--!strict
-- Floating Hero Detail Modal opened when tapping any Hero Card in HeroBrowserScreen.
-- Shows live SpritePlayer preview (Idle/Walk/Attack/Flip), Lv.1 stats, 7x3 Attack Pattern Grid,
-- Trait/Burst/Ult descriptions, and mode-aware CTA (Unlock / Start Run / Use as Starter).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)
local PatternGrid = require(UIRoot.Components.PatternGrid)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type HeroDef = Types.HeroDef
type HeroBrowserMode = Types.HeroBrowserMode
type AnimName = Types.AnimName
type Facing = Types.Facing

export type HeroDetailModalParams = {
	AppState: AppStateInstance,
	Hero: HeroDef,
	Mode: HeroBrowserMode,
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

local STAT_ROW_HEIGHT = 20
local STAT_ROWS = 4

type StatRow = {
	labelKey: string,
	value: string,
	unitKey: string?, -- text with an {n} slot for the value
}

-- Level 1 stats in the order shown, two per row
local function getStatRows(hero: HeroDef): { StatRow }
	local stats = hero.baseStats
	return {
		{ labelKey = "hero_stat_hp", value = tostring(stats.maxHp) },
		{ labelKey = "hero_stat_atk", value = tostring(stats.atk) },
		{
			labelKey = "hero_stat_interval",
			value = string.format("%.1f", stats.attackInterval),
			unitKey = "hero_stat_interval_unit",
		},
		{ labelKey = "hero_stat_range", value = tostring(stats.range), unitKey = "hero_stat_range_unit" },
		{
			labelKey = "hero_stat_speed",
			value = string.format("%.1f", stats.moveSpeed),
			unitKey = "hero_stat_speed_unit",
		},
		{ labelKey = "hero_stat_supply", value = tostring(stats.supplyCost) },
		{ labelKey = "hero_stat_stacks", value = tostring(stats.ultStacks), unitKey = "hero_stat_stacks_unit" },
		{ labelKey = "hero_stat_ult", value = string.format("%d%%", math.round(hero.combat.ult.damageMult * 100)) },
	}
end

local function HeroDetailModal(scope: Scope, params: HeroDetailModalParams, closeSelf: () -> ()): Frame
	local state = params.AppState
	local hero = params.Hero
	local mode = params.Mode

	local spriteSpec = AssetRegistry.getSpriteSpec(hero.spriteId)
	local bodySize = if spriteSpec then spriteSpec.bodySize or spriteSpec.frameSize else Vector2.new(32, 32)
	-- Extra room around the body so most of the attack animation stays in view
	local previewFitArea = Vector2.new(bodySize.X * 1.6, bodySize.Y * 1.25)

	local previewAnim = scope:Value("Idle" :: AnimName)
	local previewFacing = scope:Value("right" :: Facing)

	local isUnlocked = scope:Computed(function(use)
		return use(state.UnlockedHeroes)[hero.id] == true
	end)

	local canAfford = scope:Computed(function(use)
		return use(state.PermanentGold) >= hero.unlockCost
	end)

	local heroDisplayName = scope:Computed(function(use)
		return resolveHeroName(use(state.Language), hero)
	end)

	local raceClassTag = scope:Computed(function(use)
		local lang = use(state.Language)
		return Localization.t(lang, "race_" .. hero.race)
			.. " · "
			.. Localization.t(lang, "class_" .. hero.classId)
	end)

	local statCells: { any } = {
		scope:New "UIGridLayout" {
			CellSize = UDim2.new(0.5, -3, 0, STAT_ROW_HEIGHT),
			CellPadding = UDim2.fromOffset(6, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
	}
	for idx, stat in ipairs(getStatRows(hero)) do
		table.insert(
			statCells,
			scope:New "Frame" {
				Name = "Stat_" .. stat.labelKey,
				BackgroundColor3 = Theme.Colors.PanelSurfaceAlt,
				BorderSizePixel = 0,
				LayoutOrder = idx,
				[Fusion.Children] = {
					scope:New "UIPadding" {
						PaddingLeft = UDim.new(0, 6),
						PaddingRight = UDim.new(0, 6),
					},
					scope:New "TextLabel" {
						Name = "Label",
						Size = UDim2.fromScale(0.52, 1),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Body,
						Text = state:Text(scope, stat.labelKey),
						TextColor3 = Theme.Colors.TextSecondary,
						TextSize = 12,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
					},
					scope:New "TextLabel" {
						Name = "Value",
						Position = UDim2.fromScale(0.52, 0),
						Size = UDim2.fromScale(0.48, 1),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Mono,
						Text = scope:Computed(function(use)
							if stat.unitKey then
								return Localization.format(use(state.Language), stat.unitKey, { n = stat.value })
							end
							return stat.value
						end),
						TextColor3 = Theme.Colors.AccentCyan,
						TextSize = 12,
						TextXAlignment = Enum.TextXAlignment.Right,
					},
				},
			}
		)
	end

	local detailsText = scope:Computed(function(use)
		local lang = use(state.Language)
		return string.format(
			"%s: %s\n\n%s: %s\n\n%s: %s",
			Localization.t(lang, "hero_race_trait_label"),
			Localization.t(lang, hero.raceTraitKey),
			Localization.t(lang, "hero_burst_label"),
			Localization.t(lang, hero.burstDescKey),
			Localization.t(lang, "hero_ult_label"),
			Localization.t(lang, hero.ultDescKey)
		)
	end)

	local actionText = scope:Computed(function(use)
		local lang = use(state.Language)
		if not hero.isImplemented then
			return Localization.t(lang, "hero_status_coming_soon")
		end
		if not use(isUnlocked) then
			if use(canAfford) then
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

	local actionVariant = scope:Computed(function(use)
		if not hero.isImplemented then
			return "ghost" :: any
		end
		if not use(isUnlocked) then
			return "gold" :: any
		end
		if mode == "starter_select" then
			return "primary" :: any
		end
		return "success" :: any
	end)

	local actionDisabled = scope:Computed(function(use)
		if not hero.isImplemented then
			return true
		end
		if not use(isUnlocked) then
			return not use(canAfford)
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
		Name = "HeroDetailModalRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			-- Click-blocking scrim backdrop
			scope:New "TextButton" {
				Name = "Scrim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.Colors.ModalScrim,
				BackgroundTransparency = 0.32,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				[Fusion.OnEvent "Activated"] = closeSelf,
			},
			PixelPanel(scope, {
				Name = "Dialog",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.48),
				Size = UDim2.new(0.82, 0, 0.80, 0),
				BackgroundColor3 = Theme.Colors.PanelBg,
				BorderColor3 = scope:Computed(function(use)
					return if use(isUnlocked) then Theme.Colors.AccentCyan else Theme.Colors.AccentGold
				end),
				Padding = 14,
				ZIndex = 5,
				Children = {
					scope:New "UISizeConstraint" {
						MinSize = Vector2.new(480, 300),
						MaxSize = Vector2.new(680, 410),
					},
					-- Header: Hero Name + Race/Class + Close button
					scope:New "Frame" {
						Name = "Header",
						Size = UDim2.new(1, 0, 0, 44),
						BackgroundTransparency = 1,
						[Fusion.Children] = {
							scope:New "Frame" {
								Name = "TitleStack",
								Size = UDim2.new(1, -96, 1, 0),
								BackgroundTransparency = 1,
								[Fusion.Children] = {
									scope:New "TextLabel" {
										Name = "HeroName",
										Size = UDim2.new(1, 0, 0, 24),
										BackgroundTransparency = 1,
										FontFace = Theme.Fonts.Title,
										Text = heroDisplayName,
										TextColor3 = Theme.Colors.AccentGold,
										TextSize = 21,
										TextXAlignment = Enum.TextXAlignment.Left,
										TextTruncate = Enum.TextTruncate.AtEnd,
									},
									scope:New "TextLabel" {
										Name = "RaceClass",
										Position = UDim2.fromOffset(0, 24),
										Size = UDim2.new(1, 0, 0, 18),
										BackgroundTransparency = 1,
										FontFace = Theme.Fonts.Body,
										Text = raceClassTag,
										TextColor3 = Theme.Colors.TextSecondary,
										TextSize = 13,
										TextXAlignment = Enum.TextXAlignment.Left,
									},
								},
							},
							PixelButton(scope, {
								Name = "CloseBtn",
								Text = state:Text(scope, "modal_close"),
								Variant = "secondary",
								AnchorPoint = Vector2.new(1, 0.5),
								Position = UDim2.fromScale(1, 0.5),
								Size = UDim2.fromOffset(84, 40),
								MinHeight = 40,
								TextSize = 14,
								OnClick = closeSelf,
							}),
						},
					},
					-- Middle Content: Left (Sprite + Anim Controls) | Right (Stats + PatternGrid + Skills)
					scope:New "Frame" {
						Name = "Body",
						Position = UDim2.fromOffset(0, 52),
						Size = UDim2.new(1, 0, 1, -124),
						BackgroundTransparency = 1,
						[Fusion.Children] = {
							-- Left Column (~43%): Live Sprite Stage + Anim Test Buttons
							scope:New "Frame" {
								Name = "LeftColumn",
								Size = UDim2.new(0.43, -6, 1, 0),
								BackgroundTransparency = 1,
								[Fusion.Children] = {
									scope:New "UIListLayout" {
										FillDirection = Enum.FillDirection.Vertical,
										HorizontalAlignment = Enum.HorizontalAlignment.Center,
										SortOrder = Enum.SortOrder.LayoutOrder,
										Padding = UDim.new(0, 8),
									},
									PixelPanel(scope, {
										Name = "SpriteStage",
										Size = UDim2.new(1, 0, 1, -44),
										BackgroundColor3 = Theme.Colors.BgDeep,
										Padding = 6,
										LayoutOrder = 1,
										Children = {
											SpritePreview(scope, {
												SpriteId = hero.spriteId,
												Anim = previewAnim,
												Facing = previewFacing,
												PixelScale = 4.0,
												FitArea = previewFitArea,
											}),
										},
									}),
									-- 4 Animation Test Buttons in one row, so the hero gets the height
									scope:New "Frame" {
										Name = "AnimControls",
										Size = UDim2.new(1, 0, 0, 36),
										BackgroundTransparency = 1,
										LayoutOrder = 2,
										[Fusion.Children] = {
											scope:New "UIGridLayout" {
												CellSize = UDim2.new(0.25, -3, 0, 36),
												CellPadding = UDim2.fromOffset(4, 0),
												SortOrder = Enum.SortOrder.LayoutOrder,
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
							},
							-- Right Column (~57%): Stats + PatternGrid + Trait / Burst / Ult Descriptions
							PixelPanel(scope, {
								Name = "RightColumn",
								AnchorPoint = Vector2.new(1, 0),
								Position = UDim2.fromScale(1, 0),
								Size = UDim2.new(0.57, -6, 1, 0),
								BackgroundColor3 = Theme.Colors.BgDeep,
								Padding = 10,
								Children = {
									scope:New "ScrollingFrame" {
										Name = "DetailsScroll",
										Size = UDim2.fromScale(1, 1),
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
												PaddingRight = UDim.new(0, 4),
											},
											scope:New "UIListLayout" {
												FillDirection = Enum.FillDirection.Vertical,
												SortOrder = Enum.SortOrder.LayoutOrder,
												Padding = UDim.new(0, 8),
											},
											scope:New "TextLabel" {
												Name = "StatsLabel",
												Size = UDim2.new(1, 0, 0, 16),
												BackgroundTransparency = 1,
												FontFace = Theme.Fonts.Heading,
												Text = state:Text(scope, "hero_stats_title"),
												TextColor3 = Theme.Colors.TextSecondary,
												TextSize = 12,
												TextXAlignment = Enum.TextXAlignment.Left,
												LayoutOrder = 1,
											},
											scope:New "Frame" {
												Name = "StatsGrid",
												Size = UDim2.new(1, 0, 0, STAT_ROWS * STAT_ROW_HEIGHT + (STAT_ROWS - 1) * 4),
												BackgroundTransparency = 1,
												LayoutOrder = 2,
												[Fusion.Children] = statCells,
											},
											scope:New "TextLabel" {
												Name = "PatternLabel",
												Size = UDim2.new(1, 0, 0, 18),
												BackgroundTransparency = 1,
												FontFace = Theme.Fonts.Heading,
												Text = state:Text(scope, "hero_pattern_title"),
												TextColor3 = Theme.Colors.TextSecondary,
												TextSize = 12,
												TextXAlignment = Enum.TextXAlignment.Left,
												LayoutOrder = 3,
											},
											PatternGrid(scope, {
												Pattern = hero.patternPreview,
												LayoutOrder = 4,
											}),
											scope:New "TextLabel" {
												Name = "Descriptions",
												Size = UDim2.new(1, 0, 0, 0),
												AutomaticSize = Enum.AutomaticSize.Y,
												BackgroundTransparency = 1,
												FontFace = Theme.Fonts.Body,
												Text = detailsText,
												TextColor3 = Theme.Colors.TextPrimary,
												TextSize = 13,
												TextWrapped = true,
												TextXAlignment = Enum.TextXAlignment.Left,
												TextYAlignment = Enum.TextYAlignment.Top,
												LayoutOrder = 5,
											},
										},
									},
								},
							}),
						},
					},
					-- Pinned Bottom CTA Area
					scope:New "Frame" {
						Name = "BottomAction",
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.fromScale(0, 1),
						Size = UDim2.new(1, 0, 0, 66),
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
									return mode == "starter_select" and use(isUnlocked)
								end),
								LayoutOrder = 1,
							},
							PixelButton(scope, {
								Name = "PrimaryHeroAction",
								Text = actionText,
								Variant = actionVariant,
								Disabled = actionDisabled,
								Size = UDim2.new(1, 0, 0, 46),
								MinHeight = 44,
								TextSize = 16,
								LayoutOrder = 2,
								OnClick = function()
									if not hero.isImplemented then
										return
									end
									if not Fusion.peek(isUnlocked) then
										params.OnRequestUnlock(hero, Fusion.peek(heroDisplayName))
										return
									end
									closeSelf()
									params.OnStartRunWithHero(hero.id)
								end,
							}),
						},
					},
				},
			}),
		},
	} :: Frame
end

return HeroDetailModal
