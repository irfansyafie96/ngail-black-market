--[[
	KolamStateUtils.luau — Pure helpers for bomb/poison kolam effects.

	No Roblox APIs: safe to require on the server, the client, and in Luau tests.
	Tracks per-kolam state: bomb cooldown, spooked (slower bite), poisoned (toxic).
	Also handles mutated fish value multiplier and roll.
]]

local KolamStateUtils = {}

KolamStateUtils.BOMB_COOLDOWN_SECONDS = 60
KolamStateUtils.SPOOKED_SECONDS = 45
KolamStateUtils.POISONED_SECONDS = 45
KolamStateUtils.FLOATING_FISH_LIFETIME = 12
KolamStateUtils.FLOATING_FISH_MIN = 3
KolamStateUtils.FLOATING_FISH_MAX = 5
KolamStateUtils.MUTATED_CHANCE = 0.5
KolamStateUtils.MUTATED_VALUE_MULTIPLIER = 1.8
KolamStateUtils.SPOOKED_BITE_MULTIPLIER = 1.25
KolamStateUtils.PROXIMITY_RADIUS = 25

-- Returns true if a bomb cooldown is active for the kolam at `now`.
function KolamStateUtils.IsOnBombCooldown(bombCooldownUntil: any, now: any): boolean
	local untilTime = tonumber(bombCooldownUntil) or 0
	local timeNow = tonumber(now) or 0
	return timeNow < untilTime
end

-- Returns true if the kolam is in a "Spooked" state at `now`.
function KolamStateUtils.IsSpooked(spookedUntil: any, now: any): boolean
	local untilTime = tonumber(spookedUntil) or 0
	local timeNow = tonumber(now) or 0
	return timeNow < untilTime
end

-- Returns true if the kolam is poisoned at `now`.
function KolamStateUtils.IsPoisoned(poisonedUntil: any, now: any): boolean
	local untilTime = tonumber(poisonedUntil) or 0
	local timeNow = tonumber(now) or 0
	return timeNow < untilTime
end

-- Returns the bomb cooldown end timestamp.
function KolamStateUtils.GetBombCooldownEnd(now: any): number
	local timeNow = tonumber(now) or 0
	return timeNow + KolamStateUtils.BOMB_COOLDOWN_SECONDS
end

-- Returns the spooked end timestamp.
function KolamStateUtils.GetSpookedEnd(now: any): number
	local timeNow = tonumber(now) or 0
	return timeNow + KolamStateUtils.SPOOKED_SECONDS
end

-- Returns the poisoned end timestamp.
function KolamStateUtils.GetPoisonedEnd(now: any): number
	local timeNow = tonumber(now) or 0
	return timeNow + KolamStateUtils.POISONED_SECONDS
end

-- Returns the floating-fish despawn timestamp.
function KolamStateUtils.GetFloatingFishDespawn(now: any): number
	local timeNow = tonumber(now) or 0
	return timeNow + KolamStateUtils.FLOATING_FISH_LIFETIME
end

-- Clamps a floating-fish count to [MIN, MAX].
function KolamStateUtils.ClampFloatingFishCount(count: any): number
	local n = math.floor(tonumber(count) or 0)
	if n < KolamStateUtils.FLOATING_FISH_MIN then
		n = KolamStateUtils.FLOATING_FISH_MIN
	end
	if n > KolamStateUtils.FLOATING_FISH_MAX then
		n = KolamStateUtils.FLOATING_FISH_MAX
	end
	return n
end

-- Returns a random floating-fish count in [MIN, MAX].
function KolamStateUtils.RollFloatingFishCount(): number
	local span = KolamStateUtils.FLOATING_FISH_MAX - KolamStateUtils.FLOATING_FISH_MIN + 1
	return KolamStateUtils.FLOATING_FISH_MIN + math.random(0, span - 1)
end

-- Returns the mutated value multiplier applied to a base price.
function KolamStateUtils.GetMutatedValue(baseValue: any): number
	local value = tonumber(baseValue) or 0
	return math.floor(value * KolamStateUtils.MUTATED_VALUE_MULTIPLIER * 100 + 0.5) / 100
end

-- Rolls whether a catch is mutated given a poisoned kolam and a roll in [0,1).
function KolamStateUtils.RollMutated(isPoisoned: any, roll: any): boolean
	if isPoisoned ~= true then
		return false
	end
	local r = tonumber(roll)
	if r == nil then
		r = math.random()
	end
	return r < KolamStateUtils.MUTATED_CHANCE
end

-- Returns the spooked bite-window multiplier (longer bite window = easier).
function KolamStateUtils.GetSpookedBiteMultiplier(isSpooked: any): number
	if isSpooked == true then
		return KolamStateUtils.SPOOKED_BITE_MULTIPLIER
	end
	return 1
end

-- Returns true if the player is within proximity radius of a kolam center.
function KolamStateUtils.IsNearKolam(playerPos: any, kolamPos: any, radius: any): boolean
	if typeof(playerPos) ~= "Vector3" or typeof(kolamPos) ~= "Vector3" then
		-- Allow plain tables with X/Y/Z for tests.
		if typeof(playerPos) == "table" and typeof(kolamPos) == "table" then
			local dx = (tonumber(playerPos.X) or 0) - (tonumber(kolamPos.X) or 0)
			local dy = (tonumber(playerPos.Y) or 0) - (tonumber(kolamPos.Y) or 0)
			local dz = (tonumber(playerPos.Z) or 0) - (tonumber(kolamPos.Z) or 0)
			local r = tonumber(radius) or KolamStateUtils.PROXIMITY_RADIUS
			return math.sqrt(dx * dx + dy * dy + dz * dz) <= r
		end
		return false
	end
	local dx = playerPos.X - kolamPos.X
	local dy = playerPos.Y - kolamPos.Y
	local dz = playerPos.Z - kolamPos.Z
	local r = tonumber(radius) or KolamStateUtils.PROXIMITY_RADIUS
	return math.sqrt(dx * dx + dy * dy + dz * dz) <= r
end

-- Returns a display name for a fish, prefixed with [Mutated] when mutated.
function KolamStateUtils.GetFishDisplayName(baseName: any, isMutated: any): string
	local name = tostring(baseName or "")
	if isMutated == true then
		return "[Mutated] " .. name
	end
	return name
end

return KolamStateUtils