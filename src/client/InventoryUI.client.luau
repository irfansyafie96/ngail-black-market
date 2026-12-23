--[[
	InventoryUI.client.luau — Phase 2 Theme A cooler box UI (mobile-first).

	Controls:
		HUD button "COOLER (used/max)" (top-left) or PC key B -> open/close panel.
		Tap a fish cell -> select it (its cells get a cream-amber stroke).
		With a fish selected:
			teal cell  = placing the fish there is valid (tap to move it there)
			rust cell  = blocked / out of bounds (tap does nothing)
			ROTATE or R = rotate the held fish 90 degrees
			tap the selected fish again = cancel selection
		Inspector shows name, rarity, weight, size, base price and DISCARD.

	The server owns the cooler. This script only renders InventorySync
	snapshots and sends MoveFish / DiscardFish intents; after every request the
	server sends a fresh snapshot, so rejected moves snap back.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
player.CameraMinZoomDistance = 8
player.CameraMaxZoomDistance = 24
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))
local FishConfig = require(Shared:WaitForChild("FishConfig"))
local GridUtils = require(Shared:WaitForChild("GridUtils"))

local RequestInventory = Network.Get("RequestInventory")
local InventorySync = Network.Get("InventorySync")
local MoveFish = Network.Get("MoveFish")
local DiscardFish = Network.Get("DiscardFish")
local PlacePendingFish = Network.Get("PlacePendingFish")
local ReleasePendingFish = Network.Get("ReleasePendingFish")
local SellFishRequest = Network.Get("SellFishRequest")
local CashSync = Network.Get("CashSync")
local OpenCooler = Network.Get("OpenCooler")
local OpenBarter = Network.Get("OpenBarter")
local BarterRequest = Network.Get("BarterRequest")
local BarterResult = Network.Get("BarterResult")
local BuyMarketFishRequest = Network.Get("BuyMarketFishRequest")
local MarketStockSync = Network.Get("MarketStockSync")
local MarketBuyResult = Network.Get("MarketBuyResult")
local UseBombRequest = Network.Get("UseBombRequest")
local UsePoisonRequest = Network.Get("UsePoisonRequest")
local ZoneEffectChanged = Network.Get("ZoneEffectChanged")

-- Theme A (Dredge / Noir Harbour).
local NOIR_SLATE = Color3.fromRGB(20, 24, 28)
local NOIR_CHARCOAL = Color3.fromRGB(30, 35, 40)
local NOIR_BAR_BG = Color3.fromRGB(13, 16, 19)
local BRASS = Color3.fromRGB(176, 140, 78)
local TEAL = Color3.fromRGB(62, 128, 126)
local CREAM_AMBER = Color3.fromRGB(255, 226, 166)
local DANGER_RUST = Color3.fromRGB(170, 62, 52)
local GOLD = Color3.fromRGB(232, 190, 80)
local TEXT_MUTED = Color3.fromRGB(150, 156, 162)
local TEXT_SOFT = Color3.fromRGB(205, 210, 215)
local CELL_STROKE = Color3.fromRGB(40, 46, 52)
local DISABLED_TEXT = Color3.fromRGB(110, 116, 122)

-- Layout constants (panel inner width = 284 px, cells are at least 44 px on 6x4).
local GRID_AREA_WIDTH = 284
local GRID_GAP = 3
local GRID_TOP = 40
local MAX_CELL_SIZE = 42
local MIN_CELL_SIZE = 22
local ROTATE_BUTTON_HEIGHT = 40
local INSPECTOR_HEIGHT = 180
local MAX_PANEL_WIDTH = 320
local MAX_PANEL_HEIGHT = 580
local PANEL_SCALE_MIN = 0.72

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

------------------------------------------------------------------------
-- UI build
------------------------------------------------------------------------

local screenGui = create("ScreenGui", {
	Name = "NgailInventoryUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 3,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

-- HUD button (top-right): opens the cooler panel. Compact: crate icon + used/max counter.
local coolerButton = create("TextButton", {
	Name = "CoolerButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 16),
	Size = UDim2.new(0, 128, 0, 38),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = CREAM_AMBER,
	Text = "COOLER\n0/24",
	TextYAlignment = Enum.TextYAlignment.Center,
	Parent = screenGui,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 8) }),
	create("UIStroke", { Color = BRASS, Thickness = 2, Transparency = 0.05 }),
})

-- Small crate/cooler icon frame inside the HUD button.
local coolerIconFrame = create("Frame", {
	Name = "CrateIcon",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 6, 0.5, 0),
	Size = UDim2.new(0, 22, 0, 22),
	BackgroundColor3 = NOIR_BAR_BG,
	BorderSizePixel = 0,
	Parent = coolerButton,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 4) }),
	create("UIStroke", { Color = BRASS, Thickness = 1, Transparency = 0.15 }),
})
create("Frame", {
	Name = "Lid",
	Position = UDim2.new(0, 2, 0, 2),
	Size = UDim2.new(1, -4, 0, 6),
	BackgroundColor3 = BRASS,
	BorderSizePixel = 0,
	Parent = coolerIconFrame,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 2) }),
})
create("Frame", {
	Name = "Body",
	Position = UDim2.new(0, 2, 0, 10),
	Size = UDim2.new(1, -4, 0, 10),
	BackgroundColor3 = TEAL,
	BorderSizePixel = 0,
	Parent = coolerIconFrame,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 2) }),
})

-- Cash pill (top-right), sitting just left of the COOLER button, matching the dark slate + cream-amber HUD style.
local cashPill = create("Frame", {
	Name = "CashPill",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -152, 0, 16),
	Size = UDim2.new(0, 118, 0, 38),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	Parent = screenGui,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 8) }),
	create("UIStroke", { Color = BRASS, Thickness = 2, Transparency = 0.05 }),
})

local cashLabel = create("TextLabel", {
	Name = "Cash",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 10, 0, 0),
	Size = UDim2.new(1, -20, 1, 0),
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = CREAM_AMBER,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "RM 0",
	Parent = cashPill,
})

local function setCash(value: any)
	local amount = math.max(0, math.floor(tonumber(value) or 0))
	cashLabel.Text = string.format("RM %d", amount)
end

-- Compact bottom-center hotbar (Minecraft / Schedule 1 style): 3 slots.
local hotbarFrame = create("Frame", {
	Name = "Hotbar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -16),
	Size = UDim2.new(0, 216, 0, 68),
	BackgroundTransparency = 1,
	Parent = screenGui,
}, {
	create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local slotButtons: { TextButton } = {}
local slotBadges: { TextLabel? } = {}
local slotLabels = { "ROD", "BOMB", "POISON" }

local activeSlot = playerGui:GetAttribute("ActiveHotbarSlot")
if typeof(activeSlot) ~= "number" then
	activeSlot = 1
end

local inventory = { bombs = 0, poisons = 0 }

local updateHotbar

local function setActiveSlot(n: number)
	activeSlot = n
	playerGui:SetAttribute("ActiveHotbarSlot", n)
	updateHotbar()
end

for i = 1, 3 do
	local slot = create("TextButton", {
		Name = "Slot" .. i,
		Size = UDim2.new(0, 64, 0, 64),
		BackgroundColor3 = NOIR_CHARCOAL,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = CREAM_AMBER,
		Text = slotLabels[i],
		LayoutOrder = i,
		Parent = hotbarFrame,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 8) }),
		create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.15 }),
	})
	if i >= 2 then
		local badge = create("TextLabel", {
			Name = "CountBadge",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 4),
			Size = UDim2.new(0, 22, 0, 16),
			BackgroundColor3 = NOIR_SLATE,
			BorderSizePixel = 0,
			Font = Enum.Font.GothamBold,
			TextSize = 10,
			TextColor3 = CREAM_AMBER,
			Text = "0",
			ZIndex = 2,
			Parent = slot,
		}, {
			create("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		slotBadges[i] = badge
	end
	slot.Activated:Connect(function()
		setActiveSlot(i)
	end)
	slotButtons[i] = slot
end

updateHotbar = function()
	for i = 1, 3 do
		local slot = slotButtons[i]
		if not slot then continue end
		local stroke = slot:FindFirstChildOfClass("UIStroke")
		local active = (i == activeSlot)
		if active then
			slot.BackgroundColor3 = NOIR_CHARCOAL
			if stroke then stroke.Color = CREAM_AMBER; stroke.Thickness = 2.5; stroke.Transparency = 0 end
		else
			slot.BackgroundColor3 = NOIR_BAR_BG
			if stroke then stroke.Color = BRASS; stroke.Thickness = 1.5; stroke.Transparency = 0.25 end
		end
	end
	local inv = inventory or { bombs = 0, poisons = 0 }
	local bombs = (inv.bombs or 0)
	local poisons = (inv.poisons or 0)
	local counts = { 0, bombs, poisons }
	for i = 2, 3 do
		local slot = slotButtons[i]
		local badge = slotBadges[i]
		local c = counts[i]
		if badge then badge.Text = tostring(c) end
		slot.TextColor3 = if c > 0 then CREAM_AMBER else DISABLED_TEXT
		slot.AutoButtonColor = c > 0
		if c <= 0 then
			slot.BackgroundColor3 = NOIR_BAR_BG
		end
	end
	slotButtons[1].TextColor3 = CREAM_AMBER
	slotButtons[1].AutoButtonColor = true
end

-- Barter modal (Black Market). Compact dark-slate panel with two trade options.
local barterModal = create("Frame", {
	Name = "BarterModal",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 320, 0, 420),
	BackgroundColor3 = NOIR_SLATE,
	BorderSizePixel = 0,
	Visible = false,
	Parent = screenGui,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 8) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.05 }),
})

create("TextLabel", {
	Name = "Title",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 12),
	Size = UDim2.new(1, -60, 0, 22),
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextColor3 = CREAM_AMBER,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "BLACK MARKET",
	Parent = barterModal,
})

local barterClose = create("TextButton", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.new(0, 32, 0, 32),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = CREAM_AMBER,
	Text = "X",
	Parent = barterModal,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.1 }),
})

local barterCounts = create("TextLabel", {
	Name = "Counts",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 40),
	Size = UDim2.new(1, -32, 0, 16),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = TEXT_SOFT,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Bombs: 0    Poison: 0",
	Parent = barterModal,
})

local barterWantedBomb = create("TextLabel", {
	Name = "WantedBomb",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 60),
	Size = UDim2.new(1, -32, 0, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = CREAM_AMBER,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Bomb -- Wanted: 1x Rare fish",
	Parent = barterModal,
})

local barterWantedPoison = create("TextLabel", {
	Name = "WantedPoison",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 78),
	Size = UDim2.new(1, -32, 0, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = CREAM_AMBER,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Poison -- Wanted: 1x Rare fish",
	Parent = barterModal,
})

local barterRefresh = create("TextLabel", {
	Name = "Refresh",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 96),
	Size = UDim2.new(1, -32, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = TEXT_MUTED,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Refreshes in 10:00",
	Parent = barterModal,
})

-- Move existing hint down a bit.
local barterHint = create("TextLabel", {
	Name = "Hint",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 114),
	Size = UDim2.new(1, -32, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = TEXT_MUTED,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Cost: 1 Rare (or higher) fish from your cooler",
	Parent = barterModal,
})

local bombCountLabel = create("TextLabel", {
	Name = "BombCount",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 132),
	Size = UDim2.new(1, -32, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = TEXT_SOFT,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "You have 0 / 1",
	Parent = barterModal,
})

local bombButton = create("TextButton", {
	Name = "Bomb",
		Position = UDim2.new(0, 16, 0, 150),
	Size = UDim2.new(1, -32, 0, 46),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = CREAM_AMBER,
	Text = "TRADE BOMB",
	Parent = barterModal,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.1 }),
})

local poisonCountLabel = create("TextLabel", {
	Name = "PoisonCount",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 224),
	Size = UDim2.new(1, -32, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = TEXT_SOFT,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "You have 0 / 1",
	Parent = barterModal,
})

local poisonButton = create("TextButton", {
	Name = "Poison",
		Position = UDim2.new(0, 16, 0, 242),
	Size = UDim2.new(1, -32, 0, 46),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = CREAM_AMBER,
	Text = "TRADE POISON",
	Parent = barterModal,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.1 }),
})

local bombPicker = create("Frame", {
	Name = "BombPicker",
	Position = UDim2.new(0, 16, 0, 200),
	Size = UDim2.new(1, -32, 0, 0),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	Visible = false,
	AutomaticSize = Enum.AutomaticSize.Y,
	Parent = barterModal,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1, Transparency = 0.2 }),
	create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }),
})

local poisonPicker = create("Frame", {
	Name = "PoisonPicker",
	Position = UDim2.new(0, 16, 0, 292),
	Size = UDim2.new(1, -32, 0, 0),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	Visible = false,
	AutomaticSize = Enum.AutomaticSize.Y,
	Parent = barterModal,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1, Transparency = 0.2 }),
	create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }),
})

local barterStatus = create("TextLabel", {
	Name = "Status",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 380),
	Size = UDim2.new(1, -32, 0, 28),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = TEXT_SOFT,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextWrapped = true,
	Text = "",
	Parent = barterModal,
})

-- Panel. It is a TextButton so taps on the panel background never pass through
-- to the fishing controls behind it.
local panel = create("TextButton", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(1, -24, 0, 0),
	BackgroundColor3 = NOIR_SLATE,
	BackgroundTransparency = 0.03,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
	AutomaticSize = Enum.AutomaticSize.Y,
	Parent = screenGui,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 8) }),
	create("UISizeConstraint", { MaxSize = Vector2.new(MAX_PANEL_WIDTH, MAX_PANEL_HEIGHT) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.05 }),
	create("UIScale", { Name = "PanelScale", Scale = 1 }),
	create("UIPadding", { PaddingBottom = UDim.new(0, 12) }),
})

local panelTitle = create("TextLabel", {
	Name = "Title",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 12),
	Size = UDim2.new(0, 180, 0, 22),
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextColor3 = CREAM_AMBER,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "COOLER",
	Parent = panel,
})

local TAB_BAR_TOP = 50
local TAB_BAR_HEIGHT = 30
local tabBar = create("Frame", {
	Name = "TabBar",
	Position = UDim2.new(0, 8, 0, TAB_BAR_TOP),
	Size = UDim2.new(1, -16, 0, TAB_BAR_HEIGHT),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = panel,
})

local tabSell = create("TextButton", {
	Name = "TabSell",
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(0.5, -2, 1, 0),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = CREAM_AMBER,
	Text = "SELL",
	Parent = tabBar,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.1 }),
})

local tabBuy = create("TextButton", {
	Name = "TabBuy",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 0),
	Size = UDim2.new(0.5, -2, 1, 0),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = TEXT_MUTED,
	Text = "BUY",
	Parent = tabBar,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.1 }),
})

local buyFrame = create("Frame", {
	Name = "BuyFrame",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 84),
	Size = UDim2.new(0, GRID_AREA_WIDTH, 0, 360),
	BackgroundColor3 = NOIR_BAR_BG,
	BorderSizePixel = 0,
	Visible = false,
	Parent = panel,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1, Transparency = 0.4 }),
})

local buyScroll = create("ScrollingFrame", {
	Name = "StockList",
	Position = UDim2.new(0, 6, 0, 6),
	Size = UDim2.new(1, -12, 1, -12),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 5,
	Parent = buyFrame,
}, {
	create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }),
})

local panelCount = create("TextLabel", {
	Name = "Count",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -56, 0, 15),
	Size = UDim2.new(0, 140, 0, 18),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = TEXT_MUTED,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "0 / 24 cells",
	Parent = panel,
})

local closeButton = create("TextButton", {
	Name = "Close",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.new(0, 40, 0, 40),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = CREAM_AMBER,
	Text = "X",
	Parent = panel,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.1 }),
})

local pendingSlot = create("TextButton", {
	Name = "PendingSlot",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 44),
	Size = UDim2.new(0, 260, 0, 56),
	BackgroundColor3 = NOIR_BAR_BG,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
	Parent = panel,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.1 }),
})

local pendingIcon = create("Frame", {
	Name = "Icon",
	Position = UDim2.new(0, 8, 0, 6),
	Size = UDim2.new(0, 44, 0, 44),
	BackgroundColor3 = Color3.fromRGB(24, 26, 34),
	BorderSizePixel = 0,
	Parent = pendingSlot,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 8) }),
	create("UIStroke", { Color = BRASS, Thickness = 1, Transparency = 0.2 }),
})

local pendingBody = create("Frame", {
	Name = "Body",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0, 24, 0, 14),
	BackgroundColor3 = Color3.fromRGB(190, 190, 190),
	BorderSizePixel = 0,
	Parent = pendingIcon,
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
})

local pendingTail = create("Frame", {
	Name = "Tail",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.82, 0, 0.5, 0),
	Size = UDim2.new(0, 12, 0, 12),
	Rotation = 45,
	BackgroundColor3 = Color3.fromRGB(190, 190, 190),
	BorderSizePixel = 0,
	Parent = pendingIcon,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 3) }),
})

create("Frame", {
	Name = "Eye",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.25, 0, 0.35, 0),
	Size = UDim2.new(0, 4, 0, 4),
	BackgroundColor3 = Color3.fromRGB(20, 22, 28),
	BorderSizePixel = 0,
	ZIndex = 2,
	Parent = pendingBody,
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
})

local pendingName = create("TextLabel", {
	Name = "Name",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 60, 0, 8),
	Size = UDim2.new(1, -68, 0, 18),
	Font = Enum.Font.GothamBlack,
	TextSize = 14,
	TextColor3 = TEXT_SOFT,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "Pending catch",
	Parent = pendingSlot,
})

local pendingMeta = create("TextLabel", {
	Name = "Meta",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 60, 0, 28),
	Size = UDim2.new(1, -68, 0, 14),
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = TEXT_MUTED,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "Tap to select, then tap a cell",
	Parent = pendingSlot,
})

local gridHolder = create("Frame", {
	Name = "Grid",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, GRID_TOP),
	Size = UDim2.new(0, GRID_AREA_WIDTH, 0, 188),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Parent = panel,
})

local rotateButton = create("TextButton", {
	Name = "Rotate",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 244),
	Size = UDim2.new(0, GRID_AREA_WIDTH, 0, ROTATE_BUTTON_HEIGHT),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = CREAM_AMBER,
	Text = "ROTATE  (R)",
	Parent = panel,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
})

local rotateStroke = create("UIStroke", {
	Color = BRASS,
	Thickness = 1.5,
	Transparency = 0.1,
	Parent = rotateButton,
})

local inspector = create("Frame", {
	Name = "Inspector",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 298),
	Size = UDim2.new(0, GRID_AREA_WIDTH, 0, INSPECTOR_HEIGHT),
	BackgroundColor3 = NOIR_BAR_BG,
	BorderSizePixel = 0,
	Parent = panel,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1, Transparency = 0.4 }),
})

local inspName = create("TextLabel", {
	Name = "Name",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 10, 0, 8),
	Size = UDim2.new(1, -84, 0, 20),
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextColor3 = TEXT_MUTED,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "Tap a fish to select",
	Parent = inspector,
})

local inspBadge = create("Frame", {
	Name = "RarityBadge",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 8),
	Size = UDim2.new(0, 70, 0, 18),
	BackgroundColor3 = Color3.fromRGB(200, 200, 200),
	BorderSizePixel = 0,
	Visible = false,
	Parent = inspector,
}, {
	create("UICorner", { CornerRadius = UDim.new(1, 0) }),
})

local inspBadgeLabel = create("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = Color3.fromRGB(20, 20, 24),
	Text = "COMMON",
	Parent = inspBadge,
})

local inspWeight = create("TextLabel", {
	Name = "Weight",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 10, 0, 32),
	Size = UDim2.new(1, -20, 0, 15),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = TEXT_SOFT,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Parent = inspector,
})

local inspSize = create("TextLabel", {
	Name = "Size",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 10, 0, 48),
	Size = UDim2.new(1, -20, 0, 15),
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = TEXT_SOFT,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Parent = inspector,
})

local inspPrice = create("TextLabel", {
	Name = "Price",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 10, 0, 70),
	Size = UDim2.new(1, -20, 0, 18),
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "",
	Parent = inspector,
})

local sellButton = create("TextButton", {
	Name = "Sell",
	Visible = false,
	Position = UDim2.new(0, 10, 0, 92),
	Size = UDim2.new(1, -20, 0, 32),
	BackgroundColor3 = GOLD,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = NOIR_SLATE,
	Text = "SELL",
	Parent = inspector,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.1 }),
})

local moveButton = create("TextButton", {
	Name = "Move",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 10, 1, -10),
	Size = UDim2.new(0.5, -14, 0, 36),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = CREAM_AMBER,
	Text = "MOVE",
	Parent = inspector,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.1 }),
})

local sellAllButton = create("TextButton", {
	Name = "SellAll",
	Visible = false,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 482),
	Size = UDim2.new(0, GRID_AREA_WIDTH, 0, 36),
	BackgroundColor3 = DANGER_RUST,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = CREAM_AMBER,
	Text = "SELL ALL",
	Parent = panel,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.25 }),
})

local discardButton = create("TextButton", {
	Name = "Discard",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -10, 1, -10),
	Size = UDim2.new(0.5, -14, 0, 36),
	BackgroundColor3 = DANGER_RUST,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = CREAM_AMBER,
	Text = "DISCARD",
	Parent = inspector,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.25 }),
})

------------------------------------------------------------------------
-- Client state
------------------------------------------------------------------------

inventory = {
	gridWidth = 6,
	gridHeight = 4,
	used = 0,
	maxCells = 24,
	fish = {},
	pending = nil,
	bombs = 0,
	poisons = 0,
}

local coolerMode = "inspect"
local coolerTab = "sell"
local marketStock = {}
local wantedBombSpeciesId = nil
local wantedBombSpeciesName = nil
local wantedPoisonSpeciesId = nil
local wantedPoisonSpeciesName = nil
local nextRotationAt = 0

local selectedUid: string? = nil
local heldRotated = false
local isMovingSelectedFish = false
local panelOpen = false
local hoveredCell: { x: number, y: number }? = nil
local pressedCell: { x: number, y: number }? = nil
local ghostFrame: Frame? = nil

local function getFishSize(fishId: string): (number, number)
	local cfg = FishConfig.Get(fishId)
	if not cfg then
		return 1, 1
	end
	return cfg.width, cfg.height
end

local function findFish(uid: any): any?
	if typeof(uid) ~= "string" then
		return nil
	end
	if inventory.pending and inventory.pending.uid == uid then
		return inventory.pending
	end
	for _, fish in ipairs(inventory.fish) do
		if fish.uid == uid then
			return fish
		end
	end
	return nil
end

local function pendingFish(): any?
	return inventory.pending
end

local function findFishAt(cellX: number, cellY: number): any?
	for _, fish in ipairs(inventory.fish) do
		local cfg = FishConfig.Get(fish.fishId)
		if cfg then
			for _, cell in ipairs(GridUtils.GetCells(fish.x, fish.y, cfg.width, cfg.height, fish.rotated)) do
				if cell.x == cellX and cell.y == cellY then
					return fish
				end
			end
		end
	end
	return nil
end

local function selectedFish(): any?
	return selectedUid and findFish(selectedUid) or nil
end

local function clearSelection()
	selectedUid = nil
	heldRotated = false
	isMovingSelectedFish = false
	hoveredCell = nil
	pressedCell = nil
	if ghostFrame and ghostFrame.Parent then
		ghostFrame.Visible = false
	end
end

local function buildOccupancy(): { [string]: string }
	return GridUtils.BuildOccupancy(inventory.fish, getFishSize)
end

-- Resolves the placement preview for a selected fish.
-- A swap is valid only when placing the pending catch, or when the pending slot is free.
local function resolvePreviewMode(subject: any, cfg: any, x: number, y: number, rotated: boolean): string
	local occupied = buildOccupancy()
	local mode = GridUtils.ResolvePlacement(x, y, cfg.width, cfg.height, rotated, inventory.gridWidth, inventory.gridHeight, occupied, subject.uid)
	if mode == "swap" then
		local isPending = inventory.pending ~= nil and subject.uid == inventory.pending.uid
		if not isPending and inventory.pending ~= nil then
			return "invalid"
		end
	end
	return mode
end

local function updateBarterCounts()
	barterCounts.Text = string.format("Bombs: %d    Poison: %d", inventory.bombs or 0, inventory.poisons or 0)
end

local function updateBarterWanted()
	if wantedBombSpeciesName and wantedBombSpeciesName ~= "" then
		barterWantedBomb.Text = "Bomb -- Wanted: 1x " .. wantedBombSpeciesName
	else
		barterWantedBomb.Text = "Bomb -- Wanted: 1x Rare fish"
	end
	if wantedPoisonSpeciesName and wantedPoisonSpeciesName ~= "" then
		barterWantedPoison.Text = "Poison -- Wanted: 1x " .. wantedPoisonSpeciesName
	else
		barterWantedPoison.Text = "Poison -- Wanted: 1x Rare fish"
	end
end

local function countMatchingFish(speciesId: string?): number
	if not speciesId then
		return 0
	end
	local count = 0
	for _, fish in ipairs(inventory.fish or {}) do
		if fish.fishId == speciesId then
			count += 1
		end
	end
	return count
end

local function clearPicker(picker: Frame)
	for _, child in ipairs(picker:GetChildren()) do
		if child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
end

local function populatePicker(picker: Frame, speciesId: string?, item: string)
	clearPicker(picker)
	if not speciesId then
		return
	end
	for _, fish in ipairs(inventory.fish or {}) do
		if fish.fishId == speciesId then
			local cfg = FishConfig.Get(fish.fishId)
			local sizeText = if cfg then string.format("%dx%d", cfg.width, cfg.height) else "?"
			local rarityName = fish.rarity or (cfg and cfg.rarity) or "Rare"
			local speciesName = if cfg then cfg.name else fish.fishId
			local btn = create("TextButton", {
				Name = "Pick",
				Size = UDim2.new(1, 0, 0, 34),
				BackgroundColor3 = NOIR_BAR_BG,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Font = Enum.Font.Gotham,
				TextSize = 11,
				TextColor3 = TEXT_SOFT,
				Text = string.format("%s (%s) • %.2f kg • %s", speciesName, rarityName, tonumber(fish.weight) or 0, sizeText),
				Parent = picker,
			}, {
				create("UICorner", { CornerRadius = UDim.new(0, 4) }),
			})
			btn.MouseEnter:Connect(function()
				btn.BackgroundColor3 = NOIR_CHARCOAL
			end)
			btn.MouseLeave:Connect(function()
				btn.BackgroundColor3 = NOIR_BAR_BG
			end)
			btn.Activated:Connect(function()
				btn.BackgroundColor3 = BRASS
				BarterRequest:FireServer({ item = item, uid = fish.uid })
				picker.Visible = false
			end)
		end
	end
end

local function updateBarterTradeUI()
	local bombCount = countMatchingFish(wantedBombSpeciesId)
	local poisonCount = countMatchingFish(wantedPoisonSpeciesId)
	bombCountLabel.Text = string.format("You have %d / 1", bombCount)
	poisonCountLabel.Text = string.format("You have %d / 1", poisonCount)
	if bombCount <= 0 then
		bombButton.BackgroundColor3 = NOIR_BAR_BG
		bombButton.TextColor3 = TEXT_MUTED
		bombButton.AutoButtonColor = false
		bombCountLabel.Text = bombCountLabel.Text .. "  (Check Pasar Ikan or keep fishing)"
	else
		bombButton.BackgroundColor3 = NOIR_CHARCOAL
		bombButton.TextColor3 = CREAM_AMBER
		bombButton.AutoButtonColor = true
	end
	if poisonCount <= 0 then
		poisonButton.BackgroundColor3 = NOIR_BAR_BG
		poisonButton.TextColor3 = TEXT_MUTED
		poisonButton.AutoButtonColor = false
		poisonCountLabel.Text = poisonCountLabel.Text .. "  (Check Pasar Ikan or keep fishing)"
	else
		poisonButton.BackgroundColor3 = NOIR_CHARCOAL
		poisonButton.TextColor3 = CREAM_AMBER
		poisonButton.AutoButtonColor = true
	end
end

local function updateBarterCountdown()
	if not barterModal.Visible then
		return
	end
	local remaining = math.max(0, math.floor((nextRotationAt or 0) - Workspace:GetServerTimeNow()))
	-- fallback if server time unavailable
	if remaining == 0 and nextRotationAt > 0 then
		-- keep last value
	end
	local mins = math.floor(remaining / 60)
	local secs = remaining % 60
	barterRefresh.Text = string.format("Refreshes in %02d:%02d", mins, secs)
end

local function renderMarketStock()
	for _, child in ipairs(buyScroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	for _, entry in ipairs(marketStock) do
		local row = create("Frame", {
			Name = "StockRow",
			Size = UDim2.new(1, 0, 0, 58),
			BackgroundColor3 = NOIR_CHARCOAL,
			BorderSizePixel = 0,
			Parent = buyScroll,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0, 6) }),
			create("UIStroke", { Color = BRASS, Thickness = 1, Transparency = 0.2 }),
		})
		create("TextLabel", {
			Name = "Name",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 8, 0, 6),
			Size = UDim2.new(1, -90, 0, 16),
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextColor3 = CREAM_AMBER,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = tostring(entry.name or entry.fishId),
			Parent = row,
		})
		create("TextLabel", {
			Name = "Meta",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 8, 0, 24),
			Size = UDim2.new(1, -90, 0, 14),
			Font = Enum.Font.Gotham,
			TextSize = 11,
			TextColor3 = TEXT_SOFT,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.format("%s  •  %.2f kg", tostring(entry.rarity or ""), tonumber(entry.weight) or 0),
			Parent = row,
		})
		create("TextLabel", {
			Name = "Price",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 8, 0, 40),
			Size = UDim2.new(1, -90, 0, 14),
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextColor3 = GOLD,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.format("RM %d", tonumber(entry.buyPrice) or 0),
			Parent = row,
		})
		local buyBtn = create("TextButton", {
			Name = "Buy",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.new(0, 72, 0, 34),
			BackgroundColor3 = TEAL,
			BorderSizePixel = 0,
			AutoButtonColor = true,
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextColor3 = CREAM_AMBER,
			Text = "BUY",
			Parent = row,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0, 6) }),
		})
		buyBtn.Activated:Connect(function()
			BuyMarketFishRequest:FireServer({ id = entry.id })
		end)
	end
	if #marketStock == 0 then
		local empty = create("TextLabel", {
			Name = "Empty",
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextColor3 = TEXT_MUTED,
			Text = "No fish for sale.",
			Parent = buyScroll,
		})
	end
end

local function setCoolerTab(tab: string)
	coolerTab = tab
	local isBuy = (tab == "buy")
	buyFrame.Visible = isBuy
	-- show/hide cooler controls
	gridHolder.Visible = not isBuy
	rotateButton.Visible = not isBuy
	inspector.Visible = not isBuy
	pendingSlot.Visible = (not isBuy) and (inventory.pending ~= nil)
	sellAllButton.Visible = (not isBuy) and (coolerMode == "sell")
	sellButton.Visible = (not isBuy) and (coolerMode == "sell")
	if isBuy then
		renderMarketStock()
	end
	-- tab styles
	tabSell.BackgroundColor3 = if not isBuy then NOIR_CHARCOAL else NOIR_BAR_BG
	tabSell.TextColor3 = if not isBuy then CREAM_AMBER else TEXT_MUTED
	tabBuy.BackgroundColor3 = if isBuy then NOIR_CHARCOAL else NOIR_BAR_BG
	tabBuy.TextColor3 = if isBuy then CREAM_AMBER else TEXT_MUTED
end

local function updateHud()
	coolerButton.Text = string.format("COOLER\n%d/%d", inventory.used, inventory.maxCells)
	panelCount.Text = string.format("%d / %d cells", inventory.used, inventory.maxCells)
	sellAllButton.BackgroundColor3 = if #inventory.fish > 0 then DANGER_RUST else NOIR_CHARCOAL
	sellAllButton.TextColor3 = if #inventory.fish > 0 then CREAM_AMBER else DISABLED_TEXT
end

local function setRotateEnabled(enabled: boolean)
	rotateButton.BackgroundColor3 = if enabled then NOIR_CHARCOAL else NOIR_BAR_BG
	rotateButton.TextColor3 = if enabled then CREAM_AMBER else DISABLED_TEXT
	rotateStroke.Transparency = if enabled then 0.1 else 0.55
end

local function setDiscardEnabled(enabled: boolean)
	discardButton.BackgroundColor3 = if enabled then DANGER_RUST else NOIR_CHARCOAL
	discardButton.TextColor3 = if enabled then CREAM_AMBER else DISABLED_TEXT
end

local function setMoveEnabled(enabled: boolean)
	moveButton.BackgroundColor3 = if enabled then TEAL else NOIR_CHARCOAL
	moveButton.TextColor3 = if enabled then CREAM_AMBER else DISABLED_TEXT
end

local function setSellEnabled(enabled: boolean)
	sellButton.BackgroundColor3 = if enabled then GOLD else NOIR_CHARCOAL
	sellButton.TextColor3 = if enabled then NOIR_SLATE else DISABLED_TEXT
end

local function updateInspector()
	local fish = selectedFish()
	local cfg = fish and FishConfig.Get(fish.fishId) or nil
	if not (fish and cfg) then
		inspName.Text = "Tap a fish to select"
		inspName.TextColor3 = TEXT_MUTED
		inspBadge.Visible = false
		inspWeight.Text = ""
		inspSize.Text = ""
		inspPrice.Text = ""
		setRotateEnabled(false)
		setDiscardEnabled(false)
		setMoveEnabled(false)
		setSellEnabled(false)
		return
	end

	local mutatedPrefix = if fish.isMutated == true then "[Mutated] " else ""
	inspName.Text = mutatedPrefix .. cfg.name
	inspName.TextColor3 = CREAM_AMBER

	local rarityName = fish.rarity or cfg.rarity
	local rarityInfo = FishConfig.RARITIES[rarityName]
	inspBadge.Visible = true
	inspBadge.BackgroundColor3 = (rarityInfo and rarityInfo.color) or Color3.fromRGB(200, 200, 200)
	inspBadgeLabel.Text = string.upper(rarityName)
	inspBadge.Size = UDim2.new(0, #rarityName * 8 + 18, 0, 18)

	inspWeight.Text = string.format("Weight  %.2f kg", tonumber(fish.weight) or 0)
	local width, height = GridUtils.GetRotatedSize(cfg.width, cfg.height, heldRotated)
	inspSize.Text = string.format("Size  %dx%d%s", width, height, if heldRotated then "  (rotated)" else "")
	inspPrice.Text = string.format("Base price  RM %d", math.floor((tonumber(fish.basePrice) or cfg.value) + 0.5))

	local isPendingSelected = fish and inventory.pending and fish.uid == inventory.pending.uid
	setRotateEnabled(isPendingSelected or isMovingSelectedFish)
	setDiscardEnabled(true)
	setMoveEnabled(fish ~= nil and not isPendingSelected)
	setSellEnabled(fish ~= nil and not isPendingSelected)
end

local function getCellSize(): number
	local gridWidth = math.max(inventory.gridWidth, 1)
	local size = math.floor((GRID_AREA_WIDTH - GRID_GAP * (gridWidth - 1)) / gridWidth)
	return math.clamp(size, MIN_CELL_SIZE, MAX_CELL_SIZE)
end

local function tabBarVisible(): boolean
	return tabBar.Visible
end

local function getGridTop(): number
	local base = if pendingSlot.Visible then 104 else 40
	if tabBar.Visible then
		base += 44
	end
	return base
end

local refresh: () -> ()

local updateGhostPreview: (number?, number?) -> ()

local function onCellActivated(cellX: number, cellY: number)
	if not panelOpen then
		return
	end

	local selected = selectedFish()
	if not selected then
		local fish = findFishAt(cellX, cellY)
		if fish then
			selectedUid = fish.uid
			heldRotated = fish.rotated == true
			isMovingSelectedFish = false
			hoveredCell = nil
			if ghostFrame and ghostFrame.Parent then
				ghostFrame.Visible = false
			end
			refresh()
		end
		return
	end

	local suid = selected.uid
	local srotated = selected.rotated == true
	local owner = findFishAt(cellX, cellY)

	local isPendingSelected = inventory.pending and suid == inventory.pending.uid
	local canPlaceNow = isPendingSelected or isMovingSelectedFish

	if not canPlaceNow then
		-- Inspect mode: tapping the selected fish again (without rotating first) cancels.
		if owner and owner.uid == suid and heldRotated == srotated then
			clearSelection()
			refresh()
			return
		end
		-- Inspect mode: selecting another placed fish does not move anything.
		if owner then
			selectedUid = owner.uid
			heldRotated = owner.rotated == true
			isMovingSelectedFish = false
			hoveredCell = nil
			if ghostFrame and ghostFrame.Parent then
				ghostFrame.Visible = false
			end
			refresh()
		end
		return
	end

	local cfg = FishConfig.Get(selected.fishId)
	if not cfg then
		clearSelection()
		refresh()
		return
	end

	local mode = resolvePreviewMode(selected, cfg, cellX, cellY, heldRotated)
	if mode == "invalid" then
		return
	end

	if inventory.pending and suid == inventory.pending.uid then
		PlacePendingFish:FireServer({ x = cellX, y = cellY, rotated = heldRotated })
	else
		MoveFish:FireServer({ uid = suid, x = cellX, y = cellY, rotated = heldRotated })
	end
	isMovingSelectedFish = false
	pressedCell = nil
	-- Clear the ghost preview immediately; defer the grid rebuild so we do not
	-- destroy the clicked cell button mid-gesture. The server's InventorySync
	-- will re-render the grid (and clear the pending banner) on arrival.
	if ghostFrame and ghostFrame.Parent then
		ghostFrame.Visible = false
	end
	task.defer(function()
		clearSelection()
		refresh()
	end)
end

local function previewCellCoords(): (number?, number?)
	local pc = hoveredCell or pressedCell
	if not pc then
		return nil, nil
	end
	return pc.x, pc.y
end

local function renderGrid()
	local preservedGhost = ghostFrame
	if preservedGhost and preservedGhost.Parent == gridHolder then
		preservedGhost.Parent = nil
	end
	for _, child in ipairs(gridHolder:GetChildren()) do
		child:Destroy()
	end
	if preservedGhost then
		preservedGhost.Parent = gridHolder
		ghostFrame = preservedGhost
	else
		ghostFrame = nil
	end

	local gridTop = getGridTop()
	local gridWidth = math.max(inventory.gridWidth, 1)
	local gridHeight = math.max(inventory.gridHeight, 1)
	local cellSize = getCellSize()
	local step = cellSize + GRID_GAP
	local totalWidth = gridWidth * cellSize + (gridWidth - 1) * GRID_GAP
	local totalHeight = gridHeight * cellSize + (gridHeight - 1) * GRID_GAP

	if pendingSlot.Visible then
		pendingSlot.Position = UDim2.new(0.5, 0, 0, (if tabBar.Visible then 44 + 44 else 44))
	end
	gridHolder.Position = UDim2.new(0.5, 0, 0, gridTop)
	gridHolder.Size = UDim2.new(0, totalWidth, 0, totalHeight)

	-- Keep ROTATE and the inspector just under the grid.
	local gridBottom = gridTop + totalHeight
	rotateButton.Position = UDim2.new(0.5, 0, 0, gridBottom + 8)
	inspector.Position = UDim2.new(0.5, 0, 0, gridBottom + 8 + ROTATE_BUTTON_HEIGHT + 8)

	-- SELL ALL sits cleanly below the inspector box in the vertical flow.
	sellAllButton.Position = UDim2.new(0.5, 0, 0, gridBottom + 8 + ROTATE_BUTTON_HEIGHT + 8 + INSPECTOR_HEIGHT + 10)

	local function cellSizeOf(fishId: string): (number, number)
		return getFishSize(fishId)
	end
	local occupied = GridUtils.BuildOccupancy(inventory.fish, cellSizeOf)

	-- Which fish owns each cell (for click selection).
	local ownerByCell: { [string]: any } = {}
	for _, fish in ipairs(inventory.fish) do
		local cfg = FishConfig.Get(fish.fishId)
		if cfg then
			for _, cell in ipairs(GridUtils.GetCells(fish.x, fish.y, cfg.width, cfg.height, fish.rotated == true)) do
				ownerByCell[GridUtils.CellKey(cell.x, cell.y)] = fish
			end
		end
	end

	local selected = selectedFish()
	local selectedCfg = selected and FishConfig.Get(selected.fishId) or nil

	-- Calm grid: every empty cell stays neutral dark slate.
	for cy = 0, gridHeight - 1 do
		for cx = 0, gridWidth - 1 do
			local cellX, cellY = cx, cy
			local owner = ownerByCell[GridUtils.CellKey(cellX, cellY)]

			local backgroundColor = NOIR_BAR_BG
			local strokeColor = CELL_STROKE
			local strokeThickness = 1
			local strokeTransparency = 0.25

			if owner and selected and owner.uid == selected.uid then
				if isMovingSelectedFish then
					strokeColor = TEXT_MUTED
					strokeThickness = 1
					strokeTransparency = 0.45
					backgroundColor = NOIR_BAR_BG
				else
					-- selected fish cells get a clear cream-amber highlight on the underlying grid
					strokeColor = CREAM_AMBER
					strokeThickness = 2
					strokeTransparency = 0
					backgroundColor = CREAM_AMBER:Lerp(NOIR_BAR_BG, 0.88)
				end
			end

			local cellButton = create("TextButton", {
				Name = string.format("Cell_%d_%d", cellX, cellY),
				Position = UDim2.new(0, cellX * step, 0, cellY * step),
				Size = UDim2.new(0, cellSize, 0, cellSize),
				BackgroundColor3 = backgroundColor,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				Active = true,
				Parent = gridHolder,
			}, {
				create("UICorner", { CornerRadius = UDim.new(0, 4) }),
				create("UIStroke", { Color = strokeColor, Thickness = strokeThickness, Transparency = strokeTransparency }),
			})

			cellButton.Activated:Connect(function()
				onCellActivated(cellX, cellY)
			end)
			cellButton.MouseButton1Down:Connect(function()
				pressedCell = { x = cellX, y = cellY }
				updateGhostPreview(cellX, cellY)
			end)
		end
	end

	-- Single continuous spanning tile for each placed fish, overlaid on the grid.
	for _, fish in ipairs(inventory.fish) do
		local cfg = FishConfig.Get(fish.fishId)
		if not cfg then
			continue
		end
		local w, h = GridUtils.GetRotatedSize(cfg.width, cfg.height, fish.rotated == true)
		local tileWidth = w * cellSize + (w - 1) * GRID_GAP
		local tileHeight = h * cellSize + (h - 1) * GRID_GAP
		local rarityName = fish.rarity or cfg.rarity
		local rarityInfo = FishConfig.RARITIES[rarityName]
		local rarityColor = (rarityInfo and rarityInfo.color) or BRASS
		local isSelected = (selected and selected.uid == fish.uid)
		local isMovingThis = isSelected and isMovingSelectedFish
		local border = rarityColor
		local borderThickness = 1.5
		local borderTransparency = 0.05
		local bgTransparency = 0.08
		local tileColor = cfg.color
		if isSelected then
			if isMovingThis then
				border = TEXT_MUTED
				borderThickness = 1.5
				borderTransparency = 0.35
				bgTransparency = 0.45
				tileColor = cfg.color
			else
				border = CREAM_AMBER
				borderThickness = 3
				borderTransparency = 0
				bgTransparency = 0.04
				tileColor = cfg.color:Lerp(CREAM_AMBER, 0.18)
			end
		end

		local tile = create("Frame", {
			Name = "FishTile_" .. fish.uid,
			Position = UDim2.new(0, fish.x * step, 0, fish.y * step),
			Size = UDim2.new(0, tileWidth, 0, tileHeight),
			BackgroundColor3 = tileColor,
			BackgroundTransparency = bgTransparency,
			BorderSizePixel = 0,
			ZIndex = 4,
			Active = false,
			Parent = gridHolder,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0, 6) }),
			create("UIStroke", { Color = border, Thickness = borderThickness, Transparency = borderTransparency }),
		})

		-- Fish silhouette centered in the tile.
		local iconSize = math.max(14, math.floor(math.min(tileWidth, tileHeight) * 0.42))
		local body = create("Frame", {
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.42, 0),
			Size = UDim2.new(0, iconSize, 0, math.max(8, math.floor(iconSize * 0.58))),
			BackgroundColor3 = cfg.color,
			BorderSizePixel = 0,
			Rotation = if fish.rotated == true then 90 else 0,
			ZIndex = 5,
			Parent = tile,
		}, {
			create("UICorner", { CornerRadius = UDim.new(1, 0) }),
			create("UIStroke", { Color = Color3.fromRGB(20, 22, 28), Thickness = 1, Transparency = 0.35 }),
		})
		create("Frame", {
			Name = "Tail",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.floor(iconSize * 0.7), 0.42, 0),
			Size = UDim2.new(0, math.max(6, math.floor(iconSize * 0.45)), 0, math.max(6, math.floor(iconSize * 0.45))),
			BackgroundColor3 = cfg.color,
			BorderSizePixel = 0,
			Rotation = 45 + (if fish.rotated == true then 90 else 0),
			ZIndex = 5,
			Parent = tile,
		}, {
			create("UICorner", { CornerRadius = UDim.new(0, 3) }),
		})
		create("Frame", {
			Name = "Eye",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, -math.floor(iconSize * 0.2), 0.42, -math.floor(iconSize * 0.12)),
			Size = UDim2.new(0, math.max(3, math.floor(iconSize * 0.18)), 0, math.max(3, math.floor(iconSize * 0.18))),
			BackgroundColor3 = Color3.fromRGB(20, 22, 28),
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = body,
		}, {
			create("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})

		create("TextLabel", {
			Name = "FishName",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 4, 1, -26),
			Size = UDim2.new(1, -8, 0, 12),
			Font = Enum.Font.GothamBold,
			TextSize = 10,
			TextColor3 = CREAM_AMBER,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = cfg.shortName or cfg.name,
			ZIndex = 5,
			Parent = tile,
		})
		create("TextLabel", {
			Name = "FishWeight",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 4, 1, -14),
			Size = UDim2.new(1, -8, 0, 11),
			Font = Enum.Font.Gotham,
			TextSize = 9,
			TextColor3 = TEXT_SOFT,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = string.format("%.1fkg", tonumber(fish.weight) or 0),
			ZIndex = 5,
			Parent = tile,
		})
	end

	-- Keep ghost in sync with current hover state without rebuilding cells.
	updateGhostPreview()
end


local function updatePendingSlot()
	local pending = inventory.pending
	pendingSlot.Visible = pending ~= nil
	if not pending then
		return
	end
	local cfg = FishConfig.Get(pending.fishId)
	if not cfg then
		return
	end
	pendingBody.BackgroundColor3 = cfg.color
	pendingTail.BackgroundColor3 = cfg.color
	pendingName.Text = cfg.name

	-- Rotate the pending slot silhouette + dimensions when this fish is selected and rotated.
	local isPendingSelected = (selectedUid == pending.uid)
	local rotatedNow = isPendingSelected and heldRotated or false
	local width, height = GridUtils.GetRotatedSize(cfg.width, cfg.height, rotatedNow)
	pendingIcon.Rotation = if rotatedNow then 90 else 0
	pendingMeta.Text = string.format("%s  •  %.2f kg  •  %dx%d", cfg.shortName or cfg.name, tonumber(pending.weight) or 0, width, height)

	local rarityName = pending.rarity or cfg.rarity
	local rarityInfo = FishConfig.RARITIES[rarityName]
	local stroke = pendingSlot:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = (rarityInfo and rarityInfo.color) or BRASS
	end
	pendingIcon:FindFirstChildOfClass("UIStroke").Color = (rarityInfo and rarityInfo.color) or BRASS
end

local function ghostSubject(): (any?, any?, boolean)
	local selected = selectedFish()
	local selectedCfg = selected and FishConfig.Get(selected.fishId) or nil
	if selected and selectedCfg then
		local isPendingSelected = inventory.pending and inventory.pending.uid == selected.uid
		if isPendingSelected or isMovingSelectedFish then
			return selected, selectedCfg, heldRotated
		end
	end
	return nil, nil, false
end

local function createGhostFrame(pcx: number, pcy: number): any
	local subject, subjectCfg, rotated = ghostSubject()
	local gridWidth = math.max(inventory.gridWidth, 1)
	local gridHeight = math.max(inventory.gridHeight, 1)
	local cellSize = getCellSize()
	local step = cellSize + GRID_GAP
	local mode = "invalid"
	local gw, gh = 1, 1
	if subject and subjectCfg then
		mode = resolvePreviewMode(subject, subjectCfg, pcx, pcy, rotated)
		gw, gh = GridUtils.GetRotatedSize(subjectCfg.width, subjectCfg.height, rotated)
	end
	local ghostWidth = gw * cellSize + (gw - 1) * GRID_GAP
	local ghostHeight = gh * cellSize + (gh - 1) * GRID_GAP
	local ghostColor = if mode == "invalid" then DANGER_RUST elseif mode == "swap" then GOLD else TEAL
	local ghost = create("Frame", {
		Name = "GhostPreview",
		Position = UDim2.new(0, pcx * step, 0, pcy * step),
		Size = UDim2.new(0, ghostWidth, 0, ghostHeight),
		BackgroundColor3 = ghostColor,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 7,
		Active = false,
		Parent = gridHolder,
	}, {
		create("UICorner", { CornerRadius = UDim.new(0, 6) }),
		create("UIStroke", { Color = ghostColor, Thickness = 2, Transparency = 0.1 }),
	})
	local gIconSize = math.max(12, math.floor(math.min(ghostWidth, ghostHeight) * 0.4))
	create("Frame", {
		Name = "GhostBody",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, gIconSize, 0, math.max(8, math.floor(gIconSize * 0.58))),
		BackgroundColor3 = ghostColor,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Rotation = if rotated then 90 else 0,
		ZIndex = 8,
		Parent = ghost,
	}, {
		create("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
	create("TextLabel", {
		Name = "GhostSize",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.new(1, -4, 0, 12),
		Font = Enum.Font.GothamBold,
		TextSize = 9,
		TextColor3 = CREAM_AMBER,
		TextXAlignment = Enum.TextXAlignment.Center,
		Text = if mode == "swap" then "SWAP" else string.format("%dx%d", gw, gh),
		ZIndex = 8,
		Parent = ghost,
	})
	ghostFrame = ghost
	return ghost
end

updateGhostPreview = function(x: number?, y: number?)
	if not panelOpen then
		return
	end
	local subject, subjectCfg, rotated = ghostSubject()
	local pcx, pcy
	if x ~= nil and y ~= nil then
		pcx, pcy = x, y
	else
		pcx, pcy = previewCellCoords()
	end
	if not (subject and subjectCfg) then
		if ghostFrame and ghostFrame.Parent then
			ghostFrame.Visible = false
		end
		return
	end
	if pcx == nil or pcy == nil then
		if ghostFrame and ghostFrame.Parent then
			ghostFrame.Visible = false
		end
		return
	end
	if not (ghostFrame and ghostFrame.Parent) then
		createGhostFrame(pcx, pcy)
		return
	end
	local gridWidth = math.max(inventory.gridWidth, 1)
	local gridHeight = math.max(inventory.gridHeight, 1)
	local cellSize = getCellSize()
	local step = cellSize + GRID_GAP
	local mode = resolvePreviewMode(subject, subjectCfg, pcx, pcy, rotated)
	local gw, gh = GridUtils.GetRotatedSize(subjectCfg.width, subjectCfg.height, rotated)
	local ghostWidth = gw * cellSize + (gw - 1) * GRID_GAP
	local ghostHeight = gh * cellSize + (gh - 1) * GRID_GAP
	local ghostColor = if mode == "invalid" then DANGER_RUST elseif mode == "swap" then GOLD else TEAL
	ghostFrame.Position = UDim2.new(0, pcx * step, 0, pcy * step)
	ghostFrame.Size = UDim2.new(0, ghostWidth, 0, ghostHeight)
	ghostFrame.BackgroundColor3 = ghostColor
	ghostFrame.ZIndex = 7
	ghostFrame.Visible = true
	local stroke = ghostFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = ghostColor
	end
	local body = ghostFrame:FindFirstChild("GhostBody")
	if body then
		body.BackgroundColor3 = ghostColor
		body.Rotation = if rotated then 90 else 0
	end
	local sizeLabel = ghostFrame:FindFirstChild("GhostSize")
	if sizeLabel then
		sizeLabel.Text = if mode == "swap" then "SWAP" else string.format("%dx%d", gw, gh)
	end
end

local function updateHoverFromCursor()
	if not panelOpen then
		return
	end
	local subject = ghostSubject()
	if not subject then
		if ghostFrame and ghostFrame.Parent then
			ghostFrame.Visible = false
		end
		return
	end
	if not (gridHolder and gridHolder.Parent) then
		return
	end
	local mouseLoc = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	local pos = mouseLoc - inset
	local rel = pos - gridHolder.AbsolutePosition
	local cellSize = getCellSize()
	local step = cellSize + GRID_GAP
	local cols = math.max(inventory.gridWidth, 1)
	local rows = math.max(inventory.gridHeight, 1)
	local cx = math.floor(rel.X / step)
	local cy = math.floor(rel.Y / step)
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows then
		hoveredCell = nil
		if ghostFrame and ghostFrame.Parent then
			ghostFrame.Visible = false
		end
		return
	end
	if not hoveredCell or hoveredCell.x ~= cx or hoveredCell.y ~= cy then
		hoveredCell = { x = cx, y = cy }
		updateGhostPreview(cx, cy)
	end
end

refresh = function()
	updateHud()
	updatePendingSlot()
	renderGrid()
	updateInspector()
end

local function updatePanelScale()
	local camera = Workspace.CurrentCamera
	local viewportHeight = (camera and camera.ViewportSize.Y) or 720
	local available = viewportHeight - 40
	local scale = math.clamp(available / MAX_PANEL_HEIGHT, PANEL_SCALE_MIN, 1)
	local uiScale = panel:FindFirstChildOfClass("UIScale")
	if uiScale then
		uiScale.Scale = scale
	end
end

local function setPanelOpen(open: boolean, mode: string?)
	panelOpen = open
	panel.Visible = open
	playerGui:SetAttribute("CoolerOpen", open)
		if open then
		coolerMode = mode or "inspect"
		coolerTab = "sell"
		panelTitle.Text = if coolerMode == "sell" then "PASAR IKAN" else "COOLER"
		if inventory.pending and selectedUid == nil then
			selectedUid = inventory.pending.uid
			heldRotated = false
			isMovingSelectedFish = false
		end
		updatePanelScale()
		tabBar.Visible = (coolerMode == "sell")
		sellButton.Visible = (coolerMode == "sell")
		sellAllButton.Visible = (coolerMode == "sell")
		buyFrame.Visible = false
		gridHolder.Visible = true
		rotateButton.Visible = true
		inspector.Visible = true
		pendingSlot.Visible = inventory.pending ~= nil
		setCoolerTab("sell")
		refresh()
	else
		coolerMode = "inspect"
		coolerTab = "sell"
		tabBar.Visible = false
		buyFrame.Visible = false
		sellButton.Visible = false
		sellAllButton.Visible = false
		clearSelection()
	end
end

playerGui:GetAttributeChangedSignal("OpenCoolerRequest"):Connect(function()
	setPanelOpen(true)
	updatePanelScale()
end)

local function onViewportChanged()
	updatePanelScale()
	if panelOpen then
		refresh()
	end
end

local cam = Workspace.CurrentCamera
if cam then
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(onViewportChanged)
end

local function rotateSelected()
	local selected = selectedFish()
	if not selected then
		return
	end
	local isPendingSelected = inventory.pending and selected.uid == inventory.pending.uid
	if not (isPendingSelected or isMovingSelectedFish) then
		return
	end
	heldRotated = not heldRotated
	refresh()
	local pcx, pcy = previewCellCoords()
	if pcx ~= nil and pcy ~= nil then
		updateGhostPreview(pcx, pcy)
	else
		updateGhostPreview()
	end
end

local function discardSelected()
	local selected = selectedFish()
	if not selected then
		return
	end
	if inventory.pending and selected.uid == inventory.pending.uid then
		ReleasePendingFish:FireServer({})
	else
		DiscardFish:FireServer({ uid = selected.uid })
	end
	clearSelection()
	refresh()
end

pendingSlot.Activated:Connect(function()
	if not inventory.pending then
		return
	end
	if selectedUid == inventory.pending.uid then
		clearSelection()
	else
		selectedUid = inventory.pending.uid
		heldRotated = false
		isMovingSelectedFish = false
	end
	refresh()
end)

coolerButton.Activated:Connect(function()
	setPanelOpen(not panelOpen)
end)

closeButton.Activated:Connect(function()
	setPanelOpen(false)
end)

rotateButton.Activated:Connect(rotateSelected)

discardButton.Activated:Connect(function()
	isMovingSelectedFish = false
	hoveredCell = nil
	if ghostFrame and ghostFrame.Parent then
		ghostFrame.Visible = false
	end
	discardSelected()
end)

moveButton.Activated:Connect(function()
	local fish = selectedFish()
	if not fish then
		return
	end
	if inventory.pending and fish.uid == inventory.pending.uid then
		return
	end
	isMovingSelectedFish = true
	hoveredCell = nil
	refresh()
	updateHoverFromCursor()
end)

sellButton.Activated:Connect(function()
	local fish = selectedFish()
	if not fish then
		return
	end
	if inventory.pending and fish.uid == inventory.pending.uid then
		return
	end
	SellFishRequest:FireServer({ uid = fish.uid, marketId = "Stall" })
end)

sellAllButton.Activated:Connect(function()
	if #inventory.fish == 0 then
		return
	end
	SellFishRequest:FireServer({ uid = "ALL", marketId = "Stall" })
end)

barterClose.Activated:Connect(function()
	barterModal.Visible = false
	bombPicker.Visible = false
	poisonPicker.Visible = false
	playerGui:SetAttribute("BarterOpen", false)
end)

bombButton.Activated:Connect(function()
	if countMatchingFish(wantedBombSpeciesId) <= 0 then
		return
	end
	poisonPicker.Visible = false
	populatePicker(bombPicker, wantedBombSpeciesId, "Bomb")
	bombPicker.Visible = not bombPicker.Visible
end)

poisonButton.Activated:Connect(function()
	if countMatchingFish(wantedPoisonSpeciesId) <= 0 then
		return
	end
	bombPicker.Visible = false
	populatePicker(poisonPicker, wantedPoisonSpeciesId, "Poison")
	poisonPicker.Visible = not poisonPicker.Visible
end)

tabSell.Activated:Connect(function()
	setCoolerTab("sell")
	refresh()
end)

tabBuy.Activated:Connect(function()
	setCoolerTab("buy")
end)

gridHolder.MouseLeave:Connect(function()
	hoveredCell = nil
	updateGhostPreview()
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		updateHoverFromCursor()
	end
end)

local function isNearStall(stallName: string, maxDist: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local stall = Workspace:FindFirstChild(stallName)
	if not (root and root:IsA("BasePart") and stall and stall:IsA("BasePart")) then
		-- Can't determine distance; don't auto-close.
		return true
	end
	return (root.Position - stall.Position).Magnitude <= maxDist
end

RunService.RenderStepped:Connect(function()
	if panelOpen then
		updateHoverFromCursor()
		if coolerMode == "sell" and not isNearStall("PasarIkan", 22) then
			setPanelOpen(false)
		end
	end
	if barterModal.Visible then
		if not isNearStall("BlackMarketNPC", 22) then
			barterModal.Visible = false
			bombPicker.Visible = false
			poisonPicker.Visible = false
			playerGui:SetAttribute("BarterOpen", false)
		else
			updateBarterCountdown()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.One then
		setActiveSlot(1)
	elseif input.KeyCode == Enum.KeyCode.Two then
		setActiveSlot(2)
	elseif input.KeyCode == Enum.KeyCode.Three then
		setActiveSlot(3)
	elseif input.KeyCode == Enum.KeyCode.B then
		setPanelOpen(not panelOpen)
	elseif panelOpen and input.KeyCode == Enum.KeyCode.R then
		rotateSelected()
	elseif panelOpen and input.KeyCode == Enum.KeyCode.Escape then
		setPanelOpen(false)
	end
end)

------------------------------------------------------------------------
-- Toast feedback (for example a full cooler when buying at Pasar Ikan)
------------------------------------------------------------------------
local toastToken = 0
local toastFrame = create("Frame", {
	Name = "Toast",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 64),
	Size = UDim2.new(0, 316, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = NOIR_CHARCOAL,
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 20,
	Parent = screenGui,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 6) }),
	create("UIStroke", { Name = "Accent", Color = DANGER_RUST, Thickness = 1.5, Transparency = 0.05 }),
	create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
})

local toastLabel = create("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = CREAM_AMBER,
	TextWrapped = true,
	Text = "",
	ZIndex = 21,
	Parent = toastFrame,
})

local function showToast(message: string, accent: Color3, duration: number?)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = message
	local stroke = toastFrame:FindFirstChild("Accent")
	if stroke then
		stroke.Color = accent
	end
	toastFrame.Visible = true
	task.delay(duration or 2.4, function()
		if toastToken == token then
			toastFrame.Visible = false
		end
	end)
end

------------------------------------------------------------------------
-- Server events
------------------------------------------------------------------------

InventorySync.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local gridWidth = tonumber(payload.gridWidth) or 0
	local gridHeight = tonumber(payload.gridHeight) or 0
	if gridWidth <= 0 or gridHeight <= 0 then
		return
	end

	inventory.gridWidth = math.floor(gridWidth)
	inventory.gridHeight = math.floor(gridHeight)
	inventory.maxCells = tonumber(payload.maxCells) or (inventory.gridWidth * inventory.gridHeight)
	inventory.used = tonumber(payload.used) or 0

	local fishList = {}
	if typeof(payload.fish) == "table" then
		for _, entry in ipairs(payload.fish) do
			if typeof(entry) == "table" and typeof(entry.uid) == "string" and typeof(entry.fishId) == "string" then
				table.insert(fishList, {
					uid = entry.uid,
					fishId = entry.fishId,
					weight = tonumber(entry.weight) or 0,
					rarity = if typeof(entry.rarity) == "string" then entry.rarity else nil,
					zoneId = if typeof(entry.zoneId) == "string" then entry.zoneId else "",
					basePrice = tonumber(entry.basePrice) or 0,
					x = math.floor(tonumber(entry.x) or 0),
					y = math.floor(tonumber(entry.y) or 0),
					rotated = entry.rotated == true,
					isMutated = entry.isMutated == true,
				})
			end
		end
	end
	inventory.fish = fishList

	local pendingData = nil
	if typeof(payload.pending) == "table" and typeof(payload.pending.uid) == "string" and typeof(payload.pending.fishId) == "string" then
		pendingData = {
			uid = payload.pending.uid,
			fishId = payload.pending.fishId,
			weight = tonumber(payload.pending.weight) or 0,
			rarity = if typeof(payload.pending.rarity) == "string" then payload.pending.rarity else nil,
			zoneId = if typeof(payload.pending.zoneId) == "string" then payload.pending.zoneId else "",
			basePrice = tonumber(payload.pending.basePrice) or 0,
			isMutated = payload.pending.isMutated == true,
		}
	end
	inventory.pending = pendingData

	local consumables = (payload and payload.consumables) or { bombs = 0, poisons = 0 }
	inventory.bombs = tonumber(payload.bombs or consumables.bombs) or (inventory and inventory.bombs) or 0
	inventory.poisons = tonumber(payload.poisons or consumables.poisons) or (inventory and inventory.poisons) or 0
	updateBarterCounts()
	updateBarterTradeUI()
	updateHotbar()

	if payload.cash ~= nil then
		setCash(payload.cash)
	end

	-- A selected fish may have been discarded, placed, or released.
	if selectedUid and not findFish(selectedUid) then
		clearSelection()
	end
	if panelOpen and inventory.pending and selectedUid == nil then
		selectedUid = inventory.pending.uid
		heldRotated = false
	end

	refresh()
end)

playerGui:SetAttribute("CoolerOpen", false)
playerGui:SetAttribute("ActiveHotbarSlot", 1)
updateBarterCounts()
updateBarterTradeUI()
updateHotbar()
refresh()
RequestInventory:FireServer({})

CashSync.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) == "table" then
		setCash(payload.cash)
	end
end)

OpenCooler.OnClientEvent:Connect(function(payload: any)
	local mode = "inspect"
	if typeof(payload) == "table" and typeof(payload.mode) == "string" then
		mode = payload.mode
	end
	-- Close the Black Market modal first so only one modal is open.
	barterModal.Visible = false
	bombPicker.Visible = false
	poisonPicker.Visible = false
	playerGui:SetAttribute("BarterOpen", false)
	setPanelOpen(true, mode)
	panel.Visible = true
	playerGui:SetAttribute("CoolerOpen", true)
end)

OpenBarter.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) == "table" then
		if typeof(payload.wantedBomb) == "table" then
			wantedBombSpeciesId = if typeof(payload.wantedBomb.speciesId) == "string" then payload.wantedBomb.speciesId else wantedBombSpeciesId
			wantedBombSpeciesName = if typeof(payload.wantedBomb.speciesName) == "string" then payload.wantedBomb.speciesName else wantedBombSpeciesName
		end
		if typeof(payload.wantedPoison) == "table" then
			wantedPoisonSpeciesId = if typeof(payload.wantedPoison.speciesId) == "string" then payload.wantedPoison.speciesId else wantedPoisonSpeciesId
			wantedPoisonSpeciesName = if typeof(payload.wantedPoison.speciesName) == "string" then payload.wantedPoison.speciesName else wantedPoisonSpeciesName
		end
		if typeof(payload.nextRotationAt) == "number" then
			nextRotationAt = payload.nextRotationAt
		end
	end
	updateBarterWanted()
	updateBarterCountdown()
	updateBarterTradeUI()
	-- Close the cooler panel first so only one modal is open.
	setPanelOpen(false)
	barterModal.Visible = true
	bombPicker.Visible = false
	poisonPicker.Visible = false
	playerGui:SetAttribute("BarterOpen", true)
	playerGui:SetAttribute("CoolerOpen", false)
	updateBarterCounts()
	updateHotbar()
end)

BarterResult.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	bombPicker.Visible = false
	poisonPicker.Visible = false
	if payload.ok == true then
		barterStatus.TextColor3 = Color3.fromRGB(120, 205, 130)
		if typeof(payload.message) == "string" then
			barterStatus.Text = payload.message
		else
			barterStatus.Text = "Trade complete."
		end
	else
		barterStatus.TextColor3 = Color3.fromRGB(220, 120, 100)
		if typeof(payload.message) == "string" then
			barterStatus.Text = payload.message
		else
			barterStatus.Text = "Trade failed."
		end
	end
	updateBarterCounts()
	updateBarterTradeUI()
	updateHotbar()
end)

MarketStockSync.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" or typeof(payload.stock) ~= "table" then
		return
	end
	local newList = {}
	for _, entry in ipairs(payload.stock) do
		if typeof(entry) == "table" and typeof(entry.id) == "string" then
			table.insert(newList, entry)
		end
	end
	marketStock = newList
	if buyFrame.Visible then
		renderMarketStock()
	end
end)

MarketBuyResult.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local speciesName = tostring(payload.speciesName or "that fish")
	local price = tonumber(payload.price) or 0
	if payload.ok == true then
		showToast(string.format("Bought %s for RM %d", speciesName, price), TEAL, 1.8)
		return
	end
	if payload.reason == "NoSpace" then
		showToast(string.format("Not enough cooler space for %s — sell or rearrange first!", speciesName), DANGER_RUST, 2.8)
	elseif payload.reason == "NoCash" then
		showToast(string.format("Not enough cash for %s (RM %d)!", speciesName, price), DANGER_RUST, 2.4)
	elseif payload.reason == "SoldOut" then
		showToast("That fish is no longer for sale.", DANGER_RUST, 2.0)
	end
end)
