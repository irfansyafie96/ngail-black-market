--[[
	FishConfig.luau — Single source of truth for fish stats and cooler grid footprints.

	Footprint rules:
	- width / height are the fish size in cooler grid cells (unrotated).
	- Rotation swaps width and height at placement time (see GridUtils.luau).
	- Units: value = base price in Ringgit (RM); minWeight / maxWeight in kg
	  (the server rolls the catch weight).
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
	Epic = { order = 4, weight = 4, color = Color3.fromRGB(210, 130, 255) },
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
		shortName = "Sepat",
		imageId = "",
		width = 1,
		height = 1,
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
		shortName = "Haruan",
		imageId = "",
		width = 1,
		height = 2,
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
		shortName = "Keli",
		imageId = "",
		width = 1,
		height = 2,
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
		shortName = "Baung",
		imageId = "",
		width = 2,
		height = 2,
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
		shortName = "Toman",
		imageId = "",
		width = 1,
		height = 3,
	},
	{
		id = "ikan_patin",
		name = "Ikan Patin",
		zone = "SungaiDalam",
		rarity = "Rare",
		value = 95,
		minWeight = 3.0,
		maxWeight = 7.5,
		difficulty = 0.88,
		dartSpeed = 1.7,
		color = Color3.fromRGB(150, 160, 120),
		shortName = "Patin",
		imageId = "",
		width = 2,
		height = 2,
	},
	{
		id = "ikan_kelah",
		name = "Ikan Kelah",
		zone = "HiddenCove",
		rarity = "Epic",
		value = 200,
		minWeight = 4.0,
		maxWeight = 10.0,
		difficulty = 0.97,
		dartSpeed = 2.0,
		color = Color3.fromRGB(210, 130, 255),
		shortName = "Kelah",
		imageId = "",
		width = 2,
		height = 3,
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

return FishConfig
