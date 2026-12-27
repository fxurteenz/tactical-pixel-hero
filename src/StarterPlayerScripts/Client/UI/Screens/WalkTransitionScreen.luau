--!strict
-- Screen 5: WalkTransitionScreen (3-second top-down marching scene on StageRoot 480x224, tap anywhere to skip).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local StageData = require(ReplicatedStorage.Shared.Data.StageData)

local ClientRoot = script.Parent.Parent.Parent
local StageScaler = require(ClientRoot.Engine2D.StageScaler)
local BattleStageView = require(ClientRoot.Engine2D.BattleStageView)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelPanel = require(UIRoot.Components.PixelPanel)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type StageScalerInstance = StageScaler.StageScalerInstance

export type WalkTransitionParams = {
	AppState: AppStateInstance,
	StageScaler: StageScalerInstance,
	StageNumber: number,
	OnFinished: () -> (),
}

local WALK_DURATION_SECONDS = 3.0

local function WalkTransitionScreen(scope: Scope, params: WalkTransitionParams): Frame
	local state = params.AppState
	local stageDef = StageData.getStage(params.StageNumber)
	local run = Fusion.peek(state.ActiveRun)
	local team = if run then run.team else {}

	-- Mount imperative 60 FPS scrolling walk scene on StageLayer (StageRoot 480x224)
	local cleanupWalkStage = BattleStageView.MountWalkScene(params.StageScaler, stageDef, team)

	local finished = false
	local function completeOnce()
		if finished then
			return
		end
		finished = true
		params.OnFinished()
	end

	table.insert(scope, function()
		finished = true
		cleanupWalkStage()
	end)

	task.delay(WALK_DURATION_SECONDS, completeOnce)

	local bannerText = scope:Computed(function(use)
		local lang = use(state.Language)
		return Localization.format(lang, "walk_entering_stage", {
			stage = stageDef.stage,
			zone = Localization.t(lang, stageDef.zoneNameKey),
		})
	end)

	return scope:New "Frame" {
		Name = "WalkTransitionScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			-- Fullscreen tap-to-skip catcher
			scope:New "TextButton" {
				Name = "SkipCatcher",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = "",
				ZIndex = 1,
				[Fusion.OnEvent "Activated"] = completeOnce,
			},
			-- Top Stage Announcement Banner
			PixelPanel(scope, {
				Name = "StageBanner",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 18),
				Size = UDim2.fromOffset(420, 46),
				BackgroundColor3 = Theme.Colors.BackdropDark,
				BackgroundTransparency = 0.15,
				BorderColor3 = if stageDef.isBossStage then Theme.Colors.Danger else Theme.Colors.AccentGold,
				Padding = 8,
				ZIndex = 5,
				Children = {
					scope:New "TextLabel" {
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Title,
						Text = bannerText,
						TextColor3 = if stageDef.isBossStage then Theme.Colors.Danger else Theme.Colors.AccentGold,
						TextSize = 18,
					},
				},
			}),
			-- Bottom-right Skip Hint Pill
			PixelPanel(scope, {
				Name = "SkipHintPill",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -20, 1, -56),
				Size = UDim2.fromOffset(210, 36),
				BackgroundColor3 = Theme.Colors.BackdropDark,
				BackgroundTransparency = 0.20,
				BorderColor3 = Theme.Colors.BorderLight,
				Padding = 6,
				ZIndex = 5,
				Children = {
					scope:New "TextLabel" {
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Heading,
						Text = state:Text(scope, "walk_skip_hint"),
						TextColor3 = Theme.Colors.TextPrimary,
						TextSize = 13,
					},
				},
			}),
		},
	} :: Frame
end

return WalkTransitionScreen
