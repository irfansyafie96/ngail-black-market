# Progress — Ngail: Black Market

## Status by phase
| Phase | Scope | Status |
| --- | --- | --- |
| 0. Foundation | Memory Bank, Rojo project, shared Network/FishConfig/GearConfig | ✅ Done |
| 1. Map & World | Static map (dock, market, caravan spot), zone markers, server/client bootstrap, minimal HUD | ⬜ Not started |
| 2. Fishing Core | Cast, bite minigame, server catch resolution, `CastRequest`/`ReelInput`/`ReelResult`/`DataChanged` | ⬜ Not started |
| 3. Cooler Grid Inventory | Tetris placement, rotation, server validation, box tiers grid size | ⬜ Not started |
| 4. Economy & Black Market | Market stall, sell flow, caravan sale slots, pricing, Cash | ⬜ Not started |
| 5. Gear Progression | Shop, rod/box/caravan tier purchases, zone unlocks, equip | ⬜ Not started |
| 6. Persistence & Multiplayer | DataStore load/save (pcall + UpdateAsync + retry + reconcile), leaderboard, shared world sync | ⬜ Not started |
| 7. Events, Polish & Launch | Zone events (explosives/poison, 60–90s, one zone), Swamp/HiddenCove fish, mobile UI polish, audio/visual pass | ⬜ Not started |

## What works
- Shared config modules compile-ready as pure data (no runtime wiring yet):
  - `FishConfig`: 5 fish — Pond Minnow, Gutter Perch, Mudbelly Catfish (`DockPond`); Creek Trout, Rustjaw Pike (`DeepCreek`).
  - `GearConfig`: 3 rods, 3 boxes (4x3 / 5x4 / 6x5), 3 caravans.
  - `Network`: all Phase 0–7 remotes declared; `Init()` and `Get()` helpers exist.
- `default.project.json` created for Rojo.

## Left to build
- Everything in Phases 1–7 listed above.
- Swamp and HiddenCove fish entries.
- DataStore service and reconciliation.

## Known issues / gaps
- `src/server` and `src/client` contain only `.gitkeep` placeholders; no server or client code exists yet.
- Rojo install not verified locally.
- Studio place "Place1" is unsaved to cloud (`persistedToCloud: false`) and has no game content.
- `Network.Init()` is not called yet.

## Evolution of decisions
- Phase 0: chose normalized `{x, y}` cell lists for fish shapes; rotation handled at placement time.
- Phase 0: linear tiers stored as `OwnedRodTier` / `OwnedBoxTier` / `OwnedCaravanTier`.
- Phase 0: full `PlayerData` snapshot over `DataChanged` for simplicity; can move to diffs later if payload grows.
