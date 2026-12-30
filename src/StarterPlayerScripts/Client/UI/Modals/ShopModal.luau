--!strict
-- Run shop: 3 skill books (lockable), potions, supply and a hero roll, paid with run gold.
-- Opens after every won fight and at shop nodes. One dialog, three views:
--   goods -> heal_target (who drinks the strong potion) / hero_pick (choose 1 of the rolled heroes)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local SkillData = require(ReplicatedStorage.Shared.Data.SkillData)

local ClientRoot = script.Parent.Parent.Parent
local GameClientService = require(ClientRoot.Services.GameClientService)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelButton = require(UIRoot.Components.PixelButton)
local PixelDialog = require(UIRoot.Components.PixelDialog)
local PixelIcon = require(UIRoot.Components.PixelIcon)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelText = require(UIRoot.Components.PixelText)
local ResourcePill = require(UIRoot.Components.ResourcePill)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type ShopOffer = Types.ShopOffer
type View = "goods" | "heal_target" | "hero_pick"

export type ShopModalParams = {
	AppState: AppStateInstance,
	OnOpenTeamSkill: () -> (),
	OnLeft: () -> (),
}

local DIALOG_SIZE = Vector2.new(880, 466)
local CARD_WIDTH = 152
local CARD_GAP = 11
local CARD_HEIGHT = 226
local GOODS_X = 500 -- left edge of the right-hand column
local ROW_HEIGHT = 70
local ROW_GAP = 8
local HEADER_HEIGHT = 28

local GOODS: { { itemType: string, icon: string, descParams: { [string]: string | number }? } } = {
	{ itemType = "team_heal", icon = "potion_team", descParams = { pct = EconomyConfig.ShopTeamHealRatio * 100 } },
	{ itemType = "full_heal", icon = "potion_strong" },
	{ itemType = "supply", icon = "food" },
}

local function ShopModal(scope: Scope, params: ShopModalParams, closeSelf: () -> ()): Frame
	local state = params.AppState
	local isChoosingHeal = scope:Value(false)

	local run = state.ActiveRun
	local gold = scope:Computed(function(use): number
		local r = use(run)
		return if r then r.runGold else 0
	end)
	local view = scope:Computed(function(use): View
		local r = use(run)
		if r and r.shopHeroRoll then
			return "hero_pick"
		end
		return if use(isChoosingHeal) then "heal_target" else "goods"
	end)
	local offers = scope:Computed(function(use): { ShopOffer }
		local r = use(run)
		return if r and r.shopOffers then r.shopOffers else {}
	end)

	local function findByType(use: Fusion.Use, itemType: string): ShopOffer?
		for _, offer in ipairs(use(offers)) do
			if offer.itemType == itemType then
				return offer
			end
		end
		return nil
	end

	local function leave()
		if Fusion.peek(view) == "hero_pick" then
			return -- the roll is paid for: pick first
		end
		if state:LeaveShop() then
			closeSelf()
			params.OnLeft()
		end
	end

	local function onlyIn(target: View)
		return scope:Computed(function(use): boolean
			return use(view) == target
		end)
	end

	-- Price tag that turns into "bought"; disabled when the offer cannot be bought right now
	local function priceButton(
		buttonScope: Scope,
		name: string,
		getOffer: (use: Fusion.Use) -> ShopOffer?,
		isUseless: ((use: Fusion.Use) -> boolean)?,
		layout: { [string]: any },
		onBuy: (offer: ShopOffer) -> ()
	): GuiObject
		local isSold = buttonScope:Computed(function(use): boolean
			local offer = getOffer(use)
			return offer == nil or offer.purchased
		end)
		return PixelButton(buttonScope, {
			Name = name,
			Icon = "tiny_coin",
			Text = buttonScope:Computed(function(use): string
				local offer = getOffer(use)
				if not offer or offer.purchased then
					return Localization.t(use(state.Language), "runshop_sold")
				end
				return tostring(offer.price)
			end),
			Variant = "success",
			Disabled = buttonScope:Computed(function(use): boolean
				local offer = getOffer(use)
				return use(isSold) or offer == nil or use(gold) < offer.price or (isUseless ~= nil and isUseless(use))
			end),
			TextSize = 17,
			Size = layout.Size,
			Position = layout.Position,
			AnchorPoint = layout.AnchorPoint,
			OnClick = function()
				local offer = getOffer(Fusion.peek)
				if offer then
					onBuy(offer)
				end
			end,
		})
	end

	-- Skill books -----------------------------------------------------------
	local function skillCard(index: number): GuiObject
		local function getOffer(use: Fusion.Use): ShopOffer?
			local seen = 0
			for _, offer in ipairs(use(offers)) do
				if offer.itemType == "skill" then
					seen += 1
					if seen == index then
						return offer
					end
				end
			end
			return nil
		end
		-- The books on the shelf do not change while the shop is open
		local first = getOffer(Fusion.peek)
		local skill = if first and first.refId then SkillData.ById[first.refId] else nil
		if not skill then
			return scope:New "Frame" { Name = "SkillOffer_" .. index, BackgroundTransparency = 1, Size = UDim2.new() } :: GuiObject
		end
		return PixelPanel(scope, {
			Name = "SkillOffer_" .. index,
			Frame = "card",
			Position = UDim2.fromOffset((index - 1) * (CARD_WIDTH + CARD_GAP), HEADER_HEIGHT + 4),
			Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT),
			Padding = 12,
			Children = {
				PixelPanel(scope, {
					Name = "BookSlot",
					Frame = "slot",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromScale(0.5, 0),
					Size = UDim2.fromOffset(68, 68),
					Padding = 0,
					Children = PixelIcon(scope, {
						SkillId = skill.id,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
					}),
				}),
				PixelText(scope, {
					Name = "SkillName",
					Position = UDim2.fromOffset(0, 70),
					Size = UDim2.new(1, 0, 0, 20),
					FontFace = Theme.Fonts.Heading,
					Text = scope:Computed(function(use): string
						return if use(state.Language) == "en" then skill.nameEn else skill.nameTh
					end),
					TextSize = 15,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}),
				PixelText(scope, {
					Name = "Rarity",
					Position = UDim2.fromOffset(0, 89),
					Size = UDim2.new(1, 0, 0, 16),
					Text = state:Text(scope, "rarity_" .. skill.rarity),
					TextColor3 = Theme.RarityInk[skill.rarity],
					TextSize = 13,
				}),
				PixelText(scope, {
					Name = "Benefit",
					Position = UDim2.fromOffset(0, 106),
					Size = UDim2.new(1, 0, 0, 50),
					Text = skill.benefitTh,
					TextSize = 12,
					TextWrapped = true,
					TextYAlignment = Enum.TextYAlignment.Top,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}),
			},
			Overlay = {
				priceButton(scope, "BuySkillBtn_" .. index, getOffer, nil, {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -10),
					Size = UDim2.new(1, -22, 0, 44),
				}, function(offer)
					state:BuyShopOffer(offer.offerId)
				end),
				PixelButton(scope, {
					Name = "LockBtn_" .. index,
					Icon = "tiny_lock",
					Variant = scope:Computed(function(use)
						local offer = getOffer(use)
						return if offer and offer.locked then "gold" else "ghost"
					end),
					Disabled = scope:Computed(function(use): boolean
						local offer = getOffer(use)
						return offer == nil or offer.purchased
					end),
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, 4, 0, -4),
					Size = UDim2.fromOffset(44, 44),
					ZIndex = 5,
					OnClick = function()
						local offer = getOffer(Fusion.peek)
						if offer then
							state:ToggleShopLock(offer.offerId)
						end
					end,
				}),
			},
		})
	end

	-- Potions and supply ----------------------------------------------------
	local function isTeamHealthy(use: Fusion.Use): boolean
		local r = use(run)
		for _, inst in ipairs(if r then r.team else {}) do
			if inst.currentHp < GameClientService.GetHeroMaxHp(inst) then
				return false
			end
		end
		return true
	end

	local function goodsRow(index: number): GuiObject
		local goods = GOODS[index]
		local itemType = goods.itemType
		return PixelPanel(scope, {
			Name = "Goods_" .. itemType,
			Frame = "inset",
			Position = UDim2.fromOffset(GOODS_X, HEADER_HEIGHT + 4 + (index - 1) * (ROW_HEIGHT + ROW_GAP)),
			Size = UDim2.new(1, -GOODS_X, 0, ROW_HEIGHT),
			Padding = 0,
			Children = {
				PixelPanel(scope, {
					Name = "IconSlot",
					Frame = "slot",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 6, 0.5, 0),
					Size = UDim2.fromOffset(56, 56),
					Padding = 0,
					Children = PixelIcon(scope, {
						Icon = goods.icon,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
					}),
				}),
				PixelText(scope, {
					Name = "Title",
					Position = UDim2.fromOffset(70, 12),
					Size = UDim2.new(1, -172, 0, 24),
					FontFace = Theme.Fonts.Heading,
					Text = state:Text(scope, "runshop_" .. itemType),
					TextSize = 16,
					TextXAlignment = Enum.TextXAlignment.Left,
				}),
				PixelText(scope, {
					Name = "Desc",
					Position = UDim2.fromOffset(70, 35),
					Size = UDim2.new(1, -172, 0, 20),
					Text = state:Text(scope, "runshop_" .. itemType .. "_desc", function()
						return goods.descParams or {}
					end),
					TextColor3 = Theme.Colors.InkSoft,
					TextSize = 13,
					TextXAlignment = Enum.TextXAlignment.Left,
				}),
				priceButton(scope, "Buy_" .. itemType, function(use)
					return findByType(use, itemType)
				end, if itemType == "supply" then nil else isTeamHealthy, {
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -8, 0.5, 0),
					Size = UDim2.fromOffset(92, 46),
				}, function(offer)
					if itemType == "full_heal" then
						isChoosingHeal:set(true)
					else
						state:BuyShopOffer(offer.offerId)
					end
				end),
			},
		})
	end

	-- Hero roll ---------------------------------------------------------------
	local hasNoNewHero = function(use: Fusion.Use): boolean
		local r = use(run)
		return r == nil or #GameClientService.GetMissingHeroIds(r) == 0
	end

	local rollRow = PixelPanel(scope, {
		Name = "HeroRoll",
		Frame = "inset",
		Position = UDim2.fromOffset(0, HEADER_HEIGHT + CARD_HEIGHT + 14),
		Size = UDim2.new(1, 0, 0, 62),
		Padding = 0,
		Children = {
			PixelIcon(scope, {
				Icon = "helm",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 14, 0.5, 0),
			}),
			PixelText(scope, {
				Name = "Title",
				Position = UDim2.fromOffset(64, 9),
				Size = UDim2.new(1, -230, 0, 24),
				FontFace = Theme.Fonts.Heading,
				Text = state:Text(scope, "runshop_hero_roll"),
				TextSize = 16,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			PixelText(scope, {
				Name = "Desc",
				Position = UDim2.fromOffset(64, 32),
				Size = UDim2.new(1, -230, 0, 20),
				Text = scope:Computed(function(use): string
					local key = if hasNoNewHero(use) then "runshop_no_hero" else "runshop_hero_roll_desc"
					return Localization.t(use(state.Language), key)
				end),
				TextColor3 = Theme.Colors.InkSoft,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			priceButton(scope, "Buy_hero_roll", function(use)
				return findByType(use, "hero_roll")
			end, hasNoNewHero, {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.fromOffset(128, 46),
			}, function(offer)
				state:BuyShopOffer(offer.offerId)
			end),
		},
	})

	local function header(icon: string, key: string, x: number): { any }
		return {
			PixelIcon(scope, { Icon = icon, PixelScale = 1, Position = UDim2.fromOffset(x, 5) }),
			PixelText(scope, {
				Name = "Header_" .. key,
				Position = UDim2.fromOffset(x + 26, 0),
				Size = UDim2.fromOffset(200, HEADER_HEIGHT),
				FontFace = Theme.Fonts.Heading,
				Text = state:Text(scope, key),
				TextSize = 17,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
		}
	end

	-- Hero cards for "who drinks it" and "pick one" -----------------------------
	local function heroCard(cardScope: Scope, name: string, heroId: string, detail: Fusion.UsedAs<string>, disabled: boolean, onPick: () -> ()): GuiObject
		local def = HeroData.ById[heroId]
		return PixelPanel(cardScope, {
			Name = name,
			Frame = "card",
			Size = UDim2.fromOffset(150, 240),
			Padding = 12,
			Children = {
				PixelPanel(cardScope, {
					Name = "Portrait",
					Frame = "slot",
					Size = UDim2.new(1, 0, 0, 112),
					Padding = 6,
					Children = SpritePreview(cardScope, {
						SpriteId = def.spriteId,
						Anim = "Idle",
						Facing = "right",
						PixelScale = 3,
						FitArea = AssetRegistry.getBodySize(def.spriteId),
					}),
				}),
				PixelText(cardScope, {
					Name = "HeroName",
					Position = UDim2.fromOffset(0, 116),
					Size = UDim2.new(1, 0, 0, 22),
					FontFace = Theme.Fonts.Heading,
					Text = state:Text(cardScope, def.nameKey),
					TextSize = 15,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}),
				PixelText(cardScope, {
					Name = "Detail",
					Position = UDim2.fromOffset(0, 138),
					Size = UDim2.new(1, 0, 0, 20),
					Text = detail,
					TextColor3 = Theme.Colors.InkSoft,
					TextSize = 13,
				}),
			},
			Overlay = PixelButton(cardScope, {
				Name = "Pick_" .. name,
				Icon = "check",
				Variant = "success",
				Disabled = disabled,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -10),
				Size = UDim2.new(1, -22, 0, 46),
				OnClick = onPick,
			}),
		})
	end

	local function pickerView(target: View, titleKey: string, cards: Fusion.Child): Frame
		return scope:New "Frame" {
			Name = "View_" .. target,
			Size = UDim2.new(1, 0, 1, -54),
			BackgroundTransparency = 1,
			Visible = onlyIn(target),
			[Fusion.Children] = {
				PixelText(scope, {
					Name = "PickTitle",
					Size = UDim2.new(1, 0, 0, 34),
					FontFace = Theme.Fonts.Heading,
					Text = state:Text(scope, titleKey),
					TextSize = 19,
				}),
				scope:New "ScrollingFrame" {
					Name = "Cards",
					Position = UDim2.fromOffset(0, 42),
					Size = UDim2.new(1, 0, 0, 256),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 5,
					ScrollBarImageColor3 = Theme.Colors.InkSoft,
					ScrollingDirection = Enum.ScrollingDirection.X,
					AutomaticCanvasSize = Enum.AutomaticSize.X,
					CanvasSize = UDim2.fromOffset(0, 0),
					[Fusion.Children] = {
						scope:New "UIListLayout" {
							FillDirection = Enum.FillDirection.Horizontal,
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 12),
						},
						cards,
					},
				},
			},
		} :: Frame
	end

	local healCards = scope:Computed(function(use, cardScope)
		local cards: { any } = {}
		local r = use(run)
		if use(view) ~= "heal_target" or not r then
			return cards
		end
		for _, inst in ipairs(r.team) do
			local maxHp = GameClientService.GetHeroMaxHp(inst)
			table.insert(
				cards,
				heroCard(
					cardScope,
					"Heal_" .. inst.instanceId,
					inst.heroId,
					state:Text(cardScope, "runshop_hp", function()
						return { hp = inst.currentHp, max = maxHp }
					end),
					inst.currentHp >= maxHp,
					function()
						local offer = findByType(Fusion.peek, "full_heal")
						if offer and state:BuyShopOffer(offer.offerId, inst.instanceId) then
							isChoosingHeal:set(false)
						end
					end
				)
			)
		end
		return cards
	end)

	local rollCards = scope:Computed(function(use, cardScope)
		local cards: { any } = {}
		local r = use(run)
		for _, heroId in ipairs(if r and r.shopHeroRoll then r.shopHeroRoll else {}) do
			table.insert(
				cards,
				heroCard(
					cardScope,
					"Roll_" .. heroId,
					heroId,
					state:Text(cardScope, "class_" .. HeroData.ById[heroId].classId),
					false,
					function()
						state:PickRolledHero(heroId)
					end
				)
			)
		end
		return cards
	end)

	return PixelDialog(scope, {
		Name = "ShopModalRoot",
		Title = state:Text(scope, "runshop_title"),
		RibbonColor = "purple",
		RibbonWidth = 300,
		Size = DIALOG_SIZE,
		HasCloseButton = false,
		OnDismiss = function() end, -- a stray tap outside must not skip the shop
		Children = {
			scope:New "Frame" {
				Name = "View_goods",
				Size = UDim2.new(1, 0, 1, -54),
				BackgroundTransparency = 1,
				Visible = onlyIn("goods"),
				[Fusion.Children] = {
					header("book", "runshop_skills", 0),
					PixelText(scope, {
						Name = "LockHint",
						Position = UDim2.fromOffset(200, 0),
						Size = UDim2.fromOffset(3 * CARD_WIDTH + 2 * CARD_GAP - 204, HEADER_HEIGHT - 4),
						Text = state:Text(scope, "runshop_lock_hint"),
						TextColor3 = Theme.Colors.InkSoft,
						TextSize = 12,
						TextXAlignment = Enum.TextXAlignment.Right,
					}),
					skillCard(1),
					skillCard(2),
					skillCard(3),
					header("bag", "runshop_goods", GOODS_X),
					goodsRow(1),
					goodsRow(2),
					goodsRow(3),
					rollRow,
				},
			},
			pickerView("heal_target", "runshop_pick_heal", healCards),
			pickerView("hero_pick", "runshop_pick_hero", rollCards),
			scope:New "Frame" {
				Name = "Footer",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, 46),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Horizontal,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					},
					ResourcePill(scope, {
						Name = "Gold",
						Icon = "coin",
						Text = scope:Computed(function(use): string
							return tostring(use(gold))
						end),
						Size = UDim2.fromOffset(110, 46),
						LayoutOrder = 1,
					}),
					ResourcePill(scope, {
						Name = "Supply",
						Icon = "food",
						Text = scope:Computed(function(use): string
							local r = use(run)
							return tostring(if r then r.supplyCap else 0)
						end),
						Size = UDim2.fromOffset(100, 46),
						LayoutOrder = 2,
					}),
					PixelButton(scope, {
						Name = "ShopTeamBtn",
						Text = state:Text(scope, "run_team_skill_btn"),
						Icon = "book",
						Variant = "secondary",
						Size = UDim2.fromOffset(180, 46),
						LayoutOrder = 3,
						OnClick = params.OnOpenTeamSkill,
					}),
				},
			},
			PixelButton(scope, {
				Name = "LeaveShopBtn",
				Text = scope:Computed(function(use): string
					local key = if use(view) == "heal_target" then "runshop_back" else "runshop_leave"
					return Localization.t(use(state.Language), key)
				end),
				Icon = "boot",
				Variant = "primary",
				Disabled = onlyIn("hero_pick"),
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.fromScale(1, 1),
				Size = UDim2.fromOffset(220, 46),
				OnClick = function()
					if Fusion.peek(view) == "heal_target" then
						isChoosingHeal:set(false)
					else
						leave()
					end
				end,
			}),
		},
	})
end

return ShopModal
