--[[
	WorldBuilder.server.luau — Studio-safe world NPC hook.

	All 3D geometry, terrain, roads, lighting, and spawn framing live in Studio
	(Blender / Studio authored). This script never creates, moves, or restyles
	any map parts, Lighting, Baseplate, SpawnLocation, or FishingZones.

	It only adopts an existing Workspace.CaravanLotNPC (BasePart or Model) if
	present in Studio, attaches the "Talk to Pak Mat" ProximityPrompt, and fires
	the declared ShowToast remote when interacted with.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))

local ShowToast = Network.Get("ShowToast") :: RemoteEvent

local target = Workspace:FindFirstChild("CaravanLotNPC")
if not target then
	print("[Ngail][WorldBuilder] Workspace.CaravanLotNPC not found — Pak Mat prompt skipped (place in Studio when ready)")
	return
end

local anchor: BasePart? = nil
if target:IsA("BasePart") then
	anchor = target
elseif target:IsA("Model") then
	anchor = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
end

if not anchor then
	print("[Ngail][WorldBuilder] Workspace.CaravanLotNPC has no BasePart — Pak Mat prompt skipped")
	return
end

local prompt = anchor:FindFirstChildOfClass("ProximityPrompt")
if not prompt then
	prompt = Instance.new("ProximityPrompt")
	prompt.Parent = anchor
end
prompt.ObjectText = "Pak Mat"
prompt.ActionText = "Talk to Pak Mat"
prompt.MaxActivationDistance = 14
prompt.RequiresLineOfSight = false
prompt.Triggered:Connect(function(player: Player)
	ShowToast:FireClient(player, {
		message = "Pak Mat: Caravan's not ready yet — keep saving your RM!",
		tone = "info",
		duration = 3.0,
	})
end)

print("[Ngail][WorldBuilder] Pak Mat prompt attached to " .. anchor:GetFullName())
