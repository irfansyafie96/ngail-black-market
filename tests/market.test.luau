local MarketUtils = require("MarketUtils")

-- Buy price markup
check(MarketUtils.GetBuyPrice(10) == 12, "buy price markup")
check(MarketUtils.GetBuyPrice(78) == 94, "buy price markup round")
check(MarketUtils.GetBuyPrice(nil) == 0, "nil buy price")

-- Rotation index
local idx, nextAt = MarketUtils.GetWantedIndex(0, 3, 600)
check(idx == 1, "rotation index slot 0")
check(nextAt == 600, "next rotation slot 0")
local idx2, nextAt2 = MarketUtils.GetWantedIndex(600, 3, 600)
check(idx2 == 2, "rotation index slot 1")
check(nextAt2 == 1200, "next rotation slot 1")
local idx3, _ = MarketUtils.GetWantedIndex(1800, 3, 600)
check(idx3 == 1, "rotation wraps")
check(MarketUtils.GetWantedIndex(0, 0, 600) == 0, "zero count index")

-- RotateWanted
local species = { "a", "b", "c" }
local selected, nxt = MarketUtils.RotateWanted(0, species, 600)
check(selected == "a", "rotate first")
check(nxt == 600, "rotate next")
local selected2, _ = MarketUtils.RotateWanted(600, species, 600)
check(selected2 == "b", "rotate second")
check(MarketUtils.RotateWanted(0, {}, 600) == nil, "rotate empty")

-- Dual wanted indices
local db, dp, dn = MarketUtils.GetDualWantedIndices(0, 3, 600)
check(db == 1, "dual bomb index slot 0")
check(dp == 2, "dual poison index slot 0")
check(dn == 600, "dual next rotation slot 0")
check(db ~= dp, "dual distinct")
local db2, dp2, _ = MarketUtils.GetDualWantedIndices(600, 3, 600)
check(db2 == 2 and dp2 == 3, "dual indices slot 1")
local db3, dp3, _ = MarketUtils.GetDualWantedIndices(0, 1, 600)
check(db3 == 1 and dp3 == 1, "dual single species fallback")

-- RotateDualWanted
local a, b, n = MarketUtils.RotateDualWanted(0, species, 600)
check(a == "a" and b == "b", "rotate dual first")
check(n == 600, "rotate dual next")
local a2, b2, _ = MarketUtils.RotateDualWanted(600, species, 600)
check(a2 == "b" and b2 == "c", "rotate dual second")
check(MarketUtils.RotateDualWanted(0, {}, 600) == nil, "rotate dual empty bomb")

-- Market stock add trim
local stock = {}
for i = 1, 22 do
	stock = MarketUtils.AddToMarketStock(stock, { id = tostring(i) }, 20)
end
check(#stock == 20, "stock capped at 20")
check(stock[1].id == "3", "oldest trimmed")
check(stock[20].id == "22", "newest kept")

-- Find and remove
local s = { { id = "x" }, { id = "y" } }
local i, e = MarketUtils.FindMarketStockEntry(s, "y")
check(i == 2 and e.id == "y", "find entry")
local ns, removed = MarketUtils.RemoveFromMarketStock(s, "x")
check(#ns == 1 and ns[1].id == "y", "remove keeps other")
check(removed.id == "x", "removed entry")
local ns2, removed2 = MarketUtils.RemoveFromMarketStock(s, "nope")
check(removed2 == nil, "remove missing nil")
check(#ns2 == 2, "remove missing unchanged")

-- CanBuy
check(MarketUtils.CanBuy(100, 50, true) == true, "can buy")
check(MarketUtils.CanBuy(10, 50, true) == false, "not enough cash")
check(MarketUtils.CanBuy(100, 50, false) == false, "no space")
