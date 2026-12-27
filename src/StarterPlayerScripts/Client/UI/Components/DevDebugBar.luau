--!strict
-- Studio-Only Dev Debug Bar mounted in OverlayLayer (DisplayOrder = 40).
-- Strictly disabled outside Roblox Studio per docs/ARCHITECTURE_CONTRACT.md.
-- Milestone 2 adds +Skill and +Hero quick buttons whenever an ActiveRun exists.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local ShortScreen = require(UIRoot.ShortScreen)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance

export type DevDebugBarProps = {
	AppState: AppStateInstance,
	OnResetNavigate: () -> (),
}

local function DevDebugBar(scope: Scope, props: DevDebugBarProps): GuiObject?
	if not RunService:IsStudio() then
		return nil
	end

	local state = props.AppState
	-- Short phone screens: starts collapsed at the right edge, clear of the grid and the bottom controls
	local isShortScreen = ShortScreen(scope)
	local collapsedChoice = scope:Value(nil :: boolean?)
	local collapsed = scope:Computed(function(use): boolean
		local choice = use(collapsedChoice)
		if choice ~= nil then
			return choice
		end
		return use(isShortScreen)
	end)
	local devLabelText = state:Text(scope, "dev_label")

	local hasActiveRun = scope:Computed(function(use)
		return use(state.ActiveRun) ~= nil
	end)

	return PixelPanel(scope, {
		Name = "DevDebugBar",
		AnchorPoint = scope:Computed(function(use)
			return if use(isShortScreen) then Vector2.new(1, 0) else Vector2.new(0.5, 1)
		end),
		Position = scope:Computed(function(use)
			return if use(isShortScreen) then UDim2.new(1, -2, 0, 74) else UDim2.new(0.5, 0, 1, -6)
		end),
		Size = scope:Computed(function(use)
			if use(collapsed) then
				return UDim2.fromOffset(if use(isShortScreen) then 76 else 140, 34)
			end
			return if use(hasActiveRun)
				then UDim2.fromOffset(666, 42)
				else UDim2.fromOffset(476, 42)
		end),
		BackgroundColor3 = Theme.Colors.BackdropDark,
		BackgroundTransparency = 0.12,
		BorderColor3 = Theme.Colors.AccentCyan,
		Padding = 4,
		ZIndex = 50,
		Children = {
			scope:New "UIListLayout" {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			},
			PixelButton(scope, {
				Name = "ToggleCollapse",
				Text = scope:Computed(function(use)
					local label = use(devLabelText)
					return if use(collapsed) then (label .. " ▲") else (label .. " ▼")
				end),
				Variant = "ghost",
				Size = scope:Computed(function(use)
					return UDim2.fromOffset(if use(isShortScreen) then 66 else 118, 32)
				end),
				MinHeight = 32,
				TextSize = 11,
				LayoutOrder = 1,
				OnClick = function()
					collapsedChoice:set(not Fusion.peek(collapsed))
				end,
			}),
			scope:New "Frame" {
				Name = "Actions",
				Size = UDim2.new(1, -126, 1, 0),
				BackgroundTransparency = 1,
				Visible = scope:Computed(function(use)
					return not use(collapsed)
				end),
				LayoutOrder = 2,
				[Fusion.Children] = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 6),
					},
					PixelButton(scope, {
						Name = "AddGoldBtn",
						Text = state:Text(scope, "dev_add_gold"),
						Variant = "gold",
						Size = UDim2.fromOffset(78, 32),
						MinHeight = 32,
						TextSize = 12,
						LayoutOrder = 1,
						OnClick = function()
							state:DevAddGold(200)
						end,
					}),
					PixelButton(scope, {
						Name = "ToggleRunBtn",
						Text = state:Text(scope, "dev_toggle_run"),
						Variant = "secondary",
						Size = UDim2.fromOffset(108, 32),
						MinHeight = 32,
						TextSize = 12,
						LayoutOrder = 2,
						OnClick = function()
							state:DevToggleActiveRun()
						end,
					}),
					scope:New "Frame" {
						Name = "RunOnlyDevGroup",
						Size = UDim2.fromOffset(186, 32),
						BackgroundTransparency = 1,
						Visible = hasActiveRun,
						LayoutOrder = 3,
						[Fusion.Children] = {
							scope:New "UIListLayout" {
								FillDirection = Enum.FillDirection.Horizontal,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 6),
							},
							PixelButton(scope, {
								Name = "AddSkillBtn",
								Text = state:Text(scope, "dev_add_skill"),
								Variant = "success",
								Size = UDim2.fromOffset(86, 32),
								MinHeight = 32,
								TextSize = 12,
								LayoutOrder = 1,
								OnClick = function()
									state:DevAddRandomSkill()
								end,
							}),
							PixelButton(scope, {
								Name = "AddHeroBtn",
								Text = state:Text(scope, "dev_add_hero"),
								Variant = "primary",
								Size = UDim2.fromOffset(94, 32),
								MinHeight = 32,
								TextSize = 12,
								LayoutOrder = 2,
								OnClick = function()
									state:DevAddHeroToTeam()
								end,
							}),
						},
					},
					PixelButton(scope, {
						Name = "ResetBtn",
						Text = state:Text(scope, "dev_reset"),
						Variant = "danger",
						Size = UDim2.fromOffset(112, 32),
						MinHeight = 32,
						TextSize = 12,
						LayoutOrder = 4,
						OnClick = function()
							state:DevResetProfile()
							props.OnResetNavigate()
						end,
					}),
				},
			},
		},
	})
end

return DevDebugBar
