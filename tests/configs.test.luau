local FishConfig = require("FishConfig")
local GearConfig = require("GearConfig")
local RarityStyleUtils = require("RarityStyleUtils")

local expectedSizes = {
	ikan_sepat = { 1, 1 },
	ikan_haruan = { 1, 2 },
	ikan_keli = { 1, 2 },
	ikan_baung = { 2, 2 },
	ikan_toman = { 1, 3 },
	ikan_patin = { 2, 2 },
	ikan_kelah = { 2, 3 },
}
check(#FishConfig.fish == 7, "seven fish remain")
for _, fish in ipairs(FishConfig.fish) do
	local expected = expectedSizes[fish.id]
	check(expected ~= nil, "known fish id " .. tostring(fish.id))
	check(fish.width == expected[1] and fish.height == expected[2], fish.id .. " footprint")
	check(fish.shape == nil and fish.size == nil, fish.id .. " has no legacy shape/size")
	check(typeof(fish.shortName) == "string" and #fish.shortName > 0, fish.id .. " has shortName")
	check(fish.imageId == "", fish.id .. " imageId ready for sprite")
end
check(FishConfig.fish[1].value == 8 and FishConfig.fish[5].value == 78, "values unchanged")

local box1 = GearConfig.GetBox(1)
check(box1.grid.Width == 6 and box1.grid.Height == 4, "starter cooler is 6x4")
check(GearConfig.GetBoxCellCount(1) == 24, "starter cooler has 24 cells")
check(GearConfig.GetBoxCellCount(1) < GearConfig.GetBoxCellCount(2) and GearConfig.GetBoxCellCount(2) < GearConfig.GetBoxCellCount(3), "box tiers grow")

-- Rarity styling is shared by every fish UI.
for _, rarityName in ipairs({ "Common", "Uncommon", "Rare", "Epic" }) do
	local style = RarityStyleUtils.GetRarityStyle(rarityName)
	check(style.accent ~= nil and style.tint ~= nil and style.badge ~= nil and style.badgeText ~= nil and style.text ~= nil, rarityName .. " style complete")
	local badge = RarityStyleUtils.GetBadge(rarityName)
	check(badge.text == string.upper(rarityName), rarityName .. " badge label")
	check(RarityStyleUtils.GetBorderColor(rarityName, false) == style.accent, rarityName .. " border color")
end
check(RarityStyleUtils.GetRarityStyle("Unknown") == RarityStyleUtils.STYLES.Common, "unknown rarity falls back to Common")
check(RarityStyleUtils.GetBorderColor("Common", true) == RarityStyleUtils.MUTATED.accent, "mutated layers on top")
check(RarityStyleUtils.GetTintColor("Epic", true) == RarityStyleUtils.MUTATED.tint, "mutated tint layers on top")
check(RarityStyleUtils.GetMutatedBadge().text == "[Mutated]", "mutated badge label")
check(RarityStyleUtils.GetBorderColor("Rare", false) ~= RarityStyleUtils.GetBorderColor("Epic", false), "rarities are distinct")
