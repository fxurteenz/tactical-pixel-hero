--!strict
-- Persistent Lobby TopBar (Full-Viewport Responsive, respects mobile Safe Margins).
-- Supports both MainMenu mode (Player Name + Best Stage) and Sub-Screen mode (Back button + Title).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance

export type TopBarProps = {
	AppState: AppStateInstance,
	Title: Fusion.UsedAs<string>?,
	OnBack: (() -> ())?,
	OnOpenShop: () -> (),
	OnOpenSettings: (() -> ())?,
}

local function TopBar(scope: Scope, props: TopBarProps): Frame
	local state = props.AppState
	local localPlayer = Players.LocalPlayer
	local displayName = if localPlayer then localPlayer.DisplayName else "Player"

	local leftElement: Instance
	if props.OnBack then
		leftElement = scope:New "Frame" {
			Name = "LeftBackGroup",
			Size = UDim2.new(0.55, 0, 1, 0),
			BackgroundTransparency = 1,
			[Fusion.Children] = {
				scope:New "UIListLayout" {
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 12),
				},
				PixelButton(scope, {
					Name = "BackBtn",
					Text = state:Text(scope, "menu_back"),
					Variant = "secondary",
					Size = UDim2.fromOffset(104, 44),
					MinHeight = 44,
					TextSize = 15,
					LayoutOrder = 1,
					OnClick = props.OnBack,
				}),
				scope:New "TextLabel" {
					Name = "ScreenTitle",
					Size = UDim2.new(1, -120, 1, 0),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Title,
					Text = props.Title or "",
					TextColor3 = Theme.Colors.TextPrimary,
					TextSize = 20,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					LayoutOrder = 2,
				},
			},
		}
	else
		local bestText = state:Text(scope, "topbar_best_stage", function(use)
			return { stage = use(state.BestStage) }
		end)

		leftElement = PixelPanel(scope, {
			Name = "ProfilePill",
			Size = UDim2.fromOffset(260, 44),
			BackgroundColor3 = Theme.Colors.PanelBg,
			BackgroundTransparency = 0.12,
			Padding = 8,
			Children = {
				scope:New "UIListLayout" {
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 10),
				},
				scope:New "TextLabel" {
					Name = "PlayerName",
					Size = UDim2.new(0.52, 0, 1, 0),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Heading,
					Text = displayName,
					TextColor3 = Theme.Colors.TextPrimary,
					TextSize = 14,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					LayoutOrder = 1,
				},
				scope:New "Frame" {
					Name = "Divider",
					Size = UDim2.new(0, 2, 0.7, 0),
					BackgroundColor3 = Theme.Colors.BorderDefault,
					BorderSizePixel = 0,
					LayoutOrder = 2,
				},
				scope:New "TextLabel" {
					Name = "BestStage",
					Size = UDim2.new(0.45, -14, 1, 0),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Mono,
					Text = bestText,
					TextColor3 = Theme.Colors.AccentCyan,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Right,
					LayoutOrder = 3,
				},
			},
		})
	end

	local rightChildren: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		},
		-- Permanent Gold Pill + Top-Up '+' button
		PixelPanel(scope, {
			Name = "GoldPill",
			Size = UDim2.fromOffset(156, 44),
			BackgroundColor3 = Theme.Colors.PanelBg,
			BorderColor3 = Theme.Colors.AccentGold,
			Padding = 4,
			LayoutOrder = 1,
			Children = {
				scope:New "UIListLayout" {
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 6),
				},
				scope:New "TextLabel" {
					Name = "GoldText",
					Size = UDim2.new(1, -46, 1, 0),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Heading,
					Text = scope:Computed(function(use)
						return "★ " .. tostring(use(state.PermanentGold))
					end),
					TextColor3 = Theme.Colors.AccentGold,
					TextSize = 16,
					TextXAlignment = Enum.TextXAlignment.Center,
					LayoutOrder = 1,
				},
				PixelButton(scope, {
					Name = "AddGoldBtn",
					Text = "+",
					Variant = "gold",
					Size = UDim2.fromOffset(36, 36),
					MinHeight = 36,
					TextSize = 20,
					LayoutOrder = 2,
					OnClick = props.OnOpenShop,
				}),
			},
		}),
	}

	if props.OnOpenSettings then
		table.insert(
			rightChildren,
			PixelButton(scope, {
				Name = "SettingsBtn",
				Text = state:Text(scope, "topbar_settings"),
				Variant = "secondary",
				Size = UDim2.fromOffset(104, 44),
				MinHeight = 44,
				TextSize = 14,
				LayoutOrder = 2,
				OnClick = props.OnOpenSettings,
			})
		)
	end

	return scope:New "Frame" {
		Name = "TopBar",
		Size = UDim2.new(1, 0, 0, Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2),
		BackgroundTransparency = 1,
		ZIndex = 10,
		[Fusion.Children] = {
			scope:New "UIPadding" {
				PaddingTop = UDim.new(0, Theme.Layout.SafeMarginY),
				PaddingBottom = UDim.new(0, Theme.Layout.SafeMarginY),
				PaddingLeft = UDim.new(0, Theme.Layout.SafeMarginX),
				PaddingRight = UDim.new(0, Theme.Layout.SafeMarginX),
			},
			leftElement,
			scope:New "Frame" {
				Name = "RightGroup",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.new(0.45, 0, 1, 0),
				BackgroundTransparency = 1,
				[Fusion.Children] = rightChildren,
			},
		},
	} :: Frame
end

return TopBar
