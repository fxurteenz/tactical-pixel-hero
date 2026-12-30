--!strict
-- Persistent Lobby TopBar (Full-Viewport Responsive, respects mobile Safe Margins).
-- Supports both MainMenu mode (Player Name + Best Stage) and Sub-Screen mode (Back button + ribbon title).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelButton = require(UIRoot.Components.PixelButton)
local ResourcePill = require(UIRoot.Components.ResourcePill)
local Ribbon = require(UIRoot.Components.Ribbon)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance

export type TopBarProps = {
	AppState: AppStateInstance,
	Title: Fusion.UsedAs<string>?,
	OnBack: (() -> ())?,
	OnOpenShop: () -> (),
	OnOpenSettings: (() -> ())?,
}

-- Room the ribbon title leaves on each side for the back button and the gold pill
local SIDE_WIDTH = 176

local function TopBar(scope: Scope, props: TopBarProps): Frame
	local state = props.AppState
	local localPlayer = Players.LocalPlayer
	local displayName = if localPlayer then localPlayer.DisplayName else "Player"

	local leftChildren: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		},
	}
	if props.OnBack then
		table.insert(
			leftChildren,
			PixelButton(scope, {
				Name = "BackBtn",
				Icon = "back",
				Text = state:Text(scope, "menu_back"),
				Variant = "secondary",
				Size = UDim2.fromOffset(108, 44),
				TextSize = 15,
				LayoutOrder = 1,
				OnClick = props.OnBack,
			})
		)
	else
		table.insert(
			leftChildren,
			ResourcePill(scope, {
				Name = "ProfilePill",
				Icon = "helm",
				Text = displayName,
				Size = UDim2.new(0.42, 0, 0, 44),
				LayoutOrder = 1,
			})
		)
		table.insert(
			leftChildren,
			ResourcePill(scope, {
				Name = "BestStagePill",
				Icon = "flag",
				Text = state:Text(scope, "topbar_best_stage", function(use)
					return { stage = use(state.BestStage) }
				end),
				Size = UDim2.new(0.58, -8, 0, 44),
				LayoutOrder = 2,
			})
		)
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
		ResourcePill(scope, {
			Name = "GoldPill",
			Icon = "star",
			Text = scope:Computed(function(use)
				return tostring(use(state.PermanentGold))
			end),
			Size = UDim2.fromOffset(108, 44),
			LayoutOrder = 1,
		}),
		PixelButton(scope, {
			Name = "AddGoldBtn",
			Icon = "plus",
			Variant = "success",
			Size = UDim2.fromOffset(44, 44),
			LayoutOrder = 2,
			OnClick = props.OnOpenShop,
		}),
	}

	if props.OnOpenSettings then
		table.insert(
			rightChildren,
			PixelButton(scope, {
				Name = "SettingsBtn",
				Icon = "gear",
				Variant = "secondary",
				Size = UDim2.fromOffset(48, 44),
				LayoutOrder = 3,
				OnClick = props.OnOpenSettings,
			})
		)
	end

	local center: Instance? = nil
	if props.Title ~= nil then
		center = Ribbon(scope, {
			Name = "ScreenTitle",
			Text = props.Title,
			Color = "red",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -2 * SIDE_WIDTH, 0, 48),
			MaxWidth = 360,
		})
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
			scope:New "Frame" {
				Name = "LeftGroup",
				Size = UDim2.new(0.55, 0, 1, 0),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UISizeConstraint" { MaxSize = Vector2.new(420, math.huge) },
					leftChildren,
				},
			},
			center :: any,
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
