# System Patterns — Ngail: Black Market

## Architecture
- **Server-authoritative.** Client sends intents; server validates and replies with results. Never trust client `Cash`, catch results, grid coordinates, or prices.
- **Shared.** Config and remote definitions are required by both sides from `ReplicatedStorage.Shared` (Rojo `src/shared`).
- **Server modules** in `ServerScriptService.Server` (`src/server`): PlayerDataService, FishingService, InventoryService, MarketService, GearService, ZoneEventService (planned).
- **Client modules** in `StarterPlayerScripts.Client` (`src/client`): Hub/controller scripts + UI (planned).

## Critical paths
- **Catch:** `CastRequest` -> server validates rod reach, zone access, cooldown -> roll fish from `FishConfig` by zone/rarity/luck -> `CastResult` -> bite minigame -> `ReelInput` -> server decides -> `ReelResult` + add fish to cooler (or overflow rule in Phase 2/3) -> `DataChanged`.
- **Placement:** client previews locally -> `PlaceFishRequest(uid, gridX, gridY, rotation)` -> server checks grid bounds, overlap against equipped box grid size, valid rotation -> updates `PlayerData.Cooler` -> `DataChanged`.
- **Sell:** `SellFishRequest(uid, marketId)` -> server checks fish is in cooler, market stock/slots, computes price from `FishConfig.value * caravan.PriceMultiplier` (rounded) -> adds `Cash` -> removes fish -> `DataChanged`.
- **Buy gear:** `BuyGearRequest(gearType, targetTier)` -> server checks `targetTier == ownedTier + 1` and `Cash >= price` -> deducts Cash -> raises owned tier -> `DataChanged`.

## PlayerData schema (planned, defaultData)
```lua
{
    schemaVersion = 1,
    Cash = 0,                    -- integer >= 0
    OwnedRodTier = 1,
    OwnedBoxTier = 1,
    OwnedCaravanTier = 1,
    EquippedRodTier = 1,
    EquippedBoxTier = 1,
    EquippedCaravanTier = 1,
    NextUid = 1,                 -- server-side counter for fish uids
    Cooler = {                   -- only what fits in the equipped box grid
        -- { uid = "f1", fishId = "PondMinnow", x = 0, y = 0, rotation = 90 }
    },
    Totals = { FishCaught = 0, FishSold = 0, CashEarned = 0 },
    CreatedAt = 0,
    LastSavedAt = 0,
}
```
- `reconcile(defaultData, loadedData)` fills missing keys, drops unknown keys, clamps invalid values.
- Save with `pcall` + `UpdateAsync` + retry backoff. Save on leave and on a periodic autosave.

## Remote contracts (`src/shared/Network.luau`)
All remotes live under `ReplicatedStorage.Remotes` and are created by `Network.Init()` on the server. Client uses `Network.Get(name)`.

| Name | Class | Direction | Rate limit | Phase | Payload |
| --- | --- | --- | --- | --- | --- |
| `GetPlayerData` | RemoteFunction | C->S | 1/s | 0 | request `{}` -> response `{ ok, data }` |
| `CastRequest` | RemoteEvent | C->S | 2/s | 2 | `{ zoneId, aimPoint: Vector3 }` |
| `CastResult` | RemoteEvent | S->C | - | 2 | `{ ok, reason?, castId? }` |
| `ReelInput` | RemoteEvent | C->S | 8/s | 2 | `{ castId, action }` |
| `ReelResult` | RemoteEvent | S->C | - | 2 | `{ castId, ok, fishId?, value?, reason? }` |
| `PlaceFishRequest` | RemoteEvent | C->S | 5/s | 3 | `{ uid, gridX, gridY, rotation }` |
| `RemoveFishRequest` | RemoteEvent | C->S | 5/s | 3 | `{ uid }` |
| `SellFishRequest` | RemoteEvent | C->S | 3/s | 4 | `{ uid, marketId }` |
| `BuyGearRequest` | RemoteEvent | C->S | 2/s | 5 | `{ gearType: "Rod"|"Box"|"Caravan", targetTier }` |
| `DataChanged` | RemoteEvent | S->C | - | 2 | `{ reason, data: PlayerData }` |
| `ZoneEventChanged` | RemoteEvent | S->C | - | 7 | `{ zoneId, active, eventType?, endsAt? }` |

Rules: never create an undeclared remote. Add new remotes to `Network.luau` first, with direction, rate limit, payload, and phase. Never trust client timestamps.

## Config shapes
- **Fish** (`FishConfig.fish[]`): `id`, `name`, `zone`, `rarity`, `value`, `weightRange = {min, max}`, `reelDifficulty` (0–1), `color`, `shape = { {x, y}, ... }` (normalized, rotation 0), `size = { w, h }`.
- **Rod** (`GearConfig.Rods[]`): `tier`, `id`, `name`, `price`, `reachStuds`, `reelSpeed`, `biteWindowSeconds`, `luckBonus`, `zoneAccess`.
- **Box** (`GearConfig.Boxes[]`): `tier`, `id`, `name`, `price`, `grid = { Width, Height }`.
- **Caravan** (`GearConfig.Caravans[]`): `tier`, `id`, `name`, `price`, `saleSlots`, `priceMultiplier`, `customerIntervalSeconds`, `maxStock`.

## Shared constants
- Zones: `DockPond`, `DeepCreek`, `Swamp`, `HiddenCove`.
- Rarity order: `Common`, `Uncommon`, `Rare`.
- Zone event duration: 60–90 seconds, one zone only.
