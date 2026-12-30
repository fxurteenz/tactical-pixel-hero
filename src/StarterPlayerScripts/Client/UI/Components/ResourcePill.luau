--!strict
-- Dark top-bar pill: an icon and one short line of text.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local PixelIcon = require(script.Parent.PixelIcon)
local PixelPanel = require(script.Parent.PixelPanel)
local PixelText = require(script.Parent.PixelText)

type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

export type ResourcePillProps = {
	Name: string,
	Icon: string,
	Text: UsedAs<string>,
	TextColor3: UsedAs<Color3>?,
	MaxTextSize: number?,
	Size: UsedAs<UDim2>,
	LayoutOrder: number?,
}

local ICON_WIDTH = 38

local function ResourcePill(scope: Scope, props: ResourcePillProps): GuiObject
	return PixelPanel(scope, {
		Name = props.Name,
		Size = props.Size,
		Padding = 8,
		LayoutOrder = props.LayoutOrder,
		Children = {
			PixelIcon(scope, {
				Icon = props.Icon,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
			}),
			PixelText(scope, {
				Name = "Value",
				Position = UDim2.fromOffset(ICON_WIDTH, 0),
				Size = UDim2.new(1, -ICON_WIDTH, 1, 0),
				FontFace = Theme.Fonts.Heading,
				Text = props.Text,
				TextColor3 = props.TextColor3 or Theme.Colors.TextPrimary,
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				[Fusion.Children] = scope:New "UITextSizeConstraint" {
					MinTextSize = 9,
					MaxTextSize = props.MaxTextSize or 16,
				},
			}),
		},
	})
end

return ResourcePill
