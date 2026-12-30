--!strict
-- One icon from ui_icons, or one skill book from ui_skills, at a whole-number pixel scale.
-- Without the sheets it shows a text glyph (icons) or a rarity-coloured tile (books).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UiSheet = require(ReplicatedStorage.Shared.Config.UiSheet)
local SkillData = require(ReplicatedStorage.Shared.Data.SkillData)

type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

export type PixelIconProps = {
	Name: string?,
	Icon: string?, -- key of UiSheet.Icons
	SkillId: string?, -- key of UiSheet.Skills, instead of Icon
	PixelScale: number?,
	Position: UsedAs<UDim2>?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	ZIndex: number?,
	Visible: UsedAs<boolean>?,
}

local GLYPHS: { [string]: string } = {
	coin = "●",
	star = "★",
	heart = "♥",
	sword = "⚔",
	target = "◎",
	food = "🍞",
	lock = "🔒",
	check = "✓",
	close = "✕",
	plus = "+",
	back = "←",
	play = "▶",
	gear = "⚙",
	skull = "💀",
	flag = "⚑",
	book = "📖",
}

local function PixelIcon(scope: Scope, props: PixelIconProps): GuiObject
	local icon = props.Icon or "star"
	local sheetKey = if props.SkillId then "ui_skills" else "ui_icons"
	local spec = if props.SkillId then UiSheet.Skills[props.SkillId] else UiSheet.Icons[icon]
	local pixelScale = props.PixelScale or Theme.UiPixelScale
	local artSize = if spec then spec.Size else Vector2.new(24, 24)
	local imageId = AssetRegistry.getImageId(sheetKey)

	local shared: { [any]: any } = {
		Name = props.Name or ("Icon_" .. (props.SkillId or icon)),
		Size = UDim2.fromOffset(artSize.X * pixelScale, artSize.Y * pixelScale),
		Position = props.Position or UDim2.fromScale(0, 0),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 2,
		Visible = if props.Visible ~= nil then props.Visible else true,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}

	if imageId ~= "" and spec then
		shared.Image = imageId
		shared.ImageRectOffset = spec.Offset
		shared.ImageRectSize = spec.Size
		shared.ResampleMode = Enum.ResamplerMode.Pixelated
		return scope:New "ImageLabel"(shared) :: GuiObject
	end

	shared.FontFace = Theme.Fonts.Heading
	shared.TextColor3 = Theme.Colors.AccentGold
	shared.TextSize = math.round(artSize.Y * pixelScale * 0.6)
	if props.SkillId then
		local skill = SkillData.ById[props.SkillId]
		shared.BackgroundTransparency = 0
		shared.BackgroundColor3 = if skill then Theme.RarityInk[skill.rarity] else Theme.Colors.PanelSurfaceAlt
		shared.Text = ""
	else
		shared.Text = GLYPHS[string.gsub(icon, "^tiny_", "")] or "•"
	end
	return scope:New "TextLabel"(shared) :: GuiObject
end

return PixelIcon
