--!strict
-- Unified Screen 2 & 3: HeroBrowserScreen (Single Full-Width Card Grid Layout).
-- Displays 5 Race Tabs and 5 Hero Cards across the full screen width.
-- Tapping any Hero Card opens the floating HeroDetailModal with stats, pattern grid, anim preview, and CTA.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)

local ClientRoot = script.Parent.Parent.Parent
local AudioService = require(ClientRoot.Services.AudioService)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local ShortScreen = require(UIRoot.ShortScreen)
local ViewportSize = require(UIRoot.ViewportSize)
local TopBar = require(UIRoot.Components.TopBar)
local PixelIcon = require(UIRoot.Components.PixelIcon)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelText = require(UIRoot.Components.PixelText)
local Ribbon = require(UIRoot.Components.Ribbon)
local SceneBackdrop = require(UIRoot.Components.SceneBackdrop)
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

local TAB_HEIGHT = 46
local BODY_TOP = Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY
local FOOTER_HEIGHT = 100 -- name, stats and status below the portrait
local NARROW_WIDTH = 900

local CLASS_RIBBONS: { [Types.ClassId]: Ribbon.RibbonColor } = {
	sword = "blue",
	gunner = "green",
	mage = "purple",
	assassin = "brown",
	tank = "red",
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

	local screenTitleKey = if mode == "starter_select"
		then "hero_screen_title_starter"
		else "hero_screen_title_roster"

	local viewport = ViewportSize(scope)
	local isShortScreen = ShortScreen(scope)

	-- 5 race tabs standing on the top edge of the panel
	local raceTabs: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 4),
		},
	}
	for idx, raceId in ipairs(HeroData.Races) do
		local isSelected = scope:Computed(function(use): boolean
			return use(selectedRace) == raceId
		end)
		table.insert(
			raceTabs,
			scope:New "TextButton" {
				Name = "RaceTab_" .. raceId,
				Size = UDim2.new(0.2, -4, 1, 0),
				BackgroundTransparency = 1,
				Text = "",
				LayoutOrder = idx,
				[Fusion.OnEvent "Activated"] = function()
					AudioService.playSfx("click")
					selectedRace:set(raceId)
				end,
				[Fusion.Children] = {
					scope:New "UISizeConstraint" { MaxSize = Vector2.new(150, math.huge) },
					PixelPanel(scope, {
						Name = "Tab",
						Frame = scope:Computed(function(use): string
							return if use(isSelected) then "tab_on" else "tab_off"
						end),
						Padding = 6,
						Children = PixelText(scope, {
							Name = "Label",
							FontFace = Theme.Fonts.Heading,
							Text = state:Text(scope, "race_" .. raceId),
							TextColor3 = scope:Computed(function(use): Color3
								return if use(isSelected) then Theme.Colors.Ink else Theme.Colors.TextMuted
							end),
							TextSize = 16,
						}),
					}),
				},
			}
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

		local isUsable = cardScope:Computed(function(u): boolean
			return hero.isImplemented and u(isOwned)
		end)

		local cardFrame = cardScope:Computed(function(u): string
			if u(isHovered) then
				return "card_on"
			end
			return if u(isUsable) then "card" else "card_lock"
		end)

		-- Locked cards are dark wood, the others are parchment
		local cardInk = cardScope:Computed(function(u): Color3
			return if u(cardFrame) == "card_lock" then Theme.Colors.TextPrimary else Theme.Colors.Ink
		end)

		local statusFrame = cardScope:Computed(function(u): string
			if not hero.isImplemented then
				return "btn_off"
			end
			return if u(isOwned) then "btn_green" else "btn_gold"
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

		local function stat(order: number, icon: string, value: number): Frame
			return cardScope:New "Frame" {
				Name = "Stat_" .. icon,
				Size = UDim2.fromScale(1 / 3, 1),
				BackgroundTransparency = 1,
				LayoutOrder = order,
				[Fusion.Children] = {
					cardScope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 2),
					},
					PixelIcon(cardScope, {
						Icon = "tiny_" .. icon,
						PixelScale = if Fusion.peek(viewport).X < NARROW_WIDTH then 1 else 2,
						LayoutOrder = 1,
					}),
					PixelText(cardScope, {
						Name = "Value",
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromScale(0, 1),
						FontFace = Theme.Fonts.Heading,
						Text = tostring(value),
						TextColor3 = cardInk,
						TextSize = 14,
						LayoutOrder = 2,
					}),
				},
			} :: Frame
		end

		return cardScope:New "TextButton" {
			Name = "HeroCard_" .. hero.id,
			Size = UDim2.new(0.2, -10, 1, 0),
			BackgroundTransparency = 1,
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
					MaxSize = Vector2.new(260, 420),
				},
				PixelPanel(cardScope, {
					Name = "Card",
					Frame = cardFrame,
					Padding = 0,
					Children = {
						-- Animated portrait
						PixelPanel(cardScope, {
							Name = "SpriteBox",
							Frame = "dark_plain",
							Position = UDim2.fromOffset(12, 28),
							Size = UDim2.new(1, -24, 1, -(28 + FOOTER_HEIGHT)),
							Padding = 6,
							Children = cardScope:New "Frame" {
								Name = "Stage",
								Size = UDim2.fromScale(1, 1),
								BackgroundTransparency = 1,
								ClipsDescendants = true,
								[Fusion.Children] = {
									cardScope:New "ImageLabel" {
										Name = "Scene",
										Size = UDim2.fromScale(1, 1),
										BackgroundTransparency = 1,
										Image = AssetRegistry.getImageId("m01a_forest_battle_ground"),
										ImageColor3 = cardScope:Computed(function(u): Color3
											return if u(isUsable) then Color3.fromHex("#a8a8a8") else Color3.fromHex("#606060")
										end),
										ImageRectOffset = Vector2.new(120, 60),
										ImageRectSize = Vector2.new(96, 96),
										ScaleType = Enum.ScaleType.Crop,
										ResampleMode = Enum.ResamplerMode.Pixelated,
										ZIndex = 1,
									},
									SpritePreview(cardScope, {
										SpriteId = hero.spriteId,
										Anim = "Idle",
										Facing = "right",
										PixelScale = 3.0,
										FitArea = CARD_FIT_AREA,
									}),
									PixelIcon(cardScope, {
										Icon = "lock",
										PixelScale = if Fusion.peek(viewport).X < NARROW_WIDTH then 1 else 2,
										AnchorPoint = Vector2.new(1, 0),
										Position = UDim2.new(1, -2, 0, 4),
										ZIndex = 3,
										Visible = cardScope:Computed(function(u): boolean
											return not u(isUsable)
										end),
									}),
								},
							},
						}),
						PixelText(cardScope, {
							Name = "HeroName",
							AnchorPoint = Vector2.new(0, 1),
							Position = UDim2.new(0, 10, 1, -73),
							Size = UDim2.new(1, -20, 0, 24),
							FontFace = Theme.Fonts.Heading,
							Text = cardTitle,
							TextColor3 = cardInk,
							TextScaled = true,
							[Fusion.Children] = cardScope:New "UITextSizeConstraint" { MinTextSize = 9, MaxTextSize = 17 },
						}),
						cardScope:New "Frame" {
							Name = "MiniStats",
							AnchorPoint = Vector2.new(0, 1),
							Position = UDim2.new(0, 8, 1, -49),
							Size = UDim2.new(1, -16, 0, 24),
							BackgroundTransparency = 1,
							[Fusion.Children] = {
								cardScope:New "UIListLayout" {
									FillDirection = Enum.FillDirection.Horizontal,
									SortOrder = Enum.SortOrder.LayoutOrder,
								},
								stat(1, "heart", hero.baseStats.maxHp),
								stat(2, "sword", hero.baseStats.atk),
								stat(3, "target", hero.baseStats.range),
							},
						},
						PixelPanel(cardScope, {
							Name = "StatusBadge",
							Frame = statusFrame,
							AnchorPoint = Vector2.new(0, 1),
							Position = UDim2.new(0, 12, 1, -11),
							Size = UDim2.new(1, -24, 0, 36),
							Padding = 0,
							Children = PixelText(cardScope, {
								Name = "Label",
								Position = UDim2.fromOffset(8, 0),
								Size = UDim2.new(1, -16, 1, -5),
								FontFace = Theme.Fonts.Heading,
								Text = statusLabel,
								TextColor3 = cardScope:Computed(function(u): Color3
									return if u(statusFrame) == "btn_gold" then Theme.Colors.TextDark else Theme.Colors.TextPrimary
								end),
								TextScaled = true,
								[Fusion.Children] = cardScope:New "UITextSizeConstraint" { MinTextSize = 8, MaxTextSize = 15 },
							}),
						}),
					},
					Overlay = Ribbon(cardScope, {
						Name = "ClassRibbon",
						Text = state:Text(cardScope, "class_short_" .. hero.classId),
						Color = CLASS_RIBBONS[hero.classId],
						Position = UDim2.fromOffset(-7, -10),
						Size = UDim2.new(1, 14, 0, 42),
						TextSize = 16,
					}),
				}),
			},
		}
	end)

	return scope:New "Frame" {
		Name = "HeroBrowserScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			SceneBackdrop(scope, { Scene = "m01b_town", Dim = 0.7 }),
			TopBar(scope, {
				AppState = state,
				Title = state:Text(scope, screenTitleKey),
				OnBack = params.OnBack,
				OnOpenShop = params.OnOpenShop,
			}),
			scope:New "Frame" {
				Name = "SingleBody",
				Position = UDim2.fromOffset(18, BODY_TOP),
				Size = scope:Computed(function(use): UDim2
					-- Tall screens leave room above the Studio DevDebugBar
					return UDim2.new(1, -36, 1, -(BODY_TOP + if use(isShortScreen) then 8 else 54))
				end),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "Frame" {
						Name = "RaceTabBar",
						Position = UDim2.fromOffset(26, 0),
						Size = UDim2.new(1, -52, 0, TAB_HEIGHT),
						BackgroundTransparency = 1,
						ZIndex = 1,
						[Fusion.Children] = raceTabs,
					},
					PixelPanel(scope, {
						Name = "CardStagePanel",
						Frame = "panel",
						Position = UDim2.fromOffset(0, TAB_HEIGHT - 6),
						Size = UDim2.new(1, 0, 1, -(TAB_HEIGHT - 6)),
						Padding = 0,
						ZIndex = 2,
						Children = scope:New "Frame" {
							Name = "CardDeck",
							Position = UDim2.fromOffset(20, 28),
							Size = UDim2.new(1, -40, 1, -46),
							BackgroundTransparency = 1,
							[Fusion.Children] = {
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
					}),
				},
			},
		},
	} :: Frame
end

return HeroBrowserScreen
