--[[
	Bootstrap.server.luau — Server startup.

	Creates ReplicatedStorage.Remotes from src/shared/Network.luau.
	FishingManager talks to players through the same Network module.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))

local folder = Network.Init()
local count = 0
for _ in pairs(Network.Remotes) do
	count += 1
end

print(`[Ngail] Network ready: {count} remotes in ReplicatedStorage.{folder.Name}`)
