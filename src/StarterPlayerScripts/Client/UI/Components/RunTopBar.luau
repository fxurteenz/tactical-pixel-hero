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
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)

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
		return "● " .. tostring(if run then run.runGold else 0) .. "G"
	end)

	local supplyText = scope:Computed(function(use)
		local lang = use(state.Language)
		local run = use(state.ActiveRun)
		local cap = if run then run.supplyCap else 5
		local used = if props.SupplyUsed ~= nil then use(props.SupplyUsed) else 0
		if props.SupplyUsed ~= nil then
			return Localization.format(lang, "run_supply_label", { used = used, cap = cap })
		end
		return Localization.format(lang, "prep_supply_cost", { cost = cap })
	end)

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

	-- The right group has a fixed width; the stage name takes what is left
	local supplyWidth = if props.SupplyUsed ~= nil then 118 else 96
	local rightWidth = 88 + supplyWidth + 118 + 44 + 3 * 8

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
				Size = UDim2.new(1, -(rightWidth + 8), 1, 0),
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
						Text = state:Text(scope, props.BackLabelKey),
						Variant = "secondary",
						Size = UDim2.fromOffset(96, 44),
						MinHeight = 44,
						TextSize = 14,
						LayoutOrder = 1,
						OnClick = props.OnBack,
					}),
					PixelPanel(scope, {
						Name = "StagePill",
						Size = UDim2.new(1, -108, 0, 44),
						BackgroundColor3 = Theme.Colors.PanelBg,
						BackgroundTransparency = 0.08,
						Padding = 8,
						LayoutOrder = 2,
						Children = {
							scope:New "TextLabel" {
								Name = "StageLabel",
								Size = UDim2.fromScale(1, 1),
								BackgroundTransparency = 1,
								FontFace = Theme.Fonts.Heading,
								Text = stageTitleText,
								TextColor3 = Theme.Colors.TextPrimary,
								TextScaled = true,
								TextXAlignment = Enum.TextXAlignment.Left,
								[Fusion.Children] = scope:New "UITextSizeConstraint" { MinTextSize = 9, MaxTextSize = 14 },
							},
						},
					}),
				},
			},
			-- Right group: RunGold + Supply + Team & Skills + Settings
			scope:New "Frame" {
				Name = "RightGroup",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.new(0, rightWidth, 1, 0),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					},
					PixelPanel(scope, {
						Name = "RunGoldPill",
						Size = UDim2.fromOffset(88, 44),
						BackgroundColor3 = Theme.Colors.PanelBg,
						BorderColor3 = Theme.Colors.AccentGold,
						Padding = 6,
						LayoutOrder = 1,
						Children = {
							scope:New "TextLabel" {
								Name = "GoldVal",
								Size = UDim2.fromScale(1, 1),
								BackgroundTransparency = 1,
								FontFace = Theme.Fonts.Heading,
								Text = runGoldText,
								TextColor3 = Theme.Colors.AccentGold,
								TextSize = 15,
							},
						},
					}),
					PixelPanel(scope, {
						Name = "SupplyPill",
						Size = UDim2.fromOffset(supplyWidth, 44),
						BackgroundColor3 = Theme.Colors.PanelBg,
						BorderColor3 = scope:Computed(function(use)
							return if use(isSupplyOver) then Theme.Colors.Danger else Theme.Colors.AccentCyan
						end),
						Padding = 6,
						LayoutOrder = 2,
						Children = {
							scope:New "TextLabel" {
								Name = "SupplyVal",
								Size = UDim2.fromScale(1, 1),
								BackgroundTransparency = 1,
								FontFace = Theme.Fonts.Heading,
								Text = supplyText,
								TextColor3 = scope:Computed(function(use)
									return if use(isSupplyOver) then Theme.Colors.Danger else Theme.Colors.AccentCyan
								end),
								TextSize = 14,
							},
						},
					}),
					PixelButton(scope, {
						Name = "TeamSkillBtn",
						Text = state:Text(scope, "run_team_skill_btn"),
						Variant = "primary",
						ShowBadge = hasBagSkills,
						Size = UDim2.fromOffset(118, 44),
						MinHeight = 44,
						TextSize = 14,
						LayoutOrder = 3,
						OnClick = props.OnOpenTeamSkill,
					}),
					PixelButton(scope, {
						Name = "SettingsBtn",
						Text = "⚙",
						Variant = "secondary",
						Size = UDim2.fromOffset(44, 44),
						MinHeight = 44,
						TextSize = 18,
						LayoutOrder = 4,
						OnClick = props.OnOpenSettings,
					}),
				},
			},
		},
	} :: Frame
end

return RunTopBar
