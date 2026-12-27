--!strict
-- Unified Screen 2 & 3: HeroBrowserScreen (Single Full-Width Card Grid Layout).
-- Displays 5 Race Tabs and 5 Hero Cards across the full screen width.
-- Tapping any Hero Card opens the floating HeroDetailModal with stats, pattern grid, anim preview, and CTA.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)

local ClientRoot = script.Parent.Parent.Parent
local AudioService = require(ClientRoot.Services.AudioService)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local TopBar = require(UIRoot.Components.TopBar)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type HeroBrowserMode = Types.HeroBrowserMode
type RaceId = Types.RaceId
type HeroDef = Types.HeroDef

export type HeroBrowserParams = {
	AppState: AppStateInstance,
	Mode: HeroBrowserMode,
	OnBack: () -> (),
	OnOpenShop: () -> (),
	OnOpenHeroDetail: (hero: HeroDef) -> (),
}

-- Room for the largest hero (tank), shared by all cards so the size difference between heroes stays visible
local CARD_FIT_AREA = Vector2.new(50, 42)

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

	local screenTitleKey = if mode == "starter_select"
		then "hero_screen_title_starter"
		else "hero_screen_title_roster"

	-- Build 5 Race Tabs across top of single-section panel
	local raceTabs: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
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
				Size = UDim2.new(0.2, -7, 0, 44),
				MinHeight = 44,
				TextSize = 14,
				LayoutOrder = idx,
				OnClick = function()
					selectedRace:set(raceId)
				end,
			})
		)
	end

	-- Reactive 5 Hero Cards for the selected Race
	local currentRaceHeroes = scope:Computed(function(use)
		return HeroData.ByRace[use(selectedRace)] or {}
	end)

	local heroCards = scope:ForValues(currentRaceHeroes, function(_use, cardScope, hero: HeroDef)
		local isHovered = cardScope:Value(false)
		local isPressed = cardScope:Value(false)

		local isOwned = cardScope:Computed(function(u)
			return u(state.UnlockedHeroes)[hero.id] == true
		end)

		local cardTitle = cardScope:Computed(function(u)
			return resolveHeroName(u(state.Language), hero)
		end)

		local classTag = cardScope:Computed(function(u)
			local lang = u(state.Language)
			return Localization.t(lang, "class_" .. hero.classId)
				.. " · "
				.. Localization.format(lang, "hero_stat_range_unit", { n = hero.baseStats.range })
		end)

		local miniStats = cardScope:Computed(function(u)
			local lang = u(state.Language)
			return string.format(
				"%s %d · %s %d",
				Localization.t(lang, "hero_stat_hp"),
				hero.baseStats.maxHp,
				Localization.t(lang, "hero_stat_atk"),
				hero.baseStats.atk
			)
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

		local statusBg = cardScope:Computed(function(u)
			if not hero.isImplemented then
				return Theme.Colors.Disabled
			end
			if u(isOwned) then
				return Theme.Colors.SuccessDark
			end
			return Theme.Colors.PanelSurface
		end)

		local statusTextColor = cardScope:Computed(function(u)
			if not hero.isImplemented then
				return Theme.Colors.DisabledText
			end
			if u(isOwned) then
				return Theme.Colors.TextPrimary
			end
			return Theme.Colors.AccentGold
		end)

		local cardBorderColor = cardScope:Computed(function(u)
			if u(isHovered) then
				return Theme.Colors.AccentGold
			end
			if u(isOwned) then
				return Theme.Colors.AccentCyan
			end
			return Theme.Colors.BorderDefault
		end)

		local cardBgColor = cardScope:Computed(function(u)
			if u(isHovered) then
				return Theme.Colors.PanelSurface
			end
			return if u(isOwned) then Theme.Colors.PanelSurfaceAlt else Theme.Colors.BgDeep
		end)

		local springScale = cardScope:Spring(
			cardScope:Computed(function(u)
				if u(isPressed) then
					return 0.96
				end
				if u(isHovered) then
					return 1.03
				end
				return 1
			end),
			32,
			0.85
		)

		local classIndex = table.find(HeroData.Classes, hero.classId) or 1

		return cardScope:New "TextButton" {
			Name = "HeroCard_" .. hero.id,
			Size = UDim2.new(0.2, -10, 0.92, 0),
			BackgroundColor3 = cardScope:Spring(cardBgColor, 26, 1),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = classIndex,
			[Fusion.OnEvent "MouseEnter"] = function()
				isHovered:set(true)
			end,
			[Fusion.OnEvent "MouseLeave"] = function()
				isHovered:set(false)
				isPressed:set(false)
			end,
			[Fusion.OnEvent "MouseButton1Down"] = function()
				isPressed:set(true)
			end,
			[Fusion.OnEvent "MouseButton1Up"] = function()
				isPressed:set(false)
			end,
			[Fusion.OnEvent "Activated"] = function()
				AudioService.playSfx("click")
				params.OnOpenHeroDetail(hero)
			end,
			[Fusion.Children] = {
				cardScope:New "UIScale" {
					Scale = springScale,
				},
				cardScope:New "UISizeConstraint" {
					MinSize = Vector2.new(112, 200),
					MaxSize = Vector2.new(340, 440),
				},
				cardScope:New "UIStroke" {
					Thickness = 2,
					Color = cardBorderColor,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				},
				cardScope:New "UIPadding" {
					PaddingTop = UDim.new(0, 8),
					PaddingBottom = UDim.new(0, 8),
					PaddingLeft = UDim.new(0, 8),
					PaddingRight = UDim.new(0, 8),
				},
				-- Top Class & Range Pill
				cardScope:New "TextLabel" {
					Name = "ClassPill",
					Size = UDim2.new(1, 0, 0, 24),
					BackgroundColor3 = Theme.Colors.BackdropDark,
					BackgroundTransparency = 0.25,
					BorderSizePixel = 0,
					FontFace = Theme.Fonts.Mono,
					Text = classTag,
					TextColor3 = Theme.Colors.AccentCyan,
					TextScaled = true,
					[Fusion.Children] = cardScope:New "UITextSizeConstraint" { MinTextSize = 10, MaxTextSize = 13 },
				},
				-- Center Animated Sprite Portrait
				cardScope:New "Frame" {
					Name = "SpriteBox",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 30),
					Size = UDim2.new(1, 0, 1, -122),
					BackgroundColor3 = Theme.Colors.BgDeep,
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
							PixelScale = 3.0,
							FitArea = CARD_FIT_AREA,
						}),
					},
				},
				-- Bottom Info Block: Hero Name + Mini Stats + Status Pill
				cardScope:New "Frame" {
					Name = "Footer",
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(1, 0, 0, 84),
					BackgroundTransparency = 1,
					[Fusion.Children] = {
						cardScope:New "UIListLayout" {
							FillDirection = Enum.FillDirection.Vertical,
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							VerticalAlignment = Enum.VerticalAlignment.Bottom,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 5),
						},
						cardScope:New "TextLabel" {
							Name = "HeroName",
							Size = UDim2.new(1, 0, 0, 24),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Heading,
							Text = cardTitle,
							TextColor3 = Theme.Colors.TextPrimary,
							TextSize = 17,
							TextTruncate = Enum.TextTruncate.AtEnd,
							LayoutOrder = 1,
						},
						cardScope:New "TextLabel" {
							Name = "MiniStats",
							Size = UDim2.new(1, 0, 0, 18),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Mono,
							Text = miniStats,
							TextColor3 = Theme.Colors.TextSecondary,
							TextScaled = true,
							LayoutOrder = 2,
							[Fusion.Children] = cardScope:New "UITextSizeConstraint" { MinTextSize = 10, MaxTextSize = 13 },
						},
						cardScope:New "TextLabel" {
							Name = "StatusBadge",
							Size = UDim2.new(1, 0, 0, 28),
							BackgroundColor3 = statusBg,
							BorderSizePixel = 0,
							FontFace = Theme.Fonts.Heading,
							Text = statusLabel,
							TextColor3 = statusTextColor,
							TextSize = 13,
							TextTruncate = Enum.TextTruncate.AtEnd,
							LayoutOrder = 3,
							[Fusion.Children] = {
								cardScope:New "UIStroke" {
									Thickness = 1,
									Color = Theme.Colors.BorderDark,
								},
							},
						},
					},
				},
			},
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
			-- Single Full-Width Content Container
			scope:New "Frame" {
				Name = "SingleBody",
				Position = UDim2.new(0, 0, 0, Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2),
				Size = UDim2.new(1, 0, 1, -(Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2 + 48)),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UIPadding" {
						PaddingLeft = UDim.new(0, 18),
						PaddingRight = UDim.new(0, 18),
						PaddingTop = UDim.new(0, 4),
						PaddingBottom = UDim.new(0, 8),
					},
					PixelPanel(scope, {
						Name = "CardStagePanel",
						Size = UDim2.fromScale(1, 1),
						BackgroundColor3 = Theme.Colors.PanelBg,
						Padding = 12,
						Children = {
							-- Race Tab Bar across top
							scope:New "Frame" {
								Name = "RaceTabBar",
								Size = UDim2.new(1, 0, 0, 46),
								BackgroundTransparency = 1,
								[Fusion.Children] = raceTabs,
							},
							-- 5 Hero Cards Row centered cleanly across full width
							scope:New "Frame" {
								Name = "CardDeck",
								Position = UDim2.fromOffset(0, 56),
								Size = UDim2.new(1, 0, 1, -56),
								BackgroundTransparency = 1,
								[Fusion.Children] = {
									scope:New "UIPadding" {
										PaddingTop = UDim.new(0, 6),
										PaddingBottom = UDim.new(0, 6),
										PaddingLeft = UDim.new(0, 4),
										PaddingRight = UDim.new(0, 4),
									},
									scope:New "UIListLayout" {
										FillDirection = Enum.FillDirection.Horizontal,
										HorizontalAlignment = Enum.HorizontalAlignment.Center,
										VerticalAlignment = Enum.VerticalAlignment.Center,
										SortOrder = Enum.SortOrder.LayoutOrder,
										Padding = UDim.new(0, 12),
									},
									heroCards,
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
