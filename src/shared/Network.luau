--[[
	Network.luau — Single source of truth for every RemoteEvent / RemoteFunction.

	Rules:
	- Never create a remote anywhere else. Add new remotes to Network.Remotes first.
	- Server calls Network.Init() once at startup to create ReplicatedStorage.Remotes.
	- Client calls Network.Get(name) to wait for the remote.
	- Direction "ClientToServer" remotes are untrusted input: validate in src/server.
	- Never trust client timestamps or client-computed Cash / prices / catch results.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Network = {}

Network.FolderName = "Remotes"

-- Declared remotes. Each entry documents its contract.
Network.Remotes = {
	-- Phase 0: initial player data sync
	GetPlayerData = {
		className = "RemoteFunction",
		direction = "ClientToServer",
		rateLimitPerSecond = 1,
		phase = 0,
		requestType = "{}",
		responseType = "{ ok: boolean, data: PlayerData }",
		notes = "Returns a sanitized PlayerData snapshot for the calling player.",
	},

	-- Phase 2: fishing
	CastRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 2,
		phase = 2,
		requestType = "{ zoneId: string, aimPoint: Vector3 }",
		notes = "Server checks rod reach, zone access, cooldown. Replies with CastResult.",
	},
	CastResult = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 2,
		requestType = "{ ok: boolean, reason: string?, castId: number? }",
		notes = "castId is server-generated; client echoes it in ReelInput.",
	},
	ReelInput = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 8,
		phase = 2,
		requestType = "{ castId: number, action: string }",
		notes = "action is e.g. 'reel'. Server owns timing and decides the outcome.",
	},
	ReelResult = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 2,
		requestType = "{ castId: number, ok: boolean, fishId: string?, value: number?, reason: string? }",
		notes = "Sent when the catch is resolved or rejected.",
	},

	-- Phase 3: cooler grid placement
	PlaceFishRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 5,
		phase = 3,
		requestType = "{ uid: string, gridX: number, gridY: number, rotation: number }",
		notes = "rotation is 0/90/180/270. Server checks bounds, overlap, and box grid size.",
	},
	RemoveFishRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 5,
		phase = 3,
		requestType = "{ uid: string }",
		notes = "Removes a fish from the cooler grid (server validates ownership).",
	},

	-- Phase 4: market
	SellFishRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 3,
		phase = 4,
		requestType = "{ uid: string, marketId: string }",
		notes = "Server computes price from FishConfig value x caravan priceMultiplier.",
	},

	-- Phase 5: gear purchases
	BuyGearRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 2,
		phase = 5,
		requestType = "{ gearType: 'Rod' | 'Box' | 'Caravan', targetTier: number }",
		notes = "Server checks targetTier == ownedTier + 1 and enough Cash.",
	},

	-- Player state sync (Phases 2+)
	DataChanged = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 2,
		requestType = "{ reason: string, data: PlayerData }",
		notes = "Full sanitized snapshot. reason is a short tag such as 'catch', 'place', 'sell', 'buy'.",
	},

	-- Phase 7: localized zone events
	ZoneEventChanged = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 7,
		requestType = "{ zoneId: string, active: boolean, eventType: string?, endsAt: number? }",
		notes = "Only one zone is affected. Server time (os.clock or workspace time) used for endsAt.",
	},
}

-- Creates the Remotes folder and instances. Server only. Safe to call once at startup.
function Network.Init(): Folder
	assert(RunService:IsServer(), "Network.Init() can only be called on the server")

	local folder = ReplicatedStorage:FindFirstChild(Network.FolderName)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = Network.FolderName
		folder.Parent = ReplicatedStorage
	end

	for name, contract in pairs(Network.Remotes) do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new(contract.className)
			remote.Name = name
			remote.Parent = folder
		end
	end

	return folder :: Folder
end

-- Returns the remote instance by name. Waits if it does not exist yet.
function Network.Get(name: string): Instance
	local contract = Network.Remotes[name]
	assert(contract, `Network: unknown remote "{name}" (declare it in Network.Remotes first)`)

	local folder = ReplicatedStorage:WaitForChild(Network.FolderName)
	local remote = folder:WaitForChild(name)

	assert(remote.ClassName == contract.className,
		`Network: remote "{name}" is a {remote.ClassName}, expected {contract.className}`)

	return remote
end

-- Returns the contract entry for a remote. Useful for rate-limit checks on the server.
function Network.GetContract(name: string)
	return Network.Remotes[name]
end

return Network
