# Test Checklist — Ngail: Black Market

Use after every feature change. Test in Studio (Play Solo or local multiplayer). Check the matching section plus "Always".

## Always (every feature)
- [ ] Server starts with no errors in Output.
- [ ] Client starts with no errors in Output.
- [ ] No new RemoteEvent/RemoteFunction created outside `src/shared/Network.luau`.
- [ ] Client cannot change `Cash` directly (test with a local exploit script in Studio).
- [ ] Changed config data is loaded from `FishConfig` / `GearConfig`, not hardcoded.
- [ ] Mobile layout: buttons are easy to tap, text is readable.

## Phase 0 — Foundation / Config
- [ ] `FishConfig.fish` has 7 starter fish; each fish has `width` and `height` in cooler cells (Ikan Sepat 1x1, Ikan Haruan 1x2, Ikan Keli 1x2, Ikan Baung 2x2, Ikan Toman 1x3, Ikan Patin 2x2, Ikan Kelah 2x3). Rarities include Common, Uncommon, Rare, Epic. Each fish has `rarity`, `minWeight` <= `maxWeight`, `difficulty`, `dartSpeed`.
- [ ] Every fish zone is a valid zone (`KolamParit`, `SungaiDalam`, `Swamp`, `HiddenCove`); `ZONE_NAMES` has display names for all of them.
- [ ] Fish ids are `ikan_sepat`, `ikan_haruan`, `ikan_keli` (`KolamParit`); `ikan_baung`, `ikan_toman`, `ikan_patin` (`SungaiDalam`); `ikan_kelah` (`HiddenCove`), with display names `Ikan Sepat`, `Ikan Haruan`, `Ikan Keli`, `Ikan Baung`, `Ikan Toman`, `Ikan Patin`, `Ikan Kelah`. No old English fish ids remain in `src/`.
- [ ] `GearConfig` box grids are 6x4, 7x5, 8x6; prices and stats increase per tier.
- [ ] `Network.Remotes` names are unique; each has class, direction, rate limit (for C->S), payload, and phase.
- [ ] `default.project.json` maps all three source folders.

## Phase 1 — Core Fishing Loop
### Greybox map
- [ ] All map parts under `Workspace.Map` are `Anchored = true`.
- [ ] `Map.DockPond.DockPond_Water` and `Map.DeepCreek.DeepCreek_Water` are tagged `FishingZone` and have `ZoneId` attributes `KolamParit` and `SungaiDalam`.
- [ ] SpawnLocation puts the player on the dock, not in water or inside parts.
- [ ] Player can walk from the dock to the DeepCreek dock along the path.

### Server: Bootstrap + FishingManager
- [ ] Output shows `[Ngail] Network ready: ... remotes` and `FishingManager ready` on server start.
- [ ] `ReplicatedStorage.Remotes` exists with all remotes from `Network.luau`.
- [ ] Cast facing away from water gives toast "Face the water to cast." and no catch.
- [ ] Cast at Kolam Parit with rod tier 1 reaches Bite and Reeling; fish rolled is only from `KolamParit` (Ikan Sepat, Ikan Haruan, Ikan Keli).
- [ ] Casting at Sungai Dalam with rod tier 1 is rejected with "Your rod is too weak for that zone."
- [ ] With `game.Players["Name"]:SetAttribute("DevRodTier", 2)` in the Server command bar, Sungai Dalam works and rolls only Sungai Dalam fish (Ikan Baung, Ikan Toman).
- [ ] Not pressing HOOK during the bite window ends the cast with "The fish got away!" (MissedBite).
- [ ] Holding reel raises tension; releasing lowers it.
- [ ] Progress rises only while tension is inside the green sweet-spot band (30–70).
- [ ] Below the band (slack), progress drains fast; above the band (danger), progress drains fast and tension climbs faster; tension >= 100 snaps the line (LineSnapped, no catch).
- [ ] Do not hold after hooking: the fish escapes after ~1.2s ("The fish escaped!", reason `Escaped`).
- [ ] Let progress drain to 0 and stop holding: the fish escapes; 3.5s of continuous slack also escapes the fish.
- [ ] After a catch or escape, a cast sent within 1.2s is rejected (Cooldown); after 1.2s a new cast works.
- [ ] Fish dart: easy fish (Ikan Sepat, Ikan Haruan, Ikan Keli) dart rarely and softly (small tension jump ~3-6, delay ~1.5-3.2s); Ikan Toman darts often and hard (~18 tension jump, ~0.4-0.6s).
- [ ] Progress reaches 100 -> caught, Output prints `[Ngail][Fishing]` with fish name, rarity, zone id/name, weight, base price in `RM`, and incrementing session catch count.
- [ ] `ReelResult` for a catch includes `fishId`, `rarity`, `weight` (within the fish `minWeight`..`maxWeight`), `value`, `zoneId`, `zoneName`.
- [ ] Rapid cast/reel spam is rate-limited (Cooldown).
- [ ] Clicking Cast while already fishing is rejected (Busy).
- [ ] Server never sends `fishId` before `ReelResult`.

### Client: FishingUI
- [ ] Mobile: big action button shows CAST -> HOOK! -> HOLD TO REEL -> WAIT (1.2s) -> CAST. Button uses Theme A (dark slate/charcoal, brass border, cream-amber text).
- [ ] After a caught/escaped fish, holding the input does not start a new cast; the player must release it first.
- [ ] While WAIT shows, pressing the input does nothing.
- [ ] PC: Left Click and E do the same press/hold/release. Space jumps and does not fish.
- [ ] Left Click on a UI button (or while typing in chat) does not start or change a cast.
- [ ] Cast arc bar fills during Casting, then hides.
- [ ] Bobber dips while Waiting; BITE! shows red "!" and the bite bar shrinks.
- [ ] Tension bar moves smoothly between server updates (no visible 10 Hz snapping).
- [ ] Reel bar uses Theme A: dark slate panel, aged brass border, muted teal progress fill, rust danger band, crisp cream-amber needle at the current tension (moves smoothly).
- [ ] Hint changes between `HOLD to reel`, `SWEET SPOT`, and `TOO HIGH - release!`.
- [ ] Reel panel labels the tension bar `TENSION` and the teal progress bar `PROGRESS`; both labels are readable and do not overlap the hint.
- [ ] Reel bar sits at the bottom-left, does not cover the avatar or the action button, and text fits on a small phone screen.
- [ ] Tension bar flashes red in danger; progress bar fills muted teal.
- [ ] Rod model appears in the right hand while Casting/Waiting/Bite/Reeling and disappears on Idle.
- [ ] Bobber part appears in the water at the aim point, bobs while Waiting, dips on Bite, and is removed on Idle.
- [ ] Line part connects the rod tip to the bobber and follows the character's hand.
- [ ] Catch Card appears on a catch: fish silhouette in the fish color, rarity-colored icon border and badge, thin aged-brass outer card border, Malay fish name, zone display name (`Kolam Parit` / `Sungai Dalam`) in small muted text under the badge, weight in kg, base price in `RM` (for example `RM 28`), and a styled `OK` button (dark slate + aged brass border).
- [ ] The Catch Card does not auto-hide; it stays on screen for screenshots.
- [ ] Pressing `OK` after ~0.35s hides the card; tapping/clicking the card or pressing `E` after ~0.35s also hides it. Inputs within the first 0.35s do nothing.
- [ ] Pressing `E` to dismiss the card does not start a cast; clicking the card/OK does not start a cast.
- [ ] Catch Card hides when a new cast starts.
- [ ] The 1.2s `WAIT` cooldown still runs after a catch while the card stays open.
- [ ] Escape shows the error toast "The fish escaped!".
- [ ] Error toasts show readable messages for every rejection reason.
- [ ] UI still works after respawning (`ResetOnSpawn = false`).

## Phase 2 — Cooler Grid Inventory
- [ ] `COOLER (used/max)` HUD button is visible top-right and opens the cooler panel; B key also opens/closes it.
- [ ] Catch Card has `STORE` and `RELEASE` buttons instead of `OK`.
- [ ] Cooler grid is 6x4 for the starter box and shows occupied fish in fish colors.
- [x] Tapping a fish selects it (cream-amber stroke); tapping it again cancels.
- [x] With a fish selected, empty cells stay neutral dark slate; a translucent ghost footprint preview appears over the hovered (PC) or pressed (mobile) cell, muted teal when it fits and rust red when it does not or overlaps.
- [x] Tapping a teal cell moves the fish there; tapping a rust cell does nothing and the server snapshot keeps the fish where it was.
- [x] `ROTATE` button and R key rotate the held fish 90 degrees; the silhouette rotates (Rotation 90/0) and dimensions swap (1x2 <-> 2x1) immediately in the pending slot, inspector, and ghost preview.
- [x] Inspector shows name, rarity badge, `Weight  X.XX kg`, `Size  WxH`, `Base price  RM X`, and a working 44px `DISCARD` button.
- [x] Discarding removes the fish and updates `used/max`.
- [ ] Catch Card shows a grid size badge (e.g. `1x2`) and `Stored in Cooler (used/max)` in teal, or `Cooler Full — Released!` in light rust when the cooler is full.
- [ ] Catching a fish creates a pending catch instead of auto-storing; the Catch Card offers `STORE` and `RELEASE`.
- [ ] `STORE` opens the cooler with the pending fish pre-selected; tapping a valid cell places it and clears pending.
- [ ] `RELEASE` discards the pending catch without placing it.
- [ ] A pending slot is visible in the cooler while a fish waits, with readable name, weight, and size.
- [ ] Placed tiles render as one continuous spanning tile (width x height) with a centered fish silhouette, short name, weight, and a single rarity-colored border.
- [x] `PlacePendingFish` with out-of-bounds cells or 2+ overlapping fish is rejected and pending remains; exactly 1 overlap swaps the displaced fish into the pending slot.
- [ ] `ReleasePendingFish` with no pending catch is rejected.
- [x] `MoveFish` with out-of-bounds, fractional, NaN, or wrong-type fields is rejected and the client snaps back.
- [x] Moving or discarding another player's or an unknown `uid` is rejected and the client snaps back.
- [x] Selecting a fish then placing it on its own current cells is allowed.
- [ ] Grid size follows equipped box tier (6x4, 7x5, 8x6).
- [ ] Opening the cooler blocks casting (`CoolerOpen` attribute).
- [x] Mobile layout: cells and buttons stay at least 44 px and the inspector fits on a small phone screen; the whole Cooler modal fits on short viewports via the responsive UIScale.
- [ ] COOLER HUD button is compact with a crate icon and `used/max` counter; CAST button does not clip at the bottom edge.

## Phase 2 deferred polish (done in Phase 4A)
- [x] Better visual rarity differentiation on cooler tiles (shared rarity tint + border, Phase 4A).

## Phase 3 — Economy & Black Market
- [ ] Sell removes fish and adds the correct Cash (rounding correct).
- [ ] Selling an unknown/not-owned `uid` is rejected.
- [ ] Price uses fish value x caravan price multiplier.
- [ ] Rapid sell clicks cannot double-sell or double-pay.
- [ ] Cooler swap: dropping a pending or moved fish onto exactly one fish places it and moves the displaced fish to the pending slot; dropping onto 2+ fish shows a red ghost and rejects.
- [ ] Pasar Ikan buy with a full cooler shows `Not enough cooler space for [Species] — sell or rearrange first!`, keeps the fish in stock, and does not deduct RM.
- [ ] Poisoned kolam shows slow rising toxic-green bubbles that stop when the poison ends.

## Phase 4A — Visual Rarity System & UI/UX Polish
- [ ] Common = slate, Uncommon = emerald/teal, Rare = amber/gold, Epic = amethyst/purple across every fish UI.
- [ ] Cooler fish tiles show a subtle rarity tint and crisp rarity border; mutated fish show a toxic-green border and corner dot.
- [ ] Inspector shows a rarity pill and a `[Mutated]` pill badge for mutated fish; inspector border matches.
- [ ] Pasar Ikan BUY rows show a rarity accent bar, rarity border, rarity-colored name, and uppercase rarity tag; SELL tab matches.
- [ ] Black Market picker rows show rarity accent/border/text and a `[Mutated]` badge for mutated fish.
- [ ] Catch Card background/border matches rarity; mutated catches show toxic-green border and `[Mutated]` pill.
- [ ] Hotbar active slot has a warm-amber border and brighter slate background.
- [ ] BOMB (orange-amber) and POISON (toxic-green) accents show when count > 0 and dim at 0.
- [ ] Hotbar keybind badges show `1`, `2`, `3`; BOMB/POISON count pills are in the top-right.
- [ ] No errors in Output; UI does not poll every frame.

## Phase 4 — Gear Progression
- [ ] Buying next tier deducts exact price once.
- [ ] Buying with not enough Cash is rejected.
- [ ] Skipping tiers or buying lower tiers is rejected.
- [ ] Equip changes stats/grid/zones and persists.

## Phase 5 — Persistence & Multiplayer
- [ ] First join creates default data; rejoin loads saved data.
- [ ] New fields added to defaultData appear for old saves (`reconcile`).
- [ ] DataStore failures do not crash or wipe data (pcall + retry).
- [ ] Two players see each other's world state and separate Cash/fish.

## Phase 6 — Events & World Systems
- [ ] Explosive/poison event affects only its zone, for 60–90 seconds.
- [ ] Zone event end restores normal fishing in that zone.
- [ ] Swamp and HiddenCove fish appear only in those zones.

## Phase 7 — Polish & Launch
- [ ] No UI overlap on small phone screens.
- [ ] No client or server errors during a 10-minute session.
- [ ] First-time player can finish the full loop (fish -> grid -> sell -> upgrade) without help.
