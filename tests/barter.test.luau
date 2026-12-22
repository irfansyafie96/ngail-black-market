local BarterUtils = require("BarterUtils")

check(BarterUtils.GetRarityRank("Common") == 1, "common rank")
check(BarterUtils.GetRarityRank("Uncommon") == 2, "uncommon rank")
check(BarterUtils.GetRarityRank("Rare") == 3, "rare rank")
check(BarterUtils.GetRarityRank("Unknown") == 0, "unknown rank zero")
check(BarterUtils.GetRarityRank(nil) == 0, "nil rank zero")

check(BarterUtils.IsEligibleRarity("Rare") == true, "rare eligible")
check(BarterUtils.IsEligibleRarity("Common") == false, "common not eligible")
check(BarterUtils.IsEligibleRarity("Uncommon") == false, "uncommon not eligible")

local fish = {
	{ uid = "a", rarity = "Common" },
	{ uid = "b", rarity = "Rare" },
	{ uid = "c", rarity = "Uncommon" },
}
local idx, entry = BarterUtils.FindEligibleFish(fish)
check(idx == 2, "first eligible index")
check(entry.uid == "b", "first eligible entry")

local none = { { rarity = "Common" }, { rarity = "Uncommon" } }
check(BarterUtils.FindEligibleFish(none) == nil, "no eligible fish")

local removed, ok = BarterUtils.RemoveFirstEligible(fish)
check(ok == true, "removed flag")
check(#removed == 2, "removed one fish")
check(removed[1].uid == "a" and removed[2].uid == "c", "removed rare fish")

local removed2, ok2 = BarterUtils.RemoveFirstEligible(none)
check(ok2 == false, "nothing removed flag")
check(#removed2 == 2, "list unchanged size")

check(BarterUtils.CountEligible(fish) == 1, "count eligible")
check(BarterUtils.CountEligible({}) == 0, "empty count")

local fish2 = {
	{ uid = "a", fishId = "ikan_sepat", rarity = "Common" },
	{ uid = "b", fishId = "ikan_toman", rarity = "Rare" },
	{ uid = "c", fishId = "ikan_toman", rarity = "Rare" },
}
check(BarterUtils.CountMatching(fish2, "ikan_toman") == 2, "count matching")
check(BarterUtils.CountMatching(fish2, "nope") == 0, "count matching none")

local i, e = BarterUtils.FindFishByUid(fish2, "c", "ikan_toman")
check(i == 3 and e.uid == "c", "find by uid")
local i2, _ = BarterUtils.FindFishByUid(fish2, "b", "ikan_sepat")
check(i2 == nil, "find by uid wrong species")
local i3, _ = BarterUtils.FindFishByUid(fish2, "zzz")
check(i3 == nil, "find by uid missing")

local remaining, removed, ok = BarterUtils.RemoveByUid(fish2, "b")
check(ok == true, "remove by uid ok")
check(removed.uid == "b", "removed entry")
check(#remaining == 2, "remove by uid size")
local remaining2, removed2, ok2 = BarterUtils.RemoveByUid(fish2, "zzz")
check(ok2 == false and removed2 == nil and #remaining2 == 3, "remove by uid missing")
