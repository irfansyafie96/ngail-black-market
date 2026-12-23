# System Patterns — Ngail: Black Market

## Architecture
- **Server-authoritative.** Client sends intents; server validates and replies with results. Never trust client `Cash`, catch results, grid coordinates, or prices.
- **Shared.** Config, remote definitions, and pure helpers are required by both sides from `ReplicatedStorage.Shared` (Rojo `src/shared`): `FishConfig`, `GearConfig`, `Network`, `GridUtils`, `EconomyUtils`, `BarterUtils`, `MarketUtils`, `KolamStateUtils`, `RarityStyleUtils`.
- **Rarity styling (Phase 4A):** `RarityStyleUtils` is the single source of truth for fish UI colors. Each rarity has `accent` (border/accent bar), `tint` (subtle dark background), `badge`/`badgeText` (high-contrast pill), and `text` (readable accent text). `MUTATED` is a modifier that layers over any rarity with a toxic-green accent and a `[Mutated]` pill badge. `InventoryUI` and `FishingUI` read these colors on data events only; no per-frame UI polling.
- **Server** (`ServerScriptService.Server`, `src/server`):
  - `Bootstrap` — calls `Network.Init()` at startup.
  	  - `FishingManager` — Phase 1 fishing state machine, zone detection, rod access, fish roll, session counters.
	  - `InventoryManager` — Phase 2 in-memory cooler grid per player, first-fit auto-placement, server validation of `MoveFish` / `DiscardFish`, `InventorySync`, and the `NgailInventoryBridge` BindableFunction used by `FishingManager`.
  - `WorldBuilder` — lightweight Studio-safe NPC hook (adopts `Workspace.CaravanLotNPC` if present, attaches `Talk to Pak Mat` prompt, fires `ShowToast`; zero procedural geometry or lighting overrides).
  - Planned: PlayerDataService, MarketService, GearService, ZoneEventService.
- **Client** (`StarterPlayerScripts.Client`, `src/client`):
  	  - `FishingUI` — Phase 1 UI (cast arc, bobber, tension reel, Catch Card, toast).
  - `InventoryUI` — Phase 2 cooler HUD button, modal grid, tap-to-select/place, rotation, inspector, discard.
  - Planned: MarketUI, ShopUI, HUD.

## Zone pattern
- Fishing zones are static `BasePart`s tagged `FishingZone` in `Workspace.Map` with attribute `ZoneId` (string: `KolamParit`, `SungaiDalam`, `Swamp`, `HiddenCove`). Display names: `Kolam Parit`, `Sungai Dalam`, `Swamp`, `Hidden Cove` (`FishConfig.ZONE_NAMES`).
- Setting is Malaysia; fish ids are Malay snake_case (`ikan_sepat`, `ikan_haruan`, `ikan_keli`, `ikan_baung`, `ikan_toman`) and display names are Malay (`Ikan Sepat`, `Ikan Haruan`, `Ikan Keli`, `Ikan Baung`, `Ikan Toman`).
- Parts are `CanCollide = false`, `CanTouch = false`, `Anchored = true`.
- Server detects the zone by testing the aim point against each tagged part's local bounds (with small margins). Client `zoneId` is only a hint.

## Critical paths
- **Fishing (Phase 1):**
  1. Client raycasts to a `FishingZone` part -> `CastRequest { zoneId, aimPoint }`.
  2. Server: rate limit -> payload/aim point sanity -> not busy -> character root exists -> rod from `GearConfig` (tier) -> distance <= `reachStuds + 2` -> zone detected from aim point -> `zoneAccess` contains zone -> weighted fish roll from `FishConfig` (zone pool, rarity weight, luck boosts Uncommon/Rare).
  3. Server: `CastResult { ok, castId }` + `FishingState Casting`.
  4. After 0.65s -> `Waiting` (1.3–3.6s) -> `Bite` (duration = rod `biteWindowSeconds`).
  5. Client `ReelInput { castId, action }`: `hook` during Bite starts Reeling; `hold`/`release` toggle during Reeling.
  6. Server ticks every 0.1s. Hold -> tension += (18 + difficulty*42) * dt; release -> tension -36/s. Sweet spot band = tension 30..70: inside it progress += (30 * reelSpeed / (1 + difficulty*0.9)) * dt; below 30 (slack) progress -= (16 + difficulty*14) * dt; above 70 (danger) tension += difficulty*22*dt and progress -= (8 + difficulty*16) * dt. Fish dart: every `clamp((jitter / dartSpeed) * (1.9 - difficulty), 0.35, 3.2)` seconds tension jumps by `2 + difficulty*difficulty*18` (easy fish dart rarely and softly; Ikan Toman darts often and hard). Tension >= 100 -> `ReelResult { ok=false, reason="LineSnapped" }`. Slack for 3.5s, or 1.2s at 0 progress while not holding -> `reason="Escaped"`. Progress >= 100 -> catch (weight rolled from `minWeight`/`maxWeight`, session `CaughtCount += 1`, Output print, `ReelResult { ok=true, fishId, rarity, weight, value, zoneId }`). Bite timeout -> `reason="MissedBite"`.
  7. Every cast end starts a 1.2s cooldown (`castCooldownUntil[player]`); `CastRequest` during the cooldown is rejected with `Cooldown`. Server sends `FishingState Reeling { tension, progress, danger, sweetMin, sweetMax }` each tick. Fish identity is sent only in `ReelResult`. Client keeps server values as targets and lerps the tension/progress bars in `RunService.RenderStepped`.
  8. Client-only visuals: low-poly rod model welded to the right hand (`NgailFishingRodVisual`), bobber part at the aim point (anchored, red ball, bobs in Waiting, dips in Bite), and a thin line part from the rod tip to the bobber. All removed on Idle.
  9. Client Catch Card (center) replaces the catch toast: fish silhouette (fish `color`, rarity-colored border/badge), name, rarity, weight, base price. No auto-dismiss: the player dismisses it with the `OK` button, a tap/click on the card, or `E`, all after a 0.35s input guard (`CATCH_CARD_INPUT_GUARD`). `E` while the card is visible only dismisses the card. After a result the client sets `requireRelease` if the input was held and locks casting for 1.2s (`castLockUntil`), showing `WAIT` on the action button.
  10. Reel bar uses Theme A (Dredge / Noir Harbour): dark slate panel, aged brass border, muted teal progress fill, brass tension fill, cream-amber needle marker, rust danger band. Position stays bottom-left.
- **Cooler placement (Phase 2):** `FishingManager` calls `InventoryManager` through `ServerStorage.NgailInventoryBridge:Invoke("AddCatch", player, catchData)` on every catch. `InventoryManager` uses `GridUtils.FirstFit` (unrotated then rotated) against the equipped box grid. Client moves use `MoveFish { uid, x, y, rotated }` and `DiscardFish { uid }`; the server validates ownership, integer bounds, and overlap (ignoring the moved fish's own cells), then sends `InventorySync`. `RequestInventory` lets the client ask for the snapshot after joining.
- **Sell (Phase 3 planned):** `SellFishRequest(uid, marketId)` -> server checks fish is in cooler, market stock/slots, computes price from `FishConfig.value * caravan.PriceMultiplier` (rounded) -> adds `Cash` -> removes fish -> `DataChanged`.
- **Buy gear (Phase 4 planned):** `BuyGearRequest(gearType, targetTier)` -> server checks `targetTier == ownedTier + 1` and `Cash >= price` -> deducts Cash -> raises owned tier -> `DataChanged`.

## PlayerData schema (planned, defaultData — Phase 5)
```lua
-- Persisted shape (InventoryManager.defaultPlayerData / reconcilePlayerData):
{
    Cash = 0,                    -- integer >= 0
    Bombs = 0,                   -- consumable count (default 0)
    Poisons = 0,                 -- consumable count (default 0)
    boxTier = 1,                 -- equipped cooler box tier (1..MAX_BOX_TIER)
    caravanTier = 1,             -- equipped caravan tier (1..MAX_CARAVAN_TIER)
    nextUid = 0,                 -- server-side counter for fish uids
    fish = {                     -- cooler contents that fit in the equipped box grid
        -- { uid = "f1", fishId = "ikan_sepat", weight = 0.5, x = 0, y = 0, rotated = false }
    },
}
-- Note: Owned*Tier / Equipped*Tier / RodTier / Totals / timestamps are planned (Phase 4/5)
-- and not yet persisted; rod tier is still a session-only DevRodTier attribute.
```
- `reconcile(defaultData, loadedData)` fills missing keys, drops unknown keys, clamps invalid values.
- Save with `pcall` + `UpdateAsync` + retry backoff. Save on leave and on a periodic autosave.
- Phase 1 temporary: per-player `sessions[player] = { RodTier = 1, CaughtCount = 0 }` plus optional Player attribute `DevRodTier` (server set only).

## Remote contracts (`src/shared/Network.luau`)
All remotes live under `ReplicatedStorage.Remotes` and are created by `Network.Init()` on the server. Client uses `Network.Get(name)`. Server uses a token-bucket limiter based on each contract's `rateLimitPerSecond`.

| Name | Class | Direction | Rate limit | Phase | Payload |
| --- | --- | --- | --- | --- | --- |
| `CastRequest` | RemoteEvent | C->S | 2/s | 1 | `{ zoneId, aimPoint: Vector3 }` |
| `CastResult` | RemoteEvent | S->C | - | 1 | `{ ok, reason?, castId? }` |
| `FishingState` | RemoteEvent | S->C | - | 1 | `{ castId, state, zoneId?, tension?, progress?, danger?, sweetMin?, sweetMax?, biteWindowSeconds? }` |
| `ReelInput` | RemoteEvent | C->S | 12/s | 1 | `{ castId, action: "hook"\|"hold"\|"release" }` |
| `ReelResult` | RemoteEvent | S->C | - | 1 | `{ castId, ok, fishId?, rarity?, weight?, value?, zoneId?, zoneName?, stored?, pending?, pendingUid?, coolerUsed?, coolerMax?, reason? }` |
| `RequestInventory` | RemoteEvent | C->S | 2/s | 2 | `{}` |
| `InventorySync` | RemoteEvent | S->C | - | 2 | `{ gridWidth, gridHeight, used, maxCells, fish: { uid, fishId, weight, rarity, zoneId, basePrice, x, y, rotated }, pending: { uid, fishId, weight, rarity, zoneId, basePrice }? }` |
| `MoveFish` | RemoteEvent | C->S | 5/s | 2 | `{ uid, x, y, rotated }` |
| `DiscardFish` | RemoteEvent | C->S | 5/s | 2 | `{ uid }` |
| `PlacePendingFish` | RemoteEvent | C->S | 5/s | 2 | `{ x, y, rotated }` |
| `ReleasePendingFish` | RemoteEvent | C->S | 2/s | 2 | `{}` |
| `SellFishRequest` | RemoteEvent | C->S | 3/s | 3 | `{ uid, marketId }` |
| `CashSync` | RemoteEvent | S->C | - | 3 | `{ cash }` |
| `OpenCooler` | RemoteEvent | S->C | - | 3 | `{ mode: "inspect"\|"sell" }` |
| `OpenBarter` | RemoteEvent | S->C | - | 3 | `{ wantedBomb, wantedPoison, nextRotationAt }` |
| `BarterRequest` | RemoteEvent | C->S | 3/s | 3 | `{ item: "Bomb"\|"Poison", uid }` |
| `BarterResult` | RemoteEvent | S->C | - | 3 | `{ ok, item?, speciesName?, weight?, message? }` |
| `BuyMarketFishRequest` | RemoteEvent | C->S | 5/s | 3 | `{ id }` |
| `MarketStockSync` | RemoteEvent | S->C | - | 3 | `{ stock: [...] }` |
| `UseBombRequest` | RemoteEvent | C->S | 2/s | 3 | `{}` |
| `UsePoisonRequest` | RemoteEvent | C->S | 2/s | 3 | `{}` |
| `ZoneEffectChanged` | RemoteEvent | S->C | - | 3 | `{ zoneId, effect, endsAt? }` |
| `BuyGearRequest` | RemoteEvent | C->S | 2/s | 4 | `{ gearType: "Rod"\|"Box"\|"Caravan", targetTier }` |
| `ShowToast` | RemoteEvent | S->C | - | 4 | `{ message, tone?: "info"\|"warn"\|"success"\|"error", duration? }` |
| `GetPlayerData` | RemoteFunction | C->S | 1/s | 5 | request `{}` -> response `{ ok, data }` |
| `DataChanged` | RemoteEvent | S->C | - | 5 | `{ reason, data: PlayerData }` |
| `ZoneEventChanged` | RemoteEvent | S->C | - | 6 | `{ zoneId, active, eventType?, endsAt? }` |

Reason codes (Phase 1): cast `Cooldown`, `Busy`, `InvalidRequest`, `NoCharacter`, `OutOfReach`, `NotWater`, `ZoneLocked:<zoneId>`, `NoFish`; result `MissedBite`, `LineSnapped`, `Escaped`, `Cancelled`.

Rules: never create an undeclared remote. Add new remotes to `Network.luau` first, with direction, rate limit, payload, and phase. Never trust client timestamps.

## Config shapes
- **Fish** (`FishConfig.fish[]`): `id` (Malay snake_case), `name` (Malay display name), `zone`, `rarity`, `value`, `minWeight`, `maxWeight` (kg), `difficulty` (0.2–1.0), `dartSpeed` (0.5–2.0), `color`, `shape = { {x, y}, ... }` (normalized, rotation 0), `size = { w, h }`.
- **Rod** (`GearConfig.Rods[]`): `tier`, `id`, `name`, `price`, `reachStuds`, `reelSpeed`, `biteWindowSeconds`, `luckBonus`, `zoneAccess`.
- **Box** (`GearConfig.Boxes[]`): `tier`, `id`, `name`, `price`, `grid = { Width, Height }`.
- **Caravan** (`GearConfig.Caravans[]`): `tier`, `id`, `name`, `price`, `saleSlots`, `priceMultiplier`, `customerIntervalSeconds`, `maxStock`.

## Shared constants
- Zones: `KolamParit` (`Kolam Parit`), `SungaiDalam` (`Sungai Dalam`), `Swamp`, `HiddenCove` (`Hidden Cove`).
- Rarity order: `Common`, `Uncommon`, `Rare`, `Epic` (Epic added for Black Market distinct-wanted-species guarantee).
- Zone event duration: 60–90 seconds, one zone only.
