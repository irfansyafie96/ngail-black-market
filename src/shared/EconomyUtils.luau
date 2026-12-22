--[[
	EconomyUtils.luau — Pure helpers for market sell payouts.

	No Roblox APIs: safe to require on the server, the client, and in Luau tests.
	The server always computes payouts from config values and the equipped
	caravan's price multiplier; clients never send prices.
]]

local EconomyUtils = {}

-- Rounds a number to the nearest integer (half up).
local function round(value: number): number
	if value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	if value >= 0 then
		return math.floor(value + 0.5)
	end
	return math.ceil(value - 0.5)
end

-- Sell price for one fish: basePrice * priceMultiplier, rounded to RM.
function EconomyUtils.GetSellPrice(basePrice: any, priceMultiplier: any): number
	local price = tonumber(basePrice) or 0
	local multiplier = tonumber(priceMultiplier) or 1
	if multiplier < 0 then
		multiplier = 0
	end
	return round(price * multiplier)
end

-- Total payout for a list of fish entries (each needs basePrice/value).
function EconomyUtils.GetTotalSellPrice(fishEntries: any, priceMultiplier: any): number
	local total = 0
	if typeof(fishEntries) ~= "table" then
		return 0
	end
	local multiplier = tonumber(priceMultiplier) or 1
	for _, entry in ipairs(fishEntries) do
		local basePrice = 0
		if typeof(entry) == "table" then
			basePrice = tonumber(entry.basePrice) or tonumber(entry.value) or 0
		end
		total += EconomyUtils.GetSellPrice(basePrice, multiplier)
	end
	return total
end

-- Common aliases for callers and tests.
EconomyUtils.CalculateSellPrice = EconomyUtils.GetSellPrice
EconomyUtils.CalculateTotalSellPrice = EconomyUtils.GetTotalSellPrice
EconomyUtils.SumSellPrices = EconomyUtils.GetTotalSellPrice

return EconomyUtils
