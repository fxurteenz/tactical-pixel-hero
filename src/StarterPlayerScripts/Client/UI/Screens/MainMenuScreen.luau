--!strict
-- Screen 1: Title / Main Menu Screen.
-- Dynamically adapts primary CTA between "New Run" and "Continue Run + Abandon Run"
-- based on AppState.ActiveRun, plus Hero Roster badge when player can afford a locked hero.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local FitScale = require(UIRoot.FitScale)
local ShortScreen = require(UIRoot.ShortScreen)
local TopBar = require(UIRoot.Components.TopBar)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)
local PixelText = require(UIRoot.Components.PixelText)
local Ribbon = require(UIRoot.Components.Ribbon)
local SceneBackdrop = require(UIRoot.Components.SceneBackdrop)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance

export type MainMenuParams = {
	AppState: AppStateInstance,
	OnNewRun: () -> (),
	OnContinueRun: () -> (),
	OnOpenRoster: () -> (),
	OnOpenSettings: () -> (),
	OnOpenShop: () -> (),
	OnRequestAbandon: () -> (),
}

type ShowcaseHero = { spriteId: string, spot: Vector2, order: number }

-- Where the heroes stand, as a share of the screen (feet)
local SHOWCASE_SPOTS = {
	Vector2.new(0.31, 0.8),
	Vector2.new(0.45, 0.74),
	Vector2.new(0.42, 0.55),
	Vector2.new(0.13, 0.72),
	Vector2.new(0.26, 0.57),
}

local MENU_SIZE = Vector2.new(390, 340)
local MENU_MARGIN = 36

local function MainMenuScreen(scope: Scope, params: MainMenuParams): Frame
	local state = params.AppState

	local hasActiveRun = scope:Computed(function(use)
		return use(state.ActiveRun) ~= nil
	end)

	-- The run's team stands in the clearing; without a run, the five human heroes do
	local showcase = scope:Computed(function(use): { ShowcaseHero }
		local run = use(state.ActiveRun)
		local out: { ShowcaseHero } = {}
		if run then
			for _, inst in ipairs(run.team) do
				local def = HeroData.ById[inst.heroId]
				if def and #out < #SHOWCASE_SPOTS then
					table.insert(out, { spriteId = def.spriteId, spot = SHOWCASE_SPOTS[#out + 1], order = #out + 1 })
				end
			end
		end
		if #out == 0 then
			for i, hero in ipairs(HeroData.ByRace.human) do
				table.insert(out, { spriteId = hero.spriteId, spot = SHOWCASE_SPOTS[i], order = i })
			end
		end
		return out
	end)

	local isShortScreen = ShortScreen(scope)
	local spriteScale = scope:Computed(function(use): number
		return if use(isShortScreen) then 2 else 3
	end)

	local showcaseViews = scope:ForValues(showcase, function(_use, heroScope, entry: ShowcaseHero)
		return SpritePreview(heroScope, {
			SpriteId = entry.spriteId,
			Anim = "Idle",
			Facing = "right",
			PixelScale = spriteScale,
			AnchorPoint = Vector2.new(0.5, 0.92), -- SpritePreview puts the feet at 92% of its height
			Position = UDim2.fromScale(entry.spot.X, entry.spot.Y),
			Size = UDim2.fromOffset(120, 120),
			ZIndex = 1 + math.round(entry.spot.Y * 100),
		})
	end)

	local primaryTitle = scope:Computed(function(use)
		local lang = use(state.Language)
		local key = if use(hasActiveRun) then "menu_continue_run" else "menu_new_run"
		return Localization.t(lang, key)
	end)

	local continueSummaryText = state:Text(scope, "menu_continue_summary", function(use)
		local run = use(state.ActiveRun)
		if run then
			return {
				map = run.mapIndex,
				stage = run.stageNumber,
				team = #run.team,
			}
		end
		return { map = 1, stage = 1, team = 1 }
	end)

	local newRunSubText = state:Text(scope, "menu_new_run_sub")

	local primarySub = scope:Computed(function(use)
		return if use(hasActiveRun) then use(continueSummaryText) else use(newRunSubText)
	end)

	local rosterBtnText = state:Text(scope, "menu_hero_roster", function(use)
		return {
			owned = use(state.UnlockedCount),
			total = HeroData.TotalCount,
		}
	end)

	return scope:New "Frame" {
		Name = "MainMenuScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			SceneBackdrop(scope, {
				Scene = "m01a_forest",
				Dim = 0.18,
				Children = showcaseViews,
			}),
			TopBar(scope, {
				AppState = state,
				OnOpenShop = params.OnOpenShop,
				OnOpenSettings = params.OnOpenSettings,
			}),
			-- Menu window on the right
			PixelPanel(scope, {
				Name = "MenuPanel",
				Frame = "panel",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -MENU_MARGIN, 0.5, 40),
				Size = UDim2.fromOffset(MENU_SIZE.X, MENU_SIZE.Y),
				Padding = 0,
				Children = scope:New "Frame" {
					Name = "MenuColumn",
					Position = UDim2.fromOffset(34, 54),
					Size = UDim2.new(1, -68, 1, -84),
					BackgroundTransparency = 1,
					[Fusion.Children] = {
						scope:New "UIListLayout" {
							FillDirection = Enum.FillDirection.Vertical,
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							VerticalAlignment = Enum.VerticalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 10),
						},
						PixelText(scope, {
							Name = "Subtitle",
							Size = UDim2.new(1, 0, 0, 22),
							Text = state:Text(scope, "game_subtitle"),
							TextColor3 = Theme.Colors.InkSoft,
							TextSize = 16,
							LayoutOrder = 1,
						}),
						-- Primary CTA: New Run OR Continue Run
						PixelButton(scope, {
							Name = "PrimaryActionBtn",
							Icon = "play",
							Text = primaryTitle,
							SubText = primarySub,
							Variant = "primary",
							Size = UDim2.new(1, 0, 0, 72),
							TextSize = 23,
							LayoutOrder = 2,
							OnClick = function()
								if Fusion.peek(hasActiveRun) then
									params.OnContinueRun()
								else
									params.OnNewRun()
								end
							end,
						}),
						PixelButton(scope, {
							Name = "RosterBtn",
							Icon = "helm",
							Text = rosterBtnText,
							Variant = "secondary",
							ShowBadge = state.CanAffordLockedHero,
							Size = UDim2.new(1, 0, 0, 54),
							TextSize = 18,
							LayoutOrder = 3,
							OnClick = params.OnOpenRoster,
						}),
						-- Abandon Run, only while a run exists
						scope:New "Frame" {
							Name = "AbandonWrapper",
							Size = UDim2.new(1, 0, 0, 50),
							BackgroundTransparency = 1,
							Visible = hasActiveRun,
							LayoutOrder = 4,
							[Fusion.Children] = PixelButton(scope, {
								Name = "AbandonBtn",
								Icon = "flag",
								Text = state:Text(scope, "menu_abandon_run"),
								Variant = "danger",
								Size = UDim2.fromScale(1, 1),
								TextSize = 16,
								OnClick = params.OnRequestAbandon,
							}),
						},
					},
				},
				Overlay = {
					FitScale(scope, Vector2.new(MENU_SIZE.X * 1.7, MENU_SIZE.Y + 120)),
					Ribbon(scope, {
						Name = "Title",
						Text = state:Text(scope, "game_title"),
						Color = "red",
						Position = UDim2.fromOffset(-14, -16),
						Size = UDim2.new(1, 28, 0, 62),
						TextSize = 30,
					}),
				} :: { any },
			}),
		},
	} :: Frame
end

return MainMenuScreen
