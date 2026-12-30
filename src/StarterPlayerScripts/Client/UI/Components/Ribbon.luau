--!strict
-- Ribbon title that sits on the top edge of a window or card.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local PixelText = require(script.Parent.PixelText)
local UiSkin = require(script.Parent.UiSkin)

type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

export type RibbonColor = "red" | "green" | "blue" | "purple" | "brown"

export type RibbonProps = {
	Name: string?,
	Text: UsedAs<string>,
	Color: RibbonColor,
	Size: UsedAs<UDim2>, -- drawn for a height of 48; 36 for small cards
	Position: UsedAs<UDim2>?,
	AnchorPoint: Vector2?,
	MaxWidth: number?,
	TextSize: number?,
	PixelScale: number?,
	LayoutOrder: number?,
	ZIndex: number?,
}

local RIBBON_ART_HEIGHT = 24
local LIP_ART_HEIGHT = 4 -- the hanging tails below the text band

local function Ribbon(scope: Scope, props: RibbonProps): GuiObject
	local pixelScale = props.PixelScale or Theme.UiPixelScale
	local ribbon = UiSkin.FrameProps(scope, "ribbon_" .. props.Color, pixelScale)
	ribbon.Name = props.Name or "Ribbon"
	ribbon.Size = props.Size
	ribbon.Position = props.Position or UDim2.fromScale(0, 0)
	ribbon.AnchorPoint = props.AnchorPoint or Vector2.zero
	ribbon.LayoutOrder = props.LayoutOrder or 0
	ribbon.ZIndex = props.ZIndex or 6
	local title = PixelText(scope, {
		Name = "Title",
		Position = UDim2.new(0, 11 * pixelScale, 0, 0),
		Size = UDim2.new(1, -22 * pixelScale, 1 - LIP_ART_HEIGHT / RIBBON_ART_HEIGHT, 0),
		FontFace = Theme.Fonts.Title,
		Text = props.Text,
		TextColor3 = Theme.Colors.TextPrimary,
		TextStrokeColor3 = Theme.Colors.BorderDark,
		TextStrokeTransparency = 0.45,
		TextScaled = true,
		ZIndex = 2,
		[Fusion.Children] = scope:New "UITextSizeConstraint" { MinTextSize = 9, MaxTextSize = props.TextSize or 20 },
	})
	ribbon[Fusion.Children] = {
		title,
		if props.MaxWidth
			then scope:New "UISizeConstraint" { MaxSize = Vector2.new(props.MaxWidth, math.huge) }
			else nil,
	} :: { any }
	return scope:New(if UiSkin.HasImage("ui_kit") then "ImageLabel" else "Frame")(ribbon) :: GuiObject
end

return Ribbon
