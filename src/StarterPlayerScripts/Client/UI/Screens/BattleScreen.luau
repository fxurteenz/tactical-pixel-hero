--!strict
-- Screen 7: BattleScreen. Plays the stored fight through BattleReplayPlayer, then shows the result.
-- Won: rewards and hero summary, then back to the map. Lost: pay to fight again, or end the run.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local StageData = require(ReplicatedStorage.Shared.Data.StageData)

local ClientRoot = script.Parent.Parent.Parent
local StageScaler = require(ClientRoot.Engine2D.StageScaler)
local BattleReplayPlayer = require(ClientRoot.Engine2D.BattleReplayPlayer)
local GameClientService = require(ClientRoot.Services.GameClientService)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type StageScalerInstance = StageScaler.StageScalerInstance
type CombatReplayLog = Types.CombatReplayLog

export type BattleScreenParams = {
	AppState: AppStateInstance,
	StageScaler: StageScalerInstance,
	StageNumber: number,
	ReplayLog: CombatReplayLog,
	OnBackToMap: () -> (),
	OnRetry: () -> (),
	OnExitToMenu: () -> (),
}

local ROW_HEIGHT = 24
local COLUMNS = { 0.34, 0.15, 0.15, 0.13, 0.23 } -- share of the row width

local function BattleScreen(scope: Scope, params: BattleScreenParams): Frame
	local state = params.AppState
	local log = params.ReplayLog
	local stageDef = StageData.getStage(params.StageNumber)
	local isFinished = scope:Value(false)

	local combatSpeed = scope:Computed(function(use): number
		return use(state.Settings).combatSpeed
	end)

	local replay = BattleReplayPlayer.Mount(params.StageScaler, stageDef, log, Fusion.peek(combatSpeed), function()
		isFinished:set(true)
	end)
	table.insert(scope, function()
		replay:Destroy()
	end)
	scope:Observer(combatSpeed):onChange(function()
		replay:SetSpeed(Fusion.peek(combatSpeed))
	end)

	local function createRow(order: number, color: Color3, font: Font, texts: { Fusion.UsedAs<string> }): Frame
		local cells: { any } = {
			scope:New "UIListLayout" {
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
			},
		}
		for i, text in ipairs(texts) do
			table.insert(
				cells,
				scope:New "TextLabel" {
					Size = UDim2.fromScale(COLUMNS[i], 1),
					BackgroundTransparency = 1,
					FontFace = font,
					Text = text,
					TextColor3 = color,
					TextSize = 14,
					TextXAlignment = if i == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
					TextTruncate = Enum.TextTruncate.AtEnd,
					LayoutOrder = i,
				}
			)
		end
		return scope:New "Frame" {
			Name = "Row" .. order,
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			[Fusion.Children] = cells,
		} :: Frame
	end

	local run = Fusion.peek(state.ActiveRun)
	local teamById: { [string]: Types.RunHeroInstance } = {}
	for _, inst in ipairs(if run then run.team else {}) do
		teamById[inst.instanceId] = inst
	end

	local rows: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
	}
	local heroCount = 0
	for _, summary in ipairs(log.summary) do
		local inst = teamById[summary.unitId]
		local def = if inst then HeroData.ById[inst.heroId] else nil
		if inst and def then
			heroCount += 1
			local hpText = scope:Computed(function(use): string
				local lang = use(state.Language)
				if summary.survived then
					return string.format("%d/%d", math.max(1, math.round(summary.hpAfter)), summary.maxHp)
				elseif log.won then
					return Localization.format(lang, "battle_fallen_hp", {
						hp = math.round(EconomyConfig.FallenHeroReturnHpRatio * 100) .. "%",
					})
				end
				return Localization.t(lang, "battle_fallen")
			end)
			table.insert(
				rows,
				createRow(
					heroCount,
					if summary.survived then Theme.Colors.TextPrimary else Theme.Colors.TextMuted,
					Theme.Fonts.Body,
					{
						state:Text(scope, def.nameKey),
						tostring(math.round(summary.damageDealt)),
						tostring(math.round(summary.damageTaken)),
						tostring(summary.kills),
						hpText,
					}
				)
			)
		end
	end

	-- One result action per screen, even on a double tap during the fade
	local hasActed = false
	local function actOnce(action: () -> ())
		if not hasActed then
			hasActed = true
			action()
		end
	end

	local titleKey = if log.won
		then "battle_won_title"
		elseif log.reason == "timeout" then "battle_timeout_title"
		else "battle_lost_title"
	local accent = if log.won then Theme.Colors.AccentGold else Theme.Colors.Danger

	local buttons: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
		},
	}
	if log.won then
		table.insert(
			buttons,
			PixelButton(scope, {
				Name = "ContinueBtn",
				Text = state:Text(scope, "battle_continue"),
				Variant = "success",
				Size = UDim2.fromOffset(220, 46),
				OnClick = function()
					actOnce(function()
						state:CompleteBattle()
						params.OnBackToMap()
					end)
				end,
			})
		)
	else
		local cost = EconomyConfig.RetryPermanentGoldCost
		local canRetry = scope:Computed(function(use): boolean
			return use(state.PermanentGold) >= cost
		end)
		table.insert(
			buttons,
			PixelButton(scope, {
				Name = "RetryBtn",
				Text = scope:Computed(function(use): string
					local lang = use(state.Language)
					if use(canRetry) then
						return Localization.format(lang, "battle_retry", { cost = cost })
					end
					return Localization.format(lang, "battle_retry_poor", { have = use(state.PermanentGold), cost = cost })
				end),
				Variant = "gold",
				Disabled = scope:Computed(function(use): boolean
					return not use(canRetry)
				end),
				Size = UDim2.new(0.5, -5, 0, 46),
				TextSize = 13,
				LayoutOrder = 1,
				OnClick = function()
					if hasActed or not Fusion.peek(canRetry) then
						return
					end
					actOnce(function()
						state:RetryAfterDefeat("permanent_gold")
						params.OnRetry()
					end)
				end,
			})
		)
		table.insert(
			buttons,
			PixelButton(scope, {
				Name = "EndRunBtn",
				Text = state:Text(scope, "battle_end_run", function()
					return { reward = if run then GameClientService.ComputeAbandonReward(run) else 0 }
				end),
				Variant = "secondary",
				Size = UDim2.new(0.5, -5, 0, 46),
				TextSize = 13,
				LayoutOrder = 2,
				OnClick = function()
					actOnce(function()
						state:AbandonRun()
						params.OnExitToMenu()
					end)
				end,
			})
		)
	end

	-- Up to 3 heroes fit without scrolling, also on a 375 px high phone
	local listHeight = math.min(heroCount, 3) * ROW_HEIGHT

	return scope:New "Frame" {
		Name = "BattleScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			PixelButton(scope, {
				Name = "ExitToMenuBtn",
				Text = state:Text(scope, "battle_exit_menu"),
				Variant = "ghost",
				Position = UDim2.fromOffset(Theme.Layout.SafeMarginX, Theme.Layout.SafeMarginY),
				Size = UDim2.fromOffset(92, 44),
				TextSize = 14,
				OnClick = function()
					actOnce(params.OnExitToMenu)
				end,
			}),
			PixelPanel(scope, {
				Name = "StageTitle",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, Theme.Layout.SafeMarginY),
				Size = UDim2.fromOffset(280, 36),
				BackgroundColor3 = Theme.Colors.BackdropDark,
				BackgroundTransparency = 0.2,
				BorderColor3 = Theme.Colors.BorderDefault,
				Padding = 6,
				Children = scope:New "TextLabel" {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Heading,
					Text = scope:Computed(function(use)
						local lang = use(state.Language)
						return Localization.format(lang, "battle_stage_title", {
							stage = stageDef.stage,
							zone = Localization.t(lang, stageDef.zoneNameKey),
						})
					end),
					TextColor3 = Theme.Colors.TextPrimary,
					TextSize = 15,
				},
			}),
			PixelButton(scope, {
				Name = "SpeedBtn",
				Text = state:Text(scope, "battle_speed", function(use)
					return { n = use(combatSpeed) }
				end),
				Variant = "secondary",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -Theme.Layout.SafeMarginX, 0, Theme.Layout.SafeMarginY),
				Size = UDim2.fromOffset(128, 44),
				TextSize = 14,
				OnClick = function()
					state:UpdateSettings({ combatSpeed = if Fusion.peek(combatSpeed) == 1 then 2 else 1 })
				end,
			}),
			PixelPanel(scope, {
				Name = "ResultPanel",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.52),
				Size = UDim2.new(0, 500, 0, 176 + listHeight),
				Visible = isFinished,
				BackgroundColor3 = Theme.Colors.PanelBg,
				BackgroundTransparency = 0.04,
				BorderColor3 = accent,
				Padding = 12,
				ZIndex = 10,
				Children = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 6),
					},
					scope:New "TextLabel" {
						Name = "Title",
						Size = UDim2.new(1, 0, 0, 28),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Title,
						Text = state:Text(scope, titleKey),
						TextColor3 = accent,
						TextSize = 22,
						LayoutOrder = 1,
					},
					scope:New "TextLabel" {
						Name = "Detail",
						Size = UDim2.new(1, 0, 0, 20),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Body,
						Text = if log.won
							then state:Text(scope, "battle_reward", function()
								return { gold = stageDef.rewardGold, exp = stageDef.rewardExp }
							end)
							else state:Text(scope, "battle_lost_hint"),
						TextColor3 = Theme.Colors.TextPrimary,
						TextSize = 14,
						TextTruncate = Enum.TextTruncate.AtEnd,
						LayoutOrder = 2,
					},
					scope:New "Frame" {
						Name = "Header",
						Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
						BackgroundTransparency = 1,
						LayoutOrder = 3,
						[Fusion.Children] = createRow(0, Theme.Colors.TextSecondary, Theme.Fonts.Heading, {
							state:Text(scope, "battle_col_hero"),
							state:Text(scope, "battle_col_damage"),
							state:Text(scope, "battle_col_taken"),
							state:Text(scope, "battle_col_kills"),
							state:Text(scope, "battle_col_hp"),
						}),
					},
					scope:New "ScrollingFrame" {
						Name = "HeroRows",
						Size = UDim2.new(1, 0, 0, listHeight),
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ScrollBarThickness = 4,
						ScrollingDirection = Enum.ScrollingDirection.Y,
						AutomaticCanvasSize = Enum.AutomaticSize.Y,
						CanvasSize = UDim2.fromOffset(0, 0),
						LayoutOrder = 4,
						[Fusion.Children] = rows,
					},
					scope:New "Frame" {
						Name = "Actions",
						Size = UDim2.new(1, 0, 0, 50),
						BackgroundTransparency = 1,
						LayoutOrder = 5,
						[Fusion.Children] = buttons,
					},
				},
			}),
		},
	} :: Frame
end

return BattleScreen
