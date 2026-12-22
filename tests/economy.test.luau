local EconomyUtils = require("EconomyUtils")
local GearConfig = require("GearConfig")

check(EconomyUtils.GetSellPrice(8, 1.0) == 8, "base price with no multiplier")
check(EconomyUtils.GetSellPrice(28, 1.1) == 31, "rounded multiplier")
check(EconomyUtils.GetSellPrice(78, 1.25) == 98, "rare fish multiplier")
check(EconomyUtils.GetSellPrice("bad", 1.0) == 0, "bad base price becomes zero")
check(EconomyUtils.GetSellPrice(10, 0) == 0, "zero multiplier pays zero")

local fish = {
	{ basePrice = 8 },
	{ basePrice = 28 },
	{ basePrice = 78 },
}
check(EconomyUtils.GetTotalSellPrice(fish, 1.0) == 114, "sum of base prices")
check(EconomyUtils.GetTotalSellPrice(fish, 1.1) == 126, "sum with multiplier")

local caravan = GearConfig.GetCaravan(2)
check(EconomyUtils.GetSellPrice(100, caravan.priceMultiplier) == 110, "caravan multiplier from config")

check(EconomyUtils.CalculateSellPrice(10, 2) == 20, "alias works")
