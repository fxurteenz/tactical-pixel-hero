--!strict
-- Unified Screen 2 & 3: HeroBrowserScreen (Modes: "roster" and "starter_select").
-- Displays all 5 Races x 5 Classes (25 heroes), live SpritePlayer preview with Idle/Walk/Atk/Flip controls,
-- 7x3 Attack Pattern Grid, Permanent Gold unlock flow, and Starter Run launch CTA.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local TopBar = require(UIRoot.Components.TopBar)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)
local PatternGrid = require(UIRoot.Components.PatternGrid)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type HeroBrowserMode = Types.HeroBrowserMode
type RaceId = Types.RaceId
type HeroDef = Types.HeroDef
type AnimName = Types.AnimName
type Facing = Types.Facing

export type HeroBrowserParams = {
	AppState: AppStateInstance,
	Mode: HeroBrowserMode,
	OnBack: () -> (),
	OnOpenShop: () -> (),
	OnRequestUnlock: (hero: HeroDef, displayName: string) -> (),
	OnStartRunWithHero: (heroId: string) -> (),
}

local function resolveHeroName(lang: Types.Language, hero: HeroDef): string
	if hero.nameKey == "hero_placeholder_name" then
		return Localization.format(lang, hero.nameKey, {
			class = Localization.t(lang, "class_" .. hero.classId),
			race = Localization.t(lang, "race_" .. hero.race),
		})
	end
	return Localization.t(lang, hero.nameKey)
end

local function HeroBrowserScreen(scope: Scope, params: HeroBrowserParams): Frame
	local state = params.AppState
	local mode = params.Mode

	local selectedRace = scope:Value("human" :: RaceId)
	local selectedHeroId = scope:Value("human_warrior")
	local previewAnim = scope:Value("Idle" :: AnimName)
	local previewFacing = scope:Value("right" :: Facing)

	local selectedHero = scope:Computed(function(use): HeroDef
		local id = use(selectedHeroId)
		return HeroData.ById[id] or HeroData.All[1]
	end)

	local isSelectedUnlocked = scope:Computed(function(use)
		local hero = use(selectedHero)
		return use(state.UnlockedHeroes)[hero.id] == true
	end)

	local canAffordSelected = scope:Computed(function(use)
		local hero = use(selectedHero)
		return use(state.PermanentGold) >= hero.unlockCost
	end)

	local selectedHeroName = scope:Computed(function(use)
		return resolveHeroName(use(state.Language), use(selectedHero))
	end)

	local screenTitleKey = if mode == "starter_select"
		then "hero_screen_title_starter"
		else "hero_screen_title_roster"

	-- Build 5 Race Tabs
	local raceTabs: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		},
	}

	for idx, raceId in ipairs(HeroData.Races) do
		table.insert(
			raceTabs,
			PixelButton(scope, {
				Name = "RaceTab_" .. raceId,
				Text = state:Text(scope, "race_" .. raceId),
				Variant = scope:Computed(function(use)
					return if use(selectedRace) == raceId then "primary" else "ghost"
				end),
				Size = UDim2.new(0.2, -5, 0, 40),
				MinHeight = 40,
				TextSize = 13,
				LayoutOrder = idx,
				OnClick = function()
					selectedRace:set(raceId)
					local list = HeroData.ByRace[raceId]
					if list and list[1] then
						selectedHeroId:set(list[1].id)
						previewAnim:set("Idle")
					end
				end,
			})
		)
	end

	-- Reactive Hero List for the Selected Race (5 Class Cards)
	local currentRaceHeroes = scope:Computed(function(use)
		return HeroData.ByRace[use(selectedRace)] or {}
	end)

	local heroCards = scope:ForValues(currentRaceHeroes, function(use, cardScope, hero: HeroDef)
		local isSelected = cardScope:Computed(function(u)
			return u(selectedHeroId) == hero.id
		end)
		local isOwned = cardScope:Computed(function(u)
			return u(state.UnlockedHeroes)[hero.id] == true
		end)
		local cardTitle = cardScope:Computed(function(u)
			return resolveHeroName(u(state.Language), hero)
		end)
		local cardSub = cardScope:Computed(function(u)
			local lang = u(state.Language)
			local classLabel = Localization.t(lang, "class_" .. hero.classId)
			local rangeLabel = Localization.format(lang, "hero_stat_range_unit", { n = hero.baseStats.range })
			return classLabel .. " · " .. Localization.t(lang, "hero_stat_range") .. " " .. rangeLabel
		end)
		local statusLabel = cardScope:Computed(function(u)
			local lang = u(state.Language)
			if not hero.isImplemented then
				return Localization.t(lang, "hero_status_coming_soon")
			end
			if u(isOwned) then
				return Localization.t(lang, "hero_status_unlocked")
			end
			return Localization.format(lang, "hero_status_locked", { cost = hero.unlockCost })
		end)

		local statusColor = cardScope:Computed(function(u)
			if not hero.isImplemented then
				return Theme.Colors.TextMuted
			end
			if u(isOwned) then
				return Theme.Colors.Success
			end
			return Theme.Colors.AccentGold
		end)

		local classIndex = table.find(HeroData.Classes, hero.classId) or 1

		return cardScope:New "TextButton" {
			Name = "HeroCard_" .. hero.id,
			Size = UDim2.new(1, -6, 0, 56),
			BackgroundColor3 = cardScope:Computed(function(u)
				if u(isSelected) then
					return Theme.Colors.PanelSurface
				end
				return if u(isOwned) then Theme.Colors.PanelSurfaceAlt else Theme.Colors.BgDeep
			end),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = classIndex,
			[Fusion.OnEvent "Activated"] = function()
				selectedHeroId:set(hero.id)
				previewAnim:set("Idle")
			end,
			[Fusion.Children] = {
				cardScope:New "UIStroke" {
					Thickness = 2,
					Color = cardScope:Computed(function(u)
						return if u(isSelected) then Theme.Colors.AccentGold else Theme.Colors.BorderDefault
					end),
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				},
				cardScope:New "UIPadding" {
					PaddingLeft = UDim.new(0, 10),
					PaddingRight = UDim.new(0, 10),
					PaddingTop = UDim.new(0, 6),
					PaddingBottom = UDim.new(0, 6),
				},
				-- Mini sprite badge
				cardScope:New "Frame" {
					Name = "IconBox",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromScale(0, 0.5),
					Size = UDim2.fromOffset(40, 40),
					BackgroundColor3 = Theme.Colors.BackdropDark,
					BorderSizePixel = 0,
					[Fusion.Children] = {
						cardScope:New "UIStroke" {
							Thickness = 1,
							Color = Theme.Colors.BorderDefault,
						},
						SpritePreview(cardScope, {
							SpriteId = hero.spriteId,
							Anim = "Idle",
							Facing = "right",
							PixelScale = 1.15,
						}),
					},
				},
				-- Name + Class/Range
				cardScope:New "Frame" {
					Name = "Info",
					Position = UDim2.fromOffset(50, 0),
					Size = UDim2.new(0.55, -50, 1, 0),
					BackgroundTransparency = 1,
					[Fusion.Children] = {
						cardScope:New "TextLabel" {
							Name = "HeroName",
							Size = UDim2.new(1, 0, 0, 22),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Heading,
							Text = cardTitle,
							TextColor3 = Theme.Colors.TextPrimary,
							TextSize = 15,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTruncate = Enum.TextTruncate.AtEnd,
						},
						cardScope:New "TextLabel" {
							Name = "ClassRange",
							Position = UDim2.fromOffset(0, 22),
							Size = UDim2.new(1, 0, 0, 18),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Body,
							Text = cardSub,
							TextColor3 = Theme.Colors.TextSecondary,
							TextSize = 12,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTruncate = Enum.TextTruncate.AtEnd,
						},
					},
				},
				-- Right Status Pill
				cardScope:New "TextLabel" {
					Name = "Status",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(1, 0.5),
					Size = UDim2.new(0.42, 0, 0, 24),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Heading,
					Text = statusLabel,
					TextColor3 = statusColor,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Right,
					TextTruncate = Enum.TextTruncate.AtEnd,
				},
			},
		}
	end)

	-- Inspector Computed Values
	local inspectorStatsText = scope:Computed(function(use)
		local lang = use(state.Language)
		local hero = use(selectedHero)
		return string.format(
			"%s: %d  |  %s: %d  |  %s: %s",
			Localization.t(lang, "hero_stat_hp"),
			hero.baseStats.maxHp,
			Localization.t(lang, "hero_stat_atk"),
			hero.baseStats.atk,
			Localization.t(lang, "hero_stat_range"),
			Localization.format(lang, "hero_stat_range_unit", { n = hero.baseStats.range })
		)
	end)

	local inspectorDetailsText = scope:Computed(function(use)
		local lang = use(state.Language)
		local hero = use(selectedHero)
		return string.format(
			"%s: %s\n%s: %s\n%s: %s",
			Localization.t(lang, "hero_race_trait_label"),
			Localization.t(lang, hero.raceTraitKey),
			Localization.t(lang, "hero_burst_label"),
			Localization.t(lang, hero.burstDescKey),
			Localization.t(lang, "hero_ult_label"),
			Localization.t(lang, hero.ultDescKey)
		)
	end)

	local actionButtonText = scope:Computed(function(use)
		local lang = use(state.Language)
		local hero = use(selectedHero)
		if not hero.isImplemented then
			return Localization.t(lang, "hero_status_coming_soon")
		end
		if not use(isSelectedUnlocked) then
			if use(canAffordSelected) then
				return Localization.format(lang, "hero_btn_unlock", { cost = hero.unlockCost })
			end
			return Localization.format(lang, "hero_btn_need_gold", {
				missing = hero.unlockCost - use(state.PermanentGold),
			})
		end
		if mode == "starter_select" then
			return Localization.t(lang, "hero_btn_start_run")
		end
		if use(state.ActiveRun) ~= nil then
			return Localization.t(lang, "hero_status_unlocked")
		end
		return Localization.t(lang, "hero_btn_use_starter")
	end)

	local actionButtonVariant = scope:Computed(function(use)
		local hero = use(selectedHero)
		if not hero.isImplemented then
			return "ghost" :: any
		end
		if not use(isSelectedUnlocked) then
			return "gold" :: any
		end
		if mode == "starter_select" then
			return "primary" :: any
		end
		return "success" :: any
	end)

	local actionButtonDisabled = scope:Computed(function(use)
		local hero = use(selectedHero)
		if not hero.isImplemented then
			return true
		end
		if not use(isSelectedUnlocked) then
			return not use(canAffordSelected)
		end
		if mode == "roster" and use(state.ActiveRun) ~= nil then
			return true
		end
		return false
	end)

	local runStartHint = state:Text(scope, "hero_run_start_hint", function()
		return {
			gold = EconomyConfig.RunStartingGold,
			supply = EconomyConfig.RunStartingSupply,
		}
	end)

	return scope:New "Frame" {
		Name = "HeroBrowserScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.BgDeep,
		BackgroundTransparency = 0.08,
		[Fusion.Children] = {
			TopBar(scope, {
				AppState = state,
				Title = state:Text(scope, screenTitleKey),
				OnBack = params.OnBack,
				OnOpenShop = params.OnOpenShop,
			}),
			-- Main Split Body
			scope:New "Frame" {
				Name = "SplitBody",
				Position = UDim2.new(0, 0, 0, Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2),
				Size = UDim2.new(1, 0, 1, -(Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2 + 48)),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UIPadding" {
						PaddingLeft = UDim.new(0, 16),
						PaddingRight = UDim.new(0, 16),
						PaddingTop = UDim.new(0, 4),
						PaddingBottom = UDim.new(0, 8),
					},
					-- LEFT PANEL (~52%): 5 Race Tabs + 5 Class Cards
					PixelPanel(scope, {
						Name = "RosterPanel",
						Size = UDim2.new(0.52, -6, 1, 0),
						BackgroundColor3 = Theme.Colors.PanelBg,
						Padding = 10,
						Children = {
							scope:New "Frame" {
								Name = "RaceTabBar",
								Size = UDim2.new(1, 0, 0, 42),
								BackgroundTransparency = 1,
								[Fusion.Children] = raceTabs,
							},
							scope:New "ScrollingFrame" {
								Name = "HeroList",
								Position = UDim2.fromOffset(0, 50),
								Size = UDim2.new(1, 0, 1, -50),
								BackgroundTransparency = 1,
								BorderSizePixel = 0,
								ScrollBarThickness = 5,
								ScrollBarImageColor3 = Theme.Colors.BorderLight,
								AutomaticCanvasSize = Enum.AutomaticSize.Y,
								CanvasSize = UDim2.fromOffset(0, 0),
								[Fusion.Children] = {
									scope:New "UIPadding" {
										PaddingTop = UDim.new(0, 2),
										PaddingBottom = UDim.new(0, 2),
										PaddingLeft = UDim.new(0, 2),
										PaddingRight = UDim.new(0, 2),
									},
									scope:New "UIListLayout" {
										FillDirection = Enum.FillDirection.Vertical,
										SortOrder = Enum.SortOrder.LayoutOrder,
										Padding = UDim.new(0, 8),
									},
									heroCards,
								},
							},
						},
					}),
					-- RIGHT PANEL (~48%): Live Sprite Inspector + PatternGrid + Action Bar
					PixelPanel(scope, {
						Name = "InspectorPanel",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.fromScale(1, 0),
						Size = UDim2.new(0.48, -6, 1, 0),
						BackgroundColor3 = Theme.Colors.PanelBg,
						BorderColor3 = Theme.Colors.AccentCyan,
						Padding = 12,
						Children = {
							-- Scrollable middle info so small landscape phones never clip the CTA button
							scope:New "ScrollingFrame" {
								Name = "InspectorScroll",
								Size = UDim2.new(1, 0, 1, -74),
								BackgroundTransparency = 1,
								BorderSizePixel = 0,
								ScrollBarThickness = 4,
								ScrollBarImageColor3 = Theme.Colors.BorderLight,
								AutomaticCanvasSize = Enum.AutomaticSize.Y,
								CanvasSize = UDim2.fromOffset(0, 0),
								[Fusion.Children] = {
									scope:New "UIPadding" {
										PaddingTop = UDim.new(0, 2),
										PaddingBottom = UDim.new(0, 2),
										PaddingLeft = UDim.new(0, 2),
										PaddingRight = UDim.new(0, 2),
									},
									scope:New "UIListLayout" {
										FillDirection = Enum.FillDirection.Vertical,
										SortOrder = Enum.SortOrder.LayoutOrder,
										Padding = UDim.new(0, 8),
									},
									-- Live Sprite Stage + Anim Test Buttons
									PixelPanel(scope, {
										Name = "SpriteStageBox",
										Size = UDim2.new(1, -4, 0, 118),
										BackgroundColor3 = Theme.Colors.BgDeep,
										Padding = 6,
										LayoutOrder = 1,
										Children = {
											SpritePreview(scope, {
												SpriteId = scope:Computed(function(use)
													return use(selectedHero).spriteId
												end),
												Anim = previewAnim,
												Facing = previewFacing,
												PixelScale = 2.6,
												AnchorPoint = Vector2.new(0, 0.5),
												Position = UDim2.fromScale(0.06, 0.5),
												Size = UDim2.fromOffset(100, 96),
											}),
											-- Interactive animation test buttons (Idle / Walk / Attack / Flip)
											scope:New "Frame" {
												Name = "AnimControls",
												AnchorPoint = Vector2.new(1, 0.5),
												Position = UDim2.fromScale(0.98, 0.5),
												Size = UDim2.new(0.56, 0, 0.9, 0),
												BackgroundTransparency = 1,
												[Fusion.Children] = {
													scope:New "UIGridLayout" {
														CellSize = UDim2.new(0.48, 0, 0, 36),
														CellPadding = UDim2.fromOffset(6, 6),
														SortOrder = Enum.SortOrder.LayoutOrder,
														VerticalAlignment = Enum.VerticalAlignment.Center,
													},
													PixelButton(scope, {
														Name = "BtnIdle",
														Text = state:Text(scope, "hero_anim_idle"),
														Variant = "ghost",
														MinHeight = 36,
														TextSize = 12,
														LayoutOrder = 1,
														OnClick = function()
															previewAnim:set("Idle")
														end,
													}),
													PixelButton(scope, {
														Name = "BtnWalk",
														Text = state:Text(scope, "hero_anim_walk"),
														Variant = "ghost",
														MinHeight = 36,
														TextSize = 12,
														LayoutOrder = 2,
														OnClick = function()
															previewAnim:set("Walk")
														end,
													}),
													PixelButton(scope, {
														Name = "BtnAttack",
														Text = state:Text(scope, "hero_anim_attack"),
														Variant = "secondary",
														MinHeight = 36,
														TextSize = 12,
														LayoutOrder = 3,
														OnClick = function()
															previewAnim:set("Attack")
														end,
													}),
													PixelButton(scope, {
														Name = "BtnFlip",
														Text = state:Text(scope, "hero_anim_flip"),
														Variant = "secondary",
														MinHeight = 36,
														TextSize = 12,
														LayoutOrder = 4,
														OnClick = function()
															local cur = Fusion.peek(previewFacing)
															previewFacing:set(if cur == "right" then "left" else "right")
														end,
													}),
												},
											},
										},
									}),
									-- Name & Stats
									scope:New "TextLabel" {
										Name = "SelectedName",
										Size = UDim2.new(1, -4, 0, 24),
										BackgroundTransparency = 1,
										FontFace = Theme.Fonts.Title,
										Text = selectedHeroName,
										TextColor3 = Theme.Colors.AccentGold,
										TextSize = 19,
										TextXAlignment = Enum.TextXAlignment.Left,
										LayoutOrder = 2,
									},
									scope:New "TextLabel" {
										Name = "StatsLine",
										Size = UDim2.new(1, -4, 0, 20),
										BackgroundTransparency = 1,
										FontFace = Theme.Fonts.Mono,
										Text = inspectorStatsText,
										TextColor3 = Theme.Colors.AccentCyan,
										TextSize = 13,
										TextXAlignment = Enum.TextXAlignment.Left,
										LayoutOrder = 3,
									},
									-- Attack Pattern Grid
									scope:New "TextLabel" {
										Name = "PatternLabel",
										Size = UDim2.new(1, -4, 0, 18),
										BackgroundTransparency = 1,
										FontFace = Theme.Fonts.Heading,
										Text = state:Text(scope, "hero_pattern_title"),
										TextColor3 = Theme.Colors.TextSecondary,
										TextSize = 12,
										TextXAlignment = Enum.TextXAlignment.Left,
										LayoutOrder = 4,
									},
									PatternGrid(scope, {
										Pattern = scope:Computed(function(use)
											return use(selectedHero).patternPreview
										end),
										LayoutOrder = 5,
									}),
									-- Trait / Burst / Ult Descriptions
									scope:New "TextLabel" {
										Name = "Descriptions",
										Size = UDim2.new(1, -4, 0, 68),
										AutomaticSize = Enum.AutomaticSize.Y,
										BackgroundTransparency = 1,
										FontFace = Theme.Fonts.Body,
										Text = inspectorDetailsText,
										TextColor3 = Theme.Colors.TextPrimary,
										TextSize = 13,
										TextWrapped = true,
										TextXAlignment = Enum.TextXAlignment.Left,
										TextYAlignment = Enum.TextYAlignment.Top,
										LayoutOrder = 6,
									},
								},
							},
							-- Pinned Bottom CTA Area
							scope:New "Frame" {
								Name = "BottomAction",
								AnchorPoint = Vector2.new(0, 1),
								Position = UDim2.fromScale(0, 1),
								Size = UDim2.new(1, 0, 0, 68),
								BackgroundTransparency = 1,
								[Fusion.Children] = {
									scope:New "UIListLayout" {
										FillDirection = Enum.FillDirection.Vertical,
										VerticalAlignment = Enum.VerticalAlignment.Bottom,
										SortOrder = Enum.SortOrder.LayoutOrder,
										Padding = UDim.new(0, 4),
									},
									scope:New "TextLabel" {
										Name = "RunStartHint",
										Size = UDim2.new(1, 0, 0, 16),
										BackgroundTransparency = 1,
										FontFace = Theme.Fonts.Mono,
										Text = runStartHint,
										TextColor3 = Theme.Colors.TextSecondary,
										TextSize = 11,
										Visible = scope:Computed(function(use)
											return mode == "starter_select" and use(isSelectedUnlocked)
										end),
										LayoutOrder = 1,
									},
									PixelButton(scope, {
										Name = "PrimaryHeroAction",
										Text = actionButtonText,
										Variant = actionButtonVariant,
										Disabled = actionButtonDisabled,
										Size = UDim2.new(1, 0, 0, 46),
										MinHeight = 44,
										TextSize = 16,
										LayoutOrder = 2,
										OnClick = function()
											local hero = Fusion.peek(selectedHero)
											if not hero.isImplemented then
												return
											end
											if not Fusion.peek(isSelectedUnlocked) then
												params.OnRequestUnlock(hero, Fusion.peek(selectedHeroName))
												return
											end
											params.OnStartRunWithHero(hero.id)
										end,
									}),
								},
							},
						},
					}),
				},
			},
		},
	} :: Frame
end

return HeroBrowserScreen
