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
local TopBar = require(UIRoot.Components.TopBar)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)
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

local function MainMenuScreen(scope: Scope, params: MainMenuParams): Frame
	local state = params.AppState

	local hasActiveRun = scope:Computed(function(use)
		return use(state.ActiveRun) ~= nil
	end)

	local showcaseSpriteId = scope:Computed(function(use)
		local run = use(state.ActiveRun)
		if run and run.team[1] then
			local heroDef = HeroData.ById[run.team[1].heroId]
			if heroDef then
				return heroDef.spriteId
			end
		end
		return "hero_human_warrior"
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
			TopBar(scope, {
				AppState = state,
				OnOpenShop = params.OnOpenShop,
				OnOpenSettings = params.OnOpenSettings,
			}),
			-- Main two-column responsive content area
			scope:New "Frame" {
				Name = "Body",
				Position = UDim2.new(0, 0, 0, Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2),
				Size = UDim2.new(1, 0, 1, -(Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2 + 48)),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UIPadding" {
						PaddingLeft = UDim.new(0, 24),
						PaddingRight = UDim.new(0, 24),
						PaddingTop = UDim.new(0, 8),
						PaddingBottom = UDim.new(0, 8),
					},
					-- Left showcase: Dimensional Rift + Idle Hero Preview
					PixelPanel(scope, {
						Name = "StageShowcase",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromScale(0, 0.5),
						Size = UDim2.new(0.46, -10, 0.88, 0),
						BackgroundColor3 = Theme.Colors.BgDeep,
						BackgroundTransparency = 0.25,
						BorderColor3 = Theme.Colors.AccentPurple,
						Padding = 12,
						Children = {
							-- Wireframe dimensional rift accent strip
							scope:New "Frame" {
								Name = "RiftGlow",
								AnchorPoint = Vector2.new(0.5, 0.35),
								Position = UDim2.fromScale(0.5, 0.35),
								Size = UDim2.fromOffset(110, 128),
								BackgroundColor3 = Theme.Colors.AccentCyan,
								BackgroundTransparency = 0.85,
								BorderSizePixel = 0,
								[Fusion.Children] = {
									scope:New "UIStroke" {
										Thickness = 2,
										Color = Theme.Colors.AccentCyan,
										Transparency = 0.35,
									},
								},
							},
							-- Ground floor line
							scope:New "Frame" {
								Name = "FloorLine",
								AnchorPoint = Vector2.new(0.5, 1),
								Position = UDim2.new(0.5, 0, 1, -24),
								Size = UDim2.new(0.86, 0, 0, 4),
								BackgroundColor3 = Theme.Colors.BorderDefault,
								BorderSizePixel = 0,
							},
							SpritePreview(scope, {
								SpriteId = showcaseSpriteId,
								Anim = "Idle",
								Facing = "right",
								PixelScale = 3.5,
								AnchorPoint = Vector2.new(0.5, 1),
								Position = UDim2.new(0.5, 0, 1, -26),
								Size = UDim2.fromOffset(128, 128),
							}),
							scope:New "TextLabel" {
								Name = "StageHint",
								AnchorPoint = Vector2.new(0.5, 1),
								Position = UDim2.fromScale(0.5, 1),
								Size = UDim2.new(1, 0, 0, 18),
								BackgroundTransparency = 1,
								FontFace = Theme.Fonts.Mono,
								Text = state:Text(scope, "menu_stage_placeholder"),
								TextColor3 = Theme.Colors.TextMuted,
								TextSize = 11,
							},
						},
					}),
					-- Right Menu Action Column
					scope:New "Frame" {
						Name = "MenuColumn",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.fromScale(1, 0.5),
						Size = UDim2.new(0.52, 0, 0.88, 0),
						BackgroundTransparency = 1,
						[Fusion.Children] = {
							scope:New "UIListLayout" {
								FillDirection = Enum.FillDirection.Vertical,
								HorizontalAlignment = Enum.HorizontalAlignment.Center,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 12),
							},
							scope:New "TextLabel" {
								Name = "Title",
								Size = UDim2.new(1, 0, 0, 42),
								BackgroundTransparency = 1,
								FontFace = Theme.Fonts.Title,
								Text = state:Text(scope, "game_title"),
								TextColor3 = Theme.Colors.AccentGold,
								TextSize = 36,
								LayoutOrder = 1,
							},
							scope:New "TextLabel" {
								Name = "Subtitle",
								Size = UDim2.new(1, 0, 0, 22),
								BackgroundTransparency = 1,
								FontFace = Theme.Fonts.Body,
								Text = state:Text(scope, "game_subtitle"),
								TextColor3 = Theme.Colors.TextSecondary,
								TextSize = 15,
								LayoutOrder = 2,
							},
							-- Primary CTA: New Run OR Continue Run
							PixelButton(scope, {
								Name = "PrimaryActionBtn",
								Text = primaryTitle,
								SubText = primarySub,
								Variant = scope:Computed(function(use)
									return if use(hasActiveRun) then "success" else "primary"
								end),
								Size = UDim2.new(0.92, 0, 0, 64),
								MinHeight = 58,
								TextSize = 20,
								LayoutOrder = 3,
								OnClick = function()
									if Fusion.peek(hasActiveRun) then
										params.OnContinueRun()
									else
										params.OnNewRun()
									end
								end,
							}),
							-- Secondary Row: Hero Roster (+ Abandon Run when activeRun exists)
							scope:New "Frame" {
								Name = "SecondaryRow",
								Size = UDim2.new(0.92, 0, 0, 48),
								BackgroundTransparency = 1,
								LayoutOrder = 4,
								[Fusion.Children] = {
									scope:New "UIListLayout" {
										FillDirection = Enum.FillDirection.Horizontal,
										HorizontalAlignment = Enum.HorizontalAlignment.Center,
										VerticalAlignment = Enum.VerticalAlignment.Center,
										SortOrder = Enum.SortOrder.LayoutOrder,
										Padding = UDim.new(0, 10),
									},
									PixelButton(scope, {
										Name = "RosterBtn",
										Text = rosterBtnText,
										Variant = "secondary",
										ShowBadge = state.CanAffordLockedHero,
										Size = scope:Computed(function(use)
											return if use(hasActiveRun)
												then UDim2.new(0.56, -5, 0, 46)
												else UDim2.new(1, 0, 0, 46)
										end),
										MinHeight = 44,
										TextSize = 15,
										LayoutOrder = 1,
										OnClick = params.OnOpenRoster,
									}),
									scope:New "Frame" {
										Name = "AbandonWrapper",
										Size = UDim2.new(0.44, -5, 0, 46),
										BackgroundTransparency = 1,
										Visible = hasActiveRun,
										LayoutOrder = 2,
										[Fusion.Children] = {
											PixelButton(scope, {
												Name = "AbandonBtn",
												Text = state:Text(scope, "menu_abandon_run"),
												Variant = "danger",
												Size = UDim2.fromScale(1, 1),
												MinHeight = 44,
												TextSize = 14,
												OnClick = params.OnRequestAbandon,
											}),
										},
									},
								},
							},
						},
					},
				},
			},
		},
	} :: Frame
end

return MainMenuScreen
