--!strict
-- Reusable Confirmation Modal (used for Buying Permanent Heroes and Abandoning Active Runs).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)

local UIRoot = script.Parent.Parent
local PixelDialog = require(UIRoot.Components.PixelDialog)
local PixelButton = require(UIRoot.Components.PixelButton)
local PixelText = require(UIRoot.Components.PixelText)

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

	return PixelDialog(scope, {
		Name = "ConfirmModalRoot",
		Title = props.title,
		RibbonColor = if props.isDanger then "red" else "green",
		Size = Vector2.new(440, 236),
		HasCloseButton = false,
		OnDismiss = handleCancel,
		Children = {
			PixelText(scope, {
				Name = "Message",
				Size = UDim2.new(1, 0, 1, -62),
				Text = props.message,
				TextSize = 16,
				TextWrapped = true,
			}),
			scope:New "Frame" {
				Name = "ButtonRow",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, 52),
				BackgroundTransparency = 1,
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
						Size = UDim2.new(0.4, -6, 0, 48),
						LayoutOrder = 1,
						OnClick = handleCancel,
					}),
					PixelButton(scope, {
						Name = "ConfirmBtn",
						Text = props.confirmText,
						Variant = if props.isDanger then "danger" else "success",
						Size = UDim2.new(0.6, -6, 0, 48),
						LayoutOrder = 2,
						OnClick = handleConfirm,
					}),
				},
			},
		},
	})
end

return ConfirmModal
