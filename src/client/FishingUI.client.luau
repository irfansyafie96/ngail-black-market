--[[
	FishingUI.client.luau — Phase 1 mobile-first fishing UI.

	Flow (driven by server FishingState events):
		Idle -> Cast arc bar -> Bobber waiting / BITE! -> Tension reel bar -> Catch Card

	Controls:
		Mobile: one big action button (press / hold / release).
		PC: Left Click or E (press / hold / release).
		Clicks on UI buttons and typing in chat are ignored. Space is not used
		because it conflicts with jumping.

	The client only sends intent (CastRequest, ReelInput). Tension, progress,
	and the catch result always come from the server.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
player.CameraMinZoomDistance = 8
player.CameraMaxZoomDistance = 24
local playerGui = player:WaitForChild("PlayerGui")

local activeSlot = 1
local bombsCount = 0
local poisonsCount = 0
local function refreshActiveSlot()
	local v = playerGui:GetAttribute("ActiveHotbarSlot")
	if typeof(v) == "number" then activeSlot = v else activeSlot = 1 end
end
refreshActiveSlot()

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))
local FishConfig = require(Shared:WaitForChild("FishConfig"))
local GearConfig = require(Shared:WaitForChild("GearConfig"))
local RarityStyleUtils = require(Shared:WaitForChild("RarityStyleUtils"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local CastRequest = Network.Get("CastRequest")
local UseBombRequest = Network.Get("UseBombRequest")
local UsePoisonRequest = Network.Get("UsePoisonRequest")
local ZoneEffectChanged = Network.Get("ZoneEffectChanged")
local ConsumableResult = Network.Get("ConsumableResult")
local ShowToast = Network.Get("ShowToast")
local InventorySync = Network.Get("InventorySync")
local RequestInventory = Network.Get("RequestInventory")

-- Track consumable counts for hotbar warnings.
InventorySync.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	bombsCount = tonumber(payload.bombs) or bombsCount
	poisonsCount = tonumber(payload.poisons) or poisonsCount
end)

-- Ask for an initial snapshot so counts are populated.
task.defer(function()
	RequestInventory:FireServer({})
end)
local CastResult = Network.Get("CastResult")
local FishingState = Network.Get("FishingState")
local ReelInput = Network.Get("ReelInput")
local ReelResult = Network.Get("ReelResult")
local ReleasePendingFish = Network.Get("ReleasePendingFish")

-- Atmospheric nautical-slate theme shared with InventoryUI (see src/shared/UITheme.luau).
local C = UITheme.Color
local GOLD = C.Brass
local RED = Color3.fromRGB(235, 70, 70)
local PANEL_DARK = C.Backdrop
local TEXT_LIGHT = C.Text

local NOIR_SLATE = C.Backdrop
local NOIR_CHARCOAL = C.Surface
local NOIR_BAR_BG = C.Recessed
local BRASS = C.Brass
local TEAL = Color3.fromRGB(62, 128, 126)
local TEAL_BRIGHT = Color3.fromRGB(92, 168, 158)
local CREAM_AMBER = C.Cream
local DANGER_RUST = C.Rust
local TOXIC_GREEN = Color3.fromRGB(70, 214, 96)
-- Soft white container border; saturated strokes stay reserved for rarity / selection / CTAs.
local CONTAINER_STROKE = C.Border
-- Action button face colors (shadow retints automatically).
local ACTION_IDLE = UITheme.Variants.neutral.face
local ACTION_WAIT = UITheme.Variants.disabled.face

local REASON_TEXT: { [string]: string } = {
	Cooldown = "Slow down.",
	Busy = "You are already fishing.",
	InvalidRequest = "Invalid cast.",
	NoCharacter = "Your character is not ready.",
	OutOfReach = "That spot is out of reach.",
	NotWater = "Face the water to cast.",
	ZoneLocked = "Your rod is too weak for that zone.",
	NoFish = "Nothing bites here.",
	MissedBite = "The fish got away!",
	LineSnapped = "The line snapped!",
	Escaped = "The fish escaped!",
	Cancelled = "Cast cancelled.",
}

local function reasonText(reason: any): string
	if typeof(reason) ~= "string" then
		return "Something went wrong."
	end
	local base = string.match(reason, "^([^:]+)") or reason
	return REASON_TEXT[base] or base
end

local function create(className: string, props: { [string]: any }, children: { Instance }?): any
	local instance = Instance.new(className)
	for key, value in pairs(props) do
		instance[key] = value
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = instance
		end
	end
	return instance
end

-- Tactile buttons (backing shadow + sheen + press tween) come from UITheme.Button.
local makeButton = UITheme.Button
local corner = UITheme.Corner
local softStroke = UITheme.SoftStroke

------------------------------------------------------------------------
-- UI build
------------------------------------------------------------------------

local screenGui = create("ScreenGui", {
	Name = "NgailFishingUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

-- Toast (top center)
local toastFrame = create("Frame", {
	Name = "Toast",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 28),
	Size = UDim2.new(1, -48, 0, 52),
	BackgroundColor3 = C.Surface,
	BackgroundTransparency = 0.04,
	BorderSizePixel = 0,
	Visible = false,
	Parent = screenGui,
}, {
	corner(12),
	softStroke(),
	create("UISizeConstraint", { MaxSize = Vector2.new(420, 52) }),
})

local toastAccent = create("Frame", {
	Name = "Accent",
	Size = UDim2.new(0, 6, 1, 0),
	BackgroundColor3 = GOLD,
	BorderSizePixel = 0,
	Parent = toastFrame,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 4) }),
})

local toastLabel = create("TextLabel", {
	Name = "Text",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 0),
	Size = UDim2.new(1, -24, 1, 0),
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = C.Text,
	TextWrapped = true,
	Text = "",
	Parent = toastFrame,
})

-- Kolam status banner (poisoned / toxic water)
local zoneBanner = create("Frame", {
	Name = "ZoneStatusBanner",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 120),
	Size = UDim2.new(0, 320, 0, 28),
	BackgroundColor3 = Color3.fromRGB(12, 34, 18),
	BackgroundTransparency = 0.12,
	BorderSizePixel = 0,
	Visible = false,
	Parent = screenGui,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 8) }),
	create("UIStroke", { Color = TOXIC_GREEN, Thickness = 1.5, Transparency = 0.25 }),
})

local zoneBannerLabel = create("TextLabel", {
	Name = "Text",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 8, 0, 0),
	Size = UDim2.new(1, -16, 1, 0),
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = Color3.fromRGB(170, 255, 190),
	Text = "",
	Parent = zoneBanner,
})

-- Cast arc bar (top center)
local castPanel = create("Frame", {
	Name = "CastArc",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 96),
	Size = UDim2.new(0, 260, 0, 16),
	BackgroundColor3 = C.Recessed,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Visible = false,
	Parent = screenGui,
}, {
	corner(8),
	softStroke(),
})

local castFill = create("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = C.Brass,
	BorderSizePixel = 0,
	Parent = castPanel,
}, {
	corner(8),
})

-- Bobber dip indicator
local bobberPanel = create("Frame", {
	Name = "BobberPanel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.36, 0),
	Size = UDim2.new(0, 220, 0, 110),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = screenGui,
})

local bobber = create("Frame", {
	Name = "Bobber",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 0),
	Size = UDim2.new(0, 24, 0, 24),
	BackgroundColor3 = Color3.fromRGB(235, 235, 235),
	BorderSizePixel = 0,
	Parent = bobberPanel,
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
})

create("Frame", {
	Name = "Tip",
	Size = UDim2.new(0.5, 0, 0, 8),
	Position = UDim2.new(0.25, 0, 0, -4),
	BackgroundColor3 = RED,
	BorderSizePixel = 0,
	Parent = bobber,
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
})

local bobberLabel = create("TextLabel", {
	Name = "Label",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 46),
	Size = UDim2.new(1, 0, 0, 26),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = TEXT_LIGHT,
	TextStrokeTransparency = 0.6,
	Text = "",
	Parent = bobberPanel,
})

local biteBar = create("Frame", {
	Name = "BiteBar",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 80),
	Size = UDim2.new(0, 160, 0, 8),
	BackgroundColor3 = C.Recessed,
	BorderSizePixel = 0,
	Visible = false,
	Parent = bobberPanel,
}, {
	corner(4),
	softStroke(),
})

local biteFill = create("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = RED,
	BorderSizePixel = 0,
	Parent = biteBar,
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
})

local biteAlert = create("TextLabel", {
	Name = "Alert",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 0, -4),
	Size = UDim2.new(0, 48, 0, 44),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 40,
	TextColor3 = Color3.fromRGB(255, 90, 90),
	TextStrokeTransparency = 0.4,
	Text = "!",
	Visible = false,
	Parent = bobberPanel,
})

-- Tension reel bar (bottom left: stays clear of the avatar center and the action button)
-- Theme A: dark slate panel, aged brass border, muted teal progress, cream-amber needle.
local reelPanel = create("Frame", {
	Name = "ReelPanel",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -24),
	Size = UDim2.new(1, -190, 0, 74),
	BackgroundColor3 = NOIR_SLATE,
	BackgroundTransparency = UITheme.BACKDROP_TRANSPARENCY,
	BorderSizePixel = 0,
	Visible = false,
	Parent = screenGui,
}, {
	corner(12),
	create("UISizeConstraint", { MaxSize = Vector2.new(340, 74) }),
	create("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = CONTAINER_STROKE, Thickness = 1, Transparency = 0.88 }),
})

local reelHint = create("TextLabel", {
	Name = "Hint",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 12, 0, 5),
	Size = UDim2.new(1, -80, 0, 18),
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = CREAM_AMBER,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "HOLD to reel",
	Parent = reelPanel,
})

-- Small bar labels so the brass tension bar and the teal progress bar are easy to tell apart.
create("TextLabel", {
	Name = "TensionLabel",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 7),
	Size = UDim2.new(0, 64, 0, 14),
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = BRASS,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "TENSION",
	Parent = reelPanel,
})

local tensionBg = create("Frame", {
	Name = "TensionBg",
	Position = UDim2.new(0, 12, 0, 26),
	Size = UDim2.new(1, -24, 0, 18),
	BackgroundColor3 = NOIR_BAR_BG,
	BorderSizePixel = 0,
	Parent = reelPanel,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 3) }),
	create("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = CONTAINER_STROKE, Thickness = 1, Transparency = 0.88 }),
})

local tensionFill = create("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = BRASS,
	BorderSizePixel = 0,
	Parent = tensionBg,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 3) }),
})

-- Sweet spot band (server sends the exact bounds in FishingState).
local sweetZone = create("Frame", {
	Name = "SweetZone",
	Position = UDim2.fromScale(0.3, 0),
	Size = UDim2.fromScale(0.4, 1),
	BackgroundColor3 = TEAL,
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	ZIndex = 1,
	Parent = tensionBg,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 3) }),
})

create("Frame", {
	Name = "DangerZone",
	Position = UDim2.fromScale(0.7, 0),
	Size = UDim2.fromScale(0.3, 1),
	BackgroundColor3 = DANGER_RUST,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	ZIndex = 2,
	Parent = tensionBg,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 3) }),
})

-- Needle marker: crisp cream-amber line at the current tension.
local tensionNeedle = create("Frame", {
	Name = "Needle",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0, 0.5),
	Size = UDim2.new(0, 3, 1, 8),
	BackgroundColor3 = CREAM_AMBER,
	BorderSizePixel = 0,
	ZIndex = 4,
	Parent = tensionBg,
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
	create("UIStroke", { Color = Color3.fromRGB(10, 12, 14), Thickness = 1, Transparency = 0.15 }),
})

create("TextLabel", {
	Name = "ProgressLabel",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 12, 0, 46),
	Size = UDim2.new(0, 90, 0, 12),
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = TEAL_BRIGHT,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "PROGRESS",
	Parent = reelPanel,
})

local progressBg = create("Frame", {
	Name = "ProgressBg",
	Position = UDim2.new(0, 12, 0, 60),
	Size = UDim2.new(1, -24, 0, 8),
	BackgroundColor3 = NOIR_BAR_BG,
	BorderSizePixel = 0,
	Parent = reelPanel,
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
	create("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = CONTAINER_STROKE, Thickness = 1, Transparency = 0.88 }),
})

local progressFill = create("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = TEAL_BRIGHT,
	BorderSizePixel = 0,
	Parent = progressBg,
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
})

-- Action button (bottom right, big for thumbs). Tactile: backing shadow + sheen,
-- bold uppercase label, snappy press tween. State changes just set
-- BackgroundColor3 / Text on the face; the shadow retints itself.
local actionButton, actionButtonWrap = makeButton({
	Name = "ActionButton",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -24, 1, -28),
	Size = UDim2.new(0, 148, 0, 96),
	Text = "CAST",
	TextSize = 24,
	Variant = "neutral",
	CornerRadius = 18,
	Depth = 5,
	Parent = screenGui,
})
actionButton.TextColor3 = CREAM_AMBER
local actionStroke = actionButton:FindFirstChildOfClass("UIStroke")
if actionStroke then
	actionStroke.Color = C.Brass
	actionStroke.Transparency = 0.55
	actionStroke.Thickness = 1.5
end

-- Catch card (center): fish icon, name, rarity/size pills, zone, weight, base price.
-- It stays on screen until the player presses STORE / RELEASE, taps the card,
-- or presses E (all after a short input guard), so screenshots are easy.
local catchCard = create("TextButton", {
	Name = "CatchCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.42, 0),
	Size = UDim2.new(1, -32, 0, 232),
	BackgroundColor3 = C.Backdrop,
	BackgroundTransparency = UITheme.BACKDROP_TRANSPARENCY,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
	Parent = screenGui,
}, {
	corner(14),
	create("UISizeConstraint", { MaxSize = Vector2.new(400, 232) }),
})

local catchCardStroke = create("UIStroke", {
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = CONTAINER_STROKE,
	Thickness = 1,
	Transparency = 0.88,
	Parent = catchCard,
})

local cardIcon = create("Frame", {
	Name = "Icon",
	Position = UDim2.new(0, 16, 0, 20),
	Size = UDim2.new(0, 76, 0, 76),
	BackgroundColor3 = C.Recessed,
	BorderSizePixel = 0,
	Parent = catchCard,
}, {
	corner(14),
})

local cardIconStroke = create("UIStroke", {
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Color = CONTAINER_STROKE,
	Thickness = 1,
	Transparency = 0.82,
	Parent = cardIcon,
})

local cardTail = create("Frame", {
	Name = "Tail",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0, 60, 0, 38),
	Size = UDim2.new(0, 20, 0, 20),
	Rotation = 45,
	BackgroundColor3 = Color3.fromRGB(190, 190, 190),
	BorderSizePixel = 0,
	Parent = cardIcon,
}, {
	corner(4),
})

local cardBody = create("Frame", {
	Name = "Body",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0, 29, 0, 38),
	Size = UDim2.new(0, 44, 0, 26),
	BackgroundColor3 = Color3.fromRGB(190, 190, 190),
	BorderSizePixel = 0,
	ZIndex = 2,
	Parent = cardIcon,
}, {
	corner(13),
})

create("Frame", {
	Name = "Eye",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.28, 0, 0.36, 0),
	Size = UDim2.new(0, 6, 0, 6),
	BackgroundColor3 = Color3.fromRGB(20, 22, 28),
	BorderSizePixel = 0,
	ZIndex = 3,
	Parent = cardBody,
}, {
	corner(3),
})

local cardName = create("TextLabel", {
	Name = "Name",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 108, 0, 14),
	Size = UDim2.new(1, -124, 0, 28),
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = TEXT_LIGHT,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "Fish",
	Parent = catchCard,
})

local cardBadge = create("Frame", {
	Name = "RarityBadge",
	Position = UDim2.new(0, 108, 0, 46),
	Size = UDim2.new(0, 70, 0, 20),
	BackgroundColor3 = Color3.fromRGB(200, 200, 200),
	BorderSizePixel = 0,
	Parent = catchCard,
}, {
	corner(10),
})

local cardBadgeLabel = create("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Font = Enum.Font.GothamBlack,
	TextSize = 11,
	TextColor3 = Color3.fromRGB(20, 20, 24),
	Text = "COMMON",
	Parent = cardBadge,
})

-- Modifier pill badge shown next to the rarity badge for Mutated catches.
local cardMutBadge = create("Frame", {
	Name = "MutatedBadge",
	Position = UDim2.new(0, 184, 0, 46),
	Size = UDim2.new(0, 72, 0, 20),
	BackgroundColor3 = RarityStyleUtils.MUTATED.badge,
	BorderSizePixel = 0,
	Visible = false,
	Parent = catchCard,
}, {
	corner(10),
})

local cardMutBadgeLabel = create("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Font = Enum.Font.GothamBlack,
	TextSize = 10,
	TextColor3 = RarityStyleUtils.MUTATED.badgeText,
	Text = RarityStyleUtils.MUTATED.label,
	Parent = cardMutBadge,
})

local cardSizeBadge = create("Frame", {
	Name = "SizeBadge",
	Position = UDim2.new(0, 184, 0, 46),
	Size = UDim2.new(0, 38, 0, 20),
	BackgroundColor3 = C.Recessed,
	BorderSizePixel = 0,
	Parent = catchCard,
}, {
	corner(10),
	softStroke(C.Border, 0.84),
})

local cardSizeLabel = create("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Font = Enum.Font.GothamBlack,
	TextSize = 11,
	TextColor3 = C.TextMuted,
	Text = "1x1",
	Parent = cardSizeBadge,
})

local cardZone = create("TextLabel", {
	Name = "Zone",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 108, 0, 74),
	Size = UDim2.new(1, -124, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = C.TextMuted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Kolam Parit",
	Parent = catchCard,
})

local cardWeight = create("TextLabel", {
	Name = "Weight",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 108, 0, 92),
	Size = UDim2.new(1, -124, 0, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = C.TextMuted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Weight  0.00 kg",
	Parent = catchCard,
})

local cardPrice = create("TextLabel", {
	Name = "Price",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 108, 0, 112),
	Size = UDim2.new(1, -124, 0, 26),
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Base price  RM 0",
	Parent = catchCard,
})

local cardStored = create("TextLabel", {
	Name = "Stored",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 146),
	Size = UDim2.new(1, -32, 0, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = TEAL_BRIGHT,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "",
	Parent = catchCard,
})

-- STORE / RELEASE: crisp side-by-side tactile buttons (same style as the cooler inspector).
local cardStoreButton = makeButton({
	Name = "Store",
	Text = "STORE",
	TextSize = 15,
	Variant = "teal",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 14, 1, -14),
	Size = UDim2.new(0.5, -21, 0, 48),
	Parent = catchCard,
})

local cardReleaseButton = makeButton({
	Name = "Release",
	Text = "RELEASE",
	TextSize = 15,
	Variant = "danger",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -14, 1, -14),
	Size = UDim2.new(0.5, -21, 0, 48),
	Parent = catchCard,
})

------------------------------------------------------------------------
-- Client state
------------------------------------------------------------------------

local CAST_COOLDOWN = 1.2
local CATCH_CARD_INPUT_GUARD = 0.35
-- Client-side tension prediction while awaiting authoritative server updates.
local CLIENT_PREDICT_RISE = 32
local CLIENT_PREDICT_DECAY = 36
local ACTION_REEL_HOLD = TEAL
local actionPressTween: Tween? = nil

local status = "Idle" -- Idle | Casting | Waiting | Bite | Reeling

playerGui:GetAttributeChangedSignal("ActiveHotbarSlot"):Connect(function()
	refreshActiveSlot()
	if status == "Idle" then
		if activeSlot == 2 then
			actionButton.Text = "THROW BOMB"
			actionButton.TextSize = 18
		elseif activeSlot == 3 then
			actionButton.Text = "USE POISON"
			actionButton.TextSize = 18
		else
			actionButton.Text = "CAST"
			actionButton.TextSize = 24
		end
	end
end)
local currentCastId: number? = nil
local castPending = false
local inputHeld = false
local requireRelease = false
local castLockUntil = 0
local lastSentAction: string? = nil
local isDangerPulsing = false
local pulseToken = 0
local bobToken = 0
local castTween: Tween? = nil
local bobTween: Tween? = nil
local toastToken = 0
local catchCardShownAt = 0

-- Reeling bar interpolation state. Server values are the targets; the
-- RenderStepped loop lerps the drawn bars toward them.
local targetTension = 0
local targetProgress = 0
local shownTension = 0
local shownProgress = 0
local serverDanger = false
local sweetMin = 30
local sweetMax = 70

-- World visuals (client-only): rod in the right hand, bobber in the water, line.
local pendingAimPoint: Vector3? = nil
local currentAimPoint: Vector3? = nil
local rodModel: Model? = nil
local rodTipPart: BasePart? = nil
local bobberPart: Part? = nil
local linePart: Part? = nil
local bobberBasePosition = Vector3.zero

local function removeFishingVisuals()
	if rodModel then
		rodModel:Destroy()
		rodModel = nil
	end
	rodTipPart = nil
	if bobberPart then
		bobberPart:Destroy()
		bobberPart = nil
	end
	if linePart then
		linePart:Destroy()
		linePart = nil
	end
end

local function buildRodVisual()
	local character = player.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if not (hand and hand:IsA("BasePart")) then
		return
	end

	local old = character:FindFirstChild("NgailFishingRodVisual")
	if old then
		old:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = "NgailFishingRodVisual"

	local function rodPart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = color
		part.Material = material
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		return part
	end

	local shaft = rodPart("Shaft", Vector3.new(0.14, 0.14, 3.2), Color3.fromRGB(139, 101, 63), Enum.Material.Wood)
	local grip = rodPart("Grip", Vector3.new(0.22, 0.22, 0.7), Color3.fromRGB(60, 45, 35), Enum.Material.Wood)
	local reel = rodPart("Reel", Vector3.new(0.34, 0.34, 0.28), Color3.fromRGB(120, 125, 130), Enum.Material.Metal)
	local tip = rodPart("Tip", Vector3.new(0.2, 0.2, 0.2), Color3.fromRGB(240, 220, 120), Enum.Material.Neon)

	local rodCFrame = hand.CFrame * CFrame.new(0.2, 0.1, -0.9) * CFrame.Angles(math.rad(-55), 0, 0)
	shaft.CFrame = rodCFrame
	grip.CFrame = rodCFrame * CFrame.new(0, 0, 1.2)
	reel.CFrame = rodCFrame * CFrame.new(0.22, -0.2, 1.05)
	tip.CFrame = rodCFrame * CFrame.new(0, 0, -1.65)

	for _, part in ipairs({ shaft, grip, reel, tip }) do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = part
		weld.Parent = part
	end

	model.PrimaryPart = shaft
	model.Parent = character
	rodModel = model
	rodTipPart = tip
end

local function buildFishingVisuals()
	if not rodModel then
		buildRodVisual()
	end

	local aim = currentAimPoint
	if aim and not bobberPart then
		local part = Instance.new("Part")
		part.Name = "NgailFishingBobber"
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(0.55, 0.55, 0.55)
		part.Color = Color3.fromRGB(230, 70, 70)
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		bobberBasePosition = aim + Vector3.new(0, 0.18, 0)
		part.CFrame = CFrame.new(bobberBasePosition)
		part.Parent = Workspace
		bobberPart = part
	end

	if not linePart then
		local line = Instance.new("Part")
		line.Name = "NgailFishingLine"
		line.Size = Vector3.new(0.04, 0.04, 1)
		line.Color = Color3.fromRGB(225, 225, 225)
		line.Material = Enum.Material.SmoothPlastic
		line.Anchored = true
		line.CanCollide = false
		line.CanTouch = false
		line.CanQuery = false
		line.CastShadow = false
		line.Parent = Workspace
		linePart = line
	end
end

local function showToast(message: string, accent: Color3, duration: number?)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = message
	toastAccent.BackgroundColor3 = accent
	toastFrame.Visible = true
	toastFrame.Position = UDim2.new(0.5, 0, 0, 14)
	TweenService:Create(
		toastFrame,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 28) }
	):Play()
	task.delay(duration or 2.5, function()
		if token ~= toastToken then
			return
		end
		toastFrame.Visible = false
	end)
end

local function hideCatchCard()
	catchCard.Visible = false
end

local function canDismissCatchCard(): boolean
	return catchCard.Visible and os.clock() - catchCardShownAt >= CATCH_CARD_INPUT_GUARD
end

local function showCatchCard(
	fishId: any,
	rarity: any,
	weightValue: any,
	basePrice: number,
	zoneId: any,
	zoneName: any,
	stored: any,
	pending: any,
	coolerUsed: any,
	coolerMax: any,
	isMutated: any
)
	local fish = FishConfig.Get(tostring(fishId))
	local rarityName = (fish and fish.rarity) or (typeof(rarity) == "string" and rarity) or "Common"
	local isMutatedNow = isMutated == true
	local accent = RarityStyleUtils.GetBorderColor(rarityName, isMutatedNow)
	local badge = RarityStyleUtils.GetBadge(rarityName)
	local fishColor = (fish and fish.color) or Color3.fromRGB(190, 190, 190)
	local weight = tonumber(weightValue) or 0
	local zoneKey = tostring(zoneId or (fish and fish.zone) or "")
	local displayZone = (typeof(zoneName) == "string" and zoneName ~= "" and zoneName)
		or FishConfig.ZONE_NAMES[zoneKey]
		or zoneKey

	-- Rarity styling: deep-slate card softly tinted by rarity. Saturated border only for
	-- Rare / Epic / Mutated; Common / Uncommon keep the soft white edge.
	local rarityKey = RarityStyleUtils.NormalizeRarity(rarityName)
	local highlight = isMutatedNow or rarityKey == "Rare" or rarityKey == "Epic"
	catchCard.BackgroundColor3 = RarityStyleUtils.GetTintColor(rarityName, isMutatedNow):Lerp(C.Backdrop, 0.55)
	catchCardStroke.Color = if highlight then accent else CONTAINER_STROKE
	catchCardStroke.Transparency = if highlight then 0.15 else 0.88
	catchCardStroke.Thickness = if isMutatedNow then 2.5 elseif highlight then 1.5 else 1
	cardBody.BackgroundColor3 = fishColor
	cardTail.BackgroundColor3 = fishColor
	cardIconStroke.Color = if highlight then accent else CONTAINER_STROKE
	cardIconStroke.Transparency = if highlight then 0.1 else 0.82
	cardIconStroke.Thickness = if isMutatedNow then 2.5 elseif highlight then 2 else 1
	cardName.Text = (fish and fish.name) or tostring(fishId)
	cardName.TextColor3 = if isMutatedNow then RarityStyleUtils.MUTATED.text else TEXT_LIGHT
	cardBadge.BackgroundColor3 = badge.backgroundColor
	cardBadgeLabel.TextColor3 = badge.textColor
	cardBadgeLabel.Text = badge.text
	local badgeWidth = #badge.text * 9 + 20
	cardBadge.Size = UDim2.new(0, badgeWidth, 0, 20)
	cardBadge.Position = UDim2.new(0, 108, 0, 46)
	local nextBadgeX = 108 + badgeWidth + 6
	if isMutatedNow then
		local mutBadge = RarityStyleUtils.GetMutatedBadge()
		local mutWidth = #mutBadge.text * 7 + 14
		cardMutBadge.Visible = true
		cardMutBadge.BackgroundColor3 = mutBadge.backgroundColor
		cardMutBadgeLabel.TextColor3 = mutBadge.textColor
		cardMutBadgeLabel.Text = mutBadge.text
		cardMutBadge.Size = UDim2.new(0, mutWidth, 0, 20)
		cardMutBadge.Position = UDim2.new(0, nextBadgeX, 0, 46)
		nextBadgeX += mutWidth + 6
	else
		cardMutBadge.Visible = false
	end
	cardSizeBadge.Position = UDim2.new(0, nextBadgeX, 0, 46)
	cardSizeLabel.Text = string.format("%dx%d", (fish and fish.width) or 1, (fish and fish.height) or 1)
	cardZone.Text = displayZone
	cardWeight.Text = string.format("Weight  %.2f kg", weight)
	cardPrice.Text = string.format("Base price  RM %d", math.floor(basePrice + 0.5))

	if pending == true then
		cardStored.Text = string.format("Pending in Cooler (%d/%d)", math.floor(tonumber(coolerUsed) or 0), math.floor(tonumber(coolerMax) or 0))
		cardStored.TextColor3 = CREAM_AMBER
	elseif stored == true then
		cardStored.Text = string.format("Stored in Cooler (%d/%d)", math.floor(tonumber(coolerUsed) or 0), math.floor(tonumber(coolerMax) or 0))
		cardStored.TextColor3 = TEAL_BRIGHT
	else
		cardStored.Text = "Cooler Full — Released!"
		cardStored.TextColor3 = Color3.fromRGB(230, 120, 110)
	end

	catchCardShownAt = os.clock()
	catchCard.Position = UDim2.new(0.5, 0, 0.40, 0)
	catchCard.Visible = true
	TweenService:Create(
		catchCard,
		TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0.42, 0) }
	):Play()
end

cardStoreButton.Activated:Connect(function()
	if not canDismissCatchCard() then
		return
	end
	playerGui:SetAttribute("OpenCoolerRequest", (playerGui:GetAttribute("OpenCoolerRequest") or 0) + 1)
	hideCatchCard()
end)

cardReleaseButton.Activated:Connect(function()
	if not canDismissCatchCard() then
		return
	end
	ReleasePendingFish:FireServer({})
	hideCatchCard()
end)

catchCard.Activated:Connect(function()
	if canDismissCatchCard() then
		hideCatchCard()
	end
end)

local function setActionVisualHeld(held: boolean)
	if actionPressTween then
		actionPressTween:Cancel()
		actionPressTween = nil
	end
	local goalPos = if held then UDim2.new(0, 0, 0, 4) else UDim2.new()
	local info = TweenInfo.new(if held then 0.05 else 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	actionPressTween = TweenService:Create(actionButton, info, { Position = goalPos })
	actionPressTween:Play()

	if status == "Reeling" then
		if held then
			actionButton.BackgroundColor3 = ACTION_REEL_HOLD
			actionButton.Text = "REELING"
			actionButton.TextColor3 = C.Text
		else
			actionButton.BackgroundColor3 = ACTION_IDLE
			actionButton.Text = "HOLD TO REEL"
			actionButton.TextColor3 = CREAM_AMBER
		end
	end
end

local function setStatus(newStatus: string)
	status = newStatus
	bobToken += 1

	if bobTween then
		bobTween:Cancel()
		bobTween = nil
	end

	if newStatus ~= "Reeling" then
		isDangerPulsing = false
		pulseToken += 1
		tensionFill.BackgroundColor3 = BRASS
		reelPanel.Visible = false
		setActionVisualHeld(false)
	end

	if newStatus ~= "Waiting" and newStatus ~= "Bite" then
		bobberPanel.Visible = false
		bobber.Position = UDim2.new(0.5, 0, 0, 0)
		bobber.BackgroundColor3 = Color3.fromRGB(235, 235, 235)
		biteBar.Visible = false
		biteAlert.Visible = false
	end

	if newStatus ~= "Casting" then
		castPanel.Visible = false
		if castTween then
			castTween:Cancel()
			castTween = nil
		end
	end

	actionButton.TextColor3 = CREAM_AMBER
	if newStatus == "Idle" then
		removeFishingVisuals()
		if activeSlot == 2 then
			actionButton.Text = "THROW BOMB"
			actionButton.TextSize = 18
		elseif activeSlot == 3 then
			actionButton.Text = "USE POISON"
			actionButton.TextSize = 18
		else
			actionButton.Text = "CAST"
			actionButton.TextSize = 24
		end
		actionButton.BackgroundColor3 = ACTION_IDLE
	elseif newStatus == "Casting" then
		hideCatchCard()
		actionButton.Text = "..."
		actionButton.TextSize = 24
		actionButton.BackgroundColor3 = ACTION_WAIT
	elseif newStatus == "Waiting" then
		actionButton.Text = "..."
		actionButton.TextSize = 24
		actionButton.BackgroundColor3 = ACTION_WAIT
	elseif newStatus == "Bite" then
		actionButton.Text = "HOOK!"
		actionButton.TextSize = 24
		actionButton.BackgroundColor3 = RED
	elseif newStatus == "Reeling" then
		actionButton.Text = "HOLD TO REEL"
		actionButton.TextSize = 20
		actionButton.BackgroundColor3 = ACTION_IDLE
		reelPanel.Visible = true
	end
end

local function playCastArc()
	castPanel.Visible = true
	castFill.Size = UDim2.fromScale(0, 1)
	if castTween then
		castTween:Cancel()
	end
	castTween = TweenService:Create(
		castFill,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(1, 1) }
	)
	castTween:Play()
end

local function startBobbing()
	bobberPanel.Visible = true
	bobber.Position = UDim2.new(0.5, 0, 0, 0)
	bobber.BackgroundColor3 = Color3.fromRGB(235, 235, 235)
	bobberLabel.Text = "Waiting for a bite..."
	bobberLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
	bobberLabel.TextSize = 18
	biteBar.Visible = false
	biteAlert.Visible = false

	local token = bobToken
	task.spawn(function()
		while token == bobToken and status == "Waiting" do
			bobTween = TweenService:Create(
				bobber,
				TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Position = UDim2.new(0.5, 0, 0, 10) }
			)
			bobTween:Play()
			task.wait(0.16)
			if token ~= bobToken or status ~= "Waiting" then
				break
			end
			bobTween = TweenService:Create(
				bobber,
				TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
				{ Position = UDim2.new(0.5, 0, 0, 0) }
			)
			bobTween:Play()
			task.wait(math.random(4, 9) * 0.1)
		end
	end)
end

local function showBite(windowSeconds: number)
	bobberPanel.Visible = true
	bobberLabel.Text = "BITE!"
	bobberLabel.TextColor3 = Color3.fromRGB(255, 90, 90)
	bobberLabel.TextSize = 22
	bobber.BackgroundColor3 = RED
	bobber.Position = UDim2.new(0.5, 0, 0, 18)
	biteAlert.Visible = true
	biteBar.Visible = true
	biteFill.Size = UDim2.fromScale(1, 1)
	TweenService:Create(
		biteFill,
		TweenInfo.new(math.max(windowSeconds, 0.2), Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(0, 1) }
	):Play()
end

local function updateReelHint()
	if serverDanger or shownTension > sweetMax then
		reelHint.Text = "TOO HIGH - release!"
		reelHint.TextColor3 = Color3.fromRGB(255, 110, 110)
	elseif shownTension < sweetMin then
		reelHint.Text = "HOLD to reel"
		reelHint.TextColor3 = TEXT_LIGHT
	else
		reelHint.Text = "SWEET SPOT"
		reelHint.TextColor3 = Color3.fromRGB(150, 235, 170)
	end
end

-- Stores the latest server values as targets. The RenderStepped loop draws them.
local function updateReelBar(
	tension: number,
	progress: number,
	danger: boolean,
	newSweetMin: number?,
	newSweetMax: number?,
	snap: boolean
)
	reelPanel.Visible = true

	if typeof(newSweetMin) == "number" and typeof(newSweetMax) == "number" then
		sweetMin = math.clamp(newSweetMin, 0, 100)
		sweetMax = math.clamp(newSweetMax, 0, 100)
		local minScale = math.clamp(sweetMin / 100, 0, 1)
		local maxScale = math.clamp(sweetMax / 100, 0, 1)
		sweetZone.Position = UDim2.fromScale(minScale, 0)
		sweetZone.Size = UDim2.fromScale(math.max(maxScale - minScale, 0.02), 1)
	end

	targetTension = math.clamp(tension, 0, 100)
	targetProgress = math.clamp(progress, 0, 100)
	if snap then
		shownTension = targetTension
		shownProgress = targetProgress
		tensionFill.Size = UDim2.fromScale(shownTension / 100, 1)
		progressFill.Size = UDim2.fromScale(shownProgress / 100, 1)
		tensionNeedle.Position = UDim2.fromScale(math.clamp(shownTension / 100, 0, 1), 0.5)
	end
	serverDanger = danger

	if danger and not isDangerPulsing then
		isDangerPulsing = true
		pulseToken += 1
		local token = pulseToken
		task.spawn(function()
			local bright = true
			while token == pulseToken and status == "Reeling" do
				tensionFill.BackgroundColor3 = bright and RED or Color3.fromRGB(255, 160, 160)
				bright = not bright
				task.wait(0.12)
			end
			tensionFill.BackgroundColor3 = BRASS
		end)
	elseif not danger and isDangerPulsing then
		isDangerPulsing = false
		pulseToken += 1
		tensionFill.BackgroundColor3 = BRASS
	end

	updateReelHint()
end

-- Smooth bars and world visuals every frame.
RunService.RenderStepped:Connect(function(dt: number)
	if status == "Reeling" then
		local stepDt = math.min(math.max(dt, 0), 0.1)
		-- Predictive tension step for instant visual feedback on press/release;
		-- authoritative server FishingState overwrites targetTension at 20 Hz.
		if inputHeld then
			targetTension = math.clamp(targetTension + CLIENT_PREDICT_RISE * stepDt, 0, 100)
		else
			targetTension = math.clamp(targetTension - CLIENT_PREDICT_DECAY * stepDt, 0, 100)
		end
		local alpha = 1 - math.exp(-stepDt * 26)
		shownTension += (targetTension - shownTension) * alpha
		shownProgress += (targetProgress - shownProgress) * alpha
		tensionFill.Size = UDim2.fromScale(math.clamp(shownTension / 100, 0, 1), 1)
		progressFill.Size = UDim2.fromScale(math.clamp(shownProgress / 100, 0, 1), 1)
		tensionNeedle.Position = UDim2.fromScale(math.clamp(shownTension / 100, 0, 1), 0.5)
		updateReelHint()
	end

	if bobberPart and bobberPart.Parent then
		local t = os.clock()
		local offsetY = 0
		if status == "Waiting" then
			offsetY = math.sin(t * 2.2) * 0.05
		elseif status == "Bite" then
			offsetY = -0.22 + math.sin(t * 16) * 0.06
		elseif status == "Reeling" then
			offsetY = math.sin(t * 9) * 0.08
		end
		bobberPart.CFrame = CFrame.new(bobberBasePosition + Vector3.new(0, offsetY, 0))
	end

	if linePart and linePart.Parent and rodTipPart and bobberPart then
		local tipPos = rodTipPart.Position
		local bobPos = bobberPart.Position
		local dist = (bobPos - tipPos).Magnitude
		if dist > 0.05 then
			linePart.Size = Vector3.new(0.04, 0.04, dist)
			linePart.CFrame = CFrame.lookAt((tipPos + bobPos) * 0.5, bobPos)
		end
	end
end)

------------------------------------------------------------------------
-- Aiming and input
------------------------------------------------------------------------

local function sendAction(action: string, holding: boolean?)
	if not currentCastId then
		return
	end
	if lastSentAction == action then
		return
	end
	lastSentAction = action
	local payload: { [string]: any } = { castId = currentCastId, action = action }
	if holding ~= nil then
		payload.holding = holding
	end
	ReelInput:FireServer(payload)
end

local function getRodReach(): number
	local attr = player:GetAttribute("DevRodTier")
	local tier = 1
	if typeof(attr) == "number" then
		tier = math.clamp(math.floor(attr), 1, GearConfig.MAX_ROD_TIER)
	end
	local rod = GearConfig.GetRod(tier)
	local reach = (rod and rod.reachStuds) or 22
	return math.max(reach - 1, 4)
end

-- Finds an aim point on a part tagged "FishingZone".
-- Try 1: ray from the character chest in the facing direction, angled down.
-- Try 2: ray from the camera center (within rod reach of the character).
local function findAimPoint(): (Vector3?, string?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil, nil
	end

	local zoneParts = CollectionService:GetTagged("FishingZone")
	if #zoneParts == 0 then
		return nil, nil
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = zoneParts
	params.RespectCanCollide = false

	local reach = getRodReach()

	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	flat = flat.Unit

	local origin1 = root.Position + Vector3.new(0, 1.5, 0)
	local direction1 = (flat + Vector3.new(0, -0.4, 0)).Unit * reach
	local hit1 = Workspace:Raycast(origin1, direction1, params)
	if hit1 and hit1.Instance:IsA("BasePart") then
		local zoneId = hit1.Instance:GetAttribute("ZoneId")
		return hit1.Position, (typeof(zoneId) == "string" and zoneId or nil)
	end

	local camera = Workspace.CurrentCamera
	if camera then
		local hit2 = Workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * (reach + 40), params)
		if hit2 and hit2.Instance:IsA("BasePart") then
			local distance = (hit2.Position - root.Position).Magnitude
			if distance <= reach then
				local zoneId = hit2.Instance:GetAttribute("ZoneId")
				return hit2.Position, (typeof(zoneId) == "string" and zoneId or nil)
			end
		end
	end

	return nil, nil
end

local function tryCast()
	if status ~= "Idle" or castPending then
		return
	end
	if requireRelease or os.clock() < castLockUntil then
		return
	end
	local aimPoint, zoneId = findAimPoint()
	if not aimPoint then
		showToast("Face the water to cast.", RED, 1.8)
		return
	end
	castPending = true
	lastSentAction = nil
	pendingAimPoint = aimPoint
	CastRequest:FireServer({ zoneId = zoneId or "", aimPoint = aimPoint })
end

local function isNearStallForE(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return false
	end
	for _, name in ipairs({ "PasarIkan", "BlackMarketNPC", "CaravanLotNPC" }) do
		local stall = Workspace:FindFirstChild(name)
		if stall and stall:IsA("BasePart") then
			-- Match the prompt's own activation range (20 studs by default)
			-- instead of a wider hard-coded radius that blocks E near the pond.
			local prompt = stall:FindFirstChildOfClass("ProximityPrompt")
			local range = if prompt then prompt.MaxActivationDistance else 20
			if (root.Position - stall.Position).Magnitude <= range then
				return true
			end
		end
	end
	return false
end

local function isNearKolam(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return false
	end
	for _, part in ipairs(CollectionService:GetTagged("FishingZone")) do
		if part:IsA("BasePart") and (root.Position - part.Position).Magnitude <= 25 then
			return true
		end
	end
	return false
end

local function onPressDown()
	if requireRelease then
		return
	end
	if playerGui:GetAttribute("CoolerOpen") == true then
		return
	end
	if playerGui:GetAttribute("BarterOpen") == true then
		return
	end
	if inputHeld then
		return
	end
	inputHeld = true
	if activeSlot == 2 and status == "Idle" then
		if bombsCount <= 0 then
			showToast("No Bombs — trade at the Black Market first!", RED, 1.8)
			inputHeld = false
			return
		end
		if not isNearKolam() then
			showToast("Move closer to a kolam and face it.", RED, 1.8)
			inputHeld = false
			return
		end
		UseBombRequest:FireServer({})
		inputHeld = false
		return
	elseif activeSlot == 3 and status == "Idle" then
		if poisonsCount <= 0 then
			showToast("No Poison — trade at the Black Market first!", RED, 1.8)
			inputHeld = false
			return
		end
		if not isNearKolam() then
			showToast("Move closer to a kolam and face it.", RED, 1.8)
			inputHeld = false
			return
		end
		UsePoisonRequest:FireServer({})
		inputHeld = false
		return
	elseif status == "Idle" then
		setActionVisualHeld(true)
		tryCast()
	elseif status == "Bite" then
		setActionVisualHeld(true)
		sendAction("hook", true)
	elseif status == "Reeling" then
		setActionVisualHeld(true)
		sendAction("hold")
	end
end

local function onPressUp()
	inputHeld = false
	requireRelease = false
	setActionVisualHeld(false)
	if status == "Reeling" then
		sendAction("release")
	end
end

actionButton.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		onPressDown()
	end
end)
actionButton.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		onPressUp()
	end
end)

-- Returns true if the mouse is over any UI element (so a click there is never
-- treated as a fishing press).
local function isHoveringAnyGui(): boolean
	local location = UserInputService:GetMouseLocation()
	local objects = playerGui:GetGuiObjectsAtPosition(location.X, location.Y)
	return #objects > 0
end

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	-- gameProcessed is true while typing in chat or pressing an active UI button.
	if gameProcessed then
		return
	end
	-- Casting only starts from the CAST button. World clicks and stray input
	-- never start a cast.
	if input.KeyCode == Enum.KeyCode.E then
		if catchCard.Visible and canDismissCatchCard() then
			hideCatchCard()
			return
		end
		-- Stall prompts take priority only while idle (never block E during Bite / Reeling).
		if status == "Idle" and isNearStallForE() then
			return
		end
		-- Block casting while any modal is open.
		if playerGui:GetAttribute("CoolerOpen") == true then
			return
		end
		if playerGui:GetAttribute("BarterOpen") == true then
			return
		end
		onPressDown()
		return
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject, _gameProcessed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.E
	then
		onPressUp()
	end
end)

------------------------------------------------------------------------
-- Server events
------------------------------------------------------------------------

CastResult.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	castPending = false
	if payload.ok then
		currentCastId = payload.castId
		currentAimPoint = pendingAimPoint
		pendingAimPoint = nil
		lastSentAction = nil
	else
		currentCastId = nil
		pendingAimPoint = nil
		setStatus("Idle")
		showToast(reasonText(payload.reason), RED, 1.8)
	end
end)

FishingState.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if payload.castId ~= currentCastId then
		return
	end

	local state = payload.state
	if state == "Casting" then
		lastSentAction = nil
		setStatus("Casting")
		playCastArc()
		buildFishingVisuals()
	elseif state == "Waiting" then
		setStatus("Waiting")
		startBobbing()
	elseif state == "Bite" then
		lastSentAction = nil
		setStatus("Bite")
		showBite(payload.biteWindowSeconds or 1.0)
	elseif state == "Reeling" then
		local wasReeling = status == "Reeling"
		if not wasReeling then
			setStatus("Reeling")
		end
		updateReelBar(
			payload.tension or 0,
			payload.progress or 0,
			payload.danger == true,
			payload.sweetMin,
			payload.sweetMax,
			not wasReeling
		)
		if not wasReeling then
			if inputHeld then
				-- Server already received holding=true on hook (if sent); avoid duplicate send.
				lastSentAction = "hold"
				setActionVisualHeld(true)
			else
				-- Player tapped and released before Reeling arrived; ensure server stops holding.
				sendAction("release")
			end
		end
	end
end)

ReelResult.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if payload.castId ~= currentCastId then
		return
	end

	if payload.ok then
		local fish = FishConfig.Get(payload.fishId)
		local basePrice = payload.value or (fish and fish.value) or 0
		showCatchCard(
			payload.fishId,
			payload.rarity,
			payload.weight,
			basePrice,
			payload.zoneId,
			payload.zoneName,
			payload.stored,
			payload.pending,
			payload.coolerUsed,
			payload.coolerMax,
			payload.isMutated
		)
	else
		hideCatchCard()
		showToast(reasonText(payload.reason), RED, 2.2)
	end

	-- The player must release the cast/reel input before a new cast, and the
	-- next cast waits for the short post-catch/escape cooldown.
	local wasHolding = inputHeld
	currentCastId = nil
	currentAimPoint = nil
	lastSentAction = nil
	inputHeld = false
	requireRelease = wasHolding
	castLockUntil = os.clock() + CAST_COOLDOWN
	setStatus("Idle")
	actionButton.Text = "WAIT"
	actionButton.TextSize = 20
	actionButton.BackgroundColor3 = ACTION_WAIT
	actionButton.TextColor3 = Color3.fromRGB(170, 170, 160)
	task.delay(CAST_COOLDOWN, function()
		if status == "Idle" then
			if activeSlot == 2 then
				actionButton.Text = "THROW BOMB"
				actionButton.TextSize = 18
			elseif activeSlot == 3 then
				actionButton.Text = "USE POISON"
				actionButton.TextSize = 18
			else
				actionButton.Text = "CAST"
				actionButton.TextSize = 24
			end
			actionButton.BackgroundColor3 = ACTION_IDLE
			actionButton.TextColor3 = CREAM_AMBER
		end
	end)
end)

------------------------------------------------------------------------
-- Kolam effect feedback: poison tint/banner + bomb cooldown toast
------------------------------------------------------------------------
local poisonOriginalColors: { [BasePart]: Color3 } = {}
local poisonTintTokens: { [BasePart]: number } = {}
local zoneBannerToken = 0
local poisonBubbleEmitters: { [BasePart]: ParticleEmitter } = {}
local TOXIC_BUBBLE_COLOR = Color3.fromRGB(120, 235, 130)

-- Adds slow rising toxic-green bubbles to a poisoned zone part.
local function ensurePoisonBubbles(part: BasePart)
	local existing = poisonBubbleEmitters[part]
	if existing and existing.Parent then
		existing.Enabled = true
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "NgailToxicBubbles"
	emitter.Color = ColorSequence.new(TOXIC_BUBBLE_COLOR)
	emitter.LightEmission = 0.35
	emitter.LightInfluence = 0.4
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(0.7, 0.42),
		NumberSequenceKeypoint.new(1, 0.55),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.75, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(1.8, 3)
	emitter.Rate = 8
	emitter.Speed = NumberRange.new(0.8, 1.6)
	emitter.Acceleration = Vector3.new(0, 1.8, 0)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-40, 40)
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Parent = part
	poisonBubbleEmitters[part] = emitter
end

local function stopPoisonBubbles(part: BasePart)
	local emitter = poisonBubbleEmitters[part]
	if emitter then
		poisonBubbleEmitters[part] = nil
		emitter.Enabled = false
		task.delay(3, function()
			if emitter.Parent then
				emitter:Destroy()
			end
		end)
	end
end

local function zoneNameFor(zoneId: any, zoneName: any): string
	if typeof(zoneName) == "string" and zoneName ~= "" then
		return zoneName
	end
	if typeof(zoneId) == "string" then
		return FishConfig.ZONE_NAMES[zoneId] or zoneId
	end
	return "Kolam"
end

local function findZoneParts(zoneId: string): { BasePart }
	local parts = {}
	for _, part in ipairs(CollectionService:GetTagged("FishingZone")) do
		if part:IsA("BasePart") and part:GetAttribute("ZoneId") == zoneId then
			table.insert(parts, part)
		end
	end
	return parts
end

local function clearPoisonTint(part: BasePart)
	local original = poisonOriginalColors[part]
	if original ~= nil then
		if part.Parent then
			part.Color = original
		end
		poisonOriginalColors[part] = nil
	end
	stopPoisonBubbles(part)
	poisonTintTokens[part] = nil
end

local function applyPoisonTint(part: BasePart, duration: number)
	if poisonOriginalColors[part] == nil then
		poisonOriginalColors[part] = part.Color
	end
	part.Color = TOXIC_GREEN
	ensurePoisonBubbles(part)
	local token = (poisonTintTokens[part] or 0) + 1
	poisonTintTokens[part] = token
	task.delay(math.max(duration, 0), function()
		if poisonTintTokens[part] == token then
			clearPoisonTint(part)
		end
	end)
end

local function showPoisonBanner(zoneName: string, duration: number)
	zoneBannerToken += 1
	local token = zoneBannerToken
	local endsAt = os.clock() + math.max(duration, 0)
	local function refresh()
		if token ~= zoneBannerToken then
			return
		end
		local remaining = math.max(0, math.ceil(endsAt - os.clock()))
		if remaining <= 0 then
			zoneBanner.Visible = false
			return
		end
		zoneBannerLabel.Text = string.format("TOXIC — %s poisoned (%ds)", zoneName, remaining)
		zoneBanner.Visible = true
		task.delay(0.5, refresh)
	end
	refresh()
end

ZoneEffectChanged.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local zoneId = payload.zoneId
	if typeof(zoneId) ~= "string" then
		return
	end
	if payload.effect == "poison" then
		local duration = tonumber(payload.duration) or 45
		for _, part in ipairs(findZoneParts(zoneId)) do
			applyPoisonTint(part, duration)
		end
		showPoisonBanner(zoneNameFor(zoneId, payload.zoneName), duration)
	elseif payload.effect == "clear" then
		for _, part in ipairs(findZoneParts(zoneId)) do
			clearPoisonTint(part)
		end
	end
end)

ConsumableResult.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" or payload.ok == true then
		return
	end
	local zoneName = zoneNameFor(payload.zoneId, payload.zoneName)
	local remaining = math.max(1, math.ceil(tonumber(payload.remainingSeconds) or 0))
	if payload.reason == "Cooldown" then
		showToast(string.format("%s on bomb cooldown (%ds)", zoneName, remaining), RED, 2.4)
	elseif payload.reason == "AlreadyPoisoned" then
		showToast(string.format("%s is already poisoned (%ds)", zoneName, remaining), RED, 2.4)
	elseif payload.reason == "NoBombs" then
		showToast("No Bombs — trade at the Black Market first!", RED, 1.8)
	elseif payload.reason == "NoPoisons" then
		showToast("No Poison — trade at the Black Market first!", RED, 1.8)
	end
end)

ShowToast.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.message) ~= "string" or #payload.message == 0 then
		return
	end
	local tone = payload.tone
	local accent = GOLD
	if tone == "error" then
		accent = RED
	elseif tone == "warn" then
		accent = GOLD
	elseif tone == "success" then
		accent = TEAL_BRIGHT
	end
	local duration = math.clamp(tonumber(payload.duration) or 2.6, 0.8, 6.0)
	showToast(payload.message, accent, duration)
end)
