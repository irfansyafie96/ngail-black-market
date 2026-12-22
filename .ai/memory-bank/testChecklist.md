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
- [ ] `FishConfig.fish` has 5 starter fish; each shape is normalized (min x = 0, min y = 0), no duplicate cells, `size` matches cells.
- [ ] Every fish zone is a valid zone (`DockPond`, `DeepCreek`, `Swamp`, `HiddenCove`).
- [ ] `GearConfig` box grids are 4x3, 5x4, 6x5; prices and stats increase per tier.
- [ ] `Network.Remotes` names are unique; each has class, direction, rate limit (for C->S), payload, and phase.
- [ ] `default.project.json` maps all three source folders.

## Phase 1 — Map & World
- [ ] All static map parts are `Anchored = true`.
- [ ] Zone markers exist for each built zone; zones are physically separated.
- [ ] SpawnLocation puts the player on the dock, not in water or inside parts.

## Phase 2 — Fishing Core
- [ ] Cast far from water or out of rod reach is rejected by the server.
- [ ] Cast with a rod that lacks zone access is rejected.
- [ ] Spam casting/reeling is rate-limited.
- [ ] Catch result comes from server; client sees `ReelResult` and `DataChanged`.
- [ ] Fish rolled only from the current zone's pool.

## Phase 3 — Cooler Grid Inventory
- [ ] Fish cannot be placed outside the grid or overlapping another fish.
- [ ] All 4 rotations validate correctly near edges.
- [ ] Invalid rotation values are rejected.
- [ ] Grid size follows equipped box tier (4x3, 5x4, 6x5).
- [ ] Moving to a bigger box keeps existing fish valid; shrinking never drops fish.

## Phase 4 — Economy & Black Market
- [ ] Sell removes fish and adds the correct Cash (rounding correct).
- [ ] Selling an unknown/not-owned `uid` is rejected.
- [ ] Price uses fish value x caravan price multiplier.
- [ ] Rapid sell clicks cannot double-sell or double-pay.

## Phase 5 — Gear Progression
- [ ] Buying next tier deducts exact price once.
- [ ] Buying with not enough Cash is rejected.
- [ ] Skipping tiers or buying lower tiers is rejected.
- [ ] Equip changes stats/grid/zones and persists.

## Phase 6 — Persistence & Multiplayer
- [ ] First join creates default data; rejoin loads saved data.
- [ ] New fields added to defaultData appear for old saves (`reconcile`).
- [ ] DataStore failures do not crash or wipe data (pcall + retry).
- [ ] Two players see each other's world state and separate Cash/fish.

## Phase 7 — Events, Polish & Launch
- [ ] Explosive/poison event affects only its zone, for 60–90 seconds.
- [ ] Zone event end restores normal fishing in that zone.
- [ ] Swamp and HiddenCove fish appear only in those zones.
- [ ] No UI overlap on small phone screens.
