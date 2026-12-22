--[[
	MarketUtils.luau — Pure helpers for Black Market wanted-fish rotation
	and Pasar Ikan shared market stock (buy/sell).

	No Roblox APIs: safe to require on the server, the client, and in Luau tests.
]]

local MarketUtils = {}

MarketUtils.WANTED_INTERVAL_SECONDS = 600
MarketUtils.MAX_MARKET_STOCK = 20
MarketUtils.BUY_MARKUP = 1.2

local function round(value: number): number
	if value ~= value or value == math.huge or value == -math.huge then
		return 0
	end
	if value >= 0 then
		return math.floor(value + 0.5)
	end
	return math.ceil(value - 0.5)
end

-- Buy price for one fish: basePrice * BUY_MARKUP, rounded to RM.
function MarketUtils.GetBuyPrice(basePrice: any): number
	local price = tonumber(basePrice) or 0
	return round(price * MarketUtils.BUY_MARKUP)
end

-- Rotation slot index (0-based) for a given time.
function MarketUtils.GetRotationSlot(now: any, interval: any): number
	local timeValue = tonumber(now) or 0
	local step = tonumber(interval) or MarketUtils.WANTED_INTERVAL_SECONDS
	if step <= 0 then
		step = MarketUtils.WANTED_INTERVAL_SECONDS
	end
	return math.floor(timeValue / step)
end

-- Returns the 1-based wanted species index and the next rotation timestamp.
function MarketUtils.GetWantedIndex(now: any, count: any, interval: any): (number, number)
	local speciesCount = tonumber(count) or 0
	if speciesCount <= 0 then
		return 0, 0
	end
	local step = tonumber(interval) or MarketUtils.WANTED_INTERVAL_SECONDS
	if step <= 0 then
		step = MarketUtils.WANTED_INTERVAL_SECONDS
	end
	local slot = MarketUtils.GetRotationSlot(now, step)
	local index = (slot % speciesCount) + 1
	local nextRotationAt = (slot + 1) * step
	return index, nextRotationAt
end

-- Rotates a wanted species from a list. Returns (selectedEntry, nextRotationAt).
function MarketUtils.RotateWanted(now: any, speciesList: any, interval: any): (any?, number)
	if typeof(speciesList) ~= "table" or #speciesList == 0 then
		return nil, 0
	end
	local index, nextRotationAt = MarketUtils.GetWantedIndex(now, #speciesList, interval)
	if index < 1 or index > #speciesList then
		return nil, nextRotationAt
	end
	return speciesList[index], nextRotationAt
end

-- Returns two distinct 1-based wanted indices (bomb, poison) and the next rotation timestamp.
function MarketUtils.GetDualWantedIndices(now: any, count: any, interval: any): (number, number, number)
	local speciesCount = tonumber(count) or 0
	if speciesCount <= 0 then
		return 0, 0, 0
	end
	local step = tonumber(interval) or MarketUtils.WANTED_INTERVAL_SECONDS
	if step <= 0 then
		step = MarketUtils.WANTED_INTERVAL_SECONDS
	end
	local slot = MarketUtils.GetRotationSlot(now, step)
	local bombIndex = (slot % speciesCount) + 1
	local poisonIndex
	if speciesCount >= 2 then
		-- Always pick a different index than bombIndex.
		poisonIndex = (bombIndex % speciesCount) + 1
	else
		poisonIndex = bombIndex
	end
	local nextRotationAt = (slot + 1) * step
	return bombIndex, poisonIndex, nextRotationAt
end

-- Rotates two distinct wanted species from a list. Returns (bombEntry, poisonEntry, nextRotationAt).
function MarketUtils.RotateDualWanted(now: any, speciesList: any, interval: any): (any?, any?, number)
	if typeof(speciesList) ~= "table" or #speciesList == 0 then
		return nil, nil, 0
	end
	local bombIndex, poisonIndex, nextRotationAt = MarketUtils.GetDualWantedIndices(now, #speciesList, interval)
	if bombIndex < 1 or bombIndex > #speciesList then
		bombIndex = 1
	end
	if poisonIndex < 1 or poisonIndex > #speciesList then
		poisonIndex = bombIndex
	end
	-- Guarantee distinctness whenever 2+ species exist.
	if #speciesList >= 2 and poisonIndex == bombIndex then
		poisonIndex = (bombIndex % #speciesList) + 1
	end
	return speciesList[bombIndex], speciesList[poisonIndex], nextRotationAt
end

-- Appends a fish to market stock and trims to the most recent maxStock entries.
function MarketUtils.AddToMarketStock(stock: any, entry: any, maxStock: any): { any }
	local result = {}
	if typeof(stock) == "table" then
		for _, item in ipairs(stock) do
			table.insert(result, item)
		end
	end
	if typeof(entry) == "table" then
		table.insert(result, entry)
	end
	local limit = tonumber(maxStock) or MarketUtils.MAX_MARKET_STOCK
	if limit < 0 then
		limit = 0
	end
	while #result > limit do
		table.remove(result, 1)
	end
	return result
end

-- Finds a market stock entry by id. Returns (index, entry) or (nil, nil).
function MarketUtils.FindMarketStockEntry(stock: any, id: any): (number?, any?)
	if typeof(stock) ~= "table" or typeof(id) ~= "string" then
		return nil, nil
	end
	for index, entry in ipairs(stock) do
		if typeof(entry) == "table" and entry.id == id then
			return index, entry
		end
	end
	return nil, nil
end

-- Removes a market stock entry by id. Returns (newStock, removedEntry).
function MarketUtils.RemoveFromMarketStock(stock: any, id: any): ({ any }, any?)
	local result = {}
	local removed = nil
	if typeof(stock) ~= "table" then
		return result, nil
	end
	for _, entry in ipairs(stock) do
		if removed == nil and typeof(entry) == "table" and entry.id == id then
			removed = entry
		else
			table.insert(result, entry)
		end
	end
	return result, removed
end

-- Basic buy eligibility: enough cash and cooler space.
function MarketUtils.CanBuy(cash: any, price: any, hasSpace: any): boolean
	local money = tonumber(cash) or 0
	local cost = tonumber(price) or 0
	return money >= cost and cost >= 0 and hasSpace == true
end

return MarketUtils
