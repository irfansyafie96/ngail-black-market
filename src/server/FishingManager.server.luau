--[[
	FishingManager.server.luau — Phase 1 server-authoritative fishing loop.

	State machine per player:
		Casting (0.65s) -> Waiting (random 1.3-3.6s) -> Bite (rod biteWindow)
		-> Reeling (server tick: tension + progress) -> Caught / Escaped

	Zone detection:
		Parts in Workspace are tagged "FishingZone" and carry the attribute
		ZoneId ("KolamParit", "SungaiDalam", ...). The server checks that the
		client's aim point is inside a tagged zone part and within rod reach.

	Phase 1 is temporary: there is no DataStore yet. Each player gets a
	session table with RodTier = 1 and CaughtCount. Caught fish are placed
	into the in-memory cooler by InventoryManager through the server-only
	BindableFunction ServerStorage.NgailInventoryBridge.
	Server-only test hook: during Play, run in the Server command bar:
		game.Players["YourName"]:SetAttribute("DevRodTier", 2)
	This raises the temporary rod tier for that session (never sent from client logic).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))
local FishConfig = require(Shared:WaitForChild("FishConfig"))
local GearConfig = require(Shared:WaitForChild("GearConfig"))
local KolamStateUtils = require(Shared:WaitForChild("KolamStateUtils"))

local CastRequest = Network.Get("CastRequest") :: RemoteEvent
local CastResult = Network.Get("CastResult") :: RemoteEvent
local FishingState = Network.Get("FishingState") :: RemoteEvent
local ReelInput = Network.Get("ReelInput") :: RemoteEvent
local ReelResult = Network.Get("ReelResult") :: RemoteEvent

-- Created by InventoryManager.server.luau (waits for it at startup).
local InventoryBridge = ServerStorage:WaitForChild("NgailInventoryBridge") :: BindableFunction

-- Tuning constants (Phase 1 greybox balance).
local CAST_DURATION = 0.65
local WAIT_MIN = 1.3
local WAIT_MAX = 3.6
local BROADCAST_INTERVAL = 0.05
local TENSION_MAX = 100
local SWEET_MIN = 30
local SWEET_MAX = 70
local TENSION_DECAY_PER_SEC = 36
local BASE_TENSION_RISE = 18
local DIFFICULTY_TENSION_RISE = 42
local BASE_PROGRESS_RATE = 30
local SLACK_DRAIN_BASE = 16
local SLACK_DRAIN_DIFFICULTY = 14
local SLACK_TIMEOUT = 3.5
local ZERO_PROGRESS_GRACE = 1.2
local CAST_COOLDOWN = 1.2
local OVER_DRAIN_BASE = 8
local OVER_DRAIN_DIFFICULTY = 16
local OVER_TENSION_EXTRA = 22
local DART_BASE_IMPULSE = 2
local DART_DIFFICULTY_IMPULSE = 18
local DART_EASE_DELAY_SCALE = 1.9
local DART_MIN_DELAY = 0.35
local DART_MAX_DELAY = 3.2
local REACH_TOLERANCE = 2
local ZONE_HORIZONTAL_MARGIN = 1.5
local ZONE_VERTICAL_MARGIN = 2.5
local ZONE_TAG = "FishingZone"

type Session = {
	RodTier: number,
	CaughtCount: number,
}

type ActiveCast = {
	castId: number,
	phase: string,
	player: Player,
	zoneId: string,
	fish: any,
	rod: any,
	hold: boolean,
	holdDirty: boolean,
	heartbeatConn: RBXScriptConnection?,
	tension: number,
	progress: number,
	danger: boolean,
	dartTimer: number,
	slackTimer: number,
	zeroTimer: number,
}

type Bucket = {
	tokens: number,
	last: number,
}

local sessions: { [Player]: Session } = {}
local activeCasts: { [Player]: ActiveCast } = {}
local castCooldownUntil: { [Player]: number } = {}
local rateBuckets: { [Player]: { [string]: Bucket } } = {}
local nextCastId = 0

local function getSession(player: Player): Session
	local session = sessions[player]
	if not session then
		session = { RodTier = 1, CaughtCount = 0 }
		sessions[player] = session
	end
	return session
end

local function getRodTier(player: Player): number
	local devTier = player:GetAttribute("DevRodTier")
	if typeof(devTier) == "number" then
		return math.clamp(math.floor(devTier), 1, GearConfig.MAX_ROD_TIER)
	end
	return math.clamp(getSession(player).RodTier, 1, GearConfig.MAX_ROD_TIER)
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

-- Finds the tagged FishingZone part for a given zone id.
local function findZonePart(zoneId: string): BasePart?
	for _, object in ipairs(CollectionService:GetTagged(ZONE_TAG)) do
		if object:IsA("BasePart") then
			local zid = object:GetAttribute("ZoneId")
			if zid == zoneId then
				return object
			end
		end
	end
	return nil
end

-- Finds the tagged FishingZone part that contains the aim point.
local function findZoneAtPoint(aimPoint: Vector3): string?
	local bestZone: string? = nil
	local bestDistance = math.huge

	for _, object in ipairs(CollectionService:GetTagged(ZONE_TAG)) do
		if object:IsA("BasePart") then
			local localPoint = object.CFrame:PointToObjectSpace(aimPoint)
			local half = object.Size * 0.5
			if math.abs(localPoint.X) <= half.X + ZONE_HORIZONTAL_MARGIN
				and math.abs(localPoint.Z) <= half.Z + ZONE_HORIZONTAL_MARGIN
				and math.abs(localPoint.Y) <= half.Y + ZONE_VERTICAL_MARGIN
			then
				local zoneId = object:GetAttribute("ZoneId")
				if typeof(zoneId) == "string" then
					local distance = (aimPoint - object.Position).Magnitude
					if distance < bestDistance then
						bestDistance = distance
						bestZone = zoneId
					end
				end
			end
		end
	end

	return bestZone
end

local function rodCanAccessZone(rod: any, zoneId: string): boolean
	for _, allowed in ipairs(rod.zoneAccess) do
		if allowed == zoneId then
			return true
		end
	end
	return false
end

-- Weighted random fish from the zone pool. Rod luck raises Uncommon/Rare weight.
local function rollFish(zoneId: string, rod: any): any?
	local pool = FishConfig.GetForZone(zoneId)
	if #pool == 0 then
		return nil
	end

	local weights: { number } = {}
	local total = 0
	local luck = rod.luckBonus or 0
	for index, fish in ipairs(pool) do
		local rarity = FishConfig.RARITIES[fish.rarity]
		local weight = (rarity and rarity.weight) or 10
		if fish.rarity ~= "Common" then
			weight *= 1 + luck * 2
		end
		weights[index] = weight
		total += weight
	end

	local roll = math.random() * total
	for index, fish in ipairs(pool) do
		roll -= weights[index]
		if roll <= 0 then
			return fish
		end
	end
	return pool[#pool]
end

local function startCooldown(player: Player)
	castCooldownUntil[player] = os.clock() + CAST_COOLDOWN
end

local function finishCast(player: Player, cast: ActiveCast)
	if cast.heartbeatConn then
		cast.heartbeatConn:Disconnect()
		cast.heartbeatConn = nil
	end
	if activeCasts[player] == cast then
		activeCasts[player] = nil
	end
end

local function failCast(player: Player, cast: ActiveCast, reason: string)
	finishCast(player, cast)
	startCooldown(player)
	ReelResult:FireClient(player, { castId = cast.castId, ok = false, reason = reason })
end

-- Random catch weight from the fish's minWeight / maxWeight (kg, 2 decimals).
local function rollWeight(fish: any): number
	local minWeight = tonumber(fish.minWeight) or 0
	local maxWeight = tonumber(fish.maxWeight) or minWeight
	if maxWeight < minWeight then
		maxWeight = minWeight
	end
	local weight = minWeight + math.random() * (maxWeight - minWeight)
	return math.floor(weight * 100 + 0.5) / 100
end

-- Time until the fish's next sudden pull. Higher dartSpeed = shorter delay.
-- Easy fish (low difficulty) dart less often: the delay is stretched by
-- (DART_EASE_DELAY_SCALE - difficulty). Ikan Toman (0.95) keeps a short delay.
local function nextDartDelay(fish: any): number
	local dartSpeed = math.max(fish.dartSpeed or 1, 0.1)
	local difficulty = math.clamp(fish.difficulty or 0.5, 0.2, 1.0)
	local jitter = math.random(80, 120) / 100
	local delay = (jitter / dartSpeed) * (DART_EASE_DELAY_SCALE - difficulty)
	return math.clamp(delay, DART_MIN_DELAY, DART_MAX_DELAY)
end

local function startReeling(player: Player, cast: ActiveCast, initialHold: boolean?)
	cast.phase = "Reeling"
	cast.hold = (initialHold == true)
	cast.holdDirty = false
	cast.tension = 0
	cast.progress = 0
	cast.danger = false
	cast.slackTimer = 0
	cast.zeroTimer = 0

	FishingState:FireClient(player, {
		castId = cast.castId,
		state = "Reeling",
		tension = 0,
		progress = 0,
		danger = false,
		sweetMin = SWEET_MIN,
		sweetMax = SWEET_MAX,
	})

	local fish = cast.fish
	local rod = cast.rod
	local difficulty = math.clamp(fish.difficulty or 0.5, 0.2, 1.0)
	local tensionRisePerSec = BASE_TENSION_RISE + difficulty * DIFFICULTY_TENSION_RISE
	local progressGainPerSec = (BASE_PROGRESS_RATE * rod.reelSpeed) / (1 + difficulty * 0.9)
	local slackDrainPerSec = SLACK_DRAIN_BASE + difficulty * SLACK_DRAIN_DIFFICULTY
	local overDrainPerSec = OVER_DRAIN_BASE + difficulty * OVER_DRAIN_DIFFICULTY
	-- Quadratic in difficulty: easy fish give a small nudge, Ikan Toman still pulls hard.
	local dartImpulse = DART_BASE_IMPULSE + difficulty * difficulty * DART_DIFFICULTY_IMPULSE
	cast.dartTimer = nextDartDelay(fish)

	local broadcastElapsed = 0
	cast.heartbeatConn = RunService.Heartbeat:Connect(function(stepDt: number)
		if activeCasts[player] ~= cast then
			if cast.heartbeatConn then
				cast.heartbeatConn:Disconnect()
				cast.heartbeatConn = nil
			end
			return
		end

		local dt = math.min(stepDt, 0.25)

		-- 1. Player input moves tension.
		if cast.hold then
			cast.tension += tensionRisePerSec * dt
		else
			cast.tension = math.max(0, cast.tension - TENSION_DECAY_PER_SEC * dt)
		end

		-- 2. Fish dart: sudden tension spike, more often and stronger for rare fish.
		cast.dartTimer -= dt
		if cast.dartTimer <= 0 then
			cast.dartTimer = nextDartDelay(fish)
			cast.tension += dartImpulse
		end

		-- 3. Sweet spot: progress rises inside the band, drains outside it.
		if cast.tension > SWEET_MAX then
			cast.tension += difficulty * OVER_TENSION_EXTRA * dt
			cast.progress -= overDrainPerSec * dt
		elseif cast.tension < SWEET_MIN then
			cast.progress -= slackDrainPerSec * dt
		else
			cast.progress += progressGainPerSec * dt
		end
		cast.progress = math.clamp(cast.progress, 0, 100)
		cast.danger = cast.tension > SWEET_MAX

		-- 4. Idle / slack tracking: a player who does not reel loses the fish.
		if cast.tension < SWEET_MIN then
			cast.slackTimer += dt
		else
			cast.slackTimer = 0
		end
		if cast.progress <= 0 and not cast.hold then
			cast.zeroTimer += dt
		else
			cast.zeroTimer = 0
		end

		if cast.tension >= TENSION_MAX then
			failCast(player, cast, "LineSnapped")
			return
		end

		if cast.slackTimer >= SLACK_TIMEOUT or cast.zeroTimer >= ZERO_PROGRESS_GRACE then
			failCast(player, cast, "Escaped")
			return
		end

		if cast.progress >= 100 then
			-- Disconnect Heartbeat immediately before InventoryBridge:Invoke yields.
			finishCast(player, cast)
			startCooldown(player)
			local session = getSession(player)
			session.CaughtCount += 1
			local caughtFish = cast.fish
			local weight = rollWeight(caughtFish)
			local zoneName = FishConfig.ZONE_NAMES[cast.zoneId] or cast.zoneId

			-- Ask InventoryManager to hold the fish as a pending catch (manual placement).
			local pending = false
			local pendingUid = nil
			local coolerUsed = 0
			local coolerMax = 0
			-- Determine mutated status if the zone is poisoned.
			local zonePart = findZonePart(cast.zoneId)
			local poisoned = false
			if zonePart then
				poisoned = KolamStateUtils.IsPoisoned(zonePart:GetAttribute("PoisonedUntil"), os.clock())
			end
			local isMutated = KolamStateUtils.RollMutated(poisoned, math.random())
			local finalValue = caughtFish.value
			if isMutated then
				finalValue = KolamStateUtils.GetMutatedValue(caughtFish.value)
			end

			local invResult = InventoryBridge:Invoke("AddPendingCatch", player, {
				fishId = caughtFish.id,
				weight = weight,
				rarity = caughtFish.rarity,
				zoneId = cast.zoneId,
				basePrice = finalValue,
				isMutated = isMutated,
			})
			if typeof(invResult) == "table" then
				pending = invResult.pending == true
				pendingUid = if typeof(invResult.uid) == "string" then invResult.uid else nil
				coolerUsed = tonumber(invResult.coolerUsed) or 0
				coolerMax = tonumber(invResult.coolerMax) or 0
			end

			print(string.format(
				"[Ngail][Fishing] %s caught %s (%s, %s / %s) %.2f kg base price RM %d | pending cooler placement (%d/%d) | session catches: %d",
				player.Name, caughtFish.name, caughtFish.rarity, cast.zoneId, zoneName, weight, caughtFish.value,
				coolerUsed, coolerMax, session.CaughtCount
			))
			ReelResult:FireClient(player, {
				castId = cast.castId,
				ok = true,
				fishId = caughtFish.id,
				rarity = caughtFish.rarity,
				weight = weight,
				value = finalValue,
				zoneId = cast.zoneId,
				zoneName = zoneName,
				stored = false,
				pending = pending,
				pendingUid = pendingUid,
				coolerUsed = coolerUsed,
				coolerMax = coolerMax,
				isMutated = isMutated,
			})
			return
		end

		broadcastElapsed += dt
		if cast.holdDirty or broadcastElapsed >= BROADCAST_INTERVAL then
			broadcastElapsed = 0
			cast.holdDirty = false
			FishingState:FireClient(player, {
				castId = cast.castId,
				state = "Reeling",
				tension = math.clamp(cast.tension, 0, TENSION_MAX),
				progress = cast.progress,
				danger = cast.danger,
				sweetMin = SWEET_MIN,
				sweetMax = SWEET_MAX,
			})
		end
	end)
end

local function startCast(player: Player, zoneId: string, rod: any, fish: any)
	nextCastId += 1
	local cast: ActiveCast = {
		castId = nextCastId,
		phase = "Casting",
		player = player,
		zoneId = zoneId,
		fish = fish,
		rod = rod,
		hold = false,
		holdDirty = false,
		heartbeatConn = nil,
		tension = 0,
		progress = 0,
		danger = false,
		dartTimer = 0,
		slackTimer = 0,
		zeroTimer = 0,
	}
	activeCasts[player] = cast

	CastResult:FireClient(player, { ok = true, castId = cast.castId })
	FishingState:FireClient(player, { castId = cast.castId, state = "Casting", zoneId = zoneId })

	task.spawn(function()
		-- 1. Casting animation pause
		task.wait(CAST_DURATION)
		if activeCasts[player] ~= cast then
			return
		end

		-- 2. Waiting for a bite
		cast.phase = "Waiting"
		FishingState:FireClient(player, { castId = cast.castId, state = "Waiting" })

		local waitSeconds = WAIT_MIN + math.random() * (WAIT_MAX - WAIT_MIN)
		task.wait(waitSeconds)
		if activeCasts[player] ~= cast then
			return
		end

		-- 3. Bite window: player must send action = "hook" before it closes
		cast.phase = "Bite"
		local zonePart = findZonePart(zoneId)
		local spooked = false
		if zonePart then
			spooked = KolamStateUtils.IsSpooked(zonePart:GetAttribute("SpookedUntil"), os.clock())
		end
		local biteWindow = rod.biteWindowSeconds * KolamStateUtils.GetSpookedBiteMultiplier(spooked)
		local biteUntil = os.clock() + biteWindow
		FishingState:FireClient(player, {
			castId = cast.castId,
			state = "Bite",
			biteWindowSeconds = rod.biteWindowSeconds,
		})

		while activeCasts[player] == cast and cast.phase == "Bite" do
			task.wait(0.05)
			if activeCasts[player] == cast and cast.phase == "Bite" and os.clock() >= biteUntil then
				failCast(player, cast, "MissedBite")
				return
			end
		end
	end)
end

CastRequest.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "CastRequest") then
		CastResult:FireClient(player, { ok = false, reason = "Cooldown" })
		return
	end

	if os.clock() < (castCooldownUntil[player] or 0) then
		CastResult:FireClient(player, { ok = false, reason = "Cooldown" })
		return
	end

	if typeof(payload) ~= "table" then
		CastResult:FireClient(player, { ok = false, reason = "InvalidRequest" })
		return
	end

	local aimPoint = payload.aimPoint
	if typeof(aimPoint) ~= "Vector3" then
		CastResult:FireClient(player, { ok = false, reason = "InvalidRequest" })
		return
	end
	if aimPoint.Magnitude ~= aimPoint.Magnitude or aimPoint.Magnitude == math.huge then
		CastResult:FireClient(player, { ok = false, reason = "InvalidRequest" })
		return
	end

	if activeCasts[player] then
		CastResult:FireClient(player, { ok = false, reason = "Busy" })
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		CastResult:FireClient(player, { ok = false, reason = "NoCharacter" })
		return
	end

	local rod = GearConfig.GetRod(getRodTier(player))
	if not rod then
		CastResult:FireClient(player, { ok = false, reason = "InvalidRequest" })
		return
	end

	local distance = (aimPoint - root.Position).Magnitude
	if distance > rod.reachStuds + REACH_TOLERANCE then
		CastResult:FireClient(player, { ok = false, reason = "OutOfReach" })
		return
	end

	-- The server ignores payload.zoneId for the decision and detects the real zone.
	local zoneId = findZoneAtPoint(aimPoint)
	if not zoneId then
		CastResult:FireClient(player, { ok = false, reason = "NotWater" })
		return
	end

	if not rodCanAccessZone(rod, zoneId) then
		CastResult:FireClient(player, { ok = false, reason = "ZoneLocked:" .. zoneId })
		return
	end

	local fish = rollFish(zoneId, rod)
	if not fish then
		CastResult:FireClient(player, { ok = false, reason = "NoFish" })
		return
	end

	startCast(player, zoneId, rod, fish)
end)

ReelInput.OnServerEvent:Connect(function(player: Player, payload: any)
	if not allowRequest(player, "ReelInput") then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end

	local cast = activeCasts[player]
	if not cast or payload.castId ~= cast.castId then
		return
	end

	local action = payload.action
	if typeof(action) ~= "string" then
		return
	end

	if cast.phase == "Bite" then
		if action == "hook" then
			startReeling(player, cast, payload.holding == true)
		end
	elseif cast.phase == "Reeling" then
		if action == "hold" then
			if not cast.hold then
				cast.hold = true
				cast.holdDirty = true
			end
		elseif action == "release" then
			if cast.hold then
				cast.hold = false
				cast.holdDirty = true
			end
		end
	end
end)

local function cleanupPlayer(player: Player)
	local cast = activeCasts[player]
	if cast then
		failCast(player, cast, "Cancelled")
	end
	sessions[player] = nil
	activeCasts[player] = nil
	castCooldownUntil[player] = nil
	rateBuckets[player] = nil
end

Players.PlayerRemoving:Connect(cleanupPlayer)

print("[Ngail][Fishing] FishingManager ready (Phase 1 greybox loop)")
