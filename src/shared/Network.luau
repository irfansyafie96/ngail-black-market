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
	-- Phase 1: core fishing loop
	CastRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 2,
		phase = 1,
		requestType = "{ zoneId: string, aimPoint: Vector3 }",
		notes = "zoneId is a client hint. Server detects the zone from aimPoint using parts tagged 'FishingZone' (attribute ZoneId: KolamParit, SungaiDalam, Swamp, HiddenCove), then checks rod reach, zone access, and cooldown.",
	},
	CastResult = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 1,
		requestType = "{ ok: boolean, reason: string?, castId: number? }",
		notes = "castId is server-generated; client echoes it in ReelInput. reason codes: Cooldown, Busy, InvalidRequest, NoCharacter, OutOfReach, NotWater, ZoneLocked, NoFish.",
	},
	FishingState = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 1,
		requestType = "{ castId: number, state: 'Casting'|'Waiting'|'Bite'|'Reeling', zoneId: string?, tension: number?, progress: number?, danger: boolean?, sweetMin: number?, sweetMax: number?, biteWindowSeconds: number? }",
		notes = "Intermediate state updates for the fishing state machine. Fish identity is never sent before the catch is resolved.",
	},
	ReelInput = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 12,
		phase = 1,
		requestType = "{ castId: number, action: 'hook'|'hold'|'release', holding: boolean? }",
		notes = "hook during Bite starts Reeling (optional holding=true begins reeling held without a second round-trip). hold/release toggle reeling during Reeling. Server owns tension, progress, and timing.",
	},
	ReelResult = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 1,
		requestType = "{ castId: number, ok: boolean, fishId: string?, rarity: string?, weight: number?, value: number?, zoneId: string?, zoneName: string?, stored: boolean?, pending: boolean?, pendingUid: string?, coolerUsed: number?, coolerMax: number?, isMutated: boolean?, reason: string? }",
		notes = "Final result of a cast. reason codes: MissedBite, LineSnapped, Escaped, Cancelled. weight is rolled server-side from FishConfig minWeight/maxWeight; value is the fish base price in Ringgit (RM). zoneId/zoneName let the Catch Card show the zone display name. On a catch, stored is true when InventoryManager placed the fish in the cooler; coolerUsed/coolerMax are occupied cells and total cooler cells. When stored is false the fish is released.",
	},

	-- Phase 2: cooler grid inventory
	RequestInventory = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 2,
		phase = 2,
		requestType = "{}",
		notes = "Client asks for a fresh cooler snapshot after joining. Server replies with InventorySync.",
	},
	InventorySync = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 2,
		requestType = "{ gridWidth: number, gridHeight: number, used: number, maxCells: number, fish: { { uid: string, fishId: string, weight: number, rarity: string, zoneId: string, basePrice: number, x: number, y: number, rotated: boolean, isMutated: boolean? } }, pending: { ... isMutated? }? }",
		notes = "Full cooler snapshot. Sent after every accepted change, and after a rejected MoveFish/DiscardFish so the client corrects stale state.",
	},
	MoveFish = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 5,
		phase = 2,
		requestType = "{ uid: string, x: number, y: number, rotated: boolean }",
		notes = "rotation is a boolean (swaps width and height). Server checks ownership, integer bounds, overlap against other fish, and the equipped box grid.",
	},
	DiscardFish = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 5,
		phase = 2,
		requestType = "{ uid: string }",
		notes = "Removes one fish from the caller's cooler. Server validates ownership.",
	},
	PlacePendingFish = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 5,
		phase = 2,
		requestType = "{ x: number, y: number, rotated: boolean }",
		notes = "Places the caller's pending catch into the cooler at x, y. Server validates bounds and overlap, then clears the pending catch.",
	},
	ReleasePendingFish = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 2,
		phase = 2,
		requestType = "{}",
		notes = "Releases the caller's pending catch without storing it.",
	},

	-- Phase 3: market
	SellFishRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 3,
		phase = 3,
		requestType = "{ uid: string, marketId: string }",
		notes = "Server computes price from FishConfig value x caravan priceMultiplier. uid may be 'ALL' to sell every fish in the cooler.",
	},
	CashSync = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 3,
		requestType = "{ cash: number }",
		notes = "Server-authoritative cash balance for the owning player. Sent on join and after every sell.",
	},
	OpenCooler = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 3,
		requestType = "{ mode: 'inspect' | 'sell' }",
		notes = "Server asks the client to open the cooler in a given mode (inspect from HUD, sell from Pasar Ikan).",
	},
		OpenBarter = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 3,
		requestType = "{ wantedBomb: { speciesId: string?, speciesName: string? }, wantedPoison: { speciesId: string?, speciesName: string? }, nextRotationAt: number }",
		notes = "Server asks the client to open the Black Market barter modal. Carries two distinct wanted Rare+ species (one for Bomb, one for Poison) and the shared rotation timestamp.",
	},
		BarterRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 3,
		phase = 3,
		requestType = "{ item: 'Bomb' | 'Poison', uid: string }",
		notes = "Client requests a barter trade for an exact cooler fish uid. Server validates proximity, wanted species for that item, and uid ownership.",
	},
		BarterResult = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 3,
		requestType = "{ ok: boolean, item: string?, speciesName: string?, weight: number?, message: string? }",
		notes = "Server reports the outcome of a barter trade for inline status feedback.",
	},
	BuyMarketFishRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 5,
		phase = 3,
		requestType = "{ id: string }",
		notes = "Client requests to buy a fish from the shared Pasar Ikan market stock. Server validates proximity, cash, cooler space, then deducts cash and adds the fish.",
	},
	MarketBuyResult = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 3,
		requestType = "{ ok: boolean, reason: string?, speciesName: string?, price: number? }",
		notes = "Server reports the outcome of BuyMarketFishRequest. reason codes: NoSpace, NoCash, SoldOut. On NoSpace the fish stays in marketStock and no cash is deducted.",
	},
	MarketStockSync = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 3,
		requestType = "{ stock: { { id: string, fishId: string, name: string, rarity: string, weight: number, basePrice: number, buyPrice: number } } }",
		notes = "Full snapshot of the shared Pasar Ikan market stock. Sent on join, on stall open, and after every buy/sell.",
	},
	UseBombRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 2,
		phase = 3,
		requestType = "{}",
		notes = "Client requests to use a Bomb on the kolam the player is currently near. Server validates consumable, proximity, and cooldown.",
	},
	UsePoisonRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 2,
		phase = 3,
		requestType = "{}",
		notes = "Client requests to use a Poison on the kolam the player is currently near. Server validates consumable, proximity, and poisoned state.",
	},
	ZoneEffectChanged = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 3,
		requestType = "{ zoneId: string, zoneName: string?, effect: 'bomb'|'poison'|'spooked'|'clear', endsAt: number?, duration: number? }",
		notes = "Broadcasts kolam effect state changes (bomb shockwave, poison tint, spooked) to all clients. duration is the effect length in seconds on the client clock.",
	},
	ConsumableResult = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 3,
		requestType = "{ ok: boolean, item: 'Bomb'|'Poison'?, reason: 'Cooldown'|'AlreadyPoisoned'|'NoBombs'|'NoPoisons'?, zoneId: string?, zoneName: string?, remainingSeconds: number? }",
		notes = "Server reports the outcome of a Bomb/Poison use request so the client can show cooldown and failure feedback.",
	},

	-- Phase 4: gear purchases and world landmark notifications
	BuyGearRequest = {
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimitPerSecond = 2,
		phase = 4,
		requestType = "{ gearType: 'Rod' | 'Box' | 'Caravan', targetTier: number }",
		notes = "Server checks targetTier == ownedTier + 1 and enough Cash.",
	},
	ShowToast = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 4,
		requestType = "{ message: string, tone: 'info'|'warn'|'success'|'error'?, duration: number? }",
		notes = "Displays a client toast notification (used by world NPCs such as the Used Caravan Lot caretaker and future landmarks).",
	},

	-- Phase 5: persistence and player state sync
	GetPlayerData = {
		className = "RemoteFunction",
		direction = "ClientToServer",
		rateLimitPerSecond = 1,
		phase = 5,
		requestType = "{}",
		responseType = "{ ok: boolean, data: PlayerData }",
		notes = "Returns a sanitized PlayerData snapshot for the calling player.",
	},
	DataChanged = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 5,
		requestType = "{ reason: string, data: PlayerData }",
		notes = "Full sanitized snapshot. reason is a short tag such as 'catch', 'place', 'sell', 'buy'.",
	},

	-- Phase 6: localized zone events
	ZoneEventChanged = {
		className = "RemoteEvent",
		direction = "ServerToClient",
		phase = 6,
		requestType = "{ zoneId: string, active: boolean, eventType: string?, endsAt: number? }",
		notes = "Only one zone is affected. Server time (os.clock) used for endsAt.",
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
