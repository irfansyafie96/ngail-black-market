# Tech Context — Ngail: Black Market

## Stack
- **Engine:** Roblox Studio (Luau).
- **Project sync:** Rojo. `default.project.json` maps ONLY script folders (with `"$ignoreUnknownInstances": true` on parent services and `$path` nodes so Studio/Blender assets are never deleted):
  - `src/shared` -> `ReplicatedStorage.Shared`
  - `src/server` -> `ServerScriptService.Server`
  - `src/client` -> `StarterPlayer.StarterPlayerScripts.Client`
- `Workspace` and `Lighting` are **unmanaged by Rojo**; 3D world models, Blender imports, ponds, stalls, and lighting are authored directly in Studio.
- **Version control:** GitHub (`ngail-black-market`) + Studio Cloud save.

## Layout
```
.ai/memory-bank/        Memory Bank docs
default.project.json    Rojo project file
src/shared/             Network.luau, FishConfig.luau, GearConfig.luau, GridUtils.luau, EconomyUtils.luau, BarterUtils.luau, MarketUtils.luau, KolamStateUtils.luau, RarityStyleUtils.luau, UITheme.luau
src/server/             Bootstrap.server.luau, FishingManager.server.luau, InventoryManager.server.luau, WorldBuilder.server.luau
src/client/             FishingUI.client.luau, InventoryUI.client.luau
```
With Rojo, `Bootstrap.server.luau` and `FishingManager.server.luau` become Scripts in `ServerScriptService.Server`; `FishingUI.client.luau` becomes a LocalScript in `StarterPlayerScripts.Client`.

## Constraints
- Roblox limits: RemoteEvent payloads should stay small; `FishingState` is sent at 10 Hz only while reeling.
- DataStore size/value limits apply; `PlayerData` must stay compact and JSON-safe (no Color3/Vector3 in saved data; `Cooler` entries are plain numbers/strings).
- Mobile-first controls and UI.
- Static map parts must be `Anchored = true`.

## Dependencies
- Rojo CLI — available via Rokit (`~/.rokit/bin/rojo`); `luau` CLI also available via Rokit for tests. Scripts sync with Rojo or copy into Studio to test.
- No external packages; everything is standard Roblox APIs + Luau.

## Tool patterns
- `WorldBuilder.server.luau` is a lightweight Studio-safe NPC hook only (adopts `Workspace.CaravanLotNPC` for the `Talk to Pak Mat` -> `ShowToast` prompt; never creates or modifies map geometry, `Lighting`, `Baseplate`, `SpawnLocation`, or ponds).
- Read all Memory Bank files at the start of each task.
- Keep fish/gear numbers inside config modules only; do not hardcode stats in services or UI.
- Server-only test hook for rod tiers during Play: `game.Players["Name"]:SetAttribute("DevRodTier", 2)` in the Server command bar.

## Studio state (Phase 1)
- `Workspace.Map` greybox built with MCP `execute_luau`:
  - `DockPond` model: `DockPond_Water` (44x1x24, tagged `FishingZone`, `ZoneId=DockPond`), `Dock` (Deck + Post1-4).
  - `DeepCreek` model: `DeepCreek_Water` (44x1x24, tagged `FishingZone`, `ZoneId=DeepCreek`), `CreekDock` (Deck + Post1-2), `Path`.
- **Zone rename done in Studio:** `DockPond_Water` has `ZoneId = "KolamParit"` and `DeepCreek_Water` has `ZoneId = "SungaiDalam"` (set and verified via MCP `execute_luau`, both still tagged `FishingZone`). Part/model names are still `DockPond` / `DeepCreek`; renaming them is optional.
- `Workspace.SpawnLocation`: 6x1x6 at (0, 3.1, -9) on the pond dock.
- All parts anchored (verified: 0 unanchored parts).
- Scripts are not in Studio yet (no Rojo sync). Place is saved to cloud (placeId 105013754535017).
