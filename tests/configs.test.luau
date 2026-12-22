local FishConfig = require("FishConfig")
local GearConfig = require("GearConfig")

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
