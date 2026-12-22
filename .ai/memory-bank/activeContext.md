# Active Context — Ngail: Black Market

## Current milestone
**Phase 2 — Cooler Grid Inventory** (implemented, needs in-Studio Play test). Phase 1 still also needs Play test.

## Recent changes (catch-result card alignment with cooler inspector)
- **Catch card layout:** aligned the catch-result card with the cooler inspector: full-width 50/50 `STORE` / `RELEASE` row (36px, bottom padding 10, 6px corners), `STORE` in muted teal and `RELEASE` in rust red.
- **Spacing:** increased the card height and added vertical gaps between the badge row, zone, weight, price, and `Pending in Cooler (X/24)` so nothing clips.
- **Checks:** `node tests/run.mjs` (55 checks) and `rojo build` pass.

## Recent changes (Phase 2 cooler UI refinement: inspect/move + inspector layout)
- **Inspect vs Move:** clicking a placed fish selects it for inspection only (`selectedUid`, `isMovingSelectedFish = false`); it does not start `GhostPreview`. A dedicated `MOVE` button in the inspector sets `isMovingSelectedFish = true` and activates the live `GhostPreview` cursor tracker. `MOVE` is disabled for pending catches because they are already in placement mode.
- **Cursor tracker:** replaced per-cell hover listeners with grid-level `updateHoverFromCursor`, driven by `UserInputService.InputChanged` and `RunService.RenderStepped`, for smooth `GhostPreview` movement and `R` rotation.
- **Selection visuals:** selected placed fish use a thicker/brighter cream-amber `UIStroke` border plus a subtle background highlight. While a selected fish is in Move mode, its original slot is dimmed with a muted border while `GhostPreview` follows the cursor.
- **Inspector layout:** restructured into a vertical stack: header row (fish name left, rarity pill right), full-width stats block (`Weight`, `Size`, `Base price`), and a full-width 50/50 `MOVE` / `DISCARD` button row. `INSPECTOR_HEIGHT` increased so nothing clips.
- **Reliability:** fixed the forward-reference nil call on `updatePanelScale` before `setPanelOpen`, and deferred `refresh()` in cell `MouseButton1Down`/`MouseEnter`/`MouseLeave` so grid rebuilds do not destroy a button mid-gesture.
- **Cleanup:** removed temporary diagnostic `print` statements; only the startup ready print remains in `InventoryManager.server.luau`.
- **Checks:** `node tests/run.mjs` passed (55 checks) and `rojo build` succeeded.

## Deferred polish (later phase)
- Better visual rarity differentiation on cooler tiles.

## Recent changes (Phase 2 cooler UI refinement: calm grid + ghost preview)
- **Calm grid:** empty cooler cells stay neutral dark slate. A translucent ghost footprint preview (muted teal if it fits, rust red if blocked) is shown only over the hovered (PC) or pressed (mobile) cell.
- **Spanning tiles:** each placed fish renders as one continuous tile spanning its `width x height` cells (accounting for `rotated`), with centered silhouette, `shortName`, weight, and a single rarity-colored border.
- **Rotation UX:** `ROTATE (R)` rotates the silhouette (`Rotation = 90`/`0`) and swaps dimensions immediately in the pending slot, inspector, and ghost preview.
- **Responsive modal:** panel uses a viewport-based `UIScale`; tighter padding/cells; the whole modal fits on shorter viewports. `COOLER` HUD button is compact with a crate icon + `used/max`. `CAST` button nudged up/inward.

## Recent changes (Phase 2 refinement: manual pending placement)
- **Manual placement:** catches are no longer auto-placed. `InventoryManager` now holds each catch as a server-side `pendingCatch`; `FishingManager` calls `AddPendingCatch` and `ReelResult` reports `pending` / `pendingUid`. New `PlacePendingFish` and `ReleasePendingFish` remotes validate and apply placement or release.
- **Catch Card:** `OK` is replaced by `STORE` and `RELEASE`. `STORE` opens the cooler with the pending fish pre-selected; `RELEASE` discards the pending catch.
- **Cooler UI:** the `COOLER` HUD button moved to the top-right. A pending-catch staging slot appears in the panel while a fish waits. Placed tiles now show a rarity-colored border plus a small fish silhouette and compact `shortName` / weight text.
- **FishConfig:** added `shortName` and `imageId` (empty string for now) for future sprites.

## Recent changes (Phase 2 cooler grid inventory)
- **Fish footprints:** each fish in `FishConfig.fish` now has `width` and `height` in cooler cells: Ikan Sepat 1x1, Ikan Haruan 1x2, Ikan Keli 1x2, Ikan Baung 2x2, Ikan Toman 1x3. Legacy `shape` / `size` / `GetShapeSize` removed. Shared pure `src/shared/GridUtils.luau` adds `GetRotatedSize`, `IsInsideGrid`, `GetCells`, `CellKey`, `BuildOccupancy`, `CanPlace`, `FirstFit`.
- **Starter cooler is 6x4 (24 cells).** Box tiers grow to 7x5 (35) and 8x6 (48) in `GearConfig.Boxes`.
- **Server inventory:** `src/server/InventoryManager.server.luau` keeps per-player in-memory inventories, auto-places each catch with first-fit (unrotated then rotated), and validates `MoveFish` and `DiscardFish` strictly on the server. It exposes `ServerStorage.NgailInventoryBridge` (`Invoke("AddCatch", player, catchData)`).
- **Remotes:** `Network.luau` now declares `RequestInventory`, `InventorySync`, `MoveFish`, `DiscardFish` for Phase 2 and removes `PlaceFishRequest` / `RemoveFishRequest`. `ReelResult` carries `stored`, `coolerUsed`, `coolerMax`. `FishingManager` calls the bridge on catch and reports the result.
- **Cooler UI:** `src/client/InventoryUI.client.luau` is a Theme A modal: `COOLER (used/max)` HUD button (B key), tap-to-select / tap-to-place grid, muted-teal valid and rust-red blocked highlights, `ROTATE (R)`, inspector (name, rarity badge, weight, size, `RM` price, `DISCARD`), and `CoolerOpen` attribute so `FishingUI` blocks casts while it is open.
- **Catch Card:** shows a grid-size badge (e.g. `1x2`) and a line `Stored in Cooler (used/max)` in teal or `Cooler Full — Released!` in light rust. The `CAST` button brass stroke is slightly brightened for mobile visibility.
- **Tests:** `tests/run.mjs` plus `tests/grid_utils.test.luau` and `tests/configs.test.luau` run pure Luau helpers with the Rokit Luau CLI (`rokit.toml` now includes `luau`).

## Recent changes (Phase 1 cosmetic polish pass)
- **Currency is Malaysian Ringgit:** Catch Card shows `Base price  RM 28` instead of `$28`. Server catch print uses `base price RM 28` and includes the zone display name.
- **Action button matches Theme A:** `CAST` / `WAIT` / `HOLD TO REEL` button uses dark charcoal `(30, 35, 40)` or slate `(20, 24, 28)` background, aged brass 2px `UIStroke`, and cream-amber text. `WAIT` uses dimmer text; `HOOK!` keeps the red urgent background. The old flat `GOLD`/`AMBER` button colors are removed.
- **Catch Card polish:**
  - Outer card stroke is now always thin aged brass (`BRASS`, 1.5px), not rarity-colored. The fish icon keeps its rarity-colored stroke.
  - New `Zone` label in small muted grey text beneath the rarity badge, showing `FishConfig.ZONE_NAMES[zoneId]` (e.g. `Kolam Parit`, `Sungai Dalam`).
  - `ReelResult` catch payload now includes `zoneId` and `zoneName`; `Network.luau` note updated.
  - Rows moved up to fit the zone line: name, badge, zone, weight, price (`RM`), `OK` button.
- **Reeling bar clarity:** added a small `TENSION` tag (brass, right side of the hint row) and a small `PROGRESS` label (teal, above the thin teal progress bar). The progress bar moved down to y=60 inside the same 74px panel.

## Earlier changes (Phase 1 UI, Content & Setting refinement pass)
- **Malaysia setting recorded** in `projectbrief.md` and `productContext.md`: realistic local habitats (pond/drain -> deep river -> future mangrove/sea), Malay fish and zone names, night-dock noir tone (*Dredge* x kampung).
- **Zone ids renamed (clean break before Phase 2/DataStore):**
  - `DockPond` -> `KolamParit` (display name `Kolam Parit`)
  - `DeepCreek` -> `SungaiDalam` (display name `Sungai Dalam`)
  - FishConfig has `ZONES` (ids) and `ZONE_NAMES` (display names). GearConfig `zoneAccess` and descriptions updated; `FishingManager` comment and `Network.luau` notes updated.
- **Malay fish names and ids** (`FishConfig.fish[]`; stats, rarities, habitats and weights unchanged):
  - `id = "ikan_sepat"`, `name = "Ikan Sepat"` (`KolamParit`)
  - `id = "ikan_haruan"`, `name = "Ikan Haruan"` (`KolamParit`)
  - `id = "ikan_keli"`, `name = "Ikan Keli"` (`KolamParit`)
  - `id = "ikan_baung"`, `name = "Ikan Baung"` (`SungaiDalam`)
  - `id = "ikan_toman"`, `name = "Ikan Toman"` (`SungaiDalam`)
  - No old English fish ids remain in `src/`.
- **Softer fish darts on easy fish** (`FishingManager`):
  - Dart impulse is now quadratic in difficulty: `2 + difficulty^2 * 18` (Ikan Sepat 2.7, Ikan Haruan 3.6, Ikan Keli 5.6, Ikan Baung 7.4, Ikan Toman 18.2). Toman stays aggressive.
  - Dart delay is stretched for easy fish: `(jitter / dartSpeed) * (1.9 - difficulty)`, clamped to `0.35..3.2s` (Ikan Sepat ~2.7-3.2s, Ikan Toman ~0.4-0.6s).
- **Reel bar Theme A (Dredge / Noir Harbour)** in `FishingUI`:
  - Panel: dark slate `(20, 24, 28)` with aged brass border `(176, 140, 78)`.
  - Bars: near-black slate background `(13, 16, 19)` with thin brass strokes; tension fill is brass (pulses red in danger); progress fill is muted teal `(92, 168, 158)`; sweet-spot band is muted teal; danger band is rust red.
  - New cream-amber **needle marker** `(255, 226, 166)` on the tension bar, moved every frame to `shownTension / 100` with dark outline.
  - Still bottom-left (`AnchorPoint (0, 1)`, position `(0, 16, 1, -24)`, `MaxSize 340x74`), clear of the avatar and action button.
- **Catch Card OK button, no auto-dismiss** (`FishingUI`):
  - Card is now 160 tall (max 320x160), slate background with rarity-colored stroke.
  - Removed the 2.0s auto-dismiss timer and `CATCH_CARD_DURATION`. The card stays until dismissed.
  - Added styled `OK` button (dark charcoal `(30, 35, 40)` + aged brass stroke) under the price row.
  - Dismiss by `OK` button, tapping/clicking the card, or pressing `E`, all after a `0.35s` input guard. `E` while the card is visible dismisses the card and does not cast.
  - The 1.2s post-catch cast cooldown (server `castCooldownUntil`, client `castLockUntil` + `WAIT` button) is unchanged.
  - Card still hides when a new cast starts.

## Earlier changes (Phase 1)
- **Greybox map in Studio** (`Workspace.Map`, all parts anchored):
  - `Map.DockPond.DockPond_Water` — Part 44x1x24, tagged `FishingZone`, attribute `ZoneId = "KolamParit"` (updated via Studio MCP).
  - `Map.DockPond.Dock` — Model: wooden Deck + 4 posts over the water.
  - `Map.DeepCreek.DeepCreek_Water` — Part 44x1x24 at x=60, tagged `FishingZone`, attribute `ZoneId = "SungaiDalam"` (updated via Studio MCP).
  - `Map.DeepCreek.CreekDock` — Model: smaller deck + 2 posts. `Map.DeepCreek.Path` connects the zones.
  - `Workspace.SpawnLocation` moved onto the dock at (0, 3.1, -9), resized to 6x1x6.
- **`src/shared/Network.luau`**: `FishingState` remote added; Phase 1 remotes `CastRequest`, `CastResult`, `FishingState`, `ReelInput`, `ReelResult`. Later-phase remotes kept with phase numbers (2 grid, 3 market, 4 gear, 5 persistence, 6 zone events).
- **`src/server/Bootstrap.server.luau`**: calls `Network.Init()` and prints the remote count.
- **`src/server/FishingManager.server.luau`**: server-authoritative state machine Casting -> Waiting -> Bite -> Reeling -> Caught/Escaped. Zone detected from aim point inside `FishingZone` parts, rod reach + rod `zoneAccess` checks, weighted fish roll (zone rarity + rod luck). Temporary session table per player (`RodTier = 1`, `CaughtCount`); prints catches and increments `CaughtCount`. Token-bucket rate limiting from `Network` contracts.
- **`src/client/FishingUI.client.luau`**: full code-built UI (cast arc, bobber dip + BITE bar, reel bar, Catch Card, toast, action button) and client-only world visuals (rod in right hand, bobber at aim point, line from rod tip to bobber).
- **Phase 1 polish:**
  - Sweet-spot reeling: tension 30–70 is the sweet spot (progress rises). Below 30 = slack (progress drains `(16 + difficulty*14)/s`). Above 70 = danger (progress drains `(8 + difficulty*16)/s`, tension climbs faster). Tension >= 100 = `LineSnapped`.
  - Idle escape: `Escaped` after `3.5s` continuous slack OR `1.2s` at 0 progress while not holding.
  - Post-catch/escape cooldown `CAST_COOLDOWN = 1.2s` on server and client; input must be released after a result before the next cast.
  - `FishConfig` fish use `minWeight` / `maxWeight`; server rolls weight (2 decimals) and sends `rarity` + `weight` in `ReelResult`.

## Recent changes (pending placement nil-call fix)
- **Root cause:** `setPanelOpen` called `updatePanelScale()` before that local function was defined (forward reference), so opening the panel crashed at that line and placement flow broke. Moved `updatePanelScale` definition above `setPanelOpen`.
- **Input fix:** `refresh()` calls in cell `MouseButton1Down`/`MouseEnter`/`MouseLeave` are now deferred with `task.defer`, so rebuilding the grid no longer destroys the button mid-gesture and `Activated` (tap-to-place) fires.
- **Cleanup:** removed the temporary `warn` in `PlacePendingFish` server handler.
- Tests: `node tests/run.mjs` (55 checks) and `rojo build` pass.

## Next steps
1. Sync `src/` to Studio (Rojo or manual copy) and Play test Phase 1 and Phase 2 together: cast, catch, check the cooler HUD, tap-to-select, valid/invalid highlights, `ROTATE`, `DISCARD`, the Catch Card cooler line and size badge, and a full cooler (`Cooler Full — Released!`).
2. Verify no Lua errors in Output for both server and client, and test mobile layout for the cooler grid and inspector.
3. Tune balance and layout if needed after Play test.
4. Proceed to Phase 3 only when the user asks.

## Active decisions
- Client sends `CastRequest { zoneId (hint only), aimPoint }`. Server detects the zone from the aim point; it never trusts `zoneId` or game results.
- Fish is rolled at cast start but its identity is not sent to the client until `ReelResult`.
- Tension model: hold raises tension, release lowers it. Sweet spot is tension 30–70: progress rises only inside it, drains faster above 70. Line snaps at 100. Server owns all of this; client only smooths the display.
- Fish `difficulty` sets tension rise, progress gain, drain rates and dart impulse (quadratic); `dartSpeed` sets dart frequency with an easy-fish delay stretch.
- Zone internal ids: `KolamParit`, `SungaiDalam`, `Swamp`, `HiddenCove`. Display names live in `FishConfig.ZONE_NAMES`.
- Fish ids are Malay snake_case (`ikan_sepat`, `ikan_haruan`, `ikan_keli`, `ikan_baung`, `ikan_toman`); `name` is the Malay display name.
- Catch Card has no timer; player dismisses it with `OK`, a tap, or `E` (0.35s guard).
- Temporary server-only test hook: Player attribute `DevRodTier` (clamped 1..3). Client reads it only to pick the aim ray length.
- Reel bar UI theme is "Theme A" (Dredge / Noir Harbour): dark slate, aged brass border, muted teal progress, cream-amber needle. The action button, Catch Card, and cooler use the same theme.
- Cooler footprints are rectangular `width x height` cells in `FishConfig`; rotation swaps them (see `GridUtils`).
- Cooler inspect and Move are separate modes: click selects inspect; only the dedicated `MOVE` button enters Move mode and enables `GhostPreview`. `MOVE` is disabled for pending catches.
- Cooler inspector uses vertical rows (header, full-width stats, 50/50 `MOVE`/`DISCARD`) to avoid clipping.
- The cooler is in-memory only for now (Phase 5 adds DataStore). `InventoryManager` is the only writer of cooler state.
- Currency is Malaysian Ringgit; display text uses `RM` (for example `RM 28`). Fish `value` and prices stay as plain numbers in config.
- Catch Card outer border is always brass; rarity color shows on the fish icon stroke and rarity badge. The card shows the zone display name beneath the badge.
- Roadmap (Phases 0–7): 0 Foundation, 1 Core Fishing Loop, 2 Cooler Grid Inventory, 3 Economy & Black Market, 4 Gear Progression, 5 Persistence & Multiplayer, 6 Zone Events & World Systems, 7 Polish & Launch.

## Project insights
- Studio place is saved to cloud (`persistedToCloud: true`, placeId 105013754535017).
- Scripts live in `src/` only; Rojo is not installed on this machine, so Studio does not have the scripts yet. Use Rojo or copy scripts into Studio to Play test.
- Water parts are `CanCollide = false`, `CanTouch = false` so the player walks on the land/Baseplate and raycasts still hit the water.
- `FishingUI` is one LocalScript; all GUI is created in code (no `.rbxmx` assets).
- Studio is connected again (instance `e8346080-72f4-44c3-bed6-ff6160db8865`). Both water part `ZoneId` attributes now hold the new ids; part/model names in Explorer are still the old `DockPond` / `DeepCreek` (optional to rename).
