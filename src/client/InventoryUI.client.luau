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

local player = Players.LocalPlayer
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
local GRID_GAP = 4
local GRID_TOP = 44
local MAX_CELL_SIZE = 44
local MIN_CELL_SIZE = 24
local ROTATE_BUTTON_HEIGHT = 44
local INSPECTOR_HEIGHT = 118
local MAX_PANEL_WIDTH = 320
local MAX_PANEL_HEIGHT = 440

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

-- HUD button (top-left): opens the cooler panel.
local coolerButton = create("TextButton", {
	Name = "CoolerButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 16),
	Size = UDim2.new(0, 166, 0, 44),
	BackgroundColor3 = NOIR_CHARCOAL,
	BorderSizePixel = 0,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = CREAM_AMBER,
	Text = "COOLER (0/24)",
	Parent = screenGui,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 8) }),
	create("UIStroke", { Color = BRASS, Thickness = 2, Transparency = 0.05 }),
})

-- Panel. It is a TextButton so taps on the panel background never pass through
-- to the fishing controls behind it.
local panel = create("TextButton", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(1, -24, 0, MAX_PANEL_HEIGHT),
	BackgroundColor3 = NOIR_SLATE,
	BackgroundTransparency = 0.03,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
	Parent = screenGui,
}, {
	create("UICorner", { CornerRadius = UDim.new(0, 8) }),
	create("UISizeConstraint", { MaxSize = Vector2.new(MAX_PANEL_WIDTH, MAX_PANEL_HEIGHT) }),
	create("UIStroke", { Color = BRASS, Thickness = 1.5, Transparency = 0.05 }),
})

create("TextLabel", {
	Name = "Title",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 12),
	Size = UDim2.new(0, 110, 0, 22),
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextColor3 = CREAM_AMBER,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "COOLER",
	Parent = panel,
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
	Size = UDim2.new(1, -110, 0, 20),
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
	Position = UDim2.new(0, 10, 0, 68),
	Size = UDim2.new(1, -144, 0, 18),
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "",
	Parent = inspector,
})

local discardButton = create("TextButton", {
	Name = "Discard",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -10, 1, -10),
	Size = UDim2.new(0, 104, 0, 44),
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

local inventory = {
	gridWidth = 6,
	gridHeight = 4,
	used = 0,
	maxCells = 24,
	fish = {},
	pending = nil,
}

local selectedUid: string? = nil
local heldRotated = false
local panelOpen = false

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
end

local function buildOccupancy(): { [string]: string }
	return GridUtils.BuildOccupancy(inventory.fish, getFishSize)
end

local function updateHud()
	coolerButton.Text = string.format("COOLER (%d/%d)", inventory.used, inventory.maxCells)
	panelCount.Text = string.format("%d / %d cells", inventory.used, inventory.maxCells)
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
		return
	end

	inspName.Text = cfg.name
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

	setRotateEnabled(true)
	setDiscardEnabled(true)
end

local function getCellSize(): number
	local gridWidth = math.max(inventory.gridWidth, 1)
	local size = math.floor((GRID_AREA_WIDTH - GRID_GAP * (gridWidth - 1)) / gridWidth)
	return math.clamp(size, MIN_CELL_SIZE, MAX_CELL_SIZE)
end

local function getGridTop(): number
	return if pendingSlot.Visible then 112 else 44
end

local refresh: () -> ()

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
			refresh()
		end
		return
	end

	local suid = selected.uid
	local srotated = selected.rotated == true

	-- Tapping the selected fish again (without rotating first) cancels.
	local owner = findFishAt(cellX, cellY)
	if owner and owner.uid == suid and heldRotated == srotated then
		clearSelection()
		refresh()
		return
	end

	local cfg = FishConfig.Get(selected.fishId)
	if not cfg then
		clearSelection()
		refresh()
		return
	end

	local occupied = buildOccupancy()
	if not GridUtils.CanPlace(cellX, cellY, cfg.width, cfg.height, heldRotated, inventory.gridWidth, inventory.gridHeight, occupied, suid) then
		return
	end

	if inventory.pending and suid == inventory.pending.uid then
		PlacePendingFish:FireServer({ x = cellX, y = cellY, rotated = heldRotated })
	else
		MoveFish:FireServer({ uid = suid, x = cellX, y = cellY, rotated = heldRotated })
	end
	clearSelection()
	refresh()
end

local function renderGrid()
	for _, child in ipairs(gridHolder:GetChildren()) do
		child:Destroy()
	end

	local gridTop = getGridTop()
	local gridWidth = math.max(inventory.gridWidth, 1)
	local gridHeight = math.max(inventory.gridHeight, 1)
	local cellSize = getCellSize()
	local step = cellSize + GRID_GAP
	local totalWidth = gridWidth * cellSize + (gridWidth - 1) * GRID_GAP
	local totalHeight = gridHeight * cellSize + (gridHeight - 1) * GRID_GAP

	gridHolder.Position = UDim2.new(0.5, 0, 0, gridTop)
	gridHolder.Size = UDim2.new(0, totalWidth, 0, totalHeight)

	-- Keep ROTATE and the inspector just under the grid.
	local gridBottom = gridTop + totalHeight
	rotateButton.Position = UDim2.new(0.5, 0, 0, gridBottom + 12)
	inspector.Position = UDim2.new(0.5, 0, 0, gridBottom + 12 + ROTATE_BUTTON_HEIGHT + 10)

	local function cellSizeOf(fishId: string): (number, number)
		return getFishSize(fishId)
	end
	local occupied = GridUtils.BuildOccupancy(inventory.fish, cellSizeOf)

	-- Which fish owns each cell (for colors and selection outline).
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

	for cy = 0, gridHeight - 1 do
		for cx = 0, gridWidth - 1 do
			local cellX, cellY = cx, cy
			local owner = ownerByCell[GridUtils.CellKey(cellX, cellY)]

			local backgroundColor = NOIR_BAR_BG
			local strokeColor = CELL_STROKE
			local strokeThickness = 1
			local strokeTransparency = 0.2

			if owner then
				local ownerCfg = FishConfig.Get(owner.fishId)
				backgroundColor = (ownerCfg and ownerCfg.color) or Color3.fromRGB(120, 120, 120)
				if selected and owner.uid == selected.uid then
					strokeColor = CREAM_AMBER
					strokeThickness = 2
					strokeTransparency = 0
				else
					local rarityName = (owner.rarity or (ownerCfg and ownerCfg.rarity)) or "Common"
					local rarityInfo = FishConfig.RARITIES[rarityName]
					strokeColor = (rarityInfo and rarityInfo.color) or BRASS
					strokeThickness = 1.5
					strokeTransparency = 0.15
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
				Parent = gridHolder,
			}, {
				create("UICorner", { CornerRadius = UDim.new(0, 4) }),
				create("UIStroke", { Color = strokeColor, Thickness = strokeThickness, Transparency = strokeTransparency }),
			})

			-- Placement hints while a fish is held: teal = valid, rust = blocked.
			if selected and selectedCfg then
				local valid = GridUtils.CanPlace(
					cellX,
					cellY,
					selectedCfg.width,
					selectedCfg.height,
					heldRotated,
					gridWidth,
					gridHeight,
					occupied,
					selected.uid
				)
				create("Frame", {
					Name = "Hint",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = if valid then TEAL else DANGER_RUST,
					BackgroundTransparency = if valid then 0.42 else 0.62,
					BorderSizePixel = 0,
					ZIndex = 2,
					Parent = cellButton,
				}, {
					create("UICorner", { CornerRadius = UDim.new(0, 4) }),
				})
			end

			if owner and cellX == owner.x and cellY == owner.y then
				local ownerCfg = FishConfig.Get(owner.fishId)
				local fishColor = (ownerCfg and ownerCfg.color) or Color3.fromRGB(190, 190, 190)
				local shortName = (ownerCfg and ownerCfg.shortName) or (ownerCfg and ownerCfg.name) or owner.fishId
				local rarityName = (owner.rarity or (ownerCfg and ownerCfg.rarity)) or "Common"
				local rarityInfo = FishConfig.RARITIES[rarityName]
				local rarityColor = (rarityInfo and rarityInfo.color) or BRASS

				local iconSize = math.max(12, math.floor(cellSize * 0.55))
				local body = create("Frame", {
					Name = "FishBody",
					Position = UDim2.new(0, 4, 0, 4),
					Size = UDim2.new(0, iconSize, 0, math.max(8, math.floor(iconSize * 0.55))),
					BackgroundColor3 = fishColor,
					BorderSizePixel = 0,
					ZIndex = 3,
					Parent = cellButton,
				}, {
					create("UICorner", { CornerRadius = UDim.new(1, 0) }),
				})
				create("Frame", {
					Name = "FishTail",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0, 4 + iconSize + 2, 0, 4 + math.floor(iconSize * 0.27)),
					Size = UDim2.new(0, math.max(6, math.floor(iconSize * 0.45)), 0, math.max(6, math.floor(iconSize * 0.45))),
					Rotation = 45,
					BackgroundColor3 = fishColor,
					BorderSizePixel = 0,
					ZIndex = 3,
					Parent = cellButton,
				}, {
					create("UICorner", { CornerRadius = UDim.new(0, 3) }),
				})
				create("Frame", {
					Name = "FishEye",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0, 4 + math.floor(iconSize * 0.25), 0, 4 + math.floor(iconSize * 0.27)),
					Size = UDim2.new(0, math.max(3, math.floor(iconSize * 0.18)), 0, math.max(3, math.floor(iconSize * 0.18))),
					BackgroundColor3 = Color3.fromRGB(20, 22, 28),
					BorderSizePixel = 0,
					ZIndex = 4,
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
					TextSize = 9,
					TextColor3 = CREAM_AMBER,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Text = shortName,
					ZIndex = 4,
					Parent = cellButton,
				})
				create("TextLabel", {
					Name = "FishWeight",
					BackgroundTransparency = 1,
					Position = UDim2.new(0, 4, 1, -14),
					Size = UDim2.new(1, -8, 0, 11),
					Font = Enum.Font.Gotham,
					TextSize = 8,
					TextColor3 = TEXT_SOFT,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Text = string.format("%.1fkg", tonumber(owner.weight) or 0),
					ZIndex = 4,
					Parent = cellButton,
				})
			end

			cellButton.Activated:Connect(function()
				onCellActivated(cellX, cellY)
			end)
		end
	end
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
	pendingMeta.Text = string.format("%s  •  %.2f kg  •  %dx%d", cfg.shortName or cfg.name, tonumber(pending.weight) or 0, cfg.width, cfg.height)

	local rarityName = pending.rarity or cfg.rarity
	local rarityInfo = FishConfig.RARITIES[rarityName]
	local stroke = pendingSlot:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = (rarityInfo and rarityInfo.color) or BRASS
	end
	pendingIcon:FindFirstChildOfClass("UIStroke").Color = (rarityInfo and rarityInfo.color) or BRASS
end

refresh = function()
	updateHud()
	updatePendingSlot()
	renderGrid()
	updateInspector()
end

local function setPanelOpen(open: boolean)
	panelOpen = open
	panel.Visible = open
	playerGui:SetAttribute("CoolerOpen", open)
	if open then
		if inventory.pending and selectedUid == nil then
			selectedUid = inventory.pending.uid
			heldRotated = false
		end
		refresh()
	else
		clearSelection()
	end
end

playerGui:GetAttributeChangedSignal("OpenCoolerRequest"):Connect(function()
	setPanelOpen(true)
end)

local function rotateSelected()
	if not selectedFish() then
		return
	end
	heldRotated = not heldRotated
	refresh()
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

discardButton.Activated:Connect(discardSelected)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		setPanelOpen(not panelOpen)
	elseif panelOpen and input.KeyCode == Enum.KeyCode.R then
		rotateSelected()
	end
end)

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
		}
	end
	inventory.pending = pendingData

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
refresh()
RequestInventory:FireServer({})
