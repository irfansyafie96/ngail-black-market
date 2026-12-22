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

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))
local FishConfig = require(Shared:WaitForChild("FishConfig"))
local GearConfig = require(Shared:WaitForChild("GearConfig"))
local GridUtils = require(Shared:WaitForChild("GridUtils"))

local RequestInventory = Network.Get("RequestInventory") :: RemoteEvent
local InventorySync = Network.Get("InventorySync") :: RemoteEvent
local MoveFish = Network.Get("MoveFish") :: RemoteEvent
local DiscardFish = Network.Get("DiscardFish") :: RemoteEvent
local PlacePendingFish = Network.Get("PlacePendingFish") :: RemoteEvent
local ReleasePendingFish = Network.Get("ReleasePendingFish") :: RemoteEvent

local BRIDGE_NAME = "NgailInventoryBridge"
local STARTER_BOX_TIER = 1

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
}

type Inventory = {
	boxTier: number,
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
}

type Bucket = {
	tokens: number,
	last: number,
}

local inventories: { [Player]: Inventory } = {}
local pendingCatches: { [Player]: PendingCatch? } = {}
local rateBuckets: { [Player]: { [string]: Bucket } } = {}

local function getInventory(player: Player): Inventory
	local inv = inventories[player]
	if not inv then
		inv = { boxTier = STARTER_BOX_TIER, nextUid = 0, fish = {} }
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
		}
	end

	InventorySync:FireClient(player, {
		gridWidth = gridWidth,
		gridHeight = gridHeight,
		used = countUsedCells(inv),
		maxCells = gridWidth * gridHeight,
		fish = fishPayload,
		pending = pendingPayload,
	})
end

-- Holds a newly caught fish as a pending catch instead of auto-placing it.
-- Returns pending/used/max. The fish is not counted in used until placed.
local function addPendingCatch(player: Player, data: any): { [string]: any }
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
	}
	pendingCatches[player] = pending

	sendSync(player, inv)
	return { stored = false, pending = true, coolerUsed = used, coolerMax = maxCells, uid = pending.uid }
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
	if not GridUtils.CanPlace(x, y, cfg.width, cfg.height, rotated, gridWidth, gridHeight, occupied) then
		return false, "cannot place (bounds/overlap)"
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
	}
	table.insert(inv.fish, fish)
	pendingCatches[player] = nil
	return true, "placed"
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
local function tryMoveFish(inv: Inventory, payload: any): boolean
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
	if not GridUtils.CanPlace(x, y, cfg.width, cfg.height, rotated, gridWidth, gridHeight, occupied, uid) then
		return false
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

RequestInventory.OnServerEvent:Connect(function(player: Player, _payload: any)
	if not allowRequest(player, "RequestInventory") then
		return
	end
	sendSync(player, getInventory(player))
end)

MoveFish.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "MoveFish") then
		return
	end
	local inv = getInventory(player)
	tryMoveFish(inv, payload)
	-- Always resync: confirms valid moves and corrects stale/rejected ones.
	sendSync(player, inv)
end)

DiscardFish.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "DiscardFish") then
		return
	end
	local inv = getInventory(player)
	tryDiscardFish(inv, payload)
	sendSync(player, inv)
end)

PlacePendingFish.OnServerEvent:Connect(function(player: Player, payload: any)
	print("[Ngail][Server] PlacePendingFish received", player.Name, payload)
	if not allowRequest(player, "PlacePendingFish") then
		return
	end
	local inv = getInventory(player)
	local ok, reason = tryPlacePendingFish(player, payload)
	print("[Ngail][Server] PlacePendingFish", if ok then "succeeded" else ("rejected: " .. tostring(reason)))
	sendSync(player, inv)
end)

ReleasePendingFish.OnServerEvent:Connect(function(player: Player, _payload: any)
	if not allowRequest(player, "ReleasePendingFish") then
		return
	end
	local inv = getInventory(player)
	releasePendingFish(player)
	sendSync(player, inv)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	inventories[player] = nil
	pendingCatches[player] = nil
	rateBuckets[player] = nil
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

print("[Ngail][Inventory] InventoryManager ready (Phase 2 cooler grid, starter 6x4)")
