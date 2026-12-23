--[[
	GridUtils.luau — Pure grid helpers for the cooler box inventory.

	No Roblox APIs: safe to require on the server, the client, and in Luau tests.
	A fish footprint is a rectangle of width x height cells. Rotation is a
	boolean: rotated = true swaps width and height.

	Occupancy maps use GridUtils.CellKey(x, y) -> uid of the fish that owns the cell.
]]

type Cell = { x: number, y: number }

type Occupancy = { [string]: string }

local GridUtils = {}

-- Returns the footprint size after rotation.
function GridUtils.GetRotatedSize(width: number, height: number, rotated: boolean): (number, number)
	if rotated then
		return height, width
	end
	return width, height
end

local function isInteger(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge and math.floor(value) == value
end

-- True when x/y are integer coordinates and the rotated footprint fits in the grid.
function GridUtils.IsInsideGrid(
	x: number,
	y: number,
	width: number,
	height: number,
	rotated: boolean,
	gridWidth: number,
	gridHeight: number
): boolean
	if typeof(x) ~= "number" or typeof(y) ~= "number" then
		return false
	end
	if not isInteger(x) or not isInteger(y) then
		return false
	end
	if typeof(width) ~= "number" or typeof(height) ~= "number" then
		return false
	end
	if width <= 0 or height <= 0 or width ~= width or height ~= height then
		return false
	end
	local w, h = GridUtils.GetRotatedSize(width, height, rotated == true)
	if x < 0 or y < 0 then
		return false
	end
	return x + w <= gridWidth and y + h <= gridHeight
end

-- Returns the absolute cells covered by a footprint at (x, y). Does not check bounds.
function GridUtils.GetCells(
	x: number,
	y: number,
	width: number,
	height: number,
	rotated: boolean
): { Cell }
	local w, h = GridUtils.GetRotatedSize(width, height, rotated == true)
	local cells: { Cell } = table.create(w * h)
	for dy = 0, h - 1 do
		for dx = 0, w - 1 do
			table.insert(cells, { x = x + dx, y = y + dy })
		end
	end
	return cells
end

function GridUtils.CellKey(x: number, y: number): string
	return tostring(x) .. ":" .. tostring(y)
end

-- Maps each occupied cell key to the uid of the fish that covers it.
-- getSize(fishId) returns the fish's unrotated width and height.
function GridUtils.BuildOccupancy(
	items: { any },
	getSize: (fishId: string) -> (number, number)
): Occupancy
	local occupied: Occupancy = {}
	for _, item in ipairs(items) do
		local width, height = getSize(item.fishId)
		local cells = GridUtils.GetCells(item.x, item.y, width, height, item.rotated == true)
		for _, cell in ipairs(cells) do
			occupied[GridUtils.CellKey(cell.x, cell.y)] = item.uid
		end
	end
	return occupied
end

-- True when the footprint is inside the grid and overlaps no occupied cell
-- owned by another fish. Pass ignoreUid to move a fish onto/over its own cells.
function GridUtils.CanPlace(
	x: number,
	y: number,
	width: number,
	height: number,
	rotated: boolean,
	gridWidth: number,
	gridHeight: number,
	occupied: Occupancy,
	ignoreUid: string?
): boolean
	if not GridUtils.IsInsideGrid(x, y, width, height, rotated, gridWidth, gridHeight) then
		return false
	end
	local cells = GridUtils.GetCells(x, y, width, height, rotated)
	for _, cell in ipairs(cells) do
		local owner = occupied[GridUtils.CellKey(cell.x, cell.y)]
		if owner ~= nil and owner ~= ignoreUid then
			return false
		end
	end
	return true
end

-- Returns distinct fish uids that occupy cells of the footprint (excluding ignoreUid).
-- Returns an empty table when the footprint is out of bounds.
function GridUtils.GetOverlappingUids(
	x: number,
	y: number,
	width: number,
	height: number,
	rotated: boolean,
	gridWidth: number,
	gridHeight: number,
	occupied: Occupancy,
	ignoreUid: string?
): { string }
	local uids: { string } = {}
	if not GridUtils.IsInsideGrid(x, y, width, height, rotated, gridWidth, gridHeight) then
		return uids
	end
	local seen: { [string]: boolean } = {}
	for _, cell in ipairs(GridUtils.GetCells(x, y, width, height, rotated)) do
		local owner = occupied[GridUtils.CellKey(cell.x, cell.y)]
		if owner ~= nil and owner ~= ignoreUid and not seen[owner] then
			seen[owner] = true
			table.insert(uids, owner)
		end
	end
	return uids
end

-- Decides how a placement resolves.
-- "place": 0 overlaps. "swap": exactly 1 overlapping fish (returned as second value).
-- "invalid": out of bounds or 2+ overlapping fish.
function GridUtils.ResolvePlacement(
	x: number,
	y: number,
	width: number,
	height: number,
	rotated: boolean,
	gridWidth: number,
	gridHeight: number,
	occupied: Occupancy,
	ignoreUid: string?
): (string, string?)
	if not GridUtils.IsInsideGrid(x, y, width, height, rotated, gridWidth, gridHeight) then
		return "invalid", nil
	end
	local overlaps = GridUtils.GetOverlappingUids(x, y, width, height, rotated, gridWidth, gridHeight, occupied, ignoreUid)
	if #overlaps == 0 then
		return "place", nil
	elseif #overlaps == 1 then
		return "swap", overlaps[1]
	end
	return "invalid", nil
end

-- First-fit auto-placement. Scans row-major (y then x). At each cell tries
-- unrotated first, then rotated. Returns nil when no orientation fits.
function GridUtils.FirstFit(
	width: number,
	height: number,
	gridWidth: number,
	gridHeight: number,
	occupied: Occupancy,
	ignoreUid: string?
): (number?, number?, boolean?)
	if width <= 0 or height <= 0 or gridWidth <= 0 or gridHeight <= 0 then
		return nil
	end
	for y = 0, gridHeight - 1 do
		for x = 0, gridWidth - 1 do
			if GridUtils.CanPlace(x, y, width, height, false, gridWidth, gridHeight, occupied, ignoreUid) then
				return x, y, false
			end
			if GridUtils.CanPlace(x, y, width, height, true, gridWidth, gridHeight, occupied, ignoreUid) then
				return x, y, true
			end
		end
	end
	return nil
end

return GridUtils
