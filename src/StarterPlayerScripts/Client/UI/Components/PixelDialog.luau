--!strict
-- Standard modal window: dark scrim, parchment panel, ribbon title and a round-off close button.
-- Tapping the scrim calls OnDismiss, the same as the close button.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local UIRoot = script.Parent.Parent
local FitScale = require(UIRoot.FitScale)
local PixelButton = require(script.Parent.PixelButton)
local PixelPanel = require(script.Parent.PixelPanel)
local Ribbon = require(script.Parent.Ribbon)

type Scope = Fusion.Scope<typeof(Fusion)>

export type PixelDialogProps = {
	Name: string,
	Title: Fusion.UsedAs<string>,
	RibbonColor: Ribbon.RibbonColor?,
	RibbonWidth: number?,
	Size: Vector2, -- shrinks to fit small screens
	Padding: number?,
	HasCloseButton: boolean?,
	OnDismiss: () -> (),
	Children: Fusion.Child?, -- inside the panel, below the ribbon
}

local RIBBON_HEIGHT = 48
local RIBBON_LIFT = 14 -- how far the ribbon stands above the panel edge
local EDGE = 20

local function PixelDialog(scope: Scope, props: PixelDialogProps): Frame
	local pad = props.Padding or 26
	local topPad = RIBBON_HEIGHT - RIBBON_LIFT + 10

	return scope:New "Frame" {
		Name = props.Name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			-- Click-blocking scrim backdrop
			scope:New "TextButton" {
				Name = "Scrim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.Colors.ModalScrim,
				BackgroundTransparency = 0.3,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				[Fusion.OnEvent "Activated"] = props.OnDismiss,
			},
			PixelPanel(scope, {
				Name = "Dialog",
				Frame = "panel",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, RIBBON_LIFT // 2),
				Size = UDim2.fromOffset(props.Size.X, props.Size.Y),
				Padding = 0,
				ZIndex = 5,
				Children = scope:New "Frame" {
					Name = "Body",
					Position = UDim2.fromOffset(pad, topPad),
					Size = UDim2.new(1, -2 * pad, 1, -(topPad + pad - 4)),
					BackgroundTransparency = 1,
					[Fusion.Children] = props.Children,
				},
				Overlay = {
					FitScale(scope, props.Size + Vector2.new(2 * EDGE, RIBBON_LIFT + EDGE)),
					Ribbon(scope, {
						Text = props.Title,
						Color = props.RibbonColor or "red",
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, -RIBBON_LIFT),
						Size = UDim2.fromOffset(props.RibbonWidth or 320, RIBBON_HEIGHT),
					}),
					if props.HasCloseButton ~= false
						then PixelButton(scope, {
							Name = "CloseBtn",
							Icon = "close",
							Variant = "danger",
							AnchorPoint = Vector2.new(1, 0),
							Position = UDim2.new(1, 12, 0, -12),
							Size = UDim2.fromOffset(48, 48),
							ZIndex = 7,
							OnClick = props.OnDismiss,
						})
						else nil,
				} :: { any },
			}),
		},
	} :: Frame
end

return PixelDialog
