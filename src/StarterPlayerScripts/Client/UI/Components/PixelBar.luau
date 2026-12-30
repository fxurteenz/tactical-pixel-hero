--!strict
-- Framed progress bar (health, loading) with an optional caption on top.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local PixelText = require(script.Parent.PixelText)
local UiSkin = require(script.Parent.UiSkin)

type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

export type PixelBarProps = {
	Name: string?,
	Fill: "green" | "gold" | "red" | "blue",
	Ratio: UsedAs<number>,
	Text: UsedAs<string>?,
	PixelScale: number?,
	Size: UsedAs<UDim2>,
	Position: UsedAs<UDim2>?,
	LayoutOrder: number?,
}

local BORDER_PX = 3

local function PixelBar(scope: Scope, props: PixelBarProps): GuiObject
	local pixelScale = props.PixelScale or Theme.UiPixelScale
	local border = BORDER_PX * pixelScale
	local className = if UiSkin.HasImage("ui_kit") then "ImageLabel" else "Frame"

	local fill = UiSkin.FrameProps(scope, "fill_" .. props.Fill, pixelScale)
	fill.Name = "Fill"
	fill.Size = scope:Computed(function(use)
		return UDim2.fromScale(math.clamp(use(props.Ratio), 0, 1), 1)
	end)

	local bar = UiSkin.FrameProps(scope, "bar", pixelScale)
	bar.Name = props.Name or "PixelBar"
	bar.Size = props.Size
	bar.Position = props.Position or UDim2.fromScale(0, 0)
	bar.LayoutOrder = props.LayoutOrder or 0
	bar.ZIndex = 2
	bar[Fusion.Children] = {
		scope:New "Frame" {
			Name = "Track",
			Position = UDim2.fromOffset(border, border),
			Size = UDim2.new(1, -2 * border, 1, -2 * border),
			BackgroundTransparency = 1,
			[Fusion.Children] = scope:New(className)(fill),
		},
		if props.Text ~= nil
			then PixelText(scope, {
				Name = "Caption",
				Text = props.Text,
				TextColor3 = Theme.Colors.TextPrimary,
				TextStrokeColor3 = Theme.Colors.BorderDark,
				TextStrokeTransparency = 0.2,
				TextSize = 12,
				ZIndex = 3,
			})
			else nil,
	} :: { any }
	return scope:New(className)(bar) :: GuiObject
end

return PixelBar
