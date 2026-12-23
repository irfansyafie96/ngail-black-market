--[[
	UITheme.luau — Shared client UI tokens and tactile button helper.

	Used by InventoryUI and FishingUI so both scripts share one atmospheric
	palette ("nautical slate" surfaces, warm off-white text, soft borders) and one
	button implementation. Pure native Roblox instances: Frame, UICorner,
	UIStroke, UIGradient, TweenService. No images and no per-frame polling.

	This module touches Instances, so it is client-only and is not loaded by the
	pure Luau test runner (tests/run.mjs).
]]

local TweenService = game:GetService("TweenService")

local UITheme = {}

------------------------------------------------------------------------
-- Palette tokens
------------------------------------------------------------------------

UITheme.Color = {
	-- Surfaces (deep nautical slate with subtle layering).
	Backdrop = Color3.fromRGB(15, 22, 30), -- #0F161E modal backdrop
	Surface = Color3.fromRGB(24, 35, 48), -- #182330 header / card surface
	Recessed = Color3.fromRGB(11, 17, 23), -- #0B1117 slot / grid cell
	SurfaceHi = Color3.fromRGB(34, 48, 64), -- hover / active surface
	-- Text.
	Text = Color3.fromRGB(243, 246, 249), -- #F3F6F9 warm off-white
	TextMuted = Color3.fromRGB(143, 161, 179), -- #8FA1B3 muted slate
	TextDisabled = Color3.fromRGB(96, 112, 128),
	-- Accents.
	Brass = Color3.fromRGB(229, 178, 76), -- #E5B24C market brass / CTA
	Cream = Color3.fromRGB(255, 226, 166), -- active / selection
	Teal = Color3.fromRGB(78, 170, 164), -- cooler accent
	TealDeep = Color3.fromRGB(46, 120, 118),
	Rust = Color3.fromRGB(186, 70, 58),
	Bomb = Color3.fromRGB(226, 148, 72),
	Poison = Color3.fromRGB(112, 204, 124),
	-- Soft container border (white, very transparent).
	Border = Color3.fromRGB(255, 255, 255),
	-- Panel character: header surface + accent per panel.
	Cooler = { header = Color3.fromRGB(22, 38, 48), accent = Color3.fromRGB(78, 170, 164), tray = Color3.fromRGB(14, 26, 33) },
	Market = { header = Color3.fromRGB(42, 33, 22), accent = Color3.fromRGB(229, 178, 76), tray = Color3.fromRGB(17, 22, 28) },
	Black = {
		backdrop = Color3.fromRGB(18, 21, 16),
		header = Color3.fromRGB(32, 36, 24),
		surface = Color3.fromRGB(28, 32, 22),
		recessed = Color3.fromRGB(11, 13, 9),
		accent = Color3.fromRGB(176, 196, 92),
	},
}

UITheme.BORDER_TRANSPARENCY = 0.88
UITheme.BACKDROP_TRANSPARENCY = 0.08

-- Button variants: face color + label color. Shadow derives from the face.
UITheme.Variants = {
	primary = { face = Color3.fromRGB(229, 178, 76), text = Color3.fromRGB(34, 24, 8) },
	teal = { face = Color3.fromRGB(52, 134, 130), text = Color3.fromRGB(243, 246, 249) },
	danger = { face = Color3.fromRGB(176, 66, 56), text = Color3.fromRGB(255, 240, 232) },
	neutral = { face = Color3.fromRGB(48, 66, 86), text = Color3.fromRGB(243, 246, 249) },
	olive = { face = Color3.fromRGB(94, 108, 52), text = Color3.fromRGB(244, 248, 226) },
	disabled = { face = Color3.fromRGB(26, 37, 50), text = Color3.fromRGB(96, 112, 128) },
}

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------

function UITheme.Create(className: string, props: { [string]: any }, children: { Instance }?): any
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

-- Soft white container border. ApplyStrokeMode is Border so it never outlines text.
function UITheme.SoftStroke(color: Color3?, transparency: number?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color or UITheme.Color.Border
	stroke.Transparency = transparency or UITheme.BORDER_TRANSPARENCY
	stroke.Thickness = thickness or 1
	return stroke
end

function UITheme.Corner(radius: number): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	return corner
end

local function shadowColorFor(face: Color3): Color3
	return face:Lerp(Color3.new(0, 0, 0), 0.52)
end

-- Sets face + label colors from a named variant (shadow follows automatically).
function UITheme.ApplyVariant(button: TextButton, variantName: string)
	local variant = UITheme.Variants[variantName] or UITheme.Variants.neutral
	button.BackgroundColor3 = variant.face
	button.TextColor3 = variant.text
end

------------------------------------------------------------------------
-- Tactile button
--
-- Structure:  <Name>Wrap (transparent Frame: layout, position, size)
--               ├─ Shadow  (darker rounded frame, same UICorner, `depth` px lower)
--               └─ <Name>  (TextButton face + soft sheen overlay + soft stroke)
--
-- The face TextButton is returned first so existing code can keep reading
-- `.Activated`, `.Text`, `.TextColor3`, `.BackgroundColor3` and `.Visible`.
-- Face color changes retint the shadow; face Visible changes mirror to the wrapper.
-- Position / Size / LayoutOrder belong to the returned wrapper (second value).
------------------------------------------------------------------------

export type ButtonProps = {
	Name: string?,
	Text: string?,
	TextSize: number?,
	Variant: string?,
	Position: UDim2?,
	Size: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Visible: boolean?,
	ZIndex: number?,
	CornerRadius: number?,
	Depth: number?,
	Font: Enum.Font?,
	Parent: Instance?,
}

function UITheme.Button(props: ButtonProps): (TextButton, Frame)
	local variant = UITheme.Variants[props.Variant or "neutral"] or UITheme.Variants.neutral
	local radius = props.CornerRadius or 8
	local depth = props.Depth or 3
	local zIndex = props.ZIndex or 1
	local name = props.Name or "Button"

	local wrapper = Instance.new("Frame")
	wrapper.Name = name .. "Wrap"
	wrapper.BackgroundTransparency = 1
	wrapper.BorderSizePixel = 0
	wrapper.AnchorPoint = props.AnchorPoint or Vector2.zero
	wrapper.Position = props.Position or UDim2.new()
	wrapper.Size = props.Size or UDim2.new(0, 100, 0, 40)
	wrapper.LayoutOrder = props.LayoutOrder or 0
	wrapper.Visible = if props.Visible == nil then true else props.Visible
	wrapper.ZIndex = zIndex

	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.Position = UDim2.new(0, 0, 0, depth)
	shadow.Size = UDim2.new(1, 0, 1, -depth)
	shadow.BackgroundColor3 = shadowColorFor(variant.face)
	shadow.BorderSizePixel = 0
	shadow.ZIndex = zIndex
	shadow.Parent = wrapper
	UITheme.Corner(radius).Parent = shadow

	local face = Instance.new("TextButton")
	face.Name = name
	face.Position = UDim2.new()
	face.Size = UDim2.new(1, 0, 1, -depth)
	face.BackgroundColor3 = variant.face
	face.BorderSizePixel = 0
	face.AutoButtonColor = false
	face.Font = props.Font or Enum.Font.GothamBlack
	face.TextSize = props.TextSize or 14
	face.TextColor3 = variant.text
	face.Text = props.Text or ""
	face.Visible = wrapper.Visible
	face.ZIndex = zIndex + 1
	face.Parent = wrapper
	UITheme.Corner(radius).Parent = face
	UITheme.SoftStroke(Color3.new(0, 0, 0), 0.62, 1).Parent = face

	-- Subtle vertical gradient on the face itself for depth without washing out text.
	local gradient = Instance.new("UIGradient")
	gradient.Name = "DepthGradient"
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(218, 224, 232))
	gradient.Parent = face

	-- Keep the shadow tinted to the current face color (state changes set BackgroundColor3).
	face:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		shadow.BackgroundColor3 = shadowColorFor(face.BackgroundColor3)
	end)
	-- Callers toggle `face.Visible`; the wrapper must follow.
	face:GetPropertyChangedSignal("Visible"):Connect(function()
		wrapper.Visible = face.Visible
	end)

	-- Snappy press feedback: the face sinks toward the shadow, then springs back.
	local pressInfo = TweenInfo.new(0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local releaseInfo = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local function press()
		TweenService:Create(face, pressInfo, { Position = UDim2.new(0, 0, 0, depth - 1) }):Play()
	end
	local function release()
		TweenService:Create(face, releaseInfo, { Position = UDim2.new() }):Play()
	end
	face.MouseButton1Down:Connect(press)
	face.MouseButton1Up:Connect(release)
	face.MouseLeave:Connect(release)

	wrapper.Parent = props.Parent
	return face, wrapper
end

return UITheme
