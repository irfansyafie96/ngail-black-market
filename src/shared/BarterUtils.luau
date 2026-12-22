--[[
	BarterUtils.luau — Pure helpers for Black Market barter eligibility.

	No Roblox APIs: safe to require on the server, the client, and in Luau tests.
	A fish is eligible for barter when its rarity is Rare or higher.
]]

local BarterUtils = {}

-- Rarity rank (higher = rarer). Keep in sync with FishConfig.RARITIES order.
BarterUtils.RARITY_ORDER = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
}

-- Minimum rank that qualifies for barter (Rare).
BarterUtils.MIN_BARTER_RANK = 3

function BarterUtils.GetRarityRank(rarity: any): number
	if typeof(rarity) ~= "string" then
		return 0
	end
	return BarterUtils.RARITY_ORDER[rarity] or 0
end

function BarterUtils.IsEligibleRarity(rarity: any): boolean
	return BarterUtils.GetRarityRank(rarity) >= BarterUtils.MIN_BARTER_RANK
end

-- Returns the index and entry of the first eligible fish, or nil.
function BarterUtils.FindEligibleFish(fishEntries: any): (number?, any?)
	if typeof(fishEntries) ~= "table" then
		return nil, nil
	end
	for index, entry in ipairs(fishEntries) do
		local rarity = nil
		if typeof(entry) == "table" then
			rarity = entry.rarity
		end
		if BarterUtils.IsEligibleRarity(rarity) then
			return index, entry
		end
	end
	return nil, nil
end

-- Returns a copy of fishEntries with the first eligible fish removed,
-- plus a boolean saying whether a fish was removed.
function BarterUtils.RemoveFirstEligible(fishEntries: any): ({ any }, boolean)
	local result = {}
	if typeof(fishEntries) ~= "table" then
		return result, false
	end
	local removed = false
	for _, entry in ipairs(fishEntries) do
		if not removed and typeof(entry) == "table" and BarterUtils.IsEligibleRarity(entry.rarity) then
			removed = true
		else
			table.insert(result, entry)
		end
	end
	return result, removed
end

-- Counts fish in a list whose fishId matches speciesId.
function BarterUtils.CountMatching(fishEntries: any, speciesId: any): number
	if typeof(fishEntries) ~= "table" or typeof(speciesId) ~= "string" then
		return 0
	end
	local count = 0
	for _, entry in ipairs(fishEntries) do
		if typeof(entry) == "table" and entry.fishId == speciesId then
			count += 1
		end
	end
	return count
end

-- Returns the index and entry of the fish with the given uid, optionally
-- constrained to a wanted speciesId. Returns nil, nil if not found.
function BarterUtils.FindFishByUid(fishEntries: any, uid: any, wantedSpeciesId: any?): (number?, any?)
	if typeof(fishEntries) ~= "table" or typeof(uid) ~= "string" then
		return nil, nil
	end
	for index, entry in ipairs(fishEntries) do
		if typeof(entry) == "table" and entry.uid == uid then
			if typeof(wantedSpeciesId) == "string" and wantedSpeciesId ~= "" then
				if entry.fishId ~= wantedSpeciesId then
					return nil, nil
				end
			end
			return index, entry
		end
	end
	return nil, nil
end

-- Returns a copy of fishEntries with the fish of the given uid removed,
-- plus the removed entry and a boolean.
function BarterUtils.RemoveByUid(fishEntries: any, uid: any): ({ any }, any?, boolean)
	local result = {}
	if typeof(fishEntries) ~= "table" or typeof(uid) ~= "string" then
		return result, nil, false
	end
	local removedEntry = nil
	local removed = false
	for _, entry in ipairs(fishEntries) do
		if not removed and typeof(entry) == "table" and entry.uid == uid then
			removedEntry = entry
			removed = true
		else
			table.insert(result, entry)
		end
	end
	return result, removedEntry, removed
end

-- Counts eligible fish in a list.
function BarterUtils.CountEligible(fishEntries: any): number
	if typeof(fishEntries) ~= "table" then
		return 0
	end
	local count = 0
	for _, entry in ipairs(fishEntries) do
		local rarity = nil
		if typeof(entry) == "table" then
			rarity = entry.rarity
		end
		if BarterUtils.IsEligibleRarity(rarity) then
			count += 1
		end
	end
	return count
end

return BarterUtils
