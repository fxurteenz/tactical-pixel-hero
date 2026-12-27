--!strict
-- Reusable Confirmation Modal (used for Buying Permanent Heroes and Abandoning Active Runs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local UIRoot = script.Parent.Parent
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)

type Scope = Fusion.Scope<typeof(Fusion)>
type ConfirmModalProps = Types.ConfirmModalProps

local function ConfirmModal(scope: Scope, props: ConfirmModalProps, closeSelf: () -> ()): Frame
	local function handleCancel()
		if props.onCancel then
			props.onCancel()
		end
		closeSelf()
	end

	local function handleConfirm()
		closeSelf()
		props.onConfirm()
	end

	return scope:New "Frame" {
		Name = "ConfirmModalRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			-- Click-blocking scrim backdrop
			scope:New "TextButton" {
				Name = "Scrim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.Colors.ModalScrim,
				BackgroundTransparency = 0.35,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				[Fusion.OnEvent "Activated"] = handleCancel,
			},
			PixelPanel(scope, {
				Name = "Dialog",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(420, 220),
				BackgroundColor3 = Theme.Colors.PanelBg,
				BorderColor3 = if props.isDanger then Theme.Colors.Danger else Theme.Colors.AccentGold,
				Padding = 16,
				ZIndex = 5,
				Children = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Vertical,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 14),
					},
					scope:New "TextLabel" {
						Name = "Title",
						Size = UDim2.new(1, 0, 0, 28),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Title,
						Text = props.title,
						TextColor3 = if props.isDanger then Theme.Colors.Danger else Theme.Colors.AccentGold,
						TextSize = 20,
						LayoutOrder = 1,
					},
					scope:New "TextLabel" {
						Name = "Message",
						Size = UDim2.new(1, 0, 0, 74),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Body,
						Text = props.message,
						TextColor3 = Theme.Colors.TextPrimary,
						TextSize = 15,
						TextWrapped = true,
						LayoutOrder = 2,
					},
					scope:New "Frame" {
						Name = "ButtonRow",
						Size = UDim2.new(1, 0, 0, 46),
						BackgroundTransparency = 1,
						LayoutOrder = 3,
						[Fusion.Children] = {
							scope:New "UIListLayout" {
								FillDirection = Enum.FillDirection.Horizontal,
								HorizontalAlignment = Enum.HorizontalAlignment.Center,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 12),
							},
							PixelButton(scope, {
								Name = "CancelBtn",
								Text = props.cancelText,
								Variant = "secondary",
								Size = UDim2.new(0.46, 0, 0, 44),
								LayoutOrder = 1,
								OnClick = handleCancel,
							}),
							PixelButton(scope, {
								Name = "ConfirmBtn",
								Text = props.confirmText,
								Variant = if props.isDanger then "danger" else "success",
								Size = UDim2.new(0.50, 0, 0, 44),
								LayoutOrder = 2,
								OnClick = handleConfirm,
							}),
						},
					},
				},
			}),
		},
	} :: Frame
end

return ConfirmModal
