--[[
	RarityStyleUtils.luau — Single source of truth for visual rarity styling.

	Used by InventoryUI (cooler grid, inspector, Pasar Ikan BUY/SELL, Black Market
	picker) and FishingUI (Catch Card) so every fish UI shows the same colors.

	Style fields:
	- accent: crisp border / left accent bar color on dark slate.
	- tint: subtle dark background tint for fish cells and cards.
	- badge: pill badge background (high contrast with badgeText).
	- badgeText: dark text color for badges and pills.
	- text: readable accent text color on dark slate.

	MUTATED is a modifier that layers on top of any rarity: toxic-green accent
	border/glow and a "[Mutated]" pill badge.
]]

local RarityStyleUtils = {}

local DEFAULT_RARITY = "Common"

RarityStyleUtils.STYLES = {
	Common = {
		label = "Common",
		accent = Color3.fromRGB(148, 162, 176),
		tint = Color3.fromRGB(36, 42, 50),
		badge = Color3.fromRGB(168, 180, 192),
		badgeText = Color3.fromRGB(18, 22, 26),
		text = Color3.fromRGB(200, 210, 220),
	},
	Uncommon = {
		label = "Uncommon",
		accent = Color3.fromRGB(84, 196, 146),
		tint = Color3.fromRGB(22, 46, 40),
		badge = Color3.fromRGB(96, 204, 156),
		badgeText = Color3.fromRGB(12, 24, 20),
		text = Color3.fromRGB(136, 226, 186),
	},
	Rare = {
		label = "Rare",
		accent = Color3.fromRGB(232, 176, 72),
		tint = Color3.fromRGB(48, 38, 20),
		badge = Color3.fromRGB(238, 186, 84),
		badgeText = Color3.fromRGB(30, 22, 8),
		text = Color3.fromRGB(255, 208, 120),
	},
	Epic = {
		label = "Epic",
		accent = Color3.fromRGB(176, 108, 244),
		tint = Color3.fromRGB(40, 26, 60),
		badge = Color3.fromRGB(188, 126, 248),
		badgeText = Color3.fromRGB(22, 12, 34),
		text = Color3.fromRGB(214, 166, 255),
	},
}

RarityStyleUtils.MUTATED = {
	label = "[Mutated]",
	accent = Color3.fromRGB(120, 235, 130),
	tint = Color3.fromRGB(22, 44, 28),
	badge = Color3.fromRGB(96, 210, 112),
	badgeText = Color3.fromRGB(10, 24, 12),
	text = Color3.fromRGB(150, 240, 160),
}

-- Returns a known rarity name, or "Common" for nil / unknown values.
function RarityStyleUtils.NormalizeRarity(rarityName: any): string
	if typeof(rarityName) == "string" and RarityStyleUtils.STYLES[rarityName] then
		return rarityName
	end
	return DEFAULT_RARITY
end

function RarityStyleUtils.GetRarityStyle(rarityName: any)
	return RarityStyleUtils.STYLES[RarityStyleUtils.NormalizeRarity(rarityName)]
end

function RarityStyleUtils.GetMutatedStyle()
	return RarityStyleUtils.MUTATED
end

-- Mutated wins over the rarity accent so toxic-green always layers on top.
function RarityStyleUtils.GetBorderColor(rarityName: any, isMutated: any): any
	if isMutated == true then
		return RarityStyleUtils.MUTATED.accent
	end
	return RarityStyleUtils.GetRarityStyle(rarityName).accent
end

function RarityStyleUtils.GetTintColor(rarityName: any, isMutated: any): any
	if isMutated == true then
		return RarityStyleUtils.MUTATED.tint
	end
	return RarityStyleUtils.GetRarityStyle(rarityName).tint
end

function RarityStyleUtils.GetTextColor(rarityName: any, isMutated: any): any
	if isMutated == true then
		return RarityStyleUtils.MUTATED.text
	end
	return RarityStyleUtils.GetRarityStyle(rarityName).text
end

-- Pill badge for a rarity: uppercase label + high-contrast colors.
function RarityStyleUtils.GetBadge(rarityName: any)
	local rarity = RarityStyleUtils.NormalizeRarity(rarityName)
	local style = RarityStyleUtils.STYLES[rarity]
	return {
		text = string.upper(rarity),
		backgroundColor = style.badge,
		textColor = style.badgeText,
	}
end

-- Modifier pill badge, layered next to the rarity badge when isMutated.
function RarityStyleUtils.GetMutatedBadge()
	local style = RarityStyleUtils.MUTATED
	return {
		text = style.label,
		backgroundColor = style.badge,
		textColor = style.badgeText,
	}
end

return RarityStyleUtils
