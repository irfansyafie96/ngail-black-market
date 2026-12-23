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
check(GridUtils.IsInsideGrid(4, 3, 1, 2, true, 6, 4) == true, "rotated 2x1 at right-bottom corner")
check(GridUtils.IsInsideGrid(5, 3, 1, 2, true, 6, 4) == false, "rotated 2x1 one cell too far right")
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

-- Single-fish swap resolution (Resident Evil style).
local swapMap = { ["0:0"] = "a", ["1:0"] = "b", ["2:0"] = "c", ["1:1"] = "b" }
local overlapUids = GridUtils.GetOverlappingUids(1, 0, 1, 2, false, 6, 4, swapMap)
check(#overlapUids == 1 and overlapUids[1] == "b", "overlapping uids are distinct")

local pmode, pswap = GridUtils.ResolvePlacement(3, 1, 1, 1, false, 6, 4, swapMap)
check(pmode == "place" and pswap == nil, "0 overlaps = place")

pmode, pswap = GridUtils.ResolvePlacement(1, 0, 1, 1, false, 6, 4, swapMap)
check(pmode == "swap" and pswap == "b", "1 overlap = swap with displaced uid")

pmode, pswap = GridUtils.ResolvePlacement(1, 0, 1, 2, false, 6, 4, swapMap)
check(pmode == "swap" and pswap == "b", "1 fish covering both overlapped cells = swap")

pmode, pswap = GridUtils.ResolvePlacement(0, 0, 2, 1, false, 6, 4, swapMap)
check(pmode == "invalid" and pswap == nil, "2 overlaps = invalid")

pmode, pswap = GridUtils.ResolvePlacement(5, 3, 1, 2, false, 6, 4, swapMap)
check(pmode == "invalid" and pswap == nil, "out of bounds = invalid")

pmode, pswap = GridUtils.ResolvePlacement(1, 0, 1, 2, false, 6, 4, swapMap, "b")
check(pmode == "place" and pswap == nil, "ignoreUid ignores own cells during resolution")

pmode, pswap = GridUtils.ResolvePlacement(0, 0, 2, 1, false, 6, 4, swapMap, "b")
check(pmode == "swap" and pswap == "a", "ignoreUid still reports the other overlapping fish")

pmode, pswap = GridUtils.ResolvePlacement(0, 0, 3, 1, false, 6, 4, swapMap, "b")
check(pmode == "invalid" and pswap == nil, "ignoreUid still rejects 2+ other overlaps")

check(#GridUtils.GetOverlappingUids(5, 3, 1, 2, false, 6, 4, swapMap) == 0, "out-of-bounds overlap list is empty")
