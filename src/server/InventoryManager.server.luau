--[[
	InventoryManager.server.luau — Phase 2 server-authoritative cooler box inventory.

	Per-player state in memory (no DataStore yet):
		inventories[player] = { boxTier = 1, nextUid = 0, fish = { StoredFish... } }

	Each StoredFish: uid, fishId, weight, rarity, zoneId, basePrice, x, y, rotated.

	Remotes (see src/shared/Network.luau):
			RequestInventory     (C->S) -> InventorySync full snapshot
	MoveFish             (C->S) { uid, x, y, rotated } -> validates ownership, bounds, overlap
	DiscardFish          (C->S) { uid }               -> validates ownership
	PlacePendingFish     (C->S) { x, y, rotated }     -> places the pending catch
	ReleasePendingFish   (C->S) {}                    -> releases the pending catch
	InventorySync is always sent back after a move, discard, place, or release, so a rejected
	request makes the client snap back to the server state.


	FishingManager places catches through the server-only BindableFunction
	ServerStorage.NgailInventoryBridge:  :Invoke("AddCatch", player, catchData)
	returns { stored, coolerUsed, coolerMax, uid? }.
]]

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))
local EconomyUtils = require(Shared:WaitForChild("EconomyUtils"))
local BarterUtils = require(Shared:WaitForChild("BarterUtils"))
local MarketUtils = require(Shared:WaitForChild("MarketUtils"))
local FishConfig = require(Shared:WaitForChild("FishConfig"))
local GearConfig = require(Shared:WaitForChild("GearConfig"))
local GridUtils = require(Shared:WaitForChild("GridUtils"))

local RequestInventory = Network.Get("RequestInventory") :: RemoteEvent
local InventorySync = Network.Get("InventorySync") :: RemoteEvent
local MoveFish = Network.Get("MoveFish") :: RemoteEvent
local DiscardFish = Network.Get("DiscardFish") :: RemoteEvent
local PlacePendingFish = Network.Get("PlacePendingFish") :: RemoteEvent
local ReleasePendingFish = Network.Get("ReleasePendingFish") :: RemoteEvent
local SellFishRequest = Network.Get("SellFishRequest") :: RemoteEvent
local CashSync = Network.Get("CashSync") :: RemoteEvent
local OpenCooler = Network.Get("OpenCooler") :: RemoteEvent
local OpenBarter = Network.Get("OpenBarter") :: RemoteEvent
local BarterRequest = Network.Get("BarterRequest") :: RemoteEvent
local BarterResult = Network.Get("BarterResult") :: RemoteEvent
local BuyMarketFishRequest = Network.Get("BuyMarketFishRequest") :: RemoteEvent
local MarketStockSync = Network.Get("MarketStockSync") :: RemoteEvent
local MarketBuyResult = Network.Get("MarketBuyResult") :: RemoteEvent
local UseBombRequest = Network.Get("UseBombRequest") :: RemoteEvent
local UsePoisonRequest = Network.Get("UsePoisonRequest") :: RemoteEvent
local ZoneEffectChanged = Network.Get("ZoneEffectChanged") :: RemoteEvent
local ConsumableResult = Network.Get("ConsumableResult") :: RemoteEvent
local KolamStateUtils = require(Shared:WaitForChild("KolamStateUtils"))

local BRIDGE_NAME = "NgailInventoryBridge"
local STARTER_BOX_TIER = 1
local STARTER_CARAVAN_TIER = 1
local DATA_STORE_NAME = "NgailPlayerData_v1"

local dataStore = nil
local dataStoreReady = false
pcall(function()
	dataStore = DataStoreService:GetDataStore(DATA_STORE_NAME)
	dataStoreReady = (dataStore ~= nil)
end)

local loadedPlayers: { [Player]: boolean } = {}
local cashByPlayer: { [Player]: number } = {}
local consumablesByPlayer: { [Player]: { bombs: number, poisons: number } } = {}
local marketStock: { any } = {}
local nextMarketStockId = 0
local wantedSpeciesList: { any } = {}
local wantedBombSpeciesId: string? = nil
local wantedPoisonSpeciesId: string? = nil
local nextRotationAt: number = 0

type StoredFish = {
	uid: string,
	fishId: string,
	weight: number,
	rarity: string,
	zoneId: string,
	basePrice: number,
	x: number,
	y: number,
	rotated: boolean,
	isMutated: boolean?,
}

type Inventory = {
	boxTier: number,
	caravanTier: number,
	nextUid: number,
	fish: { StoredFish },
}

type PendingCatch = {
	uid: string,
	fishId: string,
	weight: number,
	rarity: string,
	zoneId: string,
	basePrice: number,
	isMutated: boolean?,
}

type Bucket = {
	tokens: number,
	last: number,
}

local inventories: { [Player]: Inventory } = {}
local pendingCatches: { [Player]: PendingCatch? } = {}
local rateBuckets: { [Player]: { [string]: Bucket } } = {}

local function getCaravanTier(inv: Inventory): number
	local tier = inv.caravanTier or STARTER_CARAVAN_TIER
	return math.clamp(math.floor(tier), 1, GearConfig.MAX_CARAVAN_TIER)
end

local function getInventory(player: Player): Inventory
	local inv = inventories[player]
	if not inv then
		inv = { boxTier = STARTER_BOX_TIER, caravanTier = STARTER_CARAVAN_TIER, nextUid = 0, fish = {} }
		inventories[player] = inv
	end
	return inv
end

-- Token bucket rate limiter using the rate in Network.luau.
local function allowRequest(player: Player, remoteName: string): boolean
	local contract = Network.GetContract(remoteName)
	local limit = (contract and contract.rateLimitPerSecond) or 0
	if limit <= 0 then
		return true
	end

	local buckets = rateBuckets[player]
	if not buckets then
		buckets = {}
		rateBuckets[player] = buckets
	end

	local capacity = math.max(limit, 3)
	local now = os.clock()
	local bucket = buckets[remoteName]
	if not bucket then
		buckets[remoteName] = { tokens = capacity - 1, last = now }
		return true
	end

	local elapsed = math.max(now - bucket.last, 0)
	bucket.last = now
	bucket.tokens = math.min(capacity, bucket.tokens + elapsed * limit)
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function getGrid(inv: Inventory): (number, number)
	local box = GearConfig.GetBox(inv.boxTier)
	local grid = box and box.grid
	if not grid then
		return 0, 0
	end
	return grid.Width, grid.Height
end

local function getFishSize(fishId: string): (number, number)
	local cfg = FishConfig.Get(fishId)
	if not cfg then
		return 1, 1
	end
	return cfg.width, cfg.height
end

local function buildOccupancy(inv: Inventory): { [string]: string }
	return GridUtils.BuildOccupancy(inv.fish, getFishSize)
end

local function countUsedCells(inv: Inventory): number
	local used = 0
	for _, fish in ipairs(inv.fish) do
		local width, height = getFishSize(fish.fishId)
		used += width * height
	end
	return used
end

-- Copies a placed fish into the pending-catch shape (used by single-fish swaps).
local function storedFishToPending(fish: StoredFish): PendingCatch
	return {
		uid = fish.uid,
		fishId = fish.fishId,
		weight = fish.weight,
		rarity = fish.rarity,
		zoneId = fish.zoneId,
		basePrice = fish.basePrice,
		isMutated = fish.isMutated == true,
	}
end

local function sendCash(player: Player)
	CashSync:FireClient(player, { cash = cashByPlayer[player] or 0 })
end

local function buildMarketStockPayload(): { any }
	local payload = table.create(#marketStock)
	for index, entry in ipairs(marketStock) do
		payload[index] = {
			id = entry.id,
			fishId = entry.fishId,
			name = entry.name,
			rarity = entry.rarity,
			weight = entry.weight,
			basePrice = entry.basePrice,
			buyPrice = entry.buyPrice,
			isMutated = entry.isMutated == true,
		}
	end
	return payload
end

local function sendMarketStock(player: Player?)
	local payload = { stock = buildMarketStockPayload() }
	if player then
		MarketStockSync:FireClient(player, payload)
	else
		for _, target in ipairs(Players:GetPlayers()) do
			MarketStockSync:FireClient(target, payload)
		end
	end
end

local function getCash(player: Player): number
	return cashByPlayer[player] or 0
end

local function addCash(player: Player, amount: number)
	cashByPlayer[player] = (cashByPlayer[player] or 0) + amount
	sendCash(player)
end

local function findFishIndex(inv: Inventory, uid: any): number?
	if typeof(uid) ~= "string" then
		return nil
	end
	for index, fish in ipairs(inv.fish) do
		if fish.uid == uid then
			return index
		end
	end
	return nil
end

local function sendSync(player: Player, inv: Inventory)
	local gridWidth, gridHeight = getGrid(inv)
	local fishPayload = table.create(#inv.fish)
	for index, fish in ipairs(inv.fish) do
		fishPayload[index] = {
			uid = fish.uid,
			fishId = fish.fishId,
			weight = fish.weight,
			rarity = fish.rarity,
			zoneId = fish.zoneId,
			basePrice = fish.basePrice,
			x = fish.x,
			y = fish.y,
			rotated = fish.rotated,
			isMutated = fish.isMutated == true,
		}
	end

	local pending = pendingCatches[player]
	local pendingPayload = nil
	if pending then
		pendingPayload = {
			uid = pending.uid,
			fishId = pending.fishId,
			weight = pending.weight,
			rarity = pending.rarity,
			zoneId = pending.zoneId,
			basePrice = pending.basePrice,
			isMutated = pending.isMutated == true,
		}
	end

	InventorySync:FireClient(player, {
		gridWidth = gridWidth,
		gridHeight = gridHeight,
		used = countUsedCells(inv),
		maxCells = gridWidth * gridHeight,
		fish = fishPayload,
		pending = pendingPayload,
		cash = cashByPlayer[player] or 0,
		bombs = (consumablesByPlayer[player] and consumablesByPlayer[player].bombs) or 0,
		poisons = (consumablesByPlayer[player] and consumablesByPlayer[player].poisons) or 0,
	})
end

local function defaultPlayerData(): { [string]: any }
	return {
		schemaVersion = 1,
		Cash = 0,
		Bombs = 0,
		Poisons = 0,
		boxTier = STARTER_BOX_TIER,
		caravanTier = STARTER_CARAVAN_TIER,
		nextUid = 0,
		fish = {},
	}
end

local function reconcilePlayerData(loaded: any): { [string]: any }
	local result = defaultPlayerData()
	if typeof(loaded) ~= "table" then
		return result
	end

	if typeof(loaded.Cash) == "number" and loaded.Cash == loaded.Cash then
		result.Cash = math.max(0, math.floor(loaded.Cash))
	end
	if typeof(loaded.Bombs) == "number" and loaded.Bombs == loaded.Bombs then
		result.Bombs = math.max(0, math.floor(loaded.Bombs))
	end
	if typeof(loaded.Poisons) == "number" and loaded.Poisons == loaded.Poisons then
		result.Poisons = math.max(0, math.floor(loaded.Poisons))
	end
	if typeof(loaded.boxTier) == "number" then
		result.boxTier = math.clamp(math.floor(loaded.boxTier), 1, GearConfig.MAX_BOX_TIER)
	end
	if typeof(loaded.caravanTier) == "number" then
		result.caravanTier = math.clamp(math.floor(loaded.caravanTier), 1, GearConfig.MAX_CARAVAN_TIER)
	end
	if typeof(loaded.nextUid) == "number" and loaded.nextUid >= 0 then
		result.nextUid = math.floor(loaded.nextUid)
	end

	if typeof(loaded.fish) == "table" then
		local fishList = {}
		for _, entry in ipairs(loaded.fish) do
			if typeof(entry) == "table" and typeof(entry.uid) == "string" and typeof(entry.fishId) == "string" then
				local cfg = FishConfig.Get(entry.fishId)
				if cfg then
					local x = tonumber(entry.x)
					local y = tonumber(entry.y)
					if x and y and math.floor(x) == x and math.floor(y) == y then
						table.insert(fishList, {
							uid = entry.uid,
							fishId = cfg.id,
							weight = tonumber(entry.weight) or 0,
							x = x,
							y = y,
							rotated = entry.rotated == true,
							isMutated = entry.isMutated == true,
						})
					end
				end
			end
		end
		result.fish = fishList
	end

	return result
end

local function loadData(player: Player)
	local inv = getInventory(player)
	local data = defaultPlayerData()

	if dataStoreReady and dataStore then
		local key = "player_" .. tostring(player.UserId)
		local ok, loaded = pcall(function()
			return dataStore:GetAsync(key)
		end)
		if ok then
			data = reconcilePlayerData(loaded)
		else
			warn("[Ngail][Inventory] DataStore load failed for " .. player.Name .. ": " .. tostring(loaded))
		end
	end

	inv.boxTier = data.boxTier
	inv.caravanTier = data.caravanTier
	inv.nextUid = data.nextUid
	inv.fish = {}
	for _, entry in ipairs(data.fish) do
		local cfg = FishConfig.Get(entry.fishId)
		if cfg then
			table.insert(inv.fish, {
				uid = entry.uid,
				fishId = cfg.id,
				weight = entry.weight,
				rarity = cfg.rarity,
				zoneId = cfg.zone,
				basePrice = cfg.value,
				x = entry.x,
				y = entry.y,
				rotated = entry.rotated,
			})
		end
	end
	cashByPlayer[player] = data.Cash
	consumablesByPlayer[player] = { bombs = data.Bombs or 0, poisons = data.Poisons or 0 }
		loadedPlayers[player] = true
	sendSync(player, inv)
	sendCash(player)
	sendMarketStock(player)
end

local function saveData(player: Player)
	local inv = inventories[player]
	if not inv then
		return
	end
	local data = {
		schemaVersion = 1,
		Cash = cashByPlayer[player] or 0,
		Bombs = (consumablesByPlayer[player] and consumablesByPlayer[player].bombs) or 0,
		Poisons = (consumablesByPlayer[player] and consumablesByPlayer[player].poisons) or 0,
		boxTier = inv.boxTier,
		caravanTier = inv.caravanTier or STARTER_CARAVAN_TIER,
		nextUid = inv.nextUid,
		fish = {},
	}
	for _, fish in ipairs(inv.fish) do
		table.insert(data.fish, {
			uid = fish.uid,
			fishId = fish.fishId,
			weight = fish.weight,
			x = fish.x,
			y = fish.y,
			rotated = fish.rotated,
			isMutated = fish.isMutated == true,
		})
	end

	if not dataStoreReady or not dataStore then
		return
	end
	local key = "player_" .. tostring(player.UserId)
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			dataStore:UpdateAsync(key, function()
				return data
			end)
		end)
		if ok then
			return
		end
		warn("[Ngail][Inventory] DataStore save failed for " .. player.Name .. ": " .. tostring(err))
		task.wait(math.min(2 ^ attempt, 4))
	end
end

local function ensureLoaded(player: Player)
	if loadedPlayers[player] then
		return
	end
	loadData(player)
end

-- Holds a newly caught fish as a pending catch instead of auto-placing it.
-- Returns pending/used/max. The fish is not counted in used until placed.
local function addPendingCatch(player: Player, data: any): { [string]: any }
	ensureLoaded(player)
	local inv = getInventory(player)
	local gridWidth, gridHeight = getGrid(inv)
	local maxCells = gridWidth * gridHeight
	local used = countUsedCells(inv)

	if typeof(data) ~= "table" or typeof(data.fishId) ~= "string" then
		return { stored = false, pending = false, coolerUsed = used, coolerMax = maxCells }
	end
	local cfg = FishConfig.Get(data.fishId)
	if not cfg then
		return { stored = false, pending = false, coolerUsed = used, coolerMax = maxCells }
	end

	inv.nextUid += 1
	local pending: PendingCatch = {
		uid = "p" .. tostring(inv.nextUid),
		fishId = cfg.id,
		weight = tonumber(data.weight) or 0,
		rarity = if typeof(data.rarity) == "string" then data.rarity else cfg.rarity,
		zoneId = if typeof(data.zoneId) == "string" then data.zoneId else cfg.zone,
		basePrice = tonumber(data.basePrice) or cfg.value,
		isMutated = data.isMutated == true,
	}
	pendingCatches[player] = pending

	sendSync(player, inv)
	return { stored = false, pending = true, coolerUsed = used, coolerMax = maxCells, uid = pending.uid }
end

-- Stores a floating-fish grab directly in the first free cooler cell (rotating if needed)
-- and syncs immediately so rapid grabs never overwrite each other. Falls back to the
-- pending slot and auto-opens the cooler only when there is no room.
local function storeFloatingCatch(player: Player, data: any): { [string]: any }
	ensureLoaded(player)
	local inv = getInventory(player)
	local gridWidth, gridHeight = getGrid(inv)
	local maxCells = gridWidth * gridHeight
	local used = countUsedCells(inv)

	if typeof(data) ~= "table" or typeof(data.fishId) ~= "string" then
		return { stored = false, pending = false, coolerUsed = used, coolerMax = maxCells }
	end
	local cfg = FishConfig.Get(data.fishId)
	if not cfg then
		return { stored = false, pending = false, coolerUsed = used, coolerMax = maxCells }
	end

	local occupied = buildOccupancy(inv)
	local x, y, rotated = GridUtils.FirstFit(cfg.width, cfg.height, gridWidth, gridHeight, occupied)
	if x ~= nil and y ~= nil then
		inv.nextUid += 1
		local fish: StoredFish = {
			uid = "g" .. tostring(inv.nextUid),
			fishId = cfg.id,
			weight = tonumber(data.weight) or 0,
			rarity = if typeof(data.rarity) == "string" then data.rarity else cfg.rarity,
			zoneId = if typeof(data.zoneId) == "string" then data.zoneId else cfg.zone,
			basePrice = tonumber(data.basePrice) or cfg.value,
			x = x,
			y = y,
			rotated = rotated == true,
			isMutated = data.isMutated == true,
		}
		table.insert(inv.fish, fish)
		sendSync(player, inv)
		return { stored = true, pending = false, coolerUsed = countUsedCells(inv), coolerMax = maxCells, uid = fish.uid }
	end

	-- Cooler is full: hold the fish as pending and open the cooler so the player can make room.
	local result = addPendingCatch(player, data)
	OpenCooler:FireClient(player, { mode = "inspect" })
	return result
end

-- Places the pending catch into the grid. Returns true when placed.
local function tryPlacePendingFish(player: Player, payload: any): (boolean, string?)
	local pending = pendingCatches[player]
	if not pending then
		return false, "no pending catch"
	end
	if typeof(payload) ~= "table" then
		return false, "bad payload"
	end
	local x, y, rotated = payload.x, payload.y, payload.rotated
	if typeof(x) ~= "number" or typeof(y) ~= "number" or typeof(rotated) ~= "boolean" then
		return false, "bad x/y/rotated types"
	end
	if x ~= x or y ~= y or x == math.huge or y == math.huge or x == -math.huge or y == -math.huge then
		return false, "non-finite coords"
	end
	if math.floor(x) ~= x or math.floor(y) ~= y then
		return false, "non-integer coords"
	end

	local inv = getInventory(player)
	local cfg = FishConfig.Get(pending.fishId)
	if not cfg then
		return false, "unknown fish config"
	end
	local gridWidth, gridHeight = getGrid(inv)
	local occupied = buildOccupancy(inv)
	local mode, swappedUid = GridUtils.ResolvePlacement(x, y, cfg.width, cfg.height, rotated, gridWidth, gridHeight, occupied)
	if mode == "invalid" then
		return false, "cannot place (bounds/overlap)"
	end

	-- Single-fish swap: one overlapping fish is displaced into the pending slot.
	local displacedPending: PendingCatch? = nil
	if mode == "swap" and swappedUid then
		local displacedIndex = findFishIndex(inv, swappedUid)
		if not displacedIndex then
			return false, "swap target missing"
		end
		displacedPending = storedFishToPending(inv.fish[displacedIndex])
		table.remove(inv.fish, displacedIndex)
	end

	local fish: StoredFish = {
		uid = pending.uid,
		fishId = pending.fishId,
		weight = pending.weight,
		rarity = pending.rarity,
		zoneId = pending.zoneId,
		basePrice = pending.basePrice,
		x = x,
		y = y,
		rotated = rotated,
		isMutated = pending.isMutated == true,
	}
	table.insert(inv.fish, fish)
	pendingCatches[player] = displacedPending
	return true, if mode == "swap" then "swapped" else "placed"
end

-- Releases the pending catch without storing it.
local function releasePendingFish(player: Player): boolean
	if not pendingCatches[player] then
		return false
	end
	pendingCatches[player] = nil
	return true
end

-- Validates and applies a move. Returns true when the fish was moved.
local function tryMoveFish(player: Player, inv: Inventory, payload: any): boolean
	if typeof(payload) ~= "table" then
		return false
	end
	local uid = payload.uid
	if typeof(uid) ~= "string" then
		return false
	end
	local x, y, rotated = payload.x, payload.y, payload.rotated
	if typeof(x) ~= "number" or typeof(y) ~= "number" or typeof(rotated) ~= "boolean" then
		return false
	end
	if x ~= x or y ~= y or x == math.huge or y == math.huge or x == -math.huge or y == -math.huge then
		return false
	end
	if math.floor(x) ~= x or math.floor(y) ~= y then
		return false
	end

	local index = findFishIndex(inv, uid)
	if not index then
		return false
	end
	local fish = inv.fish[index]
	local cfg = FishConfig.Get(fish.fishId)
	if not cfg then
		return false
	end

	local gridWidth, gridHeight = getGrid(inv)
	local occupied = buildOccupancy(inv)
	local mode, swappedUid = GridUtils.ResolvePlacement(x, y, cfg.width, cfg.height, rotated, gridWidth, gridHeight, occupied, uid)
	if mode == "invalid" then
		return false
	end
	if mode == "swap" then
		-- Swapping displaces the overlapped fish into the pending slot, so the slot must be free.
		if pendingCatches[player] ~= nil or swappedUid == nil then
			return false
		end
		local displacedIndex = findFishIndex(inv, swappedUid)
		if not displacedIndex then
			return false
		end
		local displacedPending = storedFishToPending(inv.fish[displacedIndex])
		table.remove(inv.fish, displacedIndex)
		pendingCatches[player] = displacedPending
	end

	fish.x = x
	fish.y = y
	fish.rotated = rotated
	return true
end

-- Validates and removes one fish. Returns true when a fish was removed.
local function tryDiscardFish(inv: Inventory, payload: any): boolean
	if typeof(payload) ~= "table" then
		return false
	end
	local index = findFishIndex(inv, payload.uid)
	if not index then
		return false
	end
	table.remove(inv.fish, index)
	return true
end

-- Sells one fish or all fish. Returns the number sold and payout.
local function sellFish(player: Player, uid: any): (number, number)
	ensureLoaded(player)
	local inv = getInventory(player)
	local caravan = GearConfig.GetCaravan(getCaravanTier(inv))
	local multiplier = (caravan and caravan.priceMultiplier) or 1

	if uid == "ALL" then
		local soldCount = #inv.fish
		local payout = EconomyUtils.GetTotalSellPrice(inv.fish, multiplier)
		inv.fish = {}
		if payout > 0 then
			addCash(player, payout)
		end
		return soldCount, payout
	end

	if typeof(uid) ~= "string" then
		return 0, 0
	end
	local index = findFishIndex(inv, uid)
	if not index then
		return 0, 0
	end
	local fish = inv.fish[index]
	local payout = EconomyUtils.GetSellPrice(fish.basePrice, multiplier)
	table.remove(inv.fish, index)
	if payout > 0 then
		addCash(player, payout)
	end
	return 1, payout
end

local function isNearStall(player: Player, stallName: string, maxDist: number?): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local stall = Workspace:FindFirstChild(stallName)
	if not (root and root:IsA("BasePart") and stall and stall:IsA("BasePart")) then
		return false
	end
	return (root.Position - stall.Position).Magnitude <= (maxDist or 25)
end

-- Finds the nearest tagged FishingZone part to the player, within radius.
local function findNearestZonePart(player: Player, radius: number?): (BasePart?, string?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil, nil
	end
	local bestPart: BasePart? = nil
	local bestZone: string? = nil
	local bestDist = radius or KolamStateUtils.PROXIMITY_RADIUS
	for _, object in ipairs(CollectionService:GetTagged("FishingZone")) do
		if object:IsA("BasePart") then
			local dist = (root.Position - object.Position).Magnitude
			if dist <= bestDist then
				bestDist = dist
				bestPart = object
				bestZone = object:GetAttribute("ZoneId")
			end
		end
	end
	return bestPart, if typeof(bestZone) == "string" then bestZone else nil
end

local function ensureStall(name: string, position: Vector3, objectText: string, actionText: string, onTrigger: (Player) -> ())
	local part = Workspace:FindFirstChild(name)
	if part and part:IsA("BasePart") then
		part.CanCollide = true
	end
	if not part then
		part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.new(4, 4, 4)
		part.Position = position
				part.Anchored = true
		part.CanCollide = true
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = Workspace
	end
	if not part:IsA("BasePart") then
		return
	end

		local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Parent = part
	end
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.MaxActivationDistance = 20
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(onTrigger)
end

-- Initialize wanted species rotation before stalls can be used.
for _, fish in ipairs(FishConfig.fish) do
	if BarterUtils.IsEligibleRarity(fish.rarity) then
		table.insert(wantedSpeciesList, fish)
	end
end
local function refreshWanted(now: number?)
	local timeValue = now or os.time()
	local bombEntry, poisonEntry, nextAt = MarketUtils.RotateDualWanted(timeValue, wantedSpeciesList, MarketUtils.WANTED_INTERVAL_SECONDS)
	if typeof(bombEntry) == "table" and typeof(bombEntry.id) == "string" then
		wantedBombSpeciesId = bombEntry.id
	else
		wantedBombSpeciesId = nil
	end
	if typeof(poisonEntry) == "table" and typeof(poisonEntry.id) == "string" then
		wantedPoisonSpeciesId = poisonEntry.id
	else
		wantedPoisonSpeciesId = nil
	end
	if typeof(nextAt) == "number" and nextAt > 0 then
		nextRotationAt = nextAt
	else
		nextRotationAt = timeValue + MarketUtils.WANTED_INTERVAL_SECONDS
	end
end
refreshWanted(os.time())
task.spawn(function()
	while true do
		task.wait(10)
		local now = os.time()
		if now >= nextRotationAt then
			refreshWanted(now)
		end
	end
end)

ensureStall("PasarIkan", Vector3.new(8, 2, -6), "Pasar Ikan", "Sell Fish", function(player: Player)
	OpenCooler:FireClient(player, { mode = "sell" })
	sendMarketStock(player)
end)

ensureStall("BlackMarketNPC", Vector3.new(-8, 2, -6), "Black Market", "Trade", function(player: Player)
	refreshWanted(os.time())
	local bombCfg = wantedBombSpeciesId and FishConfig.Get(wantedBombSpeciesId)
	local poisonCfg = wantedPoisonSpeciesId and FishConfig.Get(wantedPoisonSpeciesId)
	OpenBarter:FireClient(player, {
		wantedBomb = { speciesId = wantedBombSpeciesId, speciesName = if bombCfg then bombCfg.name else wantedBombSpeciesId },
		wantedPoison = { speciesId = wantedPoisonSpeciesId, speciesName = if poisonCfg then poisonCfg.name else wantedPoisonSpeciesId },
		nextRotationAt = nextRotationAt,
	})
end)

RequestInventory.OnServerEvent:Connect(function(player: Player, _payload: any)
	if not allowRequest(player, "RequestInventory") then
		return
	end
	ensureLoaded(player)
	sendSync(player, getInventory(player))
	sendCash(player)
	sendMarketStock(player)
end)

MoveFish.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "MoveFish") then
		return
	end
	ensureLoaded(player)
	local inv = getInventory(player)
	tryMoveFish(player, inv, payload)
	-- Always resync: confirms valid moves and corrects stale/rejected ones.
	sendSync(player, inv)
end)

DiscardFish.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "DiscardFish") then
		return
	end
	ensureLoaded(player)
	local inv = getInventory(player)
	tryDiscardFish(inv, payload)
	sendSync(player, inv)
end)

PlacePendingFish.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "PlacePendingFish") then
		return
	end
	ensureLoaded(player)
	local inv = getInventory(player)
	tryPlacePendingFish(player, payload)
	sendSync(player, inv)
end)

ReleasePendingFish.OnServerEvent:Connect(function(player: Player, _payload: any)
	if not allowRequest(player, "ReleasePendingFish") then
		return
	end
	ensureLoaded(player)
	local inv = getInventory(player)
	releasePendingFish(player)
	sendSync(player, inv)
end)

SellFishRequest.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "SellFishRequest") then
		return
	end
	if not isNearStall(player, "PasarIkan", 25) then
		return
	end
	ensureLoaded(player)
	local uid = nil
	if typeof(payload) == "table" then
		uid = payload.uid
	end
	if uid == nil and typeof(payload) == "table" then
		uid = payload.marketId == "ALL" and "ALL" or nil
	end
	if uid == nil then
		return
	end

	local inv = getInventory(player)
	local soldEntries = {}
	if uid == "ALL" then
		for _, fish in ipairs(inv.fish) do
			table.insert(soldEntries, fish)
		end
	else
		local idx = findFishIndex(inv, uid)
		if idx then
			table.insert(soldEntries, inv.fish[idx])
		end
	end

	local soldCount, payout = sellFish(player, uid)
	inv = getInventory(player)
	if soldCount > 0 then
		for _, fish in ipairs(soldEntries) do
			local cfg = FishConfig.Get(fish.fishId)
			nextMarketStockId += 1
			local entry = {
				id = "ms" .. tostring(nextMarketStockId),
				fishId = fish.fishId,
				name = if cfg then cfg.name else fish.fishId,
				rarity = fish.rarity or (cfg and cfg.rarity) or "Common",
				weight = fish.weight,
				basePrice = fish.basePrice,
				buyPrice = MarketUtils.GetBuyPrice(fish.basePrice),
				zoneId = fish.zoneId or (cfg and cfg.zone),
				isMutated = fish.isMutated == true,
			}
			marketStock = MarketUtils.AddToMarketStock(marketStock, entry, MarketUtils.MAX_MARKET_STOCK)
		end
		sendMarketStock()
		print(string.format("[Ngail][Market] %s sold %d fish for RM %d", player.Name, soldCount, payout))
	end
	sendSync(player, inv)
end)

BarterRequest.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "BarterRequest") then
		return
	end
	if not isNearStall(player, "BlackMarketNPC", 25) then
		return
	end
	ensureLoaded(player)
		local item = nil
	local uid = nil
	if typeof(payload) == "table" then
		item = payload.item
		uid = payload.uid
	end
	if item ~= "Bomb" and item ~= "Poison" then
		BarterResult:FireClient(player, { ok = false, item = item, message = "Invalid trade." })
		return
	end
	if typeof(uid) ~= "string" or uid == "" then
		BarterResult:FireClient(player, { ok = false, item = item, message = "Select a fish first." })
		return
	end

	local inv = getInventory(player)
	refreshWanted(os.time())
	local wanted = if item == "Bomb" then wantedBombSpeciesId else wantedPoisonSpeciesId
	if not wanted then
		sendSync(player, inv)
		BarterResult:FireClient(player, { ok = false, item = item, message = "No wanted fish." })
		return
	end

	local idx = nil
	local fishEntry = nil
	for i, fish in ipairs(inv.fish) do
		if fish.uid == uid and fish.fishId == wanted and BarterUtils.IsEligibleRarity(fish.rarity) then
			idx = i
			fishEntry = fish
			break
		end
	end
	if not idx or not fishEntry then
		sendSync(player, inv)
		BarterResult:FireClient(player, { ok = false, item = item, message = "That fish is not eligible." })
		return
	end

	local cfg = FishConfig.Get(fishEntry.fishId)
	local speciesName = if cfg then cfg.name else fishEntry.fishId
	local weight = fishEntry.weight

	table.remove(inv.fish, idx)
	local consumables = consumablesByPlayer[player]
	if not consumables then
		consumables = { bombs = 0, poisons = 0 }
		consumablesByPlayer[player] = consumables
	end
	if item == "Bomb" then
		consumables.bombs += 1
	else
		consumables.poisons += 1
	end
	sendSync(player, inv)
	BarterResult:FireClient(player, { ok = true, item = item, speciesName = speciesName, weight = weight, message = string.format("Traded 1x %s (%.2f kg) -> +1 %s", speciesName, weight, item) })
	print(string.format("[Ngail][BlackMarket] %s traded %s for %s", player.Name, speciesName, item))
end)

-- Bomb: validate, deduct, set spooked + cooldown, broadcast, spawn floating fish.
UseBombRequest.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "UseBombRequest") then
		return
	end
	ensureLoaded(player)
	local consumables = consumablesByPlayer[player]
	if not consumables or (consumables.bombs or 0) < 1 then
		ConsumableResult:FireClient(player, { ok = false, item = "Bomb", reason = "NoBombs" })
		return
	end

	local zonePart, zoneId = findNearestZonePart(player, KolamStateUtils.PROXIMITY_RADIUS)
	if not zonePart or not zoneId then
		return
	end

	local now = os.clock()
	local zoneName = FishConfig.ZONE_NAMES[zoneId] or zoneId
	local cooldownUntil = zonePart:GetAttribute("BombCooldownUntil")
	if KolamStateUtils.IsOnBombCooldown(cooldownUntil, now) then
		local remaining = math.max(1, math.ceil((tonumber(cooldownUntil) or now) - now))
		ConsumableResult:FireClient(player, {
			ok = false,
			item = "Bomb",
			reason = "Cooldown",
			zoneId = zoneId,
			zoneName = zoneName,
			remainingSeconds = remaining,
		})
		return
	end

	-- Deduct.
	consumables.bombs = math.max(0, (consumables.bombs or 0) - 1)
	sendSync(player, getInventory(player))

	-- Set state.
	local spookedEnd = KolamStateUtils.GetSpookedEnd(now)
	local cooldownEnd = KolamStateUtils.GetBombCooldownEnd(now)
	zonePart:SetAttribute("SpookedUntil", spookedEnd)
	zonePart:SetAttribute("BombCooldownUntil", cooldownEnd)

	-- Broadcast banner + effect.
	ZoneEffectChanged:FireAllClients({ zoneId = zoneId, effect = "bomb", endsAt = now + 2, duration = 2 })
	ConsumableResult:FireClient(player, { ok = true, item = "Bomb", zoneId = zoneId, zoneName = zoneName })
	print(string.format("[Ngail][Bomb] %s bombed %s", player.Name, zoneName))

	-- Spawn floating fish.
	local count = KolamStateUtils.RollFloatingFishCount()
	local despawnAt = KolamStateUtils.GetFloatingFishDespawn(now)
	for i = 1, count do
		local part = Instance.new("Part")
		part.Name = "FloatingFish"
		part.Size = Vector3.new(1.2, 0.6, 0.6)
		part.Position = zonePart.Position + Vector3.new((math.random() - 0.5) * 6, 0.5, (math.random() - 0.5) * 6)
		part.Anchored = true
		part.CanCollide = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(180, 160, 110)
		part.Parent = Workspace

		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Grab Fish"
		prompt.ObjectText = "Floating Fish"
		prompt.MaxActivationDistance = 8
		prompt.Parent = part

		-- Capture for closure.
		local grabbed = false
		prompt.Triggered:Connect(function(grabber: Player)
			if grabbed then return end
			grabbed = true
			ensureLoaded(grabber)
			-- Pick a random fish from the zone pool.
			local pool = FishConfig.GetForZone(zoneId)
			local chosen = if #pool > 0 then pool[math.random(1, #pool)] else nil
			if chosen then
				local weight = chosen.minWeight + math.random() * (chosen.maxWeight - chosen.minWeight)
				weight = math.floor(weight * 100 + 0.5) / 100
				local result = storeFloatingCatch(grabber, {
					fishId = chosen.id,
					weight = weight,
					rarity = chosen.rarity,
					zoneId = zoneId,
					basePrice = chosen.value,
				})
				if typeof(result) == "table" and (result.stored or result.pending) then
					print(string.format("[Ngail][Bomb] %s grabbed a floating fish", grabber.Name))
				end
			end
			part:Destroy()
		end)

		-- Despawn after lifetime.
		task.delay(KolamStateUtils.FLOATING_FISH_LIFETIME, function()
			if part and part.Parent then
				part:Destroy()
			end
		end)
	end

	-- Set spooked state attribute (bite multiplier handled in FishingManager via zone part).
	zonePart:SetAttribute("SpookedUntil", spookedEnd)
end)

-- Poison: validate, deduct, set poisoned, broadcast, tint water.
UsePoisonRequest.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "UsePoisonRequest") then
		return
	end
	ensureLoaded(player)
	local consumables = consumablesByPlayer[player]
	if not consumables or (consumables.poisons or 0) < 1 then
		ConsumableResult:FireClient(player, { ok = false, item = "Poison", reason = "NoPoisons" })
		return
	end

	local zonePart, zoneId = findNearestZonePart(player, KolamStateUtils.PROXIMITY_RADIUS)
	if not zonePart or not zoneId then
		return
	end

	local now = os.clock()
	local zoneName = FishConfig.ZONE_NAMES[zoneId] or zoneId
	local poisonedUntil = zonePart:GetAttribute("PoisonedUntil")
	if KolamStateUtils.IsPoisoned(poisonedUntil, now) then
		local remaining = math.max(1, math.ceil((tonumber(poisonedUntil) or now) - now))
		ConsumableResult:FireClient(player, {
			ok = false,
			item = "Poison",
			reason = "AlreadyPoisoned",
			zoneId = zoneId,
			zoneName = zoneName,
			remainingSeconds = remaining,
		})
		return
	end

	-- Deduct.
	consumables.poisons = math.max(0, (consumables.poisons or 0) - 1)
	sendSync(player, getInventory(player))

	local poisonEnd = KolamStateUtils.GetPoisonedEnd(now)
	zonePart:SetAttribute("PoisonedUntil", poisonEnd)

	ZoneEffectChanged:FireAllClients({
		zoneId = zoneId,
		effect = "poison",
		endsAt = poisonEnd,
		duration = KolamStateUtils.POISONED_SECONDS,
		zoneName = zoneName,
	})
	ConsumableResult:FireClient(player, { ok = true, item = "Poison", zoneId = zoneId, zoneName = zoneName })
	print(string.format("[Ngail][Poison] %s poisoned %s", player.Name, zoneName))
end)

BuyMarketFishRequest.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "BuyMarketFishRequest") then
		return
	end
	if not isNearStall(player, "PasarIkan", 25) then
		return
	end
	ensureLoaded(player)
	local id = nil
	if typeof(payload) == "table" then
		id = payload.id
	end
	if typeof(id) ~= "string" then
		return
	end

	local stockIndex, stockEntry = MarketUtils.FindMarketStockEntry(marketStock, id)
	if not stockIndex or not stockEntry then
		MarketBuyResult:FireClient(player, { ok = false, reason = "SoldOut" })
		return
	end

	local inv = getInventory(player)
	local cfg = FishConfig.Get(stockEntry.fishId)
	if not cfg then
		MarketBuyResult:FireClient(player, { ok = false, reason = "SoldOut" })
		return
	end

	local speciesName = cfg.name
	local price = tonumber(stockEntry.buyPrice) or MarketUtils.GetBuyPrice(stockEntry.basePrice)
	local gridWidth, gridHeight = getGrid(inv)
	local occupied = buildOccupancy(inv)
	local x, y, rotated = GridUtils.FirstFit(cfg.width, cfg.height, gridWidth, gridHeight, occupied)
	if x == nil then
		-- Cooler has no room: keep the fish in marketStock and do not deduct cash.
		sendSync(player, inv)
		MarketBuyResult:FireClient(player, { ok = false, reason = "NoSpace", speciesName = speciesName, price = price })
		return
	end

	local cash = getCash(player)
	if not MarketUtils.CanBuy(cash, price, true) then
		sendCash(player)
		MarketBuyResult:FireClient(player, { ok = false, reason = "NoCash", speciesName = speciesName, price = price })
		return
	end

	-- Deduct cash and remove stock.
	cashByPlayer[player] = cash - price
	marketStock, _ = MarketUtils.RemoveFromMarketStock(marketStock, id)

	-- Add fish to cooler.
	inv.nextUid += 1
	local fish: StoredFish = {
		uid = "m" .. tostring(inv.nextUid),
		fishId = cfg.id,
		weight = tonumber(stockEntry.weight) or 0,
		rarity = stockEntry.rarity or cfg.rarity,
		zoneId = stockEntry.zoneId or cfg.zone,
		basePrice = tonumber(stockEntry.basePrice) or cfg.value,
		isMutated = stockEntry.isMutated == true,
		x = x,
		y = y,
		rotated = rotated == true,
	}
	table.insert(inv.fish, fish)

	sendCash(player)
	sendSync(player, inv)
	sendMarketStock()
	MarketBuyResult:FireClient(player, { ok = true, speciesName = speciesName, price = price })
	print(string.format("[Ngail][Market] %s bought %s for RM %d", player.Name, cfg.name, price))
end)

Players.PlayerRemoving:Connect(function(player: Player)
	saveData(player)
	inventories[player] = nil
	pendingCatches[player] = nil
	rateBuckets[player] = nil
	cashByPlayer[player] = nil
	consumablesByPlayer[player] = nil
	loadedPlayers[player] = nil
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		saveData(player)
	end
end)

-- Server-only bridge so FishingManager (a separate Script) can store catches.
local bridge = Instance.new("BindableFunction")
bridge.Name = BRIDGE_NAME
	bridge.OnInvoke = function(method: any, player: any, data: any)
	if method ~= "AddPendingCatch" then
		return nil
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return nil
	end
	return addPendingCatch(player, data)
end
bridge.Parent = ServerStorage

if RunService:IsStudio() then
	local function giveFishToPlayer(player: Player, speciesName: string)
		ensureLoaded(player)
		local cfg = nil
		for _, fish in ipairs(FishConfig.fish) do
			if string.lower(fish.name) == string.lower(speciesName) then
				cfg = fish
				break
			end
		end
		if not cfg then
			warn("[Ngail][Debug] Unknown species: " .. tostring(speciesName))
			return
		end
		local inv = getInventory(player)
		local weight = cfg.minWeight + (cfg.maxWeight - cfg.minWeight) * math.random()
		inv.nextUid += 1
		local gridWidth, gridHeight = getGrid(inv)
		local occupied = buildOccupancy(inv)
		local x, y, rotated = GridUtils.FirstFit(cfg.width, cfg.height, gridWidth, gridHeight, occupied)
		if x ~= nil then
			local fish: StoredFish = {
				uid = "dbg" .. tostring(inv.nextUid),
				fishId = cfg.id,
				weight = weight,
				rarity = cfg.rarity,
				zoneId = cfg.zone,
				basePrice = cfg.value,
				x = x,
				y = y,
				rotated = rotated == true,
			}
			table.insert(inv.fish, fish)
			print(string.format("[Ngail][Debug] Gave %s to %s (cooler)", cfg.name, player.Name))
		else
			local pending: PendingCatch = {
				uid = "p" .. tostring(inv.nextUid),
				fishId = cfg.id,
				weight = weight,
				rarity = cfg.rarity,
				zoneId = cfg.zone,
				basePrice = cfg.value,
			}
			pendingCatches[player] = pending
			print(string.format("[Ngail][Debug] Gave %s to %s (pending)", cfg.name, player.Name))
		end
		sendSync(player, inv)
		sendCash(player)
	end

	local function handleChat(player: Player, message: string)
		local prefix = "/givefish "
		if string.sub(message, 1, #prefix) ~= prefix then
			return
		end
		local species = string.sub(message, #prefix + 1)
		species = species:gsub("^%s+", ""):gsub("%s+$", "")
		if species == "" then
			return
		end
		giveFishToPlayer(player, species)
	end

	local lastCommand: { [Player]: { text: string, time: number } } = {}
	local function tryHandle(player: Player, message: string)
		local now = os.clock()
		local prev = lastCommand[player]
		if prev and prev.text == message and now - prev.time < 1 then
			return
		end
		lastCommand[player] = { text = message, time = now }
		handleChat(player, message)
	end

	Players.PlayerAdded:Connect(function(player: Player)
		player.Chatted:Connect(function(message: string)
			tryHandle(player, message)
		end)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		player.Chatted:Connect(function(message: string)
			tryHandle(player, message)
		end)
	end

	-- Modern chat (TextChatService) support.
	local ok, TextChatService = pcall(function()
		return game:GetService("TextChatService")
	end)
	if ok and TextChatService then
		local channels = TextChatService:FindFirstChild("TextChannels")
		if not channels then
			channels = TextChatService:WaitForChild("TextChannels", 5)
		end
		if channels then
			local channel = channels:FindFirstChild("RBXGeneral")
			if not channel then
				channel = channels:WaitForChild("RBXGeneral", 5)
			end
			if channel then
				channel.MessageReceived:Connect(function(msg: any)
					if not msg or typeof(msg.Text) ~= "string" then
						return
					end
					local source = msg.TextSource
					local userId = source and source.UserId
					if typeof(userId) ~= "number" then
						return
					end
					local player = Players:GetPlayerByUserId(userId)
					if player then
						tryHandle(player, msg.Text)
					end
				end)
			end
		end
	end

	print("[Ngail][Debug] /givefish <Species Name> enabled (Studio only)")
end

print("[Ngail][Inventory] InventoryManager ready (Phase 2 cooler grid, starter 6x4)")
