--!strict
-- Milestone 1 Endpoint Stub Screen.
-- Confirms Run creation/resumption handoff data before Milestone 2 replaces this slot with RouteMapScreen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance

export type RunEntryStubParams = {
	AppState: AppStateInstance,
	OnBackToMenu: () -> (),
}

local function RunEntryStubScreen(scope: Scope, params: RunEntryStubParams): Frame
	local state = params.AppState

	local leadHeroSpriteId = scope:Computed(function(use)
		local run = use(state.ActiveRun)
		if run and run.team[1] then
			local def = HeroData.ById[run.team[1].heroId]
			if def then
				return def.spriteId
			end
		end
		return "hero_human_warrior"
	end)

	local modeBanner = scope:Computed(function(use)
		local lang = use(state.Language)
		local key = if use(state.LastRunEntryMode) == "resume" then "stub_mode_resume" else "stub_mode_new"
		return Localization.t(lang, key)
	end)

	local heroLine = scope:Computed(function(use)
		local lang = use(state.Language)
		local run = use(state.ActiveRun)
		if not run or not run.team[1] then
			return "-"
		end
		local inst = run.team[1]
		local def = HeroData.ById[inst.heroId]
		local heroName = if def then Localization.t(lang, def.nameKey) else inst.heroId
		return Localization.format(lang, "stub_hero", {
			hero = heroName,
			level = inst.level,
		})
	end)

	local progressLine = state:Text(scope, "stub_progress", function(use)
		local run = use(state.ActiveRun)
		return {
			map = if run then run.mapIndex else 1,
			stage = if run then run.stageNumber else 1,
			node = if run then run.currentNodeId else "m1_n1",
		}
	end)

	local resourcesLine = state:Text(scope, "stub_resources", function(use)
		local run = use(state.ActiveRun)
		return {
			gold = if run then run.runGold else 10,
			supply = if run then run.supplyCap else 5,
			team = if run then #run.team else 1,
		}
	end)

	return scope:New "Frame" {
		Name = "RunEntryStubScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.BgDeep,
		BackgroundTransparency = 0.06,
		[Fusion.Children] = {
			PixelPanel(scope, {
				Name = "StubCard",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.46),
				Size = UDim2.fromOffset(540, 368),
				BackgroundColor3 = Theme.Colors.PanelBg,
				BorderColor3 = Theme.Colors.Success,
				Padding = 16,
				Children = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Vertical,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					},
					scope:New "TextLabel" {
						Name = "Title",
						Size = UDim2.new(1, 0, 0, 28),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Title,
						Text = state:Text(scope, "stub_title"),
						TextColor3 = Theme.Colors.Success,
						TextSize = 20,
						LayoutOrder = 1,
					},
					scope:New "TextLabel" {
						Name = "ModeBanner",
						Size = UDim2.new(1, 0, 0, 20),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Heading,
						Text = modeBanner,
						TextColor3 = Theme.Colors.AccentGold,
						TextSize = 14,
						LayoutOrder = 2,
					},
					scope:New "Frame" {
						Name = "HeroSpriteHolder",
						Size = UDim2.fromOffset(96, 86),
						BackgroundTransparency = 1,
						LayoutOrder = 3,
						[Fusion.Children] = {
							SpritePreview(scope, {
								SpriteId = leadHeroSpriteId,
								Anim = "Walk",
								Facing = "right",
								PixelScale = 2.4,
							}),
						},
					},
					scope:New "TextLabel" {
						Name = "HeroLine",
						Size = UDim2.new(1, 0, 0, 20),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Heading,
						Text = heroLine,
						TextColor3 = Theme.Colors.TextPrimary,
						TextSize = 15,
						LayoutOrder = 4,
					},
					scope:New "TextLabel" {
						Name = "ProgressLine",
						Size = UDim2.new(1, 0, 0, 20),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Mono,
						Text = progressLine,
						TextColor3 = Theme.Colors.AccentCyan,
						TextSize = 13,
						LayoutOrder = 5,
					},
					scope:New "TextLabel" {
						Name = "ResourcesLine",
						Size = UDim2.new(1, 0, 0, 20),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Mono,
						Text = resourcesLine,
						TextColor3 = Theme.Colors.TextSecondary,
						TextSize = 13,
						LayoutOrder = 6,
					},
					scope:New "TextLabel" {
						Name = "NextNote",
						Size = UDim2.new(1, 0, 0, 26),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Body,
						Text = state:Text(scope, "stub_next_note"),
						TextColor3 = Theme.Colors.TextMuted,
						TextSize = 12,
						TextWrapped = true,
						LayoutOrder = 7,
					},
					PixelButton(scope, {
						Name = "BackMenuBtn",
						Text = state:Text(scope, "stub_back_menu"),
						Variant = "secondary",
						Size = UDim2.fromOffset(280, 44),
						LayoutOrder = 8,
						OnClick = params.OnBackToMenu,
					}),
				},
			}),
		},
	} :: Frame
end

return RunEntryStubScreen
