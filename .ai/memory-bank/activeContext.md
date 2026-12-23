# Active Context — Ngail: Black Market

## Current milestone
**Logic-Only Baseline Ready for `main`** (wrapping up `phase-4b-environment-stalls`). Procedural map generation has been stripped from `src/server/WorldBuilder.server.luau`; 3D world assets (landmarks, roads, ponds, *kampung* scenery, lighting) will be authored directly in **Blender + Roblox Studio** next.

## Recent changes (clean logic-only wrap-up on `phase-4b-environment-stalls`)
- **`src/server/WorldBuilder.server.luau` stripped:** removed all procedural geometry, roads, landmarks, *kampung* prop kit, `Baseplate` restyling, `Lighting` overrides, `SpawnLocation` edits, and `SungaiDalam` relocation. Now keeps only the lightweight, Studio-safe hook that adopts `Workspace.CaravanLotNPC` (if present in Studio), attaches the `"Talk to Pak Mat"` `ProximityPrompt`, and fires `ShowToast`.
- **`ShowToast` remote preserved:** `Network.ShowToast` and its client handler in `FishingUI.client.luau` (plus `"CaravanLotNPC"` in `isNearStallForE()`) remain intact for future Studio NPCs and landmarks.
- **Studio-safe stall & zone hooks:** `InventoryManager.ensureStall` no longer overwrites `CanCollide` on existing Studio `PasarIkan` / `BlackMarketNPC` parts; fallback cubes restored beside the dock (`(8, 2, -6)` and `(-8, 2, -6)`). `FishingManager.server.luau` only discovers `FishingZone`-tagged parts dynamically and never modifies their positions or visuals.
- **Rojo safety (`default.project.json`):** `Workspace` and `Lighting` remain completely unmanaged by Rojo; `"$ignoreUnknownInstances": true` added on `ReplicatedStorage`, `ServerScriptService`, `StarterPlayer`, `StarterPlayerScripts`, and the `$path`-mapped `Shared`/`Server`/`Client` nodes so imported Blender/Studio assets are never deleted on sync.
- **Next:** Merge clean logic baseline into `main`, then build and import 3D world assets in Blender + Studio (placing `PasarIkan`, `BlackMarketNPC`, `CaravanLotNPC`, and `FishingZone` water parts).

## Recent changes (Phase 4B.3: kampung kit, locked palette, road/NPC fixes, organic ponds, spawn framing)
- **Locked 16-color matte `SmoothPlastic` `PALETTE`** (`src/server/WorldBuilder.server.luau`): unified ground/hills (`GrassLight`, `GrassMoss`), earth (`LateriteTan`, `ClayBrown`), road (`Asphalt`, `Concrete`, `LaneOchre`), wood (`MerantiDark`, `TeakMid`, `BambooTan`), roofs (`Terracotta`, `SlateRoof`), and accents (`JadeTeal`, `LanternAmber`, `ToxicLime`, `Crimson`). Removed noisy `Grass`/`Pebble`/`WoodPlanks` material clash across world props & `Baseplate`.
- **Strict non-overlapping Y-layer ladder (zero Z-fighting):** Baseplate `0.00`, ground patches `0.03`, laterite dirt trails `0.08` (trimmed outside curbs), bend junctions `0.155`, asphalt road/turnaround `0.16`, ochre center dashes `0.18`, raised concrete curbs `0.36` (outside edges, trimmed `3.0` studs at bends).
- **Roadside polish:** All **6 streetlamps** placed strictly outside the concrete curb (`9.6` studs from centerline) reaching inward; added **5 weathered wooden utility poles**, **4 low wooden rail fence sections**, and a curbed turnaround shoulder past **Karavan Pak Mat**.
- **Landmark fixes:**
  - **Pasar Ikan** `(24, 0, 2)`: kept 2 ice trays, 5 fish & weighing scale; toned down lantern (`Brightness = 1.05`, `Range = 16`, `LightInfluence = 0.05` on sign); added 5 awning string-bulb dots, a wooden ***pangkin*** bench with bamboo rail, 2 gunny sacks, and a 7-part leaning bicycle silhouette.
  - **Black Market** `(-62, 0, -4)`: moved `ShadyDealerNPC` **completely outside** the van wall (`(-5.4, 0, -5.2)`) beside the hatch/crates facing the player, kept `Workspace.BlackMarketNPC` anchor + prompt at the interaction zone, added a soft amber fill lantern (`Brightness = 1.05`, `Range = 16`).
  - **`KARAVAN PAK MAT`** `(158, 0, 38)`: matte `SmoothPlastic` palette, 14-bay `XXX` steel fence, dusty caravan + `FOR SALE` sign, `PakMatNPC` / `ShowToast`.
- **Low-poly Malay *kampung* kit (`KampungScenery`):** 10 segmented leaning coconut palms (*pokok kelapa*), 8 banana clusters (*pokok pisang*), 8 *bunga raya* hibiscus bushes, 3 background *rumah kampung* silhouettes (stilts, *serambi*, stair, shuttered windows, gable roof), 5 flat moss/earth patches, and 9 stepped perimeter hill pairs encircling the horizon.
- **Organic ponds & relocated `SungaiDalam`:** irregular overhanging shore lobes, slate boulders, matte jade-teal lily pads (with crimson buds), reeds, and mooring posts around both ponds. Relocated `DeepCreek_Water` (`SungaiDalam`) to **`(118, 0.5, -52)`** (~122 studs from `KolamParit`), connected by a winding laterite trail, rustic **wooden footbridge**, and signpost (`SUNGAI DALAM • DISYORKAN: JORAN LVL 2`). Water names, `FishingZone` tags, and `ZoneId` attributes untouched so casting, Bomb floating fish, and Poison tint/bubbles require **zero code changes**.
- **Spawn framing:** hid default `SpawnLocation` (`Transparency = 1`, decal removed) on a timber/concrete arrival pad at **`(0, 0.74, 22)`** facing `(10, 0.74, -18)` — first frame shows `KolamParit` + jetty ahead, `Pasar Ikan` glowing right, road curving to `KARAVAN PAK MAT`, and palms tucking `Black Market` off left.
- **Mood lighting trio:** `ClockTime = 16.2`, balanced warm `Ambient`/`OutdoorAmbient`, `Atmosphere` (`Density = 0.31`, `Glare = 0.28`), `ColorCorrectionEffect` (`Saturation = 0.14`), subtle `SunRaysEffect` (`Intensity = 0.14`), and `DepthOfFieldEffect` disabled. No `LightingStyle`/`PrioritizeLightingQuality` scripted.

## Recent changes (Phase 4B.2: polish, roads, kolam dressing, lighting)
- **Phase 4B.1 landmark fixes (`src/server/WorldBuilder.server.luau`):**
  - **Pasar Ikan:** added 2 countertop galvanized ice trays holding **5 stylized blocky fish** (varying sizes/colors, including a purple-silver trophy fish) plus a **tabletop weighing scale** (`5` parts) resting flush on `CounterTop` (`Y = 3.86`).
  - **Black Market Caravan:** pushed the adopted `Workspace.BlackMarketNPC` ledge forward to `Z = -4.35` and repositioned `ShadyDealerNPC` to `CFrame.new(-0.8, 0.85, -3.65)` so his dark hoodie, sunglasses, and visor sit clearly in front of the dark serving window opening instead of behind the van wall.
  - **`KARAVAN PAK MAT`:** renamed the Used Caravan Lot overhead signboard to `KARAVAN PAK MAT` (`JUAL BELI KARAVAN  •  COMING SOON`), updated the `FOR SALE` subtitle (`KARAVAN TERPAKAI  •  TANYA PAK MAT`), renamed the Caretaker NPC model to `PakMatNPC`, kept anchor `Workspace.CaravanLotNPC`, and updated the prompt/toast to **Pak Mat** (`"Talk to Pak Mat"` / `"Pak Mat: Caravan's not ready yet — keep saving your RM!"`).
- **Ground & *Schedule I*–style roads (`RoadsAndLamps`):** restyled `Workspace.Baseplate` to muted Malaysian *kampung* `Grass` (`Color3.fromRGB(76, 96, 62)`, default stud textures removed, `Y = 0` flush). Built a curved `14`-stud `Asphalt` road with raised `Concrete` curbs and faded dashed center lane lines from the jetty plaza `(-2, 0, 12)` through `(34, 0, 46)` to **Karavan Pak Mat** `(96, 0, 125)`, concrete jetty walkway, Pasar Ikan forecourt spur, Sungai Dalam connector, a gritty `Pebble` dirt side path to the Black Market caravan, and **5 warm roadside streetlamps** (`PointLight`, `Shadows = false`).
- **Kolam Parit & Sungai Dalam dressing (`KolamDressing`):** framed both ponds with low earthen/slate banks leaving dock entrances open, shoreline boulders, sparse reed clusters (`CanCollide = false`), wooden mooring posts, and 2 warm jetty lanterns. **Zero changes** to `DockPond_Water`, `DeepCreek_Water`, or `FishingZones` tags/attributes.
- **Warm golden-hour lighting:** `configureLighting()` sets `ClockTime = 17.05`, `GeographicLatitude = 4.2`, `Brightness = 2.15`, warm `OutdoorAmbient` / `ColorShift_Top`, and updates `Lighting.Atmosphere` (`Density = 0.30`, `Haze = 1.5`, warm golden tint/decay) so the water, UI, and stall lanterns pop cleanly.

## Recent changes (Phase 4B.1: landmarks, NPCs, organic layout)
- **Organic layout (`src/server/WorldBuilder.server.luau`):** placed three low-part-count landmarks in `Workspace.Landmarks` at natural angles, clear of `KolamParit`/`Dock`/`Path`/`SungaiDalam` and leaving room for Phase 4B.2 roads:
  - **Pasar Ikan (`PasarIkanStall`)** at `(18, 0, 14)` facing `(0, 0, -4)` (~29 studs / ~1.8s walk from spawn `(0, 3.1, -9)`): wooden plank deck & counter (adopted `Workspace.PasarIkan`), slanted terracotta/brass awning with striped valance, 3 ice/fish display crates, warm amber lantern (`PointLight`), bold `PASAR IKAN` signboard, and **Fishmonger NPC**.
  - **Black Market (`BlackMarketCaravan`)** at `(-54, 0, 42)` facing `(0, 0, 12)` (~74 studs / ~4.6s walk from spawn): weathered olive/charcoal camper/van, sloped hood, tinted windshield, 4 wheels + fender arches, flip-up serving hatch with struts, adopted `Workspace.BlackMarketNPC` ledge, stacked crates & 2 chemical barrels, dim toxic-green lantern, gritty `BLACK MARKET` signboard, and **Shady Dealer NPC**.
  - **Used Caravan Lot (`UsedCaravanLot`)** at `(108, 0, 142)` facing `(24, 0, 26)` (~186 studs / ~11.6s walk from spawn): gravel yard pad + concrete apron, optimized iron-steel `XXX` cross-mesh fence (14 bays, continuous rails + posts + diagonals) with `12`-stud open front gate & overhead sign beam, angled dusty cream/teal parked caravan with `FOR SALE` signboard, yard pole lamp, **Caretaker / Mechanic NPC**, and `Workspace.CaravanLotNPC` `ProximityPrompt` (`Inspect Caravan`).
- **Zero mechanic regressions:** `adoptOrCreateAnchor` updates existing `Workspace.PasarIkan` and `Workspace.BlackMarketNPC` parts in place without touching `ProximityPrompt`s. `InventoryManager.server.luau` fallback positions match the new coordinates.
- **`ShowToast` remote:** declared in `src/shared/Network.luau` (`ServerToClient`, Phase 4) and handled in `src/client/FishingUI.client.luau` (maps `info`/`warn`/`success`/`error` to existing toast styling). `"CaravanLotNPC"` added to `isNearStallForE()`. Caretaker prompt fires `"Caravan's not ready yet — keep saving your RM!"`.
- **Upcoming direction recorded:**
  - **Phase 4B.2:** *Schedule I*–inspired stylized asphalt roads, curbs, streetlamps, dressed-up *Kolam Parit* & *Sungai Dalam*, and warm lighting.
  - **Phase 5+:** Purchasable caravan at the Used Caravan Lot to travel to new fishing spots, plus a simple kid-friendly `GEAR` tab (`Joran`, `Tali`, `Bait`, `Vest`).

## Recent changes (Phase 4B: nautical-slate UI redesign)
- **Shared theme & tactile button module:** new `src/shared/UITheme.luau` holds the nautical-slate palette tokens (`Backdrop` `#0F161E`, `Surface` `#182330`, `Recessed` `#0B1117`, `Text` `#F3F6F9`, `TextMuted` `#8FA1B3`, `Brass` `#E5B24C`, soft white border transparency `0.88`), per-panel accents (`Cooler` teal tackle-box, `Market` warm brass dockside, `Black` charcoal-olive), and `UITheme.Button`.
- **Tactile buttons:** removed all flat 3px `addButtonBevel` inner bottom bars from `InventoryUI` and `FishingUI`. `UITheme.Button` uses a rounded backing shadow frame (`depth` px below the face with matching `UICorner`, auto-retinted when `BackgroundColor3` changes), a vertical `UIGradient` directly on the face (without washing out text), soft dark border stroke, `GothamBlack` uppercase labels, and snappy `TweenService` press/release Y-offset feedback.
- **Modal headers & sizing:** every modal (`Cooler`, `Pasar Ikan`, `Black Market`) now has a dedicated 48px header bar with title left, capacity/countdown pill aligned cleanly left of the `32x32` close `X` button (`12px` inset), and `12px` body padding. Desktop modals scale up cleanly (`MAX_PANEL_WIDTH = 600`, `MAX_BARTER_WIDTH = 560`) and clamp to mobile viewports with `12px` side margins and scrolling bodies.
- **Layout fixes:** `coolerButton` icon/text overlap fixed (separate child `TextLabel`, no `UIPadding` shifting the crate icon); header title widths reserve space for pills + `X` (`188px` Cooler/Market, `198px` Black Market with `130px` countdown pill); inspector 3-column stat and action rows use `9px` gaps with `UDim2.new(1/3, -6, 1, 0)` for flush alignment; `setCoolerTab` defers `fitPanel`; `Escape` closes the Black Market modal.
- **Panel polish:** Cooler shows a slim visual capacity bar (`X/24`) and larger clamped grid cells (`24..64px`); Pasar Ikan `BUY` rows are `88px` tall ledger cards with bold `RM` price on the right; Black Market uses `132px` charcoal-olive `WANTED` cards for Bomb and Poison; hotbar tray is a rounded translucent dock (`64px` slots, `6px` gap/padding, active lift + warm bottom bar, `1`/`2`/`3` keycaps, high-contrast count pills).
- **`FishingUI` polish:** updated `toastFrame`, `castPanel`, `biteBar`, `reelPanel`, `actionButton` (tactile `148x96`, `18px` radius, `5px` depth, subtle brass CTA stroke), and `catchCard` (`400x232`, `cardEye` centered inside `cardBody`).
- **Polish pass (no vertical accent bars):** removed all `AccentTick` / `AccentBar` strips from `InventoryUI.client.luau`. Modal headers use a subtle `8x8` circular dot (`HeaderDot`); `Pasar Ikan BUY` (`56x56`) and `Black Market` picker (`48x48`) rows use a reusable recessed `buildFishIconSlot` holding the native fish silhouette (+ mutated dot) alongside crisp uppercase rarity/`[Mutated]` pills; `Black Market` `WANTED` cards use `48x48` recessed native bomb/poison-vial icon badges.
- **PC keybind polish:** `B` is the sole Cooler toggle keybind (`I` removed to avoid fighting Roblox camera zoom), ignored when Black Market or Pasar Ikan is open or a TextBox is focused; the top-right Cooler HUD chip shows `COOLER (B)` on keyboard devices. `E` triggers `startMoveSelected()` when the Cooler or Pasar Ikan `SELL` grid is open (button labeled `MOVE (E)` on keyboard devices), and `R` is guarded to the same grid view. `ProximityPromptService.Enabled` is disabled whenever the Cooler, Pasar Ikan, or Black Market modal is open via `syncPromptsEnabled()` / `closeBarterModal()` so `E` never leaks to stall or floating-fish prompts.
- **Fishing/reeling responsiveness fix:** replaced the server's coarse `task.wait(0.1)` reel loop with `RunService.Heartbeat` (using `dt`, 20 Hz `BROADCAST_INTERVAL = 0.05`, plus `holdDirty` for immediate next-Heartbeat sync on hold/release changes; Heartbeat disconnected immediately on `finishCast` before `InventoryBridge:Invoke` yields). Added optional `holding: boolean?` to `ReelInput` (`Network.luau`) so `hook` starts reeling already held without a second round-trip. On the client (`FishingUI.client.luau`), added immediate button press/hold feedback (`setActionVisualHeld`, works identically for `E`, mouse, and touch), `InputBegan`/`InputEnded` touch+mouse bindings, `RenderStepped` client-side tension prediction (`CLIENT_PREDICT_RISE = 32`, `CLIENT_PREDICT_DECAY = 36`, faster `alpha` = `1 - exp(-dt * 26)`) reconciled to authoritative server updates, and guarded `isNearStallForE()` to `status == "Idle"` only.
- **Checks:** `node tests/run.mjs` (6 files, 187 checks), `rojo build`, Luau syntax checks, zero `addButtonBevel` references, and zero `AccentBar`/`AccentTick` references all pass. Not yet Play-tested in Studio.

## Recent changes (Phase 4A: rarity styling, hotbar polish)
- **Shared rarity style module:** new `src/shared/RarityStyleUtils.luau` is the single source of truth for rarity colors (Common slate, Uncommon emerald/teal, Rare deep amber/gold, Epic amethyst/purple) plus the `Mutated` modifier (toxic-green accent, tint, `[Mutated]` badge). API: `GetRarityStyle`, `GetBorderColor`, `GetTintColor`, `GetTextColor`, `GetBadge`, `GetMutatedBadge`, `NormalizeRarity`.
- **Cooler grid and inspector:** fish tiles use the shared rarity tint background plus a crisp rarity `UIStroke` border; mutated tiles get a toxic-green 2.5px border and a small toxic-green corner dot. Inspector shows a rarity pill badge in shared colors, a `[Mutated]` pill badge next to it, and a rarity/mutated accent border. Pending slot uses the same accent.
- **Pasar Ikan BUY/SELL:** BUY stock rows get a rarity accent bar on the left, a rarity-tinted border, rarity-colored name, and an uppercase rarity tag on the meta line. Mutated stock entries carry `isMutated` from server to client (`InventoryManager`). SELL tab uses the styled cooler grid and inspector.
- **Black Market picker:** picker rows get a rarity accent bar and border, rarity-colored name, uppercase rarity tag, and a `[Mutated]` pill badge for mutated fish.
- **Catch Card (`FishingUI`):** card background is subtly tinted by rarity, the card/icon border matches the rarity (toxic-green and thicker when mutated), the rarity pill uses shared colors, and mutated catches show a `[Mutated]` pill badge next to it.
- **Hotbar:** active slot has a warm-amber border and brighter slate background; usable `BOMB` (muted orange-amber) and `POISON` (muted toxic-green) slots are color-coded by border, label, and count pill, and are dimmed at `0`. Each slot has a top-left keybind badge (`1`, `2`, `3`) and `BOMB`/`POISON` keep a top-right count pill.
- **Performance:** UI still updates only on server data events; no new `RenderStepped`/`Heartbeat` polling. Rarity style lookups are plain table reads.
- **Checks:** `node tests/run.mjs` and `rojo build` pass. Not yet Play-tested in Studio.

## Recent changes (Phase 3 final polish: single-fish swap, buy toast, poison bubbles)
- **Single-fish swap:** `GridUtils.GetOverlappingUids` and `GridUtils.ResolvePlacement` return `place` (0 overlaps), `swap` (1 overlapping fish) or `invalid` (out of bounds / 2+ overlaps). Wire into `tryPlacePendingFish` and `tryMoveFish`: the displaced fish becomes the new `pendingCatch` (a move swap is rejected while a pending catch already exists). Cooler ghost preview is teal for place, amber with a `SWAP` label for swap, rust red for invalid.
- **Pasar Ikan full-cooler toast:** new `MarketBuyResult` remote (`ok`, `reason`, `speciesName`, `price`). When `GridUtils.FirstFit` returns nil the server keeps the fish in `marketStock` and does not deduct RM; `InventoryUI` shows `Not enough cooler space for [Species] — sell or rearrange first!`. Also reports `NoCash` and `SoldOut`.
- **Poison bubbles:** poisoned zone water parts get a client-side `ParticleEmitter` (`NgailToxicBubbles`) with slow rising translucent toxic-green bubbles (`LightEmission = 0.35`). It is disabled and destroyed when the tint clears or the timer ends.
- **MOVE overlap click fix:** clicking a grid cell under the moving fish's own footprint (for example shifting a 2x3 fish 1 cell right) used to hit the "tap selected fish again to cancel" branch, so the move never fired. The cancel-tap now runs only in inspect mode. In MOVE mode or pending placement, a click on any cell (including cells of the moving fish) commits through `PlacePendingFish` / `MoveFish` with the normal place/swap/invalid check.
- **Checks:** `node tests/run.mjs` and `rojo build` pass. Not yet Play-tested in Studio.

## Recent changes (Phase 3 Play-test polish: floating grabs, consumable feedback, stock scrollbar)
- **Floating fish auto-place:** `InventoryManager.storeFloatingCatch` places Bomb floating-fish grabs directly into the first free cooler cell (`GridUtils.FirstFit`, rotates if needed) and syncs immediately, so rapid grabs no longer overwrite one pending catch. Only when the cooler is full does it fall back to `pendingCatches` and fire `OpenCooler` (`mode = "inspect"`).
- **Bomb cooldown + Poison feedback:** added `ConsumableResult` remote (`ok`, `item`, `reason`, `zoneId`, `zoneName`, `remainingSeconds`). Bomb cooldown rejection now toasts e.g. `Kolam Parit on bomb cooldown (38s)`; repeated Poison toasts the remaining time; missing consumables also report `NoBombs`/`NoPoisons`.
- **Poison world feedback:** `FishingUI` handles `ZoneEffectChanged`: tints the tagged `FishingZone` water part toxic green (`Color3.fromRGB(70, 214, 96)`), restores the original `Color` after `duration` (45s), and shows a top-center `TOXIC — <Zone> poisoned (Ns)` countdown banner. Server now includes `duration` and `zoneName` in the `ZoneEffectChanged` payload.
- **Pasar Ikan BUY scrollbar:** `StockList` now uses `ScrollBarThickness = 5` and `UIPadding.PaddingRight = 14` (other paddings stay 6).
- **Checks:** `node tests/run.mjs` (6 files, 160 checks) and `rojo build` pass. Not yet Play-tested in Studio.

## Recent changes (InventoryUI crash + E key fix)
- **Root cause of nil `bombs` crash:** `updateHotbar` was defined before the `inventory` local existed, so it read a global `nil` `inventory` and threw `attempt to index nil with 'bombs'` on startup. This aborted the script before `OpenCooler`/`OpenBarter` connections and `refresh()` ran -- breaking stall modals and pending-catch grid rendering. Fix: forward-declare `inventory` before `updateHotbar` and assign the full table later; guard `bombs`/`poisons` reads and `payload.consumables` in `InventorySync`.
- **E key block range:** `isNearStallForE` now uses each stall's `ProximityPrompt.MaxActivationDistance` (20) instead of hard-coded 22, so E casts at the far end of the dock while still blocked in real prompt range and while a modal is open.
- **Checks:** `node tests/run.mjs` (160 checks, 6 files) and `rojo build` pass.

## Recent changes (Black Market UX polish: guaranteed distinct wanted species)
- **Epic rarity added:** `FishConfig.RARITIES` now includes `Epic` (order 4, weight 4). `BarterUtils.RARITY_ORDER` updated to match.
- **Two new Rare+ fish:** `Ikan Patin` (Rare, SungaiDalam, 2x2) and `Ikan Kelah` (Epic, HiddenCove, 2x3). Total fish count is now 7 (was 5). Rare+ species: Ikan Toman (Rare), Ikan Patin (Rare), Ikan Kelah (Epic).
- **Distinct wanted guarantee:** `MarketUtils.GetDualWantedIndices` / `RotateDualWanted` now always return distinct indices when 2+ Rare+ species exist. Verified across 1000 rotation slots.
- **Checks:** `node tests/run.mjs` (135 checks) and `rojo build` pass.

## Recent changes (Black Market UX polish: picker row polish)
- **Picker row text:** each option now shows fish name and rarity, e.g. `Ikan Toman (Rare) • 3.89 kg • 1x3`.
- **Crisp click feedback:** picker buttons use hover highlight and a press flash (background switches to brass on `Activated`) for clear tap feedback.
- **Checks:** `node tests/run.mjs` (135 checks) and `rojo build` pass.

## Recent changes (Step 3C: Bomb & Poison kolam effects)
- **Remotes:** added `UseBombRequest`, `UsePoisonRequest`, `ZoneEffectChanged`.
- **Shared helper:** `KolamStateUtils.luau` (bomb cooldown 60s, spooked 45s with 1.25x bite window, poisoned 45s, floating fish 3-5 for 12s, mutated 50% chance with 1.8x value, proximity 25 studs) + `tests/kolam_state.test.luau` (25 checks).
- **Bomb effect:** server validates consumable/proximity/cooldown, deducts 1 Bomb, sets Spooked + 60s cooldown, broadcasts banner, spawns 3-5 floating fish parts with ProximityPrompt; any player can grab into pending catch; ungrabbed despawn after 12s.
- **Poison effect:** server validates consumable/proximity/poisoned state, deducts 1 Poison, sets Poisoned for 45s, broadcasts banner; while poisoned, catches have 50% chance to become Mutated (1.8x value, `[Mutated]` prefix in catch card and cooler inspector).
- **Client HUD:** `BOMB (X)` and `POISON (X)` buttons bottom-left, visible only when consumable count > 0.
- **isMutated** field added to StoredFish/PendingCatch/InventorySync/ReelResult and persisted.
- **Checks:** `node tests/run.mjs` (160 checks, 6 files) and `rojo build` pass.

## Recent changes (Phase 3 economy: cash, sell stall, persistence)
- **Cash:** server-authoritative `cashByPlayer` (default 0), `CashSync` remote, and a compact `RM X` pill in the top HUD. `InventorySync` also carries `cash`.
- **Sell stall:** `SellFishRequest` now sells one selected fish (`SELL`) or all fish (`SELL ALL`), pays `EconomyUtils.GetSellPrice`/`GetTotalSellPrice` using the equipped caravan multiplier, removes sold fish, and syncs cash + cooler.
- **Persistence:** `InventoryManager` loads/saves `cash`, box/caravan tier, `nextUid`, and cooler fish (uid, species, weight, x, y, rotation) with `pcall` + `UpdateAsync` + retry + `reconcilePlayerData`; safe fallback when DataStore is unavailable. Save on leave and `BindToClose`.
- **Helpers:** added `src/shared/EconomyUtils.luau` with pure sell payout helpers and `tests/economy.test.luau` (9 checks).
- **Checks:** `node tests/run.mjs` (64 checks) and `rojo build` pass.

## Recent changes (Step 3C: rotating wanted fish, market stock, stall collision)
- **Stalls:** generated `PasarIkan` and `BlackMarketNPC` parts now have `CanCollide = true` and `ProximityPrompt.MaxActivationDistance = 20`.
- **Black Market rotation:** server rotates a wanted Rare+ species every 10 minutes; `OpenBarter` carries wanted species name and `nextRotationAt`. Modal shows `Wanted: 1x [Species]` and live `Refreshes in MM:SS`. Barter validates the exact wanted fish.
- **Shared market stock:** selling at Pasar Ikan appends sold fish to a capped 20-entry server stock with 1.2x buyback markup. Pasar Ikan UI has SELL and BUY tabs; BUY checks cash and cooler space, deducts cash, auto-places fish.
- **Helpers/tests:** added `src/shared/MarketUtils.luau` and `tests/market.test.luau` (24 checks). `node tests/run.mjs` (106 checks) and `rojo build` pass.

## Recent changes (Step 3B: Pasar Ikan sell mode, Black Market barter, consumables)
- **Sell mode gating:** opening the cooler from the HUD button is Inspect/Organize mode (SELL and SELL ALL hidden; MOVE and DISCARD only). `PasarIkan` part with a `ProximityPrompt` (`ObjectText = "Pasar Ikan"`, `ActionText = "Sell Fish"`) opens the cooler in Sell mode, showing SELL and SELL ALL.
- **Server stalls:** `InventoryManager` creates `PasarIkan` and `BlackMarketNPC` parts near the dock if missing, each with a `ProximityPrompt`. Triggering fires `OpenCooler`/`OpenBarter` remotes.
- **Proximity enforcement:** `SellFishRequest` requires the player to be near `PasarIkan`; `BarterRequest` requires proximity to `BlackMarketNPC`.
- **Consumables:** server tracks `bombs` and `poisons` (default 0), persists them in DataStore, syncs them through `InventorySync`, and updates them on barter.
- **Black Market barter:** `BlackMarketNPC` prompt opens a compact dark-slate modal with TRADE BOMB and TRADE POISON buttons. Each trade costs one Rare (or higher) fish from the cooler; the server removes an eligible fish, increments the item count, and syncs cooler + consumables.
- **Helpers:** added `src/shared/BarterUtils.luau` and `tests/barter.test.luau` (18 checks).
- **Checks:** `node tests/run.mjs` (82 checks) and `rojo build` pass.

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
- (done in Phase 4A) Better visual rarity differentiation on cooler tiles.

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

## Recent changes (Black Market UX polish: dual wanted, explicit uid barter)
- **Dual wanted species:** server now rotates two distinct Rare+ species (Bomb and Poison) on the 10-minute timer via `MarketUtils.RotateDualWanted`/`GetDualWantedIndices`; `OpenBarter` carries `wantedBomb` and `wantedPoison` plus shared `nextRotationAt`. Modal shows separate `Bomb -- Wanted` and `Poison -- Wanted` lines.
- **Explicit uid barter:** `BarterRequest` now requires `uid`; server validates the exact fish belongs to the wanted species and is eligible, removes that uid, and fires `BarterResult` for inline status feedback. Client shows matching counts (`You have X / 1`), disables trades with 0 matches, and opens a compact picker to choose the exact fish.
- **Status banner:** Black Market modal shows `Traded 1x [Species] (X kg) -> +1 Bomb/Poison` (or failure message) after a trade.
- **Helpers/tests:** added `BarterUtils.CountMatching/FindFishByUid/RemoveByUid` and `MarketUtils.GetDualWantedIndices/RotateDualWanted`; `node tests/run.mjs` (120 checks) and `rojo build` pass.

## Recent changes (UI polish: BUY-list UIPadding and out-of-range auto-close)
- **BUY list padding:** `buyScroll` in `src/client/InventoryUI.client.luau` now has a `UIPadding` (6 px all sides) and stock rows/empty label are narrowed by 12 px so rounded corners do not clip against the ScrollingFrame edges; the 6 px `UIListLayout` gap remains.
- **Out-of-range auto-close:** the client `RenderStepped` loop now checks distance to the stall each frame. The Pasar Ikan panel (Sell mode only) closes when the player is more than 22 studs from `PasarIkan`; the Black Market modal closes when the player is more than 22 studs from `BlackMarketNPC`. Server-side proximity checks stay in place.
- **Checks:** `node tests/run.mjs` (106 checks) and `rojo build` pass.

## Recent changes (regression fixes: prompts, pending placement, E key, hotbar warnings)
- Fixed PasarIkan/BlackMarketNPC client listeners to close the other modal, set visibility/attributes, and open reliably.
- Pending catch placement now defers grid rebuild and clears ghost preview; sync re-renders.
- Re-enabled E key for fishing when ROD slot active; blocks near stalls and open modals.
- Added 0-count and not-near-kolam warnings for BOMB/POISON slots.
- Checks: `node tests/run.mjs` (160 checks) and `rojo build` pass.

## Next steps
1. Sync `src/` to Studio (Rojo or manual copy) and Play test Phase 1, Phase 2, and Phase 3 together: cast, catch, cooler HUD, tap-to-select, valid/invalid highlights, `ROTATE`, `DISCARD`, Catch Card cooler line and size badge, full cooler (`Cooler Full — Released!`), Pasar Ikan sell/buy tabs, Black Market barter with dual wanted pickers and status banner, stall prompts and proximity, sell/buy flows, countdown, consumable counts, persistence, tab layout, `/givefish`, auto-close, padded BUY list.
2. Verify no Lua errors in Output for both server and client, and test mobile layout for the cooler grid and inspector.
3. Tune balance, stall positions, and UI layout after Play test.
4. Proceed to Phase 4 only when the user asks.

## Active decisions
- Client sends `CastRequest { zoneId (hint only), aimPoint }`. Server detects the zone from the aim point; it never trusts `zoneId` or game results.
- Fish is rolled at cast start but its identity is not sent to the client until `ReelResult`.
- Tension model: hold raises tension, release lowers it. Sweet spot is tension 30–70: progress rises only inside it, drains faster above 70. Line snaps at 100. Server owns all of this; client only smooths the display.
- Fish `difficulty` sets tension rise, progress gain, drain rates and dart impulse (quadratic); `dartSpeed` sets dart frequency with an easy-fish delay stretch.
- Zone internal ids: `KolamParit`, `SungaiDalam`, `Swamp`, `HiddenCove`. Display names live in `FishConfig.ZONE_NAMES`.
- Fish ids are Malay snake_case (`ikan_sepat`, `ikan_haruan`, `ikan_keli`, `ikan_baung`, `ikan_toman`, `ikan_patin`, `ikan_kelah`); `name` is the Malay display name.
- Catch Card has no timer; player dismisses it with `OK`, a tap, or `E` (0.35s guard).
- Temporary server-only test hook: Player attribute `DevRodTier` (clamped 1..3). Client reads it only to pick the aim ray length.
- Reel bar UI theme is "Theme A" (Dredge / Noir Harbour): dark slate, aged brass border, muted teal progress, cream-amber needle. The action button, Catch Card, and cooler use the same theme.
- Cooler footprints are rectangular `width x height` cells in `FishConfig`; rotation swaps them (see `GridUtils`).
- Cooler inspect and Move are separate modes: click selects inspect; only the dedicated `MOVE` button enters Move mode and enables `GhostPreview`. `MOVE` is disabled for pending catches.
- Cooler inspector uses vertical rows (header, full-width stats, 50/50 `MOVE`/`DISCARD`) to avoid clipping.
- Cooler state is persisted via DataStore (cash, box/caravan tier, consumables, nextUid, cooler fish). `InventoryManager` is the only writer of cooler state; safe fallback when DataStore is unavailable.
- Currency is Malaysian Ringgit; display text uses `RM` (for example `RM 28`). Fish `value` and prices stay as plain numbers in config.
- Catch Card outer border is always brass; rarity color shows on the fish icon stroke and rarity badge. The card shows the zone display name beneath the badge.
- Roadmap (Phases 0–7): 0 Foundation, 1 Core Fishing Loop, 2 Cooler Grid Inventory, 3 Economy & Black Market, 4 Gear Progression, 5 Persistence & Multiplayer, 6 Zone Events & World Systems, 7 Polish & Launch.

## Project insights
- Studio place is saved to cloud (`persistedToCloud: true`, placeId 105013754535017).
- Scripts live in `src/` only; Rojo is available via Rokit (`~/.rokit/bin/rojo`). Sync `src/` to Studio before Play testing.
- Water parts are `CanCollide = false`, `CanTouch = false` so the player walks on the land/Baseplate and raycasts still hit the water.
- `FishingUI` is one LocalScript; all GUI is created in code (no `.rbxmx` assets).
- Studio is connected again (instance `e8346080-72f4-44c3-bed6-ff6160db8865`). Both water part `ZoneId` attributes now hold the new ids; part/model names in Explorer are still the old `DockPond` / `DeepCreek` (optional to rename).
