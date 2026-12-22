# Active Context — Ngail: Black Market

## Current milestone
**Phase 0 — Foundation** (just completed).

## Recent changes
- Created the Memory Bank in `.ai/memory-bank/` (6 core files + `testChecklist.md`).
- Added `default.project.json` for Rojo (`src/server`, `src/client`, `src/shared`).
- Added `src/shared/Network.luau`: declared all planned remotes with directions, rate limits, payload shapes, and phases. No runtime creation yet except `Network.Init()` helper.
- Added `src/shared/FishConfig.luau`: 5 starter fish with Tetris shapes across `DockPond` and `DeepCreek`. Swamp and HiddenCove are declared but have no fish yet.
- Added `src/shared/GearConfig.luau`: 3 rod tiers, 3 cooler box grid tiers (4x3, 5x4, 6x5), 3 caravan tiers.
- Added empty `.gitkeep` files in `src/server` and `src/client` so Rojo has both paths. No scripts yet.

## Next steps (Phase 1 — Map & World)
1. Create `src/server` bootstrap script (`init.server.luau`) that calls `Network.Init()`.
2. Build the static map: dock, shop/market stall, caravan parking spot, and zone markers for `DockPond` and `DeepCreek` (start small).
3. Mark all static parts `Anchored = true`.
4. Add `src/client` bootstrap and a minimal HUD (Cash + zone name).

## Active decisions
- Fish shape = list of normalized `{x, y}` integer cells. Rotation is done at placement time (0/90/180/270 degrees); config stores rotation 0 only.
- Tiers are linear: owning tier N implies owning all lower tiers. `PlayerData` stores `OwnedRodTier`, `OwnedBoxTier`, `OwnedCaravanTier`.
- Rod tiers gate zone access via `zoneAccess` in `GearConfig`.
- Remotes are declared up front in `Network.luau` with a `phase` field; only create/use them in their phase.
- `DataChanged` sends a full sanitized `PlayerData` snapshot to keep client sync simple in early phases.

## Project insights
- Workspace in the open Studio place ("Place1") has only default objects: Camera, Baseplate (+Texture), Terrain, SpawnLocation (+Decal). No game content yet.
- No DataStore code exists yet; must follow pcall + UpdateAsync + retry + `reconcile(defaultData, loadedData)` when Phase 6 starts.
