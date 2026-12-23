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
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
player.CameraMinZoomDistance = 8
player.CameraMaxZoomDistance = 24
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Network = require(Shared:WaitForChild("Network"))
local FishConfig = require(Shared:WaitForChild("FishConfig"))
local GridUtils = require(Shared:WaitForChild("GridUtils"))
local RarityStyleUtils = require(Shared:WaitForChild("RarityStyleUtils"))
local UITheme = require(Shared:WaitForChild("UITheme"))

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

-- Atmospheric nautical-slate theme. Tokens and the tactile button live in
-- src/shared/UITheme.luau so InventoryUI and FishingUI stay visually identical.
local C = UITheme.Color
local create = UITheme.Create
local softStroke = UITheme.SoftStroke
local corner = UITheme.Corner
local makeButton = UITheme.Button

-- Legacy color aliases used by the logic below.
local NOIR_SLATE = C.Backdrop
local NOIR_CHARCOAL = C.Surface
local NOIR_BAR_BG = C.Recessed
local BRASS = C.Brass
local TEAL = C.Teal
local CREAM_AMBER = C.Cream
local DANGER_RUST = C.Rust
local GOLD = C.Brass
local TEXT_MUTED = C.TextMuted
local TEXT_SOFT = C.Text
local DISABLED_TEXT = C.TextDisabled
local BOMB_ACCENT = C.Bomb
local POISON_ACCENT = C.Poison

-- Hotbar tray layout constants.
local HOTBAR_SLOT_SIZE = 64
local HOTBAR_GAP = 6
local HOTBAR_PAD = 6
local HOTBAR_WIDTH = HOTBAR_PAD * 2 + HOTBAR_SLOT_SIZE * 3 + HOTBAR_GAP * 2
local HOTBAR_HEIGHT = HOTBAR_SLOT_SIZE + HOTBAR_PAD * 2

-- Modal layout constants (px). Desktop modals cap at 600 / 560 wide; on phones
-- they use the viewport width minus a 12 px margin per side.
local MAX_PANEL_WIDTH = 600
local MAX_BARTER_WIDTH = 560
local PANEL_MARGIN = 12
local HEADER_HEIGHT = 48
local BODY_PAD = 12
local GRID_GAP = 4
local TRAY_PAD = 10
local MAX_CELL_SIZE = 64
local MIN_CELL_SIZE = 24
local ACTION_HEIGHT = 48

local FONT_BLACK = Enum.Font.GothamBlack
local FONT_BOLD = Enum.Font.GothamBold
local FONT_BODY = Enum.Font.Gotham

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

-- Shared modal header: 48 px bar with subtle dot + title on the left and a
-- 32x32 close button tucked 12 px inside the right edge. Status pills are
-- anchored 56 px from the right edge so nothing ever overlaps the X.
local function buildHeader(parent: Instance, titleText: string, headerColor: Color3, accent: Color3, rightReserve: number?)
	local reserve = rightReserve or 188
	local header = create("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
		BackgroundColor3 = headerColor,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = parent,
	}, {
		corner(14),
	})
	local fill = create("Frame", {
		Name = "HeaderFill",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundColor3 = headerColor,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = header,
	})
	create("Frame", {
		Name = "Divider",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = C.Border,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = header,
	})
	local dot = create("Frame", {
		Name = "HeaderDot",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.new(0, 8, 0, 8),
		BackgroundColor3 = accent,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = header,
	}, {
		corner(4),
	})
	local title = create("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 32, 0, 0),
		Size = UDim2.new(1, -(32 + reserve), 1, 0),
		Font = FONT_BLACK,
		TextSize = 18,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = titleText,
		ZIndex = 3,
		Parent = header,
	})
	local close = makeButton({
		Name = "Close",
		Text = "X",
		TextSize = 14,
		Variant = "neutral",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 34),
		Depth = 2,
		ZIndex = 3,
		Parent = header,
	})
	return { header = header, fill = fill, dot = dot, title = title, close = close }
end

-- Scrolling modal body with a vertical list. Content never overlaps the header.
local function buildBody(parent: Instance)
	local body = create("ScrollingFrame", {
		Name = "Body",
		Position = UDim2.new(0, 0, 0, HEADER_HEIGHT),
		Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.TextMuted,
		ScrollBarImageTransparency = 0.4,
		Parent = parent,
	})
	local list = create("UIListLayout", {
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = body,
	})
	create("UIPadding", {
		PaddingTop = UDim.new(0, BODY_PAD),
		PaddingBottom = UDim.new(0, BODY_PAD),
		PaddingLeft = UDim.new(0, BODY_PAD),
		PaddingRight = UDim.new(0, BODY_PAD),
		Parent = body,
	})
	return body, list
end

-- HUD chip (top-right): cooler capacity. Flat dark glass chip with a soft border.
local COOLER_CHIP_TITLE = if UserInputService.KeyboardEnabled then "COOLER (B)" else "COOLER"
local COOLER_CHIP_WIDTH = if UserInputService.KeyboardEnabled then 144 else 132

local coolerButton = create("TextButton", {
	Name = "CoolerButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 16),
	Size = UDim2.new(0, COOLER_CHIP_WIDTH, 0, 40),
	BackgroundColor3 = C.Surface,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Parent = screenGui,
}, {
	corner(10),
	softStroke(),
})

local coolerButtonLabel = create("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 36, 0, 0),
	Size = UDim2.new(1, -44, 1, 0),
	Font = FONT_BLACK,
	TextSize = 12,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	Text = COOLER_CHIP_TITLE .. "\n0/24",
	Parent = coolerButton,
})

local coolerIconFrame = create("Frame", {
	Name = "CrateIcon",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 8, 0.5, 0),
	Size = UDim2.new(0, 22, 0, 22),
	BackgroundColor3 = C.Recessed,
	BorderSizePixel = 0,
	Parent = coolerButton,
}, {
	corner(5),
	softStroke(C.Border, 0.82),
})
create("Frame", {
	Name = "Lid",
	Position = UDim2.new(0, 2, 0, 2),
	Size = UDim2.new(1, -4, 0, 6),
	BackgroundColor3 = C.Brass,
	BorderSizePixel = 0,
	Parent = coolerIconFrame,
}, {
	corner(2),
})
create("Frame", {
	Name = "Body",
	Position = UDim2.new(0, 2, 0, 10),
	Size = UDim2.new(1, -4, 0, 10),
	BackgroundColor3 = C.Teal,
	BorderSizePixel = 0,
	Parent = coolerIconFrame,
}, {
	corner(2),
})

-- Cash pill (top-right), just left of the COOLER chip.
local cashPill = create("Frame", {
	Name = "CashPill",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -(16 + COOLER_CHIP_WIDTH + 8), 0, 16),
	Size = UDim2.new(0, 124, 0, 40),
	BackgroundColor3 = C.Surface,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Parent = screenGui,
}, {
	corner(10),
	softStroke(),
})

local cashLabel = create("TextLabel", {
	Name = "Cash",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 12, 0, 0),
	Size = UDim2.new(1, -24, 1, 0),
	Font = FONT_BLACK,
	TextSize = 15,
	TextColor3 = C.Brass,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "RM 0",
	Parent = cashPill,
})

local function setCash(value: any)
	local amount = math.max(0, math.floor(tonumber(value) or 0))
	cashLabel.Text = string.format("RM %d", amount)
end

-- Bottom-center hotbar: sleek dark-translucent rounded dock with 6 px padding.
local hotbarFrame = create("Frame", {
	Name = "Hotbar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -16),
	Size = UDim2.new(0, HOTBAR_WIDTH, 0, HOTBAR_HEIGHT),
	BackgroundColor3 = C.Backdrop,
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	Parent = screenGui,
}, {
	corner(14),
	softStroke(),
})

local slotButtons: { TextButton } = {}
local slotBadges: { TextLabel? } = {}
local slotActiveBars: { Frame? } = {}
local slotLabels = { "ROD", "BOMB", "POISON" }
local HOTBAR_TWEEN = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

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
	local slotX = HOTBAR_PAD + (i - 1) * (HOTBAR_SLOT_SIZE + HOTBAR_GAP)
	local slot = create("TextButton", {
		Name = "Slot" .. i,
		Position = UDim2.new(0, slotX, 0, HOTBAR_PAD),
		Size = UDim2.new(0, HOTBAR_SLOT_SIZE, 0, HOTBAR_SLOT_SIZE),
		BackgroundColor3 = C.Surface,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = FONT_BLACK,
		TextSize = 11,
		TextColor3 = C.Text,
		Text = slotLabels[i],
		Parent = hotbarFrame,
	}, {
		corner(10),
		softStroke(),
	})
	-- Clean keycap (1, 2, 3) in the top-left of every slot.
	create("TextLabel", {
		Name = "KeyBadge",
		Position = UDim2.new(0, 5, 0, 5),
		Size = UDim2.new(0, 18, 0, 18),
		BackgroundColor3 = C.Recessed,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Font = FONT_BLACK,
		TextSize = 11,
		TextColor3 = C.TextMuted,
		Text = tostring(i),
		ZIndex = 2,
		Parent = slot,
	}, {
		corner(5),
		softStroke(C.Border, 0.86),
	})
	if i >= 2 then
		-- High-contrast count pill in the top-right of BOMB and POISON.
		local badge = create("TextLabel", {
			Name = "CountBadge",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -5, 0, 5),
			Size = UDim2.new(0, 24, 0, 18),
			BackgroundColor3 = C.Recessed,
			BorderSizePixel = 0,
			Font = FONT_BLACK,
			TextSize = 11,
			TextColor3 = C.Cream,
			Text = "0",
			ZIndex = 3,
			Parent = slot,
		}, {
			corner(9),
		})
		slotBadges[i] = badge
	end
	-- Warm cream/amber bottom indicator, shown only on the active slot.
	create("Frame", {
		Name = "ActiveBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -6),
		Size = UDim2.new(0.5, 0, 0, 3),
		BackgroundColor3 = C.Cream,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
		Parent = slot,
	}, {
		corner(2),
	})
	slotActiveBars[i] = slot:FindFirstChild("ActiveBar") :: Frame
	slot.Activated:Connect(function()
		setActiveSlot(i)
	end)
	slotButtons[i] = slot
end

updateHotbar = function()
	local inv = inventory or { bombs = 0, poisons = 0 }
	local counts = { 0, (inv.bombs or 0), (inv.poisons or 0) }
	for i = 1, 3 do
		local slot = slotButtons[i]
		if not slot then continue end
		local stroke = slot:FindFirstChildOfClass("UIStroke")
		local active = (i == activeSlot)
		local count = counts[i]
		local usable = (i == 1) or count > 0
		local accent = C.Brass
		if i == 2 then
			accent = BOMB_ACCENT
		elseif i == 3 then
			accent = POISON_ACCENT
		end
		-- Active slot lifts 4 px and grows 4 px taller; the others sit on the tray baseline.
		local slotX = HOTBAR_PAD + (i - 1) * (HOTBAR_SLOT_SIZE + HOTBAR_GAP)
		local goalPos = if active then UDim2.new(0, slotX, 0, HOTBAR_PAD - 4) else UDim2.new(0, slotX, 0, HOTBAR_PAD)
		local goalSize = if active then UDim2.new(0, HOTBAR_SLOT_SIZE, 0, HOTBAR_SLOT_SIZE + 4) else UDim2.new(0, HOTBAR_SLOT_SIZE, 0, HOTBAR_SLOT_SIZE)
		local goalBg
		if active then
			goalBg = C.SurfaceHi
		elseif usable then
			goalBg = C.Surface
		else
			goalBg = C.Recessed
		end
		TweenService:Create(slot, HOTBAR_TWEEN, { Position = goalPos, Size = goalSize, BackgroundColor3 = goalBg }):Play()
		local activeBar = slotActiveBars[i]
		if activeBar then
			activeBar.Visible = active
		end
		-- Borders stay soft; the active slot gets a faint warm edge, usable consumables a faint accent edge.
		if stroke then
			if active then
				stroke.Color = C.Cream
				stroke.Transparency = 0.55
			elseif usable and i > 1 then
				stroke.Color = accent
				stroke.Transparency = 0.7
			else
				stroke.Color = C.Border
				stroke.Transparency = UITheme.BORDER_TRANSPARENCY
			end
		end
		if i == 1 then
			slot.TextColor3 = if active then C.Cream else C.Text
		else
			local badge = slotBadges[i]
			if badge then
				badge.Text = tostring(count)
				if usable then
					badge.BackgroundColor3 = accent
					badge.TextColor3 = C.Recessed
				else
					badge.BackgroundColor3 = C.Recessed
					badge.TextColor3 = DISABLED_TEXT
				end
			end
			slot.TextColor3 = if not usable then DISABLED_TEXT elseif active then C.Cream else accent
		end
	end
end

------------------------------------------------------------------------
-- Black Market modal: gritty charcoal-olive surfaces, WANTED cards, countdown pill
------------------------------------------------------------------------

local barterModal = create("TextButton", {
	Name = "BarterModal",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(1, -PANEL_MARGIN * 2, 0, 460),
	BackgroundColor3 = C.Black.backdrop,
	BackgroundTransparency = UITheme.BACKDROP_TRANSPARENCY,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
	Parent = screenGui,
}, {
	corner(14),
	softStroke(),
	create("UISizeConstraint", { MaxSize = Vector2.new(MAX_BARTER_WIDTH, 100000) }),
})

local barterHeader = buildHeader(barterModal, "BLACK MARKET", C.Black.header, C.Black.accent, 198)
local barterClose = barterHeader.close

-- Countdown pill, sitting cleanly left of the X button.
local barterPill = create("Frame", {
	Name = "CountdownPill",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -54, 0.5, 0),
	Size = UDim2.new(0, 130, 0, 28),
	BackgroundColor3 = C.Black.recessed,
	BorderSizePixel = 0,
	ZIndex = 3,
	Parent = barterHeader.header,
}, {
	corner(14),
	softStroke(C.Black.accent, 0.6),
})
create("Frame", {
	Name = "Dot",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 11, 0.5, 0),
	Size = UDim2.new(0, 8, 0, 8),
	BackgroundColor3 = C.Black.accent,
	BorderSizePixel = 0,
	ZIndex = 4,
	Parent = barterPill,
}, {
	corner(4),
})
local barterRefresh = create("TextLabel", {
	Name = "Refresh",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 26, 0, 0),
	Size = UDim2.new(1, -32, 1, 0),
	Font = FONT_BLACK,
	TextSize = 11,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "REFRESH 10:00",
	ZIndex = 4,
	Parent = barterPill,
})

local barterBody, barterList = buildBody(barterModal)

local barterCounts = create("TextLabel", {
	Name = "Counts",
	LayoutOrder = 1,
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 16),
	Font = FONT_BOLD,
	TextSize = 12,
	TextColor3 = C.TextMuted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "YOUR STOCK   Bombs 0  •  Poison 0",
	Parent = barterBody,
})

local barterHint = create("TextLabel", {
	Name = "Hint",
	LayoutOrder = 2,
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 16),
	Font = FONT_BODY,
	TextSize = 12,
	TextColor3 = C.TextMuted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Each trade costs 1 Rare (or higher) fish from your cooler.",
	Parent = barterBody,
})

-- WANTED card: recessed 48x48 item icon slot, red WANTED stamp, bold species name, owned count and TRADE button.
local function buildWantedCard(order: number, itemName: string, accent: Color3, tradeText: string)
	local card = create("Frame", {
		Name = itemName .. "Card",
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 132),
		BackgroundColor3 = C.Black.surface,
		BorderSizePixel = 0,
		Parent = barterBody,
	}, {
		corner(12),
		softStroke(accent, 0.72),
	})
	local iconSlot = create("Frame", {
		Name = "IconSlot",
		Position = UDim2.new(0, 14, 0, 14),
		Size = UDim2.new(0, 48, 0, 48),
		BackgroundColor3 = accent:Lerp(C.Black.recessed, 0.82),
		BorderSizePixel = 0,
		Parent = card,
	}, {
		corner(10),
		softStroke(accent, 0.45, 1.5),
	})
	if itemName == "Bomb" then
		-- Native minimal bomb glyph: round body, cap, and amber spark.
		create("Frame", {
			Name = "Cap",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.28, 0),
			Size = UDim2.new(0, 8, 0, 5),
			BackgroundColor3 = Color3.fromRGB(48, 54, 60),
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = iconSlot,
		}, {
			corner(2),
		})
		create("Frame", {
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.56, 0),
			Size = UDim2.new(0, 22, 0, 22),
			BackgroundColor3 = Color3.fromRGB(26, 30, 34),
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = iconSlot,
		}, {
			corner(11),
			softStroke(accent, 0.35, 1.5),
		})
		create("Frame", {
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.66, 0, 0.22, 0),
			Size = UDim2.new(0, 7, 0, 7),
			BackgroundColor3 = accent,
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = iconSlot,
		}, {
			corner(4),
		})
	else
		-- Native minimal poison vial glyph: flask neck, bottle body, liquid fill, and bubble.
		create("Frame", {
			Name = "Neck",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.22, 0),
			Size = UDim2.new(0, 10, 0, 6),
			BackgroundColor3 = C.Black.recessed,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = iconSlot,
		}, {
			corner(2),
			softStroke(accent, 0.4, 1),
		})
		local body = create("Frame", {
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.58, 0),
			Size = UDim2.new(0, 24, 0, 22),
			BackgroundColor3 = C.Black.recessed,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = iconSlot,
		}, {
			corner(8),
			softStroke(accent, 0.35, 1.5),
		})
		local liquid = create("Frame", {
			Name = "Liquid",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -3),
			Size = UDim2.new(0, 18, 0, 10),
			BackgroundColor3 = accent,
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = body,
		}, {
			corner(5),
		})
		create("Frame", {
			Name = "Bubble",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.32, 0, 0.42, 0),
			Size = UDim2.new(0, 4, 0, 4),
			BackgroundColor3 = Color3.fromRGB(220, 255, 225),
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = liquid,
		}, {
			corner(2),
		})
	end
	create("TextLabel", {
		Name = "Item",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 74, 0, 14),
		Size = UDim2.new(1, -172, 0, 16),
		Font = FONT_BLACK,
		TextSize = 12,
		TextColor3 = accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = string.upper(itemName),
		Parent = card,
	})
	create("Frame", {
		Name = "WantedStamp",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 12),
		Size = UDim2.new(0, 76, 0, 20),
		BackgroundColor3 = C.Rust,
		BorderSizePixel = 0,
		Parent = card,
	}, {
		corner(10),
		create("TextLabel", {
			Name = "Label",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Font = FONT_BLACK,
			TextSize = 10,
			TextColor3 = Color3.fromRGB(255, 240, 232),
			Text = "WANTED",
		}),
	})
	local species = create("TextLabel", {
		Name = "Species",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 74, 0, 34),
		Size = UDim2.new(1, -90, 0, 28),
		Font = FONT_BLACK,
		TextSize = 20,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "1x Rare fish",
		Parent = card,
	})
	local count = create("TextLabel", {
		Name = "Count",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 78),
		Size = UDim2.new(1, -184, 0, 42),
		Font = FONT_BOLD,
		TextSize = 12,
		TextColor3 = C.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = true,
		Text = "You have 0 / 1",
		Parent = card,
	})
	local trade = makeButton({
		Name = itemName,
		Text = tradeText,
		TextSize = 14,
		Variant = "primary",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -14, 1, -12),
		Size = UDim2.new(0, 150, 0, 45),
		Parent = card,
	})
	return species, count, trade
end

local barterWantedBomb, bombCountLabel, bombButton = buildWantedCard(3, "Bomb", BOMB_ACCENT, "TRADE BOMB")

-- Picker (inline list of the exact matching fish).
local function buildPicker(order: number, name: string)
	return create("Frame", {
		Name = name,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundColor3 = C.Black.recessed,
		BorderSizePixel = 0,
		Visible = false,
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = barterBody,
	}, {
		corner(12),
		softStroke(),
		create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		create("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}),
	})
end

local bombPicker = buildPicker(4, "BombPicker")
local barterWantedPoison, poisonCountLabel, poisonButton = buildWantedCard(5, "Poison", POISON_ACCENT, "TRADE POISON")
local poisonPicker = buildPicker(6, "PoisonPicker")

local barterStatus = create("TextLabel", {
	Name = "Status",
	LayoutOrder = 7,
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Font = FONT_BOLD,
	TextSize = 12,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextWrapped = true,
	Text = "",
	Parent = barterBody,
})

local function fitBarter()
	local camera = Workspace.CurrentCamera
	local viewportHeight = (camera and camera.ViewportSize.Y) or 720
	local content = barterList.AbsoluteContentSize.Y + BODY_PAD * 2
	local height = math.min(HEADER_HEIGHT + content, viewportHeight - PANEL_MARGIN * 2)
	barterModal.Size = UDim2.new(1, -PANEL_MARGIN * 2, 0, math.max(height, 160))
end
barterList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitBarter)

------------------------------------------------------------------------
-- Cooler / Pasar Ikan panel
-- It is a TextButton so taps on the panel background never pass through to
-- the fishing controls behind it.
------------------------------------------------------------------------

local panel = create("TextButton", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(1, -PANEL_MARGIN * 2, 0, 520),
	BackgroundColor3 = C.Backdrop,
	BackgroundTransparency = UITheme.BACKDROP_TRANSPARENCY,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
	Parent = screenGui,
}, {
	corner(14),
	softStroke(),
	create("UISizeConstraint", { MaxSize = Vector2.new(MAX_PANEL_WIDTH, 100000) }),
})

local panelHeaderParts = buildHeader(panel, "COOLER", C.Cooler.header, C.Cooler.accent, 188)
local panelTitle = panelHeaderParts.title
local closeButton = panelHeaderParts.close

-- Capacity pill: slim capacity bar + "X/24", sitting 12 px left of the X button.
local capacityPill = create("Frame", {
	Name = "CapacityPill",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -56, 0.5, 0),
	Size = UDim2.new(0, 116, 0, 28),
	BackgroundColor3 = C.Recessed,
	BorderSizePixel = 0,
	ZIndex = 3,
	Parent = panelHeaderParts.header,
}, {
	corner(14),
	softStroke(),
})
local capacityTrack = create("Frame", {
	Name = "Track",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 11, 0.5, 0),
	Size = UDim2.new(0, 44, 0, 6),
	BackgroundColor3 = C.Border,
	BackgroundTransparency = 0.88,
	BorderSizePixel = 0,
	ZIndex = 4,
	Parent = capacityPill,
}, {
	corner(3),
})
local capacityFill = create("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = C.Teal,
	BorderSizePixel = 0,
	ZIndex = 5,
	Parent = capacityTrack,
}, {
	corner(3),
})
local panelCount = create("TextLabel", {
	Name = "Count",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 62, 0, 0),
	Size = UDim2.new(1, -68, 1, 0),
	Font = FONT_BLACK,
	TextSize = 12,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "0/24",
	ZIndex = 4,
	Parent = capacityPill,
})

local panelBody, panelList = buildBody(panel)

-- Segmented SELL / BUY tab control (Pasar Ikan only).
local TAB_BAR_HEIGHT = 40
local tabBar = create("Frame", {
	Name = "TabBar",
	LayoutOrder = 1,
	Size = UDim2.new(1, 0, 0, TAB_BAR_HEIGHT),
	BackgroundColor3 = C.Recessed,
	BorderSizePixel = 0,
	Visible = false,
	Parent = panelBody,
}, {
	corner(10),
	softStroke(),
	create("UIPadding", {
		PaddingTop = UDim.new(0, 3),
		PaddingBottom = UDim.new(0, 3),
		PaddingLeft = UDim.new(0, 3),
		PaddingRight = UDim.new(0, 3),
	}),
})

local tabSell = create("TextButton", {
	Name = "TabSell",
	Size = UDim2.new(0.5, -2, 1, 0),
	BackgroundColor3 = C.Brass,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = FONT_BLACK,
	TextSize = 13,
	TextColor3 = Color3.fromRGB(34, 24, 8),
	Text = "SELL",
	Parent = tabBar,
}, {
	corner(8),
})

local tabBuy = create("TextButton", {
	Name = "TabBuy",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 0),
	Size = UDim2.new(0.5, -2, 1, 0),
	BackgroundColor3 = C.Recessed,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = FONT_BLACK,
	TextSize = 13,
	TextColor3 = C.TextMuted,
	Text = "BUY",
	Parent = tabBar,
}, {
	corner(8),
})

-- Pending catch slot.
local pendingSlot = create("TextButton", {
	Name = "PendingSlot",
	LayoutOrder = 2,
	Size = UDim2.new(1, 0, 0, 64),
	BackgroundColor3 = C.Surface,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
	Parent = panelBody,
}, {
	corner(12),
	softStroke(C.Brass, 0.5, 1.5),
})

local pendingIcon = create("Frame", {
	Name = "Icon",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 10, 0.5, 0),
	Size = UDim2.new(0, 48, 0, 48),
	BackgroundColor3 = C.Recessed,
	BorderSizePixel = 0,
	Parent = pendingSlot,
}, {
	corner(10),
	softStroke(C.Border, 0.82),
})

local pendingBody = create("Frame", {
	Name = "Body",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.44, 0, 0.5, 0),
	Size = UDim2.new(0, 26, 0, 15),
	BackgroundColor3 = Color3.fromRGB(190, 190, 190),
	BorderSizePixel = 0,
	Parent = pendingIcon,
}, {
	corner(8),
})

local pendingTail = create("Frame", {
	Name = "Tail",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.8, 0, 0.5, 0),
	Size = UDim2.new(0, 12, 0, 12),
	Rotation = 45,
	BackgroundColor3 = Color3.fromRGB(190, 190, 190),
	BorderSizePixel = 0,
	Parent = pendingIcon,
}, {
	corner(3),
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
	corner(2),
})

local pendingName = create("TextLabel", {
	Name = "Name",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 70, 0, 11),
	Size = UDim2.new(1, -170, 0, 22),
	Font = FONT_BLACK,
	TextSize = 16,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "Pending catch",
	Parent = pendingSlot,
})

local pendingMeta = create("TextLabel", {
	Name = "Meta",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 70, 0, 35),
	Size = UDim2.new(1, -170, 0, 16),
	Font = FONT_BODY,
	TextSize = 12,
	TextColor3 = C.TextMuted,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "Tap to select, then tap a cell",
	Parent = pendingSlot,
})

create("TextLabel", {
	Name = "Hint",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.new(0, 84, 0, 16),
	BackgroundTransparency = 1,
	Font = FONT_BLACK,
	TextSize = 11,
	TextColor3 = C.Brass,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "PLACE  ›",
	Parent = pendingSlot,
})

-- Cooler tray: insulated tackle-box tray that holds the grid.
local gridTray = create("Frame", {
	Name = "GridTray",
	LayoutOrder = 3,
	Size = UDim2.new(1, 0, 0, 280),
	BackgroundColor3 = C.Cooler.tray,
	BorderSizePixel = 0,
	Parent = panelBody,
}, {
	corner(12),
	create("UIStroke", {
		Name = "TrayStroke",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = C.Cooler.accent,
		Transparency = 0.72,
		Thickness = 1,
	}),
})
local gridTrayStroke = gridTray:FindFirstChild("TrayStroke") :: UIStroke

local gridHolder = create("Frame", {
	Name = "Grid",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, TRAY_PAD),
	Size = UDim2.new(0, 300, 0, 200),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Parent = gridTray,
})

-- Pasar Ikan BUY list.
local buyFrame = create("Frame", {
	Name = "BuyFrame",
	LayoutOrder = 3,
	Size = UDim2.new(1, 0, 0, 360),
	BackgroundColor3 = C.Recessed,
	BorderSizePixel = 0,
	Visible = false,
	Parent = panelBody,
}, {
	corner(12),
	softStroke(),
})

local buyScroll = create("ScrollingFrame", {
	Name = "StockList",
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.TextMuted,
	ScrollBarImageTransparency = 0.4,
	Parent = buyFrame,
}, {
	create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	create("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 14),
		PaddingTop = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 10),
	}),
})

-- Inspector: name, pills, three stat cells, then crisp side-by-side actions.
local inspector = create("Frame", {
	Name = "Inspector",
	LayoutOrder = 4,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C.Surface,
	BorderSizePixel = 0,
	Parent = panelBody,
}, {
	corner(12),
	create("UIStroke", {
		Name = "Accent",
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = C.Border,
		Transparency = UITheme.BORDER_TRANSPARENCY,
		Thickness = 1,
	}),
	create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	create("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
	}),
})

local inspectorStroke = inspector:FindFirstChild("Accent") :: UIStroke

local inspNameRow = create("Frame", {
	Name = "NameRow",
	LayoutOrder = 1,
	Size = UDim2.new(1, 0, 0, 24),
	BackgroundTransparency = 1,
	Parent = inspector,
})

local inspName = create("TextLabel", {
	Name = "Name",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Font = FONT_BLACK,
	TextSize = 18,
	TextColor3 = C.TextMuted,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "Tap a fish to select",
	Parent = inspNameRow,
})

local inspBadgeRow = create("Frame", {
	Name = "BadgeRow",
	LayoutOrder = 2,
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Parent = inspector,
}, {
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	}),
})

local inspBadge = create("Frame", {
	Name = "RarityBadge",
	LayoutOrder = 1,
	Size = UDim2.new(0, 70, 0, 20),
	BackgroundColor3 = Color3.fromRGB(200, 200, 200),
	BorderSizePixel = 0,
	Visible = false,
	Parent = inspBadgeRow,
}, {
	corner(10),
})

local inspBadgeLabel = create("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Font = FONT_BLACK,
	TextSize = 10,
	TextColor3 = Color3.fromRGB(20, 20, 24),
	Text = "COMMON",
	Parent = inspBadge,
})

-- Modifier pill next to the rarity pill when the fish is Mutated.
local inspMutBadge = create("Frame", {
	Name = "MutatedBadge",
	LayoutOrder = 2,
	Size = UDim2.new(0, 72, 0, 20),
	BackgroundColor3 = RarityStyleUtils.MUTATED.badge,
	BorderSizePixel = 0,
	Visible = false,
	Parent = inspBadgeRow,
}, {
	corner(10),
})

local inspMutBadgeLabel = create("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Font = FONT_BLACK,
	TextSize = 10,
	TextColor3 = RarityStyleUtils.MUTATED.badgeText,
	Text = RarityStyleUtils.MUTATED.label,
	Parent = inspMutBadge,
})

local inspStatsRow = create("Frame", {
	Name = "Stats",
	LayoutOrder = 3,
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundTransparency = 1,
	Parent = inspector,
}, {
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 9),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local function buildStat(order: number, caption: string, valueColor: Color3): TextLabel
	local cell = create("Frame", {
		Name = caption,
		LayoutOrder = order,
		Size = UDim2.new(1 / 3, -6, 1, 0),
		BackgroundColor3 = C.Recessed,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Parent = inspStatsRow,
	}, {
		corner(8),
	})
	create("TextLabel", {
		Name = "Caption",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 6),
		Size = UDim2.new(1, -20, 0, 12),
		Font = FONT_BOLD,
		TextSize = 10,
		TextColor3 = C.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = string.upper(caption),
		Parent = cell,
	})
	return create("TextLabel", {
		Name = "Value",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 21),
		Size = UDim2.new(1, -20, 0, 18),
		Font = FONT_BLACK,
		TextSize = 15,
		TextColor3 = valueColor,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "-",
		Parent = cell,
	})
end

local inspWeight = buildStat(1, "Weight", C.Text)
local inspSize = buildStat(2, "Size", C.Text)
local inspPrice = buildStat(3, "Base price", C.Brass)

-- Sell row (Pasar Ikan only): SELL selected | SELL ALL.
local sellRow = create("Frame", {
	Name = "SellRow",
	LayoutOrder = 4,
	Size = UDim2.new(1, 0, 0, ACTION_HEIGHT),
	BackgroundTransparency = 1,
	Visible = false,
	Parent = inspector,
}, {
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local sellButton = makeButton({
	Name = "Sell",
	Text = "SELL",
	TextSize = 14,
	Variant = "primary",
	LayoutOrder = 1,
	Size = UDim2.new(0.5, -4, 1, 0),
	Parent = sellRow,
})

local sellAllButton = makeButton({
	Name = "SellAll",
	Text = "SELL ALL",
	TextSize = 14,
	Variant = "danger",
	LayoutOrder = 2,
	Size = UDim2.new(0.5, -4, 1, 0),
	Parent = sellRow,
})

local actionRow = create("Frame", {
	Name = "Actions",
	LayoutOrder = 5,
	Size = UDim2.new(1, 0, 0, ACTION_HEIGHT),
	BackgroundTransparency = 1,
	Parent = inspector,
}, {
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 9),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})

local rotateButton = makeButton({
	Name = "Rotate",
	Text = if UserInputService.KeyboardEnabled then "ROTATE (R)" else "ROTATE",
	TextSize = 12,
	Variant = "neutral",
	LayoutOrder = 1,
	Size = UDim2.new(1 / 3, -6, 1, 0),
	Parent = actionRow,
})

local moveButton = makeButton({
	Name = "Move",
	Text = if UserInputService.KeyboardEnabled then "MOVE (E)" else "MOVE",
	TextSize = 12,
	Variant = "teal",
	LayoutOrder = 2,
	Size = UDim2.new(1 / 3, -6, 1, 0),
	Parent = actionRow,
})

local discardButton = makeButton({
	Name = "Discard",
	Text = "DISCARD",
	TextSize = 13,
	Variant = "danger",
	LayoutOrder = 3,
	Size = UDim2.new(1 / 3, -6, 1, 0),
	Parent = actionRow,
})

-- Fit the panel to its content (scrolls if the viewport is shorter). Event-driven only.
local function fitPanel()
	local camera = Workspace.CurrentCamera
	local viewportHeight = (camera and camera.ViewportSize.Y) or 720
	local content = panelList.AbsoluteContentSize.Y + BODY_PAD * 2
	local height = math.min(HEADER_HEIGHT + content, viewportHeight - PANEL_MARGIN * 2)
	panel.Size = UDim2.new(1, -PANEL_MARGIN * 2, 0, math.max(height, 160))
end
panelList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitPanel)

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

local function isHighlightRarity(rarityName: any, isMutated: boolean): boolean
	local key = RarityStyleUtils.NormalizeRarity(rarityName)
	return isMutated or key == "Rare" or key == "Epic"
end

-- Small rounded pill (rarity / mutated). Returns the frame.
local function makePill(parent: Instance, text: string, background: Color3, textColor: Color3, width: number, height: number, textSize: number): Frame
	return create("Frame", {
		Name = "Pill",
		Size = UDim2.new(0, width, 0, height),
		BackgroundColor3 = background,
		BorderSizePixel = 0,
		Parent = parent,
	}, {
		corner(math.floor(height / 2)),
		create("TextLabel", {
			Name = "Label",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Font = FONT_BLACK,
			TextSize = textSize,
			TextColor3 = textColor,
			Text = text,
		}),
	})
end

-- Recessed square icon slot holding a native fish silhouette (matches Cooler / CatchCard).
local function buildFishIconSlot(parent: Instance, slotSize: number, fishColor: Color3, rarityAccent: Color3, isMutated: boolean, zIndex: number?): Frame
	local z = zIndex or 2
	local slot = create("Frame", {
		Name = "IconSlot",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.new(0, slotSize, 0, slotSize),
		BackgroundColor3 = C.Recessed,
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = parent,
	}, {
		corner(10),
		softStroke(rarityAccent, if isMutated then 0.2 else 0.55, if isMutated then 1.5 else 1),
	})
	local tailSize = math.floor(slotSize * 0.25)
	create("Frame", {
		Name = "Tail",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.76, 0, 0.5, 0),
		Size = UDim2.new(0, tailSize, 0, tailSize),
		Rotation = 45,
		BackgroundColor3 = fishColor,
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = slot,
	}, {
		corner(3),
	})
	local body = create("Frame", {
		Name = "Body",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.42, 0, 0.5, 0),
		Size = UDim2.new(0, math.floor(slotSize * 0.52), 0, math.floor(slotSize * 0.30)),
		BackgroundColor3 = fishColor,
		BorderSizePixel = 0,
		ZIndex = z + 1,
		Parent = slot,
	}, {
		corner(math.floor(slotSize * 0.16)),
	})
	local eyeSize = math.max(4, math.floor(slotSize * 0.08))
	create("Frame", {
		Name = "Eye",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.28, 0, 0.36, 0),
		Size = UDim2.new(0, eyeSize, 0, eyeSize),
		BackgroundColor3 = Color3.fromRGB(16, 20, 26),
		BorderSizePixel = 0,
		ZIndex = z + 2,
		Parent = body,
	}, {
		corner(4),
	})
	if isMutated then
		create("Frame", {
			Name = "MutatedDot",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -5, 0, 5),
			Size = UDim2.new(0, 8, 0, 8),
			BackgroundColor3 = RarityStyleUtils.MUTATED.accent,
			BorderSizePixel = 0,
			ZIndex = z + 3,
			Parent = slot,
		}, {
			corner(4),
		})
	end
	return slot
end

local function updateBarterCounts()
	barterCounts.Text = string.format("YOUR STOCK   Bombs %d  •  Poison %d", inventory.bombs or 0, inventory.poisons or 0)
end

local function wantedText(speciesName: string?): string
	if speciesName and speciesName ~= "" then
		return "1x " .. speciesName
	end
	return "1x Rare fish"
end

local function updateBarterWanted()
	barterWantedBomb.Text = wantedText(wantedBombSpeciesName)
	barterWantedPoison.Text = wantedText(wantedPoisonSpeciesName)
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
			local isMutated = fish.isMutated == true
			local speciesName = if cfg then cfg.name else fish.fishId
			local accent = RarityStyleUtils.GetBorderColor(rarityName, isMutated)
			local rarityText = RarityStyleUtils.GetTextColor(rarityName, isMutated)
			local highlight = isHighlightRarity(rarityName, isMutated)
			local fishColor = (cfg and cfg.color) or Color3.fromRGB(190, 190, 190)
			local btn = create("TextButton", {
				Name = "Pick",
				Size = UDim2.new(1, 0, 0, 68),
				BackgroundColor3 = C.Black.surface,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				Parent = picker,
			}, {
				corner(10),
				softStroke(if highlight then accent else C.Border, if highlight then 0.4 else UITheme.BORDER_TRANSPARENCY),
			})
			buildFishIconSlot(btn, 48, fishColor, accent, isMutated, 2)
			local nameRow = create("Frame", {
				Name = "NameRow",
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				Position = UDim2.new(0, 72, 0, 12),
				Size = UDim2.new(1, -162, 0, 22),
				ZIndex = 2,
				Parent = btn,
			}, {
				create("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, 6),
					SortOrder = Enum.SortOrder.LayoutOrder,
					VerticalAlignment = Enum.VerticalAlignment.Center,
				}),
			})
			create("TextLabel", {
				Name = "Name",
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				Size = UDim2.new(0, 0, 1, 0),
				AutomaticSize = Enum.AutomaticSize.X,
				Font = FONT_BLACK,
				TextSize = 15,
				TextColor3 = rarityText,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = speciesName,
				ZIndex = 2,
				Parent = nameRow,
			})
			local badge = RarityStyleUtils.GetBadge(rarityName)
			local rarityPill = makePill(nameRow, badge.text, badge.backgroundColor, badge.textColor, #badge.text * 7 + 14, 17, 9)
			rarityPill.LayoutOrder = 2
			rarityPill.ZIndex = 2
			rarityPill.Label.ZIndex = 2
			if isMutated then
				local mutBadge = RarityStyleUtils.GetMutatedBadge()
				local mutPill = makePill(nameRow, mutBadge.text, mutBadge.backgroundColor, mutBadge.textColor, #mutBadge.text * 6 + 14, 17, 9)
				mutPill.LayoutOrder = 3
				mutPill.ZIndex = 2
				mutPill.Label.ZIndex = 2
			end
			create("TextLabel", {
				Name = "Meta",
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 72, 0, 38),
				Size = UDim2.new(1, -162, 0, 16),
				Font = FONT_BODY,
				TextSize = 12,
				TextColor3 = C.TextMuted,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = string.format("%.2f kg  •  %s", tonumber(fish.weight) or 0, sizeText),
				ZIndex = 2,
				Parent = btn,
			})
			create("TextLabel", {
				Name = "Offer",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -14, 0.5, 0),
				Size = UDim2.new(0, 78, 0, 18),
				BackgroundTransparency = 1,
				Font = FONT_BLACK,
				TextSize = 12,
				TextColor3 = C.Brass,
				TextXAlignment = Enum.TextXAlignment.Right,
				Text = "OFFER  →",
				ZIndex = 2,
				Parent = btn,
			})
			btn.MouseEnter:Connect(function()
				btn.BackgroundColor3 = C.Black.header
			end)
			btn.MouseLeave:Connect(function()
				btn.BackgroundColor3 = C.Black.surface
			end)
			btn.Activated:Connect(function()
				btn.BackgroundColor3 = C.Brass
				BarterRequest:FireServer({ item = item, uid = fish.uid })
				picker.Visible = false
			end)
		end
	end
end

local function styleTradeCard(button: TextButton, countLabel: TextLabel, count: number, accent: Color3)
	if count <= 0 then
		countLabel.Text = "You have 0 / 1 — catch or buy one at Pasar Ikan."
		countLabel.TextColor3 = C.TextMuted
		UITheme.ApplyVariant(button, "disabled")
	else
		countLabel.Text = string.format("You have %d / 1 — ready to trade.", count)
		countLabel.TextColor3 = accent
		UITheme.ApplyVariant(button, "primary")
	end
end

local function updateBarterTradeUI()
	styleTradeCard(bombButton, bombCountLabel, countMatchingFish(wantedBombSpeciesId), BOMB_ACCENT)
	styleTradeCard(poisonButton, poisonCountLabel, countMatchingFish(wantedPoisonSpeciesId), POISON_ACCENT)
end

local function updateBarterCountdown()
	if not barterModal.Visible then
		return
	end
	local remaining = math.max(0, math.floor((nextRotationAt or 0) - Workspace:GetServerTimeNow()))
	local mins = math.floor(remaining / 60)
	local secs = remaining % 60
	barterRefresh.Text = string.format("REFRESH %02d:%02d", mins, secs)
end

-- Pasar Ikan BUY: tall ledger-style cards. Bold species name on the left, bold RM price on the right.
local function renderMarketStock()
	for _, child in ipairs(buyScroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	for index, entry in ipairs(marketStock) do
		local rarityName = entry.rarity or "Common"
		local isMutated = entry.isMutated == true
		local accent = RarityStyleUtils.GetBorderColor(rarityName, isMutated)
		local rarityText = RarityStyleUtils.GetTextColor(rarityName, isMutated)
		local highlight = isHighlightRarity(rarityName, isMutated)
		local cfg = FishConfig.Get(tostring(entry.fishId))
		local sizeText = if cfg then string.format("%dx%d", cfg.width, cfg.height) else "?"
		local fishColor = (cfg and cfg.color) or Color3.fromRGB(190, 190, 190)
		local row = create("Frame", {
			Name = "StockRow",
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 88),
			BackgroundColor3 = C.Surface,
			BorderSizePixel = 0,
			Parent = buyScroll,
		}, {
			corner(12),
			softStroke(if highlight then accent else C.Border, if highlight then 0.45 else UITheme.BORDER_TRANSPARENCY),
		})
		buildFishIconSlot(row, 56, fishColor, accent, isMutated, 2)
		local nameRow = create("Frame", {
			Name = "NameRow",
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = UDim2.new(0, 80, 0, 16),
			Size = UDim2.new(1, -200, 0, 24),
			Parent = row,
		}, {
			create("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Center,
			}),
		})
		create("TextLabel", {
			Name = "Name",
			LayoutOrder = 1,
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			Font = FONT_BLACK,
			TextSize = 16,
			TextColor3 = rarityText,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = tostring(entry.name or entry.fishId),
			Parent = nameRow,
		})
		local badge = RarityStyleUtils.GetBadge(rarityName)
		local rarityPill = makePill(nameRow, badge.text, badge.backgroundColor, badge.textColor, #badge.text * 7 + 14, 18, 9)
		rarityPill.LayoutOrder = 2
		if isMutated then
			local mutBadge = RarityStyleUtils.GetMutatedBadge()
			local pill = makePill(nameRow, mutBadge.text, mutBadge.backgroundColor, mutBadge.textColor, #mutBadge.text * 6 + 14, 18, 9)
			pill.LayoutOrder = 3
		end
		create("TextLabel", {
			Name = "Meta",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 80, 0, 46),
			Size = UDim2.new(1, -200, 0, 18),
			Font = FONT_BODY,
			TextSize = 12,
			TextColor3 = C.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = string.format("%.2f kg  •  %s", tonumber(entry.weight) or 0, sizeText),
			Parent = row,
		})
		create("TextLabel", {
			Name = "Price",
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			Position = UDim2.new(1, -14, 0, 12),
			Size = UDim2.new(0, 110, 0, 26),
			Font = FONT_BLACK,
			TextSize = 22,
			TextColor3 = C.Brass,
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = string.format("RM %d", tonumber(entry.buyPrice) or 0),
			Parent = row,
		})
		local buyBtn = makeButton({
			Name = "Buy",
			Text = "BUY",
			TextSize = 13,
			Variant = "teal",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -14, 1, -10),
			Size = UDim2.new(0, 96, 0, 36),
			Parent = row,
		})
		buyBtn.Activated:Connect(function()
			BuyMarketFishRequest:FireServer({ id = entry.id })
		end)
	end
	if #marketStock == 0 then
		create("TextLabel", {
			Name = "Empty",
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundTransparency = 1,
			Font = FONT_BOLD,
			TextSize = 13,
			TextColor3 = C.TextMuted,
			Text = "No fish for sale right now.",
			Parent = buyScroll,
		})
	end
end

-- Per-panel character: cooler = teal tackle-box tray, Pasar Ikan = warm brass dockside.
local panelAccent = C.Cooler.accent
local function applyPanelTheme(mode: string)
	local theme = if mode == "sell" then C.Market else C.Cooler
	panelAccent = theme.accent
	panelHeaderParts.header.BackgroundColor3 = theme.header
	panelHeaderParts.fill.BackgroundColor3 = theme.header
	panelHeaderParts.dot.BackgroundColor3 = theme.accent
	gridTray.BackgroundColor3 = theme.tray
	gridTrayStroke.Color = theme.accent
end

local function styleTab(button: TextButton, active: boolean)
	if active then
		button.BackgroundTransparency = 0
		button.BackgroundColor3 = C.Brass
		button.TextColor3 = Color3.fromRGB(34, 24, 8)
	else
		button.BackgroundTransparency = 1
		button.TextColor3 = C.TextMuted
	end
end

local function setCoolerTab(tab: string)
	coolerTab = tab
	local isBuy = (tab == "buy")
	buyFrame.Visible = isBuy
	gridTray.Visible = not isBuy
	inspector.Visible = not isBuy
	pendingSlot.Visible = (not isBuy) and (inventory.pending ~= nil)
	sellRow.Visible = (coolerMode == "sell")
	if isBuy then
		renderMarketStock()
	end
	styleTab(tabSell, not isBuy)
	styleTab(tabBuy, isBuy)
	task.defer(fitPanel)
end

local function updateHud()
	coolerButtonLabel.Text = string.format("%s\n%d/%d", COOLER_CHIP_TITLE, inventory.used, inventory.maxCells)
	panelCount.Text = string.format("%d/%d", inventory.used, inventory.maxCells)
	local fraction = math.clamp(inventory.used / math.max(inventory.maxCells, 1), 0, 1)
	capacityFill.Size = UDim2.fromScale(fraction, 1)
	capacityFill.BackgroundColor3 = if fraction >= 1 then C.Rust elseif fraction >= 0.8 then C.Brass else panelAccent
	UITheme.ApplyVariant(sellAllButton, if #inventory.fish > 0 then "danger" else "disabled")
end

local function setRotateEnabled(enabled: boolean)
	UITheme.ApplyVariant(rotateButton, if enabled then "neutral" else "disabled")
end

local function setDiscardEnabled(enabled: boolean)
	UITheme.ApplyVariant(discardButton, if enabled then "danger" else "disabled")
end

local function setMoveEnabled(enabled: boolean)
	UITheme.ApplyVariant(moveButton, if enabled then "teal" else "disabled")
end

local function setSellEnabled(enabled: boolean)
	UITheme.ApplyVariant(sellButton, if enabled then "primary" else "disabled")
end

local function setInspectorAccent(color: Color3?, transparency: number?)
	inspectorStroke.Color = color or C.Border
	inspectorStroke.Transparency = transparency or UITheme.BORDER_TRANSPARENCY
end

local function updateInspector()
	local fish = selectedFish()
	local cfg = fish and FishConfig.Get(fish.fishId) or nil
	if not (fish and cfg) then
		inspName.Text = "Tap a fish to select"
		inspName.TextColor3 = C.TextMuted
		inspBadge.Visible = false
		inspMutBadge.Visible = false
		setInspectorAccent(nil, nil)
		inspWeight.Text = "-"
		inspSize.Text = "-"
		inspPrice.Text = "-"
		setRotateEnabled(false)
		setDiscardEnabled(false)
		setMoveEnabled(false)
		setSellEnabled(false)
		return
	end

	local rarityName = fish.rarity or cfg.rarity
	local isMutated = fish.isMutated == true
	local badge = RarityStyleUtils.GetBadge(rarityName)
	inspName.Text = cfg.name
	inspName.TextColor3 = if isMutated then RarityStyleUtils.MUTATED.text else C.Text
	inspBadge.Visible = true
	inspBadge.BackgroundColor3 = badge.backgroundColor
	inspBadgeLabel.Text = badge.text
	inspBadgeLabel.TextColor3 = badge.textColor
	inspBadge.Size = UDim2.new(0, #badge.text * 8 + 22, 0, 20)
	if isMutated then
		local mutBadge = RarityStyleUtils.GetMutatedBadge()
		inspMutBadge.Visible = true
		inspMutBadge.BackgroundColor3 = mutBadge.backgroundColor
		inspMutBadgeLabel.TextColor3 = mutBadge.textColor
		inspMutBadgeLabel.Text = mutBadge.text
		inspMutBadge.Size = UDim2.new(0, #mutBadge.text * 7 + 18, 0, 20)
	else
		inspMutBadge.Visible = false
	end
	-- Saturated border only for Rare / Epic / Mutated; everything else stays soft.
	if isHighlightRarity(rarityName, isMutated) then
		setInspectorAccent(RarityStyleUtils.GetBorderColor(rarityName, isMutated), 0.35)
	else
		setInspectorAccent(nil, nil)
	end

	inspWeight.Text = string.format("%.2f kg", tonumber(fish.weight) or 0)
	local width, height = GridUtils.GetRotatedSize(cfg.width, cfg.height, heldRotated)
	inspSize.Text = string.format("%dx%d%s", width, height, if heldRotated then " ↻" else "")
	inspPrice.Text = string.format("RM %d", math.floor((tonumber(fish.basePrice) or cfg.value) + 0.5))

	local isPendingSelected = fish and inventory.pending and fish.uid == inventory.pending.uid
	setRotateEnabled(isPendingSelected or isMovingSelectedFish)
	setDiscardEnabled(true)
	setMoveEnabled(fish ~= nil and not isPendingSelected)
	setSellEnabled(fish ~= nil and not isPendingSelected)
end

-- Cell size adapts to the real panel width so the grid never clips on phones and
-- grows (up to MAX_CELL_SIZE) on desktop.
local function getCellSize(): number
	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local panelWidth = math.min(viewport.X - PANEL_MARGIN * 2, MAX_PANEL_WIDTH)
	local availableWidth = panelWidth - BODY_PAD * 2 - TRAY_PAD * 2
	local gridWidth = math.max(inventory.gridWidth, 1)
	local gridHeight = math.max(inventory.gridHeight, 1)
	local byWidth = math.floor((availableWidth - GRID_GAP * (gridWidth - 1)) / gridWidth)
	local byHeight = math.floor((viewport.Y - 360 - TRAY_PAD * 2 - GRID_GAP * (gridHeight - 1)) / gridHeight)
	return math.clamp(math.min(byWidth, byHeight), MIN_CELL_SIZE, MAX_CELL_SIZE)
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

	local gridWidth = math.max(inventory.gridWidth, 1)
	local gridHeight = math.max(inventory.gridHeight, 1)
	local cellSize = getCellSize()
	local step = cellSize + GRID_GAP
	local totalWidth = gridWidth * cellSize + (gridWidth - 1) * GRID_GAP
	local totalHeight = gridHeight * cellSize + (gridHeight - 1) * GRID_GAP

	-- The tray, pending slot, inspector and actions are all laid out by UIListLayout;
	-- only the tray height and the grid holder depend on the cell size.
	gridHolder.Size = UDim2.new(0, totalWidth, 0, totalHeight)
	gridTray.Size = UDim2.new(1, 0, 0, totalHeight + TRAY_PAD * 2)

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

			-- Recessed slot with a barely-there border; saturated color is reserved for selection.
			local backgroundColor = C.Recessed
			local strokeColor = C.Border
			local strokeThickness = 1
			local strokeTransparency = 0.93

			if owner and selected and owner.uid == selected.uid then
				if isMovingSelectedFish then
					strokeColor = C.Border
					strokeTransparency = 0.88
				else
					strokeColor = C.Cream
					strokeThickness = 1.5
					strokeTransparency = 0.35
					backgroundColor = C.Cream:Lerp(C.Recessed, 0.9)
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
				corner(6),
				softStroke(strokeColor, strokeTransparency, strokeThickness),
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
		local isMutated = fish.isMutated == true
		local rarityAccent = RarityStyleUtils.GetBorderColor(rarityName, isMutated)
		local rarityTint = RarityStyleUtils.GetTintColor(rarityName, isMutated)
		local isSelected = (selected and selected.uid == fish.uid)
		local isMovingThis = isSelected and isMovingSelectedFish
		-- Subtle rarity tint background. Saturated borders only for Rare / Epic / Mutated;
		-- Common / Uncommon keep a soft white edge. Selection is cream-amber.
		local highlight = isHighlightRarity(rarityName, isMutated)
		local border = if highlight then rarityAccent else C.Border
		local borderThickness = if isMutated then 2 elseif highlight then 1.5 else 1
		local borderTransparency = if highlight then 0.2 else 0.84
		local bgTransparency = 0.06
		local tileColor = rarityTint:Lerp(C.Recessed, 0.2)
		if isSelected then
			if isMovingThis then
				border = C.Border
				borderThickness = 1
				borderTransparency = 0.8
				bgTransparency = 0.55
			else
				border = C.Cream
				borderThickness = 2.5
				borderTransparency = 0
				bgTransparency = 0.02
				tileColor = tileColor:Lerp(C.Cream, 0.14)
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
			corner(8),
			softStroke(border, borderTransparency, borderThickness),
		})

		if isMutated then
			-- Toxic-green corner dot marks a mutated fish without adding text to the tile.
			create("Frame", {
				Name = "MutatedDot",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -4, 0, 4),
				Size = UDim2.new(0, 8, 0, 8),
				BackgroundColor3 = RarityStyleUtils.MUTATED.accent,
				BorderSizePixel = 0,
				ZIndex = 6,
				Parent = tile,
			}, {
				create("UICorner", { CornerRadius = UDim.new(1, 0) }),
			})
		end

		-- Declutter: fish silhouette only, with a rarity cue; full details live in the inspector.
		local minDimension = math.min(tileWidth, tileHeight)
		-- Tiny weight tag only when the tile is roomy enough to hold it comfortably.
		local showWeight = minDimension >= 52 and tileWidth >= 56
		local centerY = if showWeight then 0.44 else 0.5
		local iconSize = math.max(14, math.floor(minDimension * 0.44))
		local body = create("Frame", {
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, centerY, 0),
			Size = UDim2.new(0, iconSize, 0, math.max(8, math.floor(iconSize * 0.58))),
			BackgroundColor3 = cfg.color,
			BorderSizePixel = 0,
			Rotation = if fish.rotated == true then 90 else 0,
			ZIndex = 5,
			Parent = tile,
		}, {
			create("UICorner", { CornerRadius = UDim.new(1, 0) }),
			softStroke(Color3.fromRGB(8, 12, 16), 0.5, 1),
		})
		create("Frame", {
			Name = "Tail",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.floor(iconSize * 0.7), centerY, 0),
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
			Position = UDim2.new(0.5, -math.floor(iconSize * 0.2), centerY, -math.floor(iconSize * 0.12)),
			Size = UDim2.new(0, math.max(3, math.floor(iconSize * 0.18)), 0, math.max(3, math.floor(iconSize * 0.18))),
			BackgroundColor3 = Color3.fromRGB(20, 22, 28),
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = body,
		}, {
			create("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})

		-- Crisp rarity dot in the bottom-right corner.
		create("Frame", {
			Name = "RarityDot",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -4, 1, -4),
			Size = UDim2.new(0, 8, 0, 8),
			BackgroundColor3 = rarityAccent,
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = tile,
		}, {
			create("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})

		if showWeight then
			create("TextLabel", {
				Name = "FishWeight",
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 7, 1, -5),
				Size = UDim2.new(1, -24, 0, 12),
				Font = FONT_BOLD,
				TextSize = 10,
				TextColor3 = C.TextMuted,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = string.format("%.1fkg", tonumber(fish.weight) or 0),
				ZIndex = 5,
				Parent = tile,
			})
		end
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
	local isMutated = pending.isMutated == true
	local accent = RarityStyleUtils.GetBorderColor(rarityName, isMutated)
	local stroke = pendingSlot:FindFirstChildOfClass("UIStroke")
	local highlight = isHighlightRarity(rarityName, isMutated)
	if stroke then
		stroke.Color = if highlight then accent else C.Brass
		stroke.Transparency = if highlight then 0.2 else 0.5
		stroke.Thickness = if isMutated then 2 else 1.5
	end
	pendingIcon:FindFirstChildOfClass("UIStroke").Color = if highlight then accent else C.Border
	pendingName.TextColor3 = if isMutated then RarityStyleUtils.MUTATED.text else C.Text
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

-- Panels size themselves to their content (see fitPanel / fitBarter); this just re-fits on open / resize.
local function updatePanelScale()
	fitPanel()
	fitBarter()
end

local function syncPromptsEnabled()
	ProximityPromptService.Enabled = not (panelOpen or barterModal.Visible)
end

local function closeBarterModal()
	barterModal.Visible = false
	bombPicker.Visible = false
	poisonPicker.Visible = false
	playerGui:SetAttribute("BarterOpen", false)
	syncPromptsEnabled()
end

local function setPanelOpen(open: boolean, mode: string?)
	panelOpen = open
	panel.Visible = open
	playerGui:SetAttribute("CoolerOpen", open)
	syncPromptsEnabled()
		if open then
		coolerMode = mode or "inspect"
		coolerTab = "sell"
		panelTitle.Text = if coolerMode == "sell" then "PASAR IKAN" else "COOLER"
		applyPanelTheme(coolerMode)
		if inventory.pending and selectedUid == nil then
			selectedUid = inventory.pending.uid
			heldRotated = false
			isMovingSelectedFish = false
		end
		updatePanelScale()
		tabBar.Visible = (coolerMode == "sell")
		sellRow.Visible = (coolerMode == "sell")
		buyFrame.Visible = false
		gridTray.Visible = true
		inspector.Visible = true
		pendingSlot.Visible = inventory.pending ~= nil
		setCoolerTab("sell")
		refresh()
	else
		coolerMode = "inspect"
		coolerTab = "sell"
		tabBar.Visible = false
		buyFrame.Visible = false
		sellRow.Visible = false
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

local function startMoveSelected()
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
end

moveButton.Activated:Connect(startMoveSelected)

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

barterClose.Activated:Connect(closeBarterModal)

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
			closeBarterModal()
		else
			updateBarterCountdown()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	if input.KeyCode == Enum.KeyCode.One then
		setActiveSlot(1)
	elseif input.KeyCode == Enum.KeyCode.Two then
		setActiveSlot(2)
	elseif input.KeyCode == Enum.KeyCode.Three then
		setActiveSlot(3)
	elseif input.KeyCode == Enum.KeyCode.B then
		if not barterModal.Visible and not (panelOpen and coolerMode == "sell") then
			setPanelOpen(not panelOpen)
		end
	elseif panelOpen and coolerTab == "sell" and gridTray.Visible and input.KeyCode == Enum.KeyCode.E then
		startMoveSelected()
	elseif panelOpen and coolerTab == "sell" and gridTray.Visible and input.KeyCode == Enum.KeyCode.R then
		rotateSelected()
	elseif panelOpen and input.KeyCode == Enum.KeyCode.Escape then
		setPanelOpen(false)
	elseif barterModal.Visible and input.KeyCode == Enum.KeyCode.Escape then
		closeBarterModal()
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
	Size = UDim2.new(0, 340, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C.Surface,
	BackgroundTransparency = 0.04,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 20,
	Parent = screenGui,
}, {
	corner(12),
	create("UIStroke", { Name = "Accent", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = DANGER_RUST, Thickness = 1.5, Transparency = 0.35 }),
	create("UISizeConstraint", { MaxSize = Vector2.new(480, 200) }),
	create("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }),
})

local toastLabel = create("TextLabel", {
	Name = "Label",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Font = FONT_BOLD,
	TextSize = 13,
	TextColor3 = C.Text,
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
	closeBarterModal()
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
	syncPromptsEnabled()
	fitBarter()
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
