--[[
	GearConfig.luau — Single source of truth for rods, cooler boxes, and caravans.

	Tier rules:
	- Tiers are linear. Owning tier N implies owning all lower tiers.
	- price = Cash needed to upgrade from tier - 1 to this tier. Tier 1 price is 0 (starter).
	- Never hardcode these stats in services or UI.
]]

local GearConfig = {}

GearConfig.MAX_ROD_TIER = 3
GearConfig.MAX_BOX_TIER = 3
GearConfig.MAX_CARAVAN_TIER = 3

-- Rods: reach and zone access, reel speed, bite window, luck.
GearConfig.Rods = {
	{
		tier = 1,
		id = "BentWireRod",
		name = "Bent Wire Rod",
		price = 0,
		reachStuds = 22,
		reelSpeed = 1.0,
		biteWindowSeconds = 1.1,
		luckBonus = 0.0,
		zoneAccess = { "KolamParit" },
		description = "A wire coat hanger and a lot of hope. Kolam Parit only.",
	},
	{
		tier = 2,
		id = "BrassReelRod",
		name = "Brass Reel Rod",
		price = 450,
		reachStuds = 30,
		reelSpeed = 1.35,
		biteWindowSeconds = 0.95,
		luckBonus = 0.15,
		zoneAccess = { "KolamParit", "SungaiDalam" },
		description = "Smoother reel. Opens Sungai Dalam.",
	},
	{
		tier = 3,
		id = "BlackwaterRod",
		name = "Blackwater Rod",
		price = 1800,
		reachStuds = 38,
		reelSpeed = 1.7,
		biteWindowSeconds = 0.85,
		luckBonus = 0.35,
		zoneAccess = { "KolamParit", "SungaiDalam", "Swamp", "HiddenCove" },
		description = "Rumored to pull things that should stay sunk. Opens every zone.",
	},
}

-- Cooler boxes: Tetris grid size (Width x Height).
GearConfig.Boxes = {
	{
		tier = 1,
		id = "RustyCooler",
		name = "Rusty Cooler",
		price = 0,
		grid = { Width = 4, Height = 3 },
		description = "Small, dented, and it leaks a little. 12 slots.",
	},
	{
		tier = 2,
		id = "SteelCooler",
		name = "Steel Cooler",
		price = 600,
		grid = { Width = 5, Height = 4 },
		description = "Keeps fish cold and buyers interested. 20 slots.",
	},
	{
		tier = 3,
		id = "ReinforcedFreezerBox",
		name = "Reinforced Freezer Box",
		price = 2200,
		grid = { Width = 6, Height = 5 },
		description = "A crate built for big catches and shady deals. 30 slots.",
	},
}

-- Caravans: mobile market capacity and selling power.
-- saleSlots: how many fish can be listed for sale at once.
-- priceMultiplier: multiplied with fish value when selling.
-- customerIntervalSeconds: time between buyers.
-- maxStock: max fish the caravan can hold for sale.
GearConfig.Caravans = {
	{
		tier = 1,
		id = "BlanketStall",
		name = "Blanket Stall",
		price = 0,
		saleSlots = 3,
		priceMultiplier = 1.0,
		customerIntervalSeconds = 6.0,
		maxStock = 8,
		description = "A blanket on the ground. Buyers come slowly.",
	},
	{
		tier = 2,
		id = "PaintedWagon",
		name = "Painted Wagon",
		price = 1100,
		saleSlots = 6,
		priceMultiplier = 1.1,
		customerIntervalSeconds = 4.5,
		maxStock = 16,
		description = "Looks official from a distance. Pays 10% more.",
	},
	{
		tier = 3,
		id = "BlackMarketBarge",
		name = "Black Market Barge",
		price = 3800,
		saleSlots = 10,
		priceMultiplier = 1.25,
		customerIntervalSeconds = 3.0,
		maxStock = 30,
		description = "A floating market that never asks questions. Pays 25% more.",
	},
}

local function findByTier(list, tier: number)
	for _, entry in ipairs(list) do
		if entry.tier == tier then
			return entry
		end
	end
	return nil
end

function GearConfig.GetRod(tier: number)
	return findByTier(GearConfig.Rods, tier)
end

function GearConfig.GetBox(tier: number)
	return findByTier(GearConfig.Boxes, tier)
end

function GearConfig.GetCaravan(tier: number)
	return findByTier(GearConfig.Caravans, tier)
end

-- Grid cell count for a box tier (Width * Height).
function GearConfig.GetBoxCellCount(tier: number): number
	local box = GearConfig.GetBox(tier)
	if not box then return 0 end
	return box.grid.Width * box.grid.Height
end

return GearConfig
