# Phase 2 — Cooler Grid Inventory Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a server-authoritative, Dredge-style grid cooler box that stores each catch, supports tap-to-select/tap-to-place moves with 90° rotation and discard, and shows the result on a Theme A HUD and Catch Card.

**Architecture:** Shared pure grid helpers (`src/shared/GridUtils.luau`) own all bounds/overlap/rotation/first-fit logic. `src/server/InventoryManager.server.luau` keeps per-player cooler state in memory, validates every move/discard, syncs full snapshots with `InventorySync`, and answers `FishingManager` through a server-only `BindableFunction` bridge. `src/client/InventoryUI.client.luau` renders the cooler and never decides validity on its own. Fish footprints are rectangular `width x height` cells.

**Tech Stack:** Roblox Studio, Luau, Rojo, Node.js + Luau CLI (`luau-lang/luau` via Rokit) for pure helper tests.

**Spec:** This plan implements the user request "Start Phase 2: Dredge-style Grid Cooler Box inventory" (2026-12-22).

## Global Constraints

- Build only Phase 2. Do not add DataStore, market selling, gear purchases, or driving.
- Server authority: never trust the client. All remotes live in `src/shared/Network.luau`. Fish/gear stats live only in `FishConfig` / `GearConfig`.
- Starter cooler: `Width = 6`, `Height = 4` (24 cells).
- Fish footprints: `ikan_sepat` 1x1, `ikan_haruan` 1x2, `ikan_keli` 1x2, `ikan_baung` 2x2, `ikan_toman` 1x3.
- `MoveFish` payload: `{ uid, x, y, rotated }`. `DiscardFish` payload: `{ uid }`. `InventorySync` is a server -> client full snapshot.
- Stored fish fields: `uid`, `fishId`, `weight`, `rarity`, `zoneId`, `basePrice`, `x`, `y`, `rotated`.
- `ReelResult` catch payload adds `stored`, `coolerUsed`, `coolerMax`.
- Theme A: dark slate/charcoal panels, aged-brass `UIStroke` borders, muted teal highlights, rust red for blocked cells, cream-amber text.
- Mobile-first: touch targets at least 44 px, tap-to-select/tap-to-place, no drag-only interaction.
- Keep the visual language of existing `FishingUI`; currency text is `RM`.
- Read all `.ai/memory-bank/` files before work; update them at the end.

## Review Focus

- A fish selected and dropped onto its own current cells must be allowed (ignore its own uid in the collision check) — pinned by `GridUtils.CanPlace` test with `ignoreUid`.
- A full cooler must reject the catch without losing the fish data and still report `coolerUsed` / `coolerMax` — pinned by `GridUtils.FirstFit` nil test; server path checked in test checklist.
- Out-of-bounds, fractional, NaN, or wrong-type payload fields from a client must be rejected without changing state — server input checks; checked in test checklist.
- Moving or discarding a `uid` owned by another player or that does not exist must be rejected and resynced — server ownership check; checked in test checklist.
- A fish that rotates into a valid fit must be found by `FirstFit` (unrotated fails, rotated fits) — pinned by `GridUtils.FirstFit` rotated test.
- A rotated fish near the right/bottom edge must not overflow the grid — pinned by `GridUtils.IsInsideGrid` rotated bounds test.
- The server snapshot after a rejected move must correct a stale client — `InventoryManager` always sends `InventorySync` after `MoveFish` / `DiscardFish`; checked in test checklist.

---

### Task 1: Shared grid helpers and footprints

**Files:**
- Create: `src/shared/GridUtils.luau`
- Modify: `src/shared/FishConfig.luau`
- Modify: `src/shared/GearConfig.luau`
- Create: `tests/run.mjs`
- Create: `tests/grid_utils.test.luau`
- Create: `tests/configs.test.luau`
- Modify: `rokit.toml` (adds `luau = "luau-lang/luau@0.751.0"`)

**Interfaces:**
- `GridUtils.GetRotatedSize(width: number, height: number, rotated: boolean) -> (number, number)` — swaps w/h when `rotated == true`.
- `GridUtils.IsInsideGrid(x: number, y: number, width: number, height: number, rotated: boolean, gridWidth: number, gridHeight: number) -> boolean` — requires integer x/y, positive width/height, and fitted rotated footprint.
- `GridUtils.GetCells(x: number, y: number, width: number, height: number, rotated: boolean) -> { { x: number, y: number } }` — absolute footprint cells, no bounds check.
- `GridUtils.CellKey(x: number, y: number) -> string` — `"x:y"`.
- `GridUtils.BuildOccupancy(items: { any }, getSize: (fishId: string) -> (number, number)) -> { [string]: string }` — maps cell key to `uid`; items need `uid`, `fishId`, `x`, `y`, `rotated`; cells outside the grid are skipped by the caller's valid placements.
- `GridUtils.CanPlace(x: number, y: number, width: number, height: number, rotated: boolean, gridWidth: number, gridHeight: number, occupied: { [string]: string }, ignoreUid: string?) -> boolean` — bounds + collision, skipping cells owned by `ignoreUid`.
- `GridUtils.FirstFit(width: number, height: number, gridWidth: number, gridHeight: number, occupied: { [string]: string }, ignoreUid: string?) -> (number?, number?, boolean?)` — row-major scan; at each cell tries unrotated then rotated; returns `nil` when nothing fits.
- `FishConfig` fish entries: `width`, `height`; remove `shape`, `size`, `GetShapeSize`.
- `GearConfig.Boxes`: tier 1 `{ Width = 6, Height = 4 }`, tier 2 `{ Width = 7, Height = 5 }`, tier 3 `{ Width = 8, Height = 6 }`.

- [ ] **Step 1: Write the failing tests**

`tests/grid_utils.test.luau`:
```lua
local GridUtils = require("GridUtils")

check(GridUtils.GetRotatedSize(1, 2, false) == 1 and select(2, GridUtils.GetRotatedSize(1, 2, false)) == 2, "unrotated size 1x2")
local rw, rh = GridUtils.GetRotatedSize(1, 2, true)
check(rw == 2 and rh == 1, "rotated size swaps to 2x1")

check(GridUtils.IsInsideGrid(0, 0, 1, 1, false, 6, 4) == true, "origin inside 6x4")
check(GridUtils.IsInsideGrid(5, 3, 1, 1, false, 6, 4) == true, "last cell inside 6x4")
check(GridUtils.IsInsideGrid(6, 0, 1, 1, false, 6, 4) == false, "x past right edge")
check(GridUtils.IsInsideGrid(0, 4, 1, 1, false, 6, 4) == false, "y past bottom edge")
check(GridUtils.IsInsideGrid(-1, 0, 1, 1, false, 6, 4) == false, "negative x")
check(GridUtils.IsInsideGrid(0.5, 0, 1, 1, false, 6, 4) == false, "fractional x")
check(GridUtils.IsInsideGrid(0, 0, 0, 1, false, 6, 4) == false, "zero width")
check(GridUtils.IsInsideGrid(5, 3, 1, 2, true, 6, 4) == true, "rotated 2x1 at right-bottom corner")
check(GridUtils.IsInsideGrid(5, 3, 1, 2, false, 6, 4) == false, "unrotated 1x2 at bottom-right overflows")

local cells = GridUtils.GetCells(2, 1, 1, 2, false)
check(#cells == 2 and cells[1].x == 2 and cells[1].y == 1 and cells[2].x == 2 and cells[2].y == 2, "vertical cells")
local rcells = GridUtils.GetCells(2, 1, 1, 2, true)
check(#rcells == 2 and rcells[1].x == 2 and rcells[1].y == 1 and rcells[2].x == 3 and rcells[2].y == 1, "rotated horizontal cells")

local occupied = { ["0:0"] = "f1" }
check(GridUtils.CanPlace(1, 0, 1, 1, false, 6, 4, occupied) == true, "free cell allowed")
check(GridUtils.CanPlace(0, 0, 1, 1, false, 6, 4, occupied) == false, "occupied cell blocked")
check(GridUtils.CanPlace(0, 0, 1, 1, false, 6, 4, occupied, "f1") == true, "own cell ignored with ignoreUid")
check(GridUtils.CanPlace(5, 3, 1, 2, false, 6, 4, {}, nil) == false, "bounds check inside CanPlace")

local occupancyItems = {
	{ uid = "a", fishId = "ikan_sepat", x = 0, y = 0, rotated = false },
	{ uid = "b", fishId = "ikan_haruan", x = 2, y = 0, rotated = false },
}
local map = GridUtils.BuildOccupancy(occupancyItems, function(fishId)
	if fishId == "ikan_sepat" then return 1, 1 end
	return 1, 2
end)
check(map["0:0"] == "a" and map["2:0"] == "b" and map["2:1"] == "b" and map["3:0"] == nil, "occupancy map")

local x, y, rot = GridUtils.FirstFit(1, 1, 6, 4, {})
check(x == 0 and y == 0 and rot == false, "first fit 1x1 empty grid")
x, y, rot = GridUtils.FirstFit(1, 2, 6, 4, { ["0:0"] = "z" })
check(x == 1 and y == 0 and rot == false, "first fit skips occupied top-left")
x, y, rot = GridUtils.FirstFit(1, 2, 3, 1, {})
check(x == 0 and y == 0 and rot == true, "first fit rotates when unrotated cannot fit")
x, y, rot = GridUtils.FirstFit(1, 1, 2, 1, { ["0:0"] = "z", ["1:0"] = "z" })
check(x == nil, "first fit nil when full")
x, y, rot = GridUtils.FirstFit(2, 2, 6, 4, { ["0:0"] = "z" })
check(x == 1 and y == 0 and rot == false, "first fit 2x2 after top-left cell")

local ux, uy, urot = GridUtils.FirstFit(2, 1, 2, 1, { ["0:0"] = "self" }, "self")
check(ux == 0 and uy == 0 and urot == false, "first fit honours ignoreUid")
```

`tests/configs.test.luau`:
```lua
local FishConfig = require("FishConfig")
local GearConfig = require("GearConfig")

local expectedSizes = {
	ikan_sepat = { 1, 1 },
	ikan_haruan = { 1, 2 },
	ikan_keli = { 1, 2 },
	ikan_baung = { 2, 2 },
	ikan_toman = { 1, 3 },
}
check(#FishConfig.fish == 5, "five fish remain")
for _, fish in ipairs(FishConfig.fish) do
	local expected = expectedSizes[fish.id]
	check(expected ~= nil, "known fish id " .. tostring(fish.id))
	check(fish.width == expected[1] and fish.height == expected[2], fish.id .. " footprint")
	check(fish.shape == nil and fish.size == nil, fish.id .. " has no legacy shape/size")
end
check(FishConfig.fish[1].value == 8 and FishConfig.fish[5].value == 78, "values unchanged")

local box1 = GearConfig.GetBox(1)
check(box1.grid.Width == 6 and box1.grid.Height == 4, "starter cooler is 6x4")
check(GearConfig.GetBoxCellCount(1) == 24, "starter cooler has 24 cells")
check(GearConfig.GetBoxCellCount(1) < GearConfig.GetBoxCellCount(2) and GearConfig.GetBoxCellCount(2) < GearConfig.GetBoxCellCount(3), "box tiers grow")
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `node tests/run.mjs`
Expected: FAIL (missing `src/shared/GridUtils.luau`, missing width/height).

- [ ] **Step 3: Implement**

`src/shared/GridUtils.luau`: pure Luau, no Roblox APIs. All functions above. `GetCells` iterates rotated w/h. `CanPlace` checks `IsInsideGrid` then cells against `occupied`, skipping `ignoreUid`. `FirstFit` loops `y = 0..gridHeight-1`, `x = 0..gridWidth-1`, tries `rotated = false` then `true`, returns at first valid.

`FishConfig.luau`: replace `shape`/`size` with `width`/`height` per fish; update header comment; delete `GetShapeSize`.

`GearConfig.luau`: update Box grids to 6x4 / 7x5 / 8x6 and descriptions to 24 / 35 / 48 slots.

`tests/run.mjs`: Node script. For each `tests/*.test.luau`, bundle a stub prelude (`check`/`require`/`Color3` stub + module sources for `GridUtils`, `FishConfig`, `GearConfig`) into a temp `.luau` file in the OS temp dir, run `luau.exe` (`$HOME/.rokit/bin/luau.exe` fallback `luau`), print output, delete temp file, exit non-zero on failure.

- [ ] **Step 4: Run tests to verify they pass**

Run: `node tests/run.mjs`
Expected: PASS for `grid_utils.test.luau` and `configs.test.luau`, exit 0.

- [ ] **Step 5: Commit**

```bash
git add src/shared/GridUtils.luau src/shared/FishConfig.luau src/shared/GearConfig.luau tests rokit.toml
git commit -m "add cooler grid helpers and fish footprints"
```

---

### Task 2: Server inventory and remote contracts

**Files:**
- Modify: `src/shared/Network.luau`
- Create: `src/server/InventoryManager.server.luau`
- Modify: `src/server/FishingManager.server.luau`

**Interfaces:**
- Remotes (Phase 2): `RequestInventory` (C->S, 2/s, `{}`), `InventorySync` (S->C, `{ gridWidth, gridHeight, used, maxCells, fish = { StoredFish... } }`), `MoveFish` (C->S, 5/s, `{ uid, x, y, rotated }`), `DiscardFish` (C->S, 5/s, `{ uid }`). Remove `PlaceFishRequest` / `RemoveFishRequest`.
- `ReelResult` catch payload adds `stored: boolean`, `coolerUsed: number`, `coolerMax: number`.
- Server bridge: `ServerStorage.NgailInventoryBridge` (BindableFunction), `Invoke("AddCatch", player, { fishId, weight, rarity, zoneId, basePrice })` -> `{ stored: boolean, coolerUsed: number, coolerMax: number, uid: string? }`.

**Steps:**
- [ ] Update `Network.Remotes`: replace Phase 2 entries; update `ReelResult` contract text.
- [ ] Create `InventoryManager.server.luau`: per-player `{ boxTier = 1, nextUid = 0, fish = {} }`, token-bucket limiter using `Network.GetContract`, `getGrid` from `GearConfig.GetBox(1).grid`, `BuildOccupancy`/`FirstFit`/`CanPlace`/`IsInsideGrid` from `GridUtils`, `sendSync`, `addCatch`, `MoveFish`/`DiscardFish`/`RequestInventory` handlers (validate types, ownership, bounds, collision; always `sendSync` after move/discard), `PlayerRemoving` cleanup, bridge `OnInvoke` for `"AddCatch"`, startup print.
- [ ] Update `FishingManager.server.luau`: wait for `ServerStorage:WaitForChild("NgailInventoryBridge")`; in catch branch invoke `"AddCatch"`, read `stored` / `coolerUsed` / `coolerMax` with safe defaults, extend Output print and `ReelResult` payload; update header comment.
- [ ] Syntax check: run `"$HOME/.rokit/bin/luau.exe" src/server/InventoryManager.server.luau` and verify the error is a runtime error (`game` nil), not a parse error.
- [ ] Commit.

---

### Task 3: Theme A cooler UI

**Files:**
- Create: `src/client/InventoryUI.client.luau`

**Interfaces:**
- Consumes remotes `RequestInventory`, `InventorySync`, `MoveFish`, `DiscardFish`; `FishConfig`, `GearConfig`, `GridUtils`.
- Sets `playerGui:SetAttribute("CoolerOpen", true/false)` so `FishingUI` blocks casts while the cooler is open.

**Steps:**
- [ ] Build `NgailInventoryUI` ScreenGui (`ResetOnSpawn = false`, `IgnoreGuiInset = true`, `DisplayOrder = 3`).
- [ ] HUD button `COOLER (used/max)` top-left, 44 px tall, Theme A (charcoal, brass stroke, cream-amber text), toggles panel on click or `B`.
- [ ] Modal panel (TextButton so clicks do not pass through): header `COOLER` + `used / max cells` + close `X`; grid container; `ROTATE (R)` button; inspector.
- [ ] Grid cells sized from `gridWidth` (max 44 px, min 24 px, 4 px gap), rebuilt on `InventorySync`. Empty cell `NOIR_BAR_BG`; occupied cell fish color; selected fish cells get cream-amber stroke.
- [ ] Selecting a fish (tap occupied cell) sets `selectedUid`, `heldRotated = fish.rotated`, lifts the fish logically (occupancy ignores its uid). With a fish selected, every cell shows an overlay: teal (`TEAL`) where `CanPlace` is true, rust (`DANGER_RUST`) otherwise.
- [ ] Tapping a valid cell sends `MoveFish { uid, x, y, rotated }` and clears selection; tapping the selected fish's own cell deselects; tapping a blocked cell does nothing.
- [ ] `ROTATE` button / `R` key toggles `heldRotated` when a fish is selected and re-renders highlights and inspector size.
- [ ] Inspector shows name, rarity badge (color from `FishConfig.RARITIES`), `Weight  X.XX kg`, `Size  WxH` (rotated), `Base price  RM X`, and `DISCARD` (rust button, 100x44) which fires `DiscardFish { uid }` and clears selection. Empty state shows a hint; buttons look disabled when nothing is selected.
- [ ] On startup fire `RequestInventory`; on `InventorySync` validate payload, rebuild state, clear stale selection, update HUD text and panel.
- [ ] Closing panel (`X`, `B`, or HUD button) clears selection and `CoolerOpen`.
- [ ] Commit.

---

### Task 4: Catch Card cooler line, size badge, and CAST stroke

**Files:**
- Modify: `src/client/FishingUI.client.luau`

**Steps:**
- [ ] Add `BRASS_BRIGHT = Color3.fromRGB(212, 174, 104)`; action button stroke uses it with `Thickness = 2.5`, `Transparency = 0`.
- [ ] Add `cardSizeBadge` + `cardSizeLabel` (`WxH`, charcoal fill, brass stroke, cream-amber text) to the right of the rarity badge; add `cardStored` small label under the price.
- [ ] Reflow Catch Card rows to fit 160 px height: name 8..32, badge/size 34..54, zone 57..70, weight 71..87, price 88..106, stored 107..121, OK 123..150.
- [ ] `showCatchCard(..., stored, coolerUsed, coolerMax)` sets size badge from `FishConfig` `width`/`height`; stored line is `Stored in Cooler (used/max)` in `TEAL_BRIGHT` when `stored == true`, else `Cooler Full — Released!` in light rust `(230, 120, 110)`.
- [ ] Pass the three new payload fields from `ReelResult`.
- [ ] Block fishing press (`onPressDown`) while `playerGui:GetAttribute("CoolerOpen") == true`.
- [ ] Syntax check both client scripts with `luau.exe` (expect runtime `game` nil error, not parse error).
- [ ] Commit.

---

### Task 5: Memory Bank and final verification

**Files:**
- Modify: `.ai/memory-bank/activeContext.md`, `systemPatterns.md`, `progress.md`, `testChecklist.md`, `projectbrief.md`, `techContext.md` (facts touched: box grids, fish footprints, tests)

**Steps:**
- [ ] Update phase table (Phase 2 implemented, needs Play test), recent changes, decisions, remote contracts, PlayerData/Inventory schema, server bridge pattern, fish footprint config, box tiers, test tooling.
- [ ] Rewrite Phase 2 section of `testChecklist.md` with checks for cooler HUD, select/rotate/place/discard, highlights, Catch Card stored line + size badge, full cooler release, server rejections, mobile layout.
- [ ] Run `node tests/run.mjs`; syntax check all changed scripts.
- [ ] Commit.

## Self-review notes
- Spec coverage: requirements 1 (FishConfig widths/heights, GridUtils helpers, starter 6x4), 2 (per-player inventory fields, catch auto-place + ReelResult fields, InventorySync/MoveFish/DiscardFish with server validation), 3 (HUD button + B, tap select/place with teal/rust highlights, ROTATE/R, inspector + DISCARD, Theme A + brightened CAST stroke, Catch Card stored line + size badge) and Memory Bank update each map to a task.
- Decided box tiers 2/3 grow to 7x5 and 8x6 so the 6x4 starter still leaves room for upgrades.
- Server script logic cannot run under the Luau CLI because it uses `game:GetService`; pure helpers and configs are test-covered, server/client behavior is covered by `testChecklist.md`.
