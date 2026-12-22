--[[
	FishConfig.luau — Single source of truth for fish stats and Tetris grid shapes.

	Shape rules:
	- shape is a list of normalized integer cells { x, y }, min x = 0 and min y = 0.
	- Cells are rotation 0 only. Rotation (0/90/180/270) is applied at placement time.
	- size = { w, h } must match the cells' bounding box (max x + 1, max y + 1).
	- Units: value = Cash, weightRange in kg, reelDifficulty 0..1 (higher = harder).
]]

local FishConfig = {}

FishConfig.ZONES = { "DockPond", "DeepCreek", "Swamp", "HiddenCove" }

FishConfig.RARITIES = {
	Common = { order = 1, weight = 60, color = Color3.fromRGB(200, 200, 200) },
	Uncommon = { order = 2, weight = 30, color = Color3.fromRGB(120, 205, 130) },
	Rare = { order = 3, weight = 10, color = Color3.fromRGB(120, 150, 255) },
}

FishConfig.fish = {
	{
		id = "PondMinnow",
		name = "Pond Minnow",
		zone = "DockPond",
		rarity = "Common",
		value = 8,
		weightRange = { 0.2, 0.8 },
		reelDifficulty = 0.2,
		color = Color3.fromRGB(196, 208, 210),
		shape = {
			{ x = 0, y = 0 },
			{ x = 1, y = 0 },
		},
		size = { w = 2, h = 1 },
	},
	{
		id = "GutterPerch",
		name = "Gutter Perch",
		zone = "DockPond",
		rarity = "Common",
		value = 14,
		weightRange = { 0.5, 1.4 },
		reelDifficulty = 0.3,
		color = Color3.fromRGB(180, 160, 110),
		shape = {
			{ x = 0, y = 0 },
			{ x = 0, y = 1 },
			{ x = 1, y = 1 },
		},
		size = { w = 2, h = 2 },
	},
	{
		id = "MudbellyCatfish",
		name = "Mudbelly Catfish",
		zone = "DockPond",
		rarity = "Uncommon",
		value = 28,
		weightRange = { 1.5, 3.2 },
		reelDifficulty = 0.45,
		color = Color3.fromRGB(110, 100, 70),
		shape = {
			{ x = 0, y = 0 },
			{ x = 1, y = 0 },
			{ x = 0, y = 1 },
			{ x = 1, y = 1 },
		},
		size = { w = 2, h = 2 },
	},
	{
		id = "CreekTrout",
		name = "Creek Trout",
		zone = "DeepCreek",
		rarity = "Uncommon",
		value = 36,
		weightRange = { 1.0, 2.4 },
		reelDifficulty = 0.5,
		color = Color3.fromRGB(190, 150, 150),
		shape = {
			{ x = 0, y = 0 },
			{ x = 1, y = 0 },
			{ x = 2, y = 0 },
		},
		size = { w = 3, h = 1 },
	},
	{
		id = "RustjawPike",
		name = "Rustjaw Pike",
		zone = "DeepCreek",
		rarity = "Rare",
		value = 78,
		weightRange = { 2.5, 6.0 },
		reelDifficulty = 0.7,
		color = Color3.fromRGB(170, 90, 60),
		shape = {
			{ x = 0, y = 0 },
			{ x = 1, y = 0 },
			{ x = 1, y = 1 },
			{ x = 2, y = 1 },
		},
		size = { w = 3, h = 2 },
	},
}

-- Returns the fish entry by id, or nil.
function FishConfig.Get(id: string)
	for _, fish in ipairs(FishConfig.fish) do
		if fish.id == id then
			return fish
		end
	end
	return nil
end

-- Returns all fish entries for one zone.
function FishConfig.GetForZone(zoneId: string)
	local result = {}
	for _, fish in ipairs(FishConfig.fish) do
		if fish.zone == zoneId then
			table.insert(result, fish)
		end
	end
	return result
end

-- Returns the bounding box size { w, h } of a shape cell list.
function FishConfig.GetShapeSize(cells)
	local maxX, maxY = 0, 0
	for _, cell in ipairs(cells) do
		if cell.x > maxX then maxX = cell.x end
		if cell.y > maxY then maxY = cell.y end
	end
	return { w = maxX + 1, h = maxY + 1 }
end

return FishConfig
