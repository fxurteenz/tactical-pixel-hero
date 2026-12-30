--!strict
-- Shared Top HUD Bar for Run Loop screens (RouteMapScreen & BattlePrepScreen).
-- Full-Viewport Responsive with safe margins: Back button, Stage/Zone info, Run Gold, Supply, Team & Skills, Settings.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local StageData = require(ReplicatedStorage.Shared.Data.StageData)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local ShortScreen = require(UIRoot.ShortScreen)
local PixelButton = require(UIRoot.Components.PixelButton)
local ResourcePill = require(UIRoot.Components.ResourcePill)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance

export type RunTopBarProps = {
	AppState: AppStateInstance,
	BackLabelKey: string,
	SupplyUsed: Fusion.UsedAs<number>?,
	OnBack: () -> (),
	OnOpenTeamSkill: () -> (),
	OnOpenSettings: () -> (),
}

local GOLD_WIDTH = 92
local TEAM_WIDTH = 146

local function RunTopBar(scope: Scope, props: RunTopBarProps): Frame
	local state = props.AppState

	local stageTitleText = scope:Computed(function(use)
		local lang = use(state.Language)
		local run = use(state.ActiveRun)
		local stageNum = if run then run.stageNumber else 1
		local mapIdx = if run then run.mapIndex else 1
		local stageDef = StageData.getStage(stageNum)
		return Localization.format(lang, "run_stage_label", {
			map = mapIdx,
			stage = stageNum,
			zone = Localization.t(lang, stageDef.zoneNameKey),
		})
	end)

	local runGoldText = scope:Computed(function(use)
		local run = use(state.ActiveRun)
		return tostring(if run then run.runGold else 0)
	end)

	local supplyText = scope:Computed(function(use)
		local run = use(state.ActiveRun)
		local cap = if run then run.supplyCap else 5
		if props.SupplyUsed ~= nil then
			return string.format("%d/%d", use(props.SupplyUsed), cap)
		end
		return tostring(cap)
	end)

	local teamSkillText = state:Text(scope, "run_team_skill_btn")

	local isSupplyOver = scope:Computed(function(use)
		if props.SupplyUsed == nil then
			return false
		end
		local run = use(state.ActiveRun)
		local cap = if run then run.supplyCap else 5
		return use(props.SupplyUsed) > cap
	end)

	local hasBagSkills = scope:Computed(function(use)
		local run = use(state.ActiveRun)
		return run ~= nil and #run.skillBag > 0
	end)

	-- The right group has a fixed width; the stage name takes what is left.
	-- Short phone screens drop the words from the team button, its book icon stays.
	local isShortScreen = ShortScreen(scope)
	local supplyWidth = if props.SupplyUsed ~= nil then 100 else 86
	local rightWidth = scope:Computed(function(use): number
		return GOLD_WIDTH + supplyWidth + (if use(isShortScreen) then 48 else TEAM_WIDTH) + 48 + 3 * 8
	end)

	return scope:New "Frame" {
		Name = "RunTopBar",
		Size = UDim2.new(1, 0, 0, Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2),
		BackgroundTransparency = 1,
		ZIndex = 20,
		[Fusion.Children] = {
			scope:New "UIPadding" {
				PaddingTop = UDim.new(0, Theme.Layout.SafeMarginY),
				PaddingBottom = UDim.new(0, Theme.Layout.SafeMarginY),
				PaddingLeft = UDim.new(0, Theme.Layout.SafeMarginX),
				PaddingRight = UDim.new(0, Theme.Layout.SafeMarginX),
			},
			-- Left group: Back + Stage/Zone Pill
			scope:New "Frame" {
				Name = "LeftGroup",
				Size = scope:Computed(function(use)
					return UDim2.new(1, -(use(rightWidth) + 8), 1, 0)
				end),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UISizeConstraint" { MaxSize = Vector2.new(620, math.huge) },
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					},
					PixelButton(scope, {
						Name = "BackBtn",
						Icon = "back",
						Text = state:Text(scope, props.BackLabelKey),
						Variant = "secondary",
						Size = UDim2.fromOffset(112, 44),
						TextSize = 15,
						LayoutOrder = 1,
						OnClick = props.OnBack,
					}),
					ResourcePill(scope, {
						Name = "StagePill",
						Icon = "flag",
						Text = stageTitleText,
						Size = UDim2.new(1, -120, 0, 44),
						MaxTextSize = 15,
						LayoutOrder = 2,
					}),
				},
			},
			-- Right group: RunGold + Supply + Team & Skills + Settings
			scope:New "Frame" {
				Name = "RightGroup",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = scope:Computed(function(use)
					return UDim2.new(0, use(rightWidth), 1, 0)
				end),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					},
					ResourcePill(scope, {
						Name = "RunGoldPill",
						Icon = "coin",
						Text = runGoldText,
						Size = UDim2.fromOffset(GOLD_WIDTH, 44),
						LayoutOrder = 1,
					}),
					ResourcePill(scope, {
						Name = "SupplyPill",
						Icon = "food",
						Text = supplyText,
						TextColor3 = scope:Computed(function(use)
							return if use(isSupplyOver) then Theme.Colors.Danger else Theme.Colors.TextPrimary
						end),
						Size = UDim2.fromOffset(supplyWidth, 44),
						LayoutOrder = 2,
					}),
					PixelButton(scope, {
						Name = "TeamSkillBtn",
						Icon = "book",
						Text = scope:Computed(function(use)
							return if use(isShortScreen) then "" else use(teamSkillText)
						end),
						Variant = "secondary",
						ShowBadge = hasBagSkills,
						Size = scope:Computed(function(use)
							return UDim2.fromOffset(if use(isShortScreen) then 48 else TEAM_WIDTH, 44)
						end),
						TextSize = 14,
						LayoutOrder = 3,
						OnClick = props.OnOpenTeamSkill,
					}),
					PixelButton(scope, {
						Name = "SettingsBtn",
						Icon = "gear",
						Variant = "secondary",
						Size = UDim2.fromOffset(48, 44),
						LayoutOrder = 4,
						OnClick = props.OnOpenSettings,
					}),
				},
			},
		},
	} :: Frame
end

return RunTopBar
