# Progress — Ngail: Black Market

## Status by phase
| Phase | Scope | Status |
| --- | --- | --- |
| 0. Foundation | Memory Bank, Rojo project, shared Network/FishConfig/GearConfig | ✅ Done |
| 1. Core Fishing Loop | Greybox Kolam Parit + Sungai Dalam map, Bootstrap, FishingManager state machine, FishingUI (cast arc, bobber, Theme A tension reel, Catch Card with OK button), Malay fish/zone names | 🟡 Implemented, needs Play test |
| 2. Cooler Grid Inventory | Tetris placement, rotation, server validation, 6x4 starter grid, inventory remotes, cooler UI | 🟡 Implemented, needs Play test |
| 3. Economy & Black Market | Market stall, sell flow, caravan sale slots, pricing, Cash | 🟡 Implemented, needs Play test |
| 4. Gear Progression | Shop, rod/box/caravan tier purchases, equip, zone unlocks | 🟡 Partial (4A rarity, 4B UI redesign & `ShowToast`/Studio-safe NPC hook ready for `main`; 3D world moves to Blender + Studio; `GEAR` tab pending) |
| 5. Persistence & Multiplayer | DataStore load/save (pcall + UpdateAsync + retry + reconcile), `GetPlayerData`/`DataChanged`, leaderboard, world sync, purchasable caravan travel | 🟡 Partial (cooler/cash/consumables persist; `GetPlayerData`/`DataChanged`/leaderboard/caravan travel pending) |
| 6. Events & World Systems | Zone events (explosives/poison, 60–90s, one zone), Swamp/HiddenCove fish + zones | ⬜ Not started |
| 7. Polish & Launch | Mobile UI polish, audio/visual pass, balance, launch prep | ⬜ Not started |

## What works
- **Phase 0:** shared configs (`FishConfig` 7 fish with Epic rarity, `GearConfig` 3 rods / 3 boxes / 3 caravans, `Network` remote declarations + `Init()`/`Get()`, `EconomyUtils`, `BarterUtils`, `MarketUtils`), `default.project.json`.
- **Phase 1 (written, not yet Play tested):**
  - Greybox map in Studio: `Workspace.Map.DockPond` (water + dock), `Workspace.Map.DeepCreek` (water + creek dock + path). Water parts tagged `FishingZone` with `ZoneId` attributes `KolamParit` and `SungaiDalam` (updated and verified via Studio MCP). All parts anchored; spawn on dock. Verified with MCP (tags, attributes, anchored = true, 0 unanchored parts).
  - `Bootstrap.server.luau` initializes remotes.
  - `FishingManager.server.luau` runs the server-authoritative state machine, zone and rod-tier checks, weighted fish roll, session counter + Output print.
  - `FishingUI.client.luau` gives mobile/PC controls, cast arc bar, bobber dip indicator, tension reel bar with red danger pulse, and a Catch Card (fish icon, name, rarity badge, weight, base price).
  - Final polish pass: idle/slack escape (`Escaped`), faster slack drain, 1.2s post-catch/escape cooldown on server + client, input-release gate before a new cast, reel bar moved to bottom-left clear of the avatar, `minWeight`/`maxWeight` per fish with server-rolled weight sent in `ReelResult`.
  - UI, Content & Setting refinement pass: Malaysia setting in Memory Bank; zones renamed `DockPond` -> `KolamParit` and `DeepCreek` -> `SungaiDalam` with display names (`ZONE_NAMES`); Malay fish names and ids (`ikan_sepat` / Ikan Sepat, `ikan_haruan` / Ikan Haruan, `ikan_keli` / Ikan Keli, `ikan_baung` / Ikan Baung, `ikan_toman` / Ikan Toman); easy fish dart softer and less often (quadratic impulse, delay stretch); reel bar restyled to Theme A (slate + brass + muted teal + cream-amber needle); Catch Card auto-dismiss removed and `OK` button added (`E` and tap also dismiss after 0.35s). Studio water part `ZoneId` attributes updated to `KolamParit` and `SungaiDalam`.

## What works (Phase 2, written, not yet Play tested)
- `src/shared/GridUtils.luau`: pure grid helpers tested by `tests/grid_utils.test.luau`.
- `src/shared/FishConfig.luau`: fish footprints `width`/`height` replace legacy `shape`/`size`.
- `src/shared/GearConfig.luau`: cooler boxes are 6x4 (starter), 7x5, 8x6.
- `src/server/InventoryManager.server.luau`: in-memory cooler, first-fit auto-placement, server validation, `InventorySync`, `MoveFish`, `DiscardFish`, `RequestInventory`, bridge for `FishingManager`.
- `src/client/InventoryUI.client.luau`: Theme A cooler HUD button, modal grid, tap-to-select/place, rotation, inspector, discard.
- Phase 2 cooler UI refinement: inspect/move separation, grid-level cursor tracker, vertical inspector layout, forward-reference and mid-click rebuild fixes, diagnostic prints removed. `node tests/run.mjs` (55 checks) and `rojo build` pass.
- Catch-result card aligned with cooler inspector: 50/50 `STORE` / `RELEASE` row, teal/rust styling, and added vertical spacing.
- Phase 3 economy vertical slice: server-authoritative cash, `SELL` / `SELL ALL`, caravan-multiplier payouts, DataStore persistence with Studio fallback, and `EconomyUtils` tests.
- Phase 3 Step 3B: Pasar Ikan sell mode gating, Black Market barter (Bomb/Poison for one Rare+ fish), consumable tracking/persistence, stall proximity enforcement, `BarterUtils` tests.
- Phase 3 Step 3C: rotating wanted Rare+ species with 10-minute timer, shared 20-entry market stock with 1.2x buyback, SELL/BUY tabs, collision-enabled stalls, `MarketUtils` tests.
- Phase 3 UI polish: BUY-list `UIPadding` (6 px) so rounded cards do not clip; Pasar Ikan (Sell mode) and Black Market modals auto-close when the player walks more than 22 studs from the stall.
- Phase 3 Black Market UX polish: dual distinct wanted Rare+ species for Bomb/Poison, explicit uid fish selection with pickers and counts, inline trade status banner, `BarterResult` remote.
- Phase 3 guaranteed distinct wanted species: added Epic rarity and two Rare+ fish (`Ikan Patin` Rare, `Ikan Kelah` Epic) for 3 Rare+ species total; hardened `MarketUtils.GetDualWantedIndices`/`RotateDualWanted` to always return distinct indices when 2+ Rare+ exist; verified across 1000 slots.
- Phase 3 picker row polish: picker option text now includes fish name and rarity (e.g. `Ikan Toman (Rare) • 3.89 kg • 1x3`); crisp hover highlight and press flash for clear tap feedback.
- Phase 3 Step 3C: Bomb & Poison kolam effects — `UseBombRequest`/`UsePoisonRequest`/`ZoneEffectChanged` remotes, `KolamStateUtils` + tests, bomb shockwave/floating fish/spooked/cooldown, poison tint/mutated catches (50%, 1.8x), consumable HUD buttons, `isMutated` persistence. `node tests/run.mjs` (160 checks) and `rojo build` pass.
- Phase 3 final polish: single-fish swap (`GridUtils.GetOverlappingUids`/`ResolvePlacement`, 0 = place, 1 = swap displaced fish into pending, 2+ = invalid), Pasar Ikan `MarketBuyResult` full-cooler toast (`NoSpace`/`NoCash`/`SoldOut`; no RM deducted, fish stays in stock), toxic-green rising bubble `ParticleEmitter` on poisoned kolams. `node tests/run.mjs` and `rojo build` pass.
- `FishingUI` Catch Card now shows grid size and cooler result line; `CAST` stroke slightly brightened.
- Phase 4A visual rarity system: new `src/shared/RarityStyleUtils.luau` (Common slate, Uncommon emerald/teal, Rare amber/gold, Epic amethyst, `Mutated` toxic-green modifier with `[Mutated]` pill). Applied to cooler grid tiles, inspector, pending slot, Pasar Ikan BUY/SELL rows, Black Market picker rows, and the FishingUI Catch Card. Hotbar polish: warm-amber active slot, subtle color-coded usable BOMB/POISON slots with dimmed 0 state, keybind badges (`1`/`2`/`3`), count pills. Market stock now carries `isMutated`. `node tests/run.mjs` and `rojo build` pass.
- Phase 4B atmospheric nautical-slate UI redesign (`phase-4-visuals-environment-sfx`): new `src/shared/UITheme.luau` with cohesive slate tokens, per-panel character palettes (Cooler teal, Pasar Ikan brass, Black Market charcoal-olive), tactile rounded-shadow + gradient buttons (`TweenService` press feedback, zero `addButtonBevel` bars), 48px modal headers with non-overlapping pills and `32x32` close button, larger desktop modals (`600`/`560` max width), `88px` Pasar Ikan `BUY` cards, `132px` Black Market `WANTED` cards, sleek hotbar dock, and aligned `FishingUI` toast/cast/bite/reel/catch/action widgets. `node tests/run.mjs` (187 checks) and `rojo build` pass.
- Phase 4B wrap-up (logic-only baseline for `main`): stripped all procedural map geometry, roads, landmarks, *kampung* kit, `Baseplate`/`Lighting`/`SpawnLocation` overrides, and `SungaiDalam` relocation from `src/server/WorldBuilder.server.luau`, keeping only the Studio-safe `Workspace.CaravanLotNPC` (`Talk to Pak Mat`) -> `ShowToast` hook. Confirmed `InventoryManager.ensureStall` preserves existing Studio stall visuals/collision (`CanCollide` no longer overwritten; fallback cubes restored beside dock `(±8, 2, -6)`), and `default.project.json` leaves `Workspace`/`Lighting` unmanaged with `"$ignoreUnknownInstances": true` on `Shared`/`Server`/`Client` so imported Blender/Studio assets are never deleted. 3D world assets will be built in Blender + Studio next.

## Left to build
- Studio Play test of Phase 1 and Phase 2.
- Everything in Phases 3–7.
- Swamp and HiddenCove zones and fish entries.
- DataStore service and reconciliation.

## Known issues / gaps
- Rojo is available via Rokit (`~/.rokit/bin/rojo`); `src/` still needs to be synced to Studio before Play testing. The `phase-3-economy-black-market` work is committed.
- Studio place "Place1" is not saved to cloud (`persistedToCloud: false`).
- `DevRodTier` attribute is a temporary Phase 1 test hook (no shop/upgrade system yet).
- DataStore persistence is implemented for cash, box/caravan tier, consumables, nextUid, and cooler fish (pcall + UpdateAsync + retry + reconcile); safe fallback when DataStore is unavailable. Save on leave and BindToClose.
- `rojo build` passes; the Luau CLI parse still fails at line 19 (`GetService` nil) without a Roblox runtime, which is expected.
- (Done in Phase 4A) Better visual rarity differentiation on cooler tiles.

## Evolution of decisions
- Phase 0: normalized `{x, y}` fish shape cells; rotation at placement time. Linear tiers stored as `Owned*Tier`.
- Phase 1 (roadmap change): user renamed Phase 1 to **Core Fishing Loop**; old Phase 1 (Map & World) and old Phase 2 (Fishing Core) are merged into it, and later phases are renumbered.
- Phase 1: zone is detected server-side from the aim point on `FishingZone`-tagged parts; client `zoneId` is only a hint.
- Phase 1: `FishingState` remote added for intermediate state updates; fish identity sent only in `ReelResult`.
- Phase 1: catch toast shows fish name + base price only (no Cash yet).
- Phase 1: catch toast shows fish name + base price only (no Cash yet).
- Phase 1 polish: sweet-spot reeling model with `difficulty` and `dartSpeed` per fish; client lerps bars in `RenderStepped`; client-only rod, bobber, and line visuals. Fish `reelDifficulty` was replaced by `difficulty`.
- Phase 1 final polish: `weightRange` replaced by `minWeight`/`maxWeight`; catch toast replaced by the Catch Card; slack timeout (3.5s) or 1.2s at 0 progress while not holding -> `Escaped`; 1.2s cast cooldown on server and client; input must be released after a result before the next cast.
- Phase 1 refinement pass: game setting is Malaysia (realistic local habitats, Malay fish/zone names, night-dock noir tone). Zone ids changed before DataStore exists: `KolamParit`, `SungaiDalam`. Fish ids changed to Malay snake_case (`ikan_sepat`, `ikan_haruan`, `ikan_keli`, `ikan_baung`, `ikan_toman`); display `name` is Malay. Fish darts use quadratic difficulty impulse and an easy-fish delay stretch. Reel bar uses Theme A. Catch Card stays until the player dismisses it (`OK` / tap / `E`).
