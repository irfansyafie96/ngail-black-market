--[[
	FishConfig.luau — Single source of truth for fish stats and Tetris grid shapes.

	Shape rules:
	- shape is a list of normalized integer cells { x, y }, min x = 0 and min y = 0.
	- Cells are rotation 0 only. Rotation (0/90/180/270) is applied at placement time.
	- size = { w, h } must match the cells' bounding box (max x + 1, max y + 1).
	- Units: value = Cash; minWeight / maxWeight in kg (server rolls the catch weight).
	- difficulty: 0.2..1.0. Higher = tension rises faster, dart pulls are stronger,
	  and progress drains faster when tension is outside the sweet spot.
	- dartSpeed: 0.5..2.0. Higher = the fish darts more often (sudden tension spikes).
]]

local FishConfig = {}

FishConfig.ZONES = { "KolamParit", "SungaiDalam", "Swamp", "HiddenCove" }

-- Player-facing zone names. Internal ids above are used in code and data.
FishConfig.ZONE_NAMES = {
	KolamParit = "Kolam Parit",
	SungaiDalam = "Sungai Dalam",
	Swamp = "Swamp",
	HiddenCove = "Hidden Cove",
}

FishConfig.RARITIES = {
	Common = { order = 1, weight = 60, color = Color3.fromRGB(200, 200, 200) },
	Uncommon = { order = 2, weight = 30, color = Color3.fromRGB(120, 205, 130) },
	Rare = { order = 3, weight = 10, color = Color3.fromRGB(120, 150, 255) },
}

FishConfig.fish = {
	{
		id = "ikan_sepat",
		name = "Ikan Sepat",
		zone = "KolamParit",
		rarity = "Common",
		value = 8,
		minWeight = 0.2,
		maxWeight = 0.8,
		difficulty = 0.2,
		dartSpeed = 0.5,
		color = Color3.fromRGB(196, 208, 210),
		shape = {
			{ x = 0, y = 0 },
			{ x = 1, y = 0 },
		},
		size = { w = 2, h = 1 },
	},
	{
		id = "ikan_haruan",
		name = "Ikan Haruan",
		zone = "KolamParit",
		rarity = "Common",
		value = 14,
		minWeight = 0.5,
		maxWeight = 1.4,
		difficulty = 0.3,
		dartSpeed = 0.7,
		color = Color3.fromRGB(180, 160, 110),
		shape = {
			{ x = 0, y = 0 },
			{ x = 0, y = 1 },
			{ x = 1, y = 1 },
		},
		size = { w = 2, h = 2 },
	},
	{
		id = "ikan_keli",
		name = "Ikan Keli",
		zone = "KolamParit",
		rarity = "Uncommon",
		value = 28,
		minWeight = 1.5,
		maxWeight = 3.2,
		difficulty = 0.45,
		dartSpeed = 0.9,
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
		id = "ikan_baung",
		name = "Ikan Baung",
		zone = "SungaiDalam",
		rarity = "Uncommon",
		value = 36,
		minWeight = 1.0,
		maxWeight = 2.4,
		difficulty = 0.55,
		dartSpeed = 1.1,
		color = Color3.fromRGB(190, 150, 150),
		shape = {
			{ x = 0, y = 0 },
			{ x = 1, y = 0 },
			{ x = 2, y = 0 },
		},
		size = { w = 3, h = 1 },
	},
	{
		id = "ikan_toman",
		name = "Ikan Toman",
		zone = "SungaiDalam",
		rarity = "Rare",
		value = 78,
		minWeight = 2.5,
		maxWeight = 6.0,
		difficulty = 0.95,
		dartSpeed = 1.9,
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
