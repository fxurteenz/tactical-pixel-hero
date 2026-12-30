--!strict
-- Team & Passive Skill Management Modal, drawn as an open book: hero and slots on the left page,
-- skill bag and the selected skill on the right, one ribbon tab per hero on the edge.
-- Slot rules (2 base slots + up to 2 Slot Expander slots = max 4 normal slots).
-- Strictly enforces all rules from docs/ลิสต์สกิลติดตัว.xlsx:
--   - No duplicate skill names on the same hero
--   - Class-restricted skills checked before equip
--   - Unequipping a Slot Expander automatically returns overflow skills safely to skillBag.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local SkillData = require(ReplicatedStorage.Shared.Data.SkillData)

local ClientRoot = script.Parent.Parent.Parent
local AudioService = require(ClientRoot.Services.AudioService)
local GameClientService = require(ClientRoot.Services.GameClientService)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local FitScale = require(UIRoot.FitScale)
local PixelButton = require(UIRoot.Components.PixelButton)
local PixelIcon = require(UIRoot.Components.PixelIcon)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelText = require(UIRoot.Components.PixelText)
local UiSkin = require(UIRoot.Components.UiSkin)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type RunHeroInstance = Types.RunHeroInstance
type PassiveSkillDef = Types.PassiveSkillDef

export type TeamSkillModalParams = {
	AppState: AppStateInstance,
	InitialHeroInstanceId: string?,
}

-- Where the selected book sits: the bag, or one of the hero's two slot rows
type BookSource = "bag" | "normal" | "expander"
type SlotEntry = { index: number, skillId: string?, isLocked: boolean }
type SelectedBook = { source: BookSource, index: number, skillId: string }

local BOOK_SIZE = Vector2.new(820, 476) -- the book with its tabs, without the hero tabs on the right
local OUTER_SIZE = Vector2.new(1000, 500)
local BOOK_TOP = 44
local SLOT = 78
local BAG_COLUMNS = 4
local MIN_BAG_SLOTS = 8
local CLASS_TABS: { [Types.ClassId]: string } = {
	sword = "hang_blue",
	gunner = "hang_green",
	mage = "hang_purple",
	assassin = "hang_brown",
	tank = "hang_red",
}

local function getSkillDisplayName(lang: Types.Language, skill: PassiveSkillDef): string
	return if lang == "en" then skill.nameEn else skill.nameTh
end

local function TeamSkillModal(scope: Scope, params: TeamSkillModalParams, closeSelf: () -> ()): Frame
	local state = params.AppState

	local initialRun = Fusion.peek(state.ActiveRun)
	local defaultHeroId = params.InitialHeroInstanceId
	if not defaultHeroId and initialRun and initialRun.team[1] then
		defaultHeroId = initialRun.team[1].instanceId
	end

	local selectedInstanceId = scope:Value(defaultHeroId or "")
	local feedbackText = scope:Value("")
	local feedbackIsError = scope:Value(false)

	local teamList = scope:Computed(function(use): { RunHeroInstance }
		local run = use(state.ActiveRun)
		return if run then run.team else {}
	end)

	local selectedHeroInst = scope:Computed(function(use): RunHeroInstance?
		local team = use(teamList)
		local targetId = use(selectedInstanceId)
		for _, h in ipairs(team) do
			if h.instanceId == targetId then
				return h
			end
		end
		return team[1]
	end)

	local skillBagList = scope:Computed(function(use): { { bagIndex: number, skillId: string } }
		local run = use(state.ActiveRun)
		local out: { { bagIndex: number, skillId: string } } = {}
		if run then
			for i, sid in ipairs(run.skillBag) do
				table.insert(out, { bagIndex = i, skillId = sid })
			end
		end
		return out
	end)

	local function showError(code: string?)
		local lang = Fusion.peek(state.Language)
		feedbackIsError:set(true)
		if code == "DUPLICATE_SKILL" then
			feedbackText:set(Localization.t(lang, "skill_err_duplicate"))
		elseif code == "NORMAL_SLOTS_FULL" then
			feedbackText:set(Localization.t(lang, "skill_err_slots_full"))
		elseif code == "EXPANDER_SLOTS_FULL" then
			feedbackText:set(Localization.t(lang, "skill_err_expander_full"))
		elseif code and string.sub(code, 1, 17) == "CLASS_RESTRICTED:" then
			local reqClass = string.sub(code, 18)
			feedbackText:set(Localization.format(lang, "skill_err_class", {
				class = Localization.t(lang, "class_" .. reqClass),
			}))
		else
			feedbackText:set(code or "Error")
		end
	end

	local normalHeaderText = state:Text(scope, "skill_normal_slots", function(use)
		local h = use(selectedHeroInst)
		return {
			used = if h then #h.normalSkills else 0,
			max = if h then GameClientService.GetHeroMaxNormalSlots(h) else 2,
		}
	end)

	local expanderHeaderText = state:Text(scope, "skill_expander_slots", function(use)
		local h = use(selectedHeroInst)
		return { used = if h then #h.expanderSkills else 0 }
	end)

	local bagHeaderText = state:Text(scope, "skill_bag_title", function(use)
		return { count = #use(skillBagList) }
	end)

	-- The book the player tapped; if it has moved or left, the first book in the bag is shown instead
	local selectedBook = scope:Value(nil :: SelectedBook?)
	local shownBook = scope:Computed(function(use): SelectedBook?
		local selected = use(selectedBook)
		local hero = use(selectedHeroInst)
		local bag = use(skillBagList)
		if selected then
			if selected.source == "normal" and hero and table.find(hero.normalSkills, selected.skillId) then
				return selected
			elseif selected.source == "expander" and hero and table.find(hero.expanderSkills, selected.skillId) then
				return selected
			elseif selected.source == "bag" and bag[selected.index] and bag[selected.index].skillId == selected.skillId then
				return selected
			end
		end
		return if bag[1] then { source = "bag" :: BookSource, index = 1, skillId = bag[1].skillId } else nil
	end)

	-- One square slot: an empty hole, a skill book, or a locked slot
	local function bookSlot(
		slotScope: Scope,
		name: string,
		order: number,
		source: BookSource,
		skillId: string?,
		isLocked: boolean
	): TextButton
		local isKnown = skillId ~= nil and SkillData.ById[skillId] ~= nil
		return slotScope:New "TextButton" {
			Name = name,
			Size = UDim2.fromOffset(SLOT, SLOT),
			BackgroundTransparency = 1,
			Text = "",
			LayoutOrder = order,
			[Fusion.OnEvent "Activated"] = function()
				if isKnown and skillId then
					AudioService.playSfx("click")
					selectedBook:set({ source = source, index = order, skillId = skillId })
					feedbackText:set("")
				end
			end,
			[Fusion.Children] = PixelPanel(slotScope, {
				Name = "Slot",
				Frame = slotScope:Computed(function(use): string
					if isLocked then
						return "slot_lock"
					end
					local shown = use(shownBook)
					local isShown = shown ~= nil and shown.source == source and shown.index == order
					return if isShown then "slot_on" else "slot"
				end),
				Padding = 0,
				Children = if isKnown or isLocked
					then PixelIcon(slotScope, {
						SkillId = if isKnown then skillId else nil,
						Icon = "lock",
						PixelScale = if isKnown then 3 else 2,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
					})
					else nil,
			}),
		} :: TextButton
	end

	-- Hero tabs on the right edge of the book
	local heroTabs = scope:ForValues(teamList, function(_use, tabScope, heroInst: RunHeroInstance)
		local heroDef = HeroData.ById[heroInst.heroId]
		local tab = UiSkin.FrameProps(tabScope, if heroDef then CLASS_TABS[heroDef.classId] else "hang_brown")
		tab.Name = "Cloth"
		tab.Size = UDim2.fromScale(1, 1)
		return tabScope:New "TextButton" {
			Name = "TeamHero_" .. heroInst.instanceId,
			Size = UDim2.fromOffset(72, 50),
			BackgroundTransparency = 1,
			Text = "",
			[Fusion.OnEvent "Activated"] = function()
				AudioService.playSfx("click")
				selectedInstanceId:set(heroInst.instanceId)
				selectedBook:set(nil)
				feedbackText:set("")
			end,
			[Fusion.Children] = tabScope:New "Frame" {
				Name = "Slide",
				-- The open hero's tab is pulled further out of the book
				Position = tabScope:Computed(function(use)
					local current = use(selectedHeroInst)
					local isOpen = current ~= nil and current.instanceId == heroInst.instanceId
					return UDim2.fromOffset(if isOpen then 0 else -14, 0)
				end),
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					tabScope:New(if UiSkin.HasImage("ui_kit") then "ImageLabel" else "Frame")(tab),
					tabScope:New "Frame" {
						Name = "Portrait",
						Position = UDim2.fromOffset(10, 0),
						Size = UDim2.fromOffset(50, 46),
						BackgroundTransparency = 1,
						ClipsDescendants = true,
						ZIndex = 2,
						[Fusion.Children] = SpritePreview(tabScope, {
							SpriteId = if heroDef then heroDef.spriteId else "hero_human_sword",
							Anim = "Idle",
							Facing = "right",
							PixelScale = if heroDef and heroDef.classId == "tank" then 1 else 1.5,
						}),
					},
				},
			},
		}
	end)

	-- Left page: slot rows. Closed normal slots stay visible with a lock.
	local normalSlotsData = scope:Computed(function(use): { SlotEntry }
		local hero = use(selectedHeroInst)
		local open = if hero then GameClientService.GetHeroMaxNormalSlots(hero) else EconomyConfig.BaseSkillSlots
		local slots: { SlotEntry } = {}
		for i = 1, EconomyConfig.MaxNormalSkillSlots do
			table.insert(slots, { index = i, skillId = if hero then hero.normalSkills[i] else nil, isLocked = i > open })
		end
		return slots
	end)
	local normalSlotViews = scope:ForValues(normalSlotsData, function(_use, slotScope, entry: SlotEntry)
		return bookSlot(slotScope, "NormalSlot_" .. entry.index, entry.index, "normal", entry.skillId, entry.isLocked)
	end)

	local expanderSlotsData = scope:Computed(function(use): { SlotEntry }
		local hero = use(selectedHeroInst)
		local slots: { SlotEntry } = {}
		for i = 1, EconomyConfig.MaxExpanderSkillSlots do
			table.insert(slots, { index = i, skillId = if hero then hero.expanderSkills[i] else nil, isLocked = false })
		end
		return slots
	end)
	local expanderSlotViews = scope:ForValues(expanderSlotsData, function(_use, slotScope, entry: SlotEntry)
		return bookSlot(slotScope, "ExpanderSlot_" .. entry.index, entry.index, "expander", entry.skillId, false)
	end)

	-- Right page: the bag always fills whole rows with empty slots
	local bagSlotsData = scope:Computed(function(use): { SlotEntry }
		local bag = use(skillBagList)
		local count = math.max(MIN_BAG_SLOTS, math.ceil(#bag / BAG_COLUMNS) * BAG_COLUMNS)
		local slots: { SlotEntry } = {}
		for i = 1, count do
			table.insert(slots, { index = i, skillId = if bag[i] then bag[i].skillId else nil, isLocked = false })
		end
		return slots
	end)
	local bagViews = scope:ForValues(bagSlotsData, function(_use, slotScope, entry: SlotEntry)
		return bookSlot(slotScope, "BagSkill_" .. entry.index, entry.index, "bag", entry.skillId, false)
	end)

	-- Hero facts on the left page
	local heroSpriteId = scope:Computed(function(use): string
		local hero = use(selectedHeroInst)
		local def = if hero then HeroData.ById[hero.heroId] else nil
		return if def then def.spriteId else "hero_human_sword"
	end)
	local heroSpriteScale = scope:Computed(function(use): number
		return if AssetRegistry.getBodySize(use(heroSpriteId)).X > 36 then 2 else 3
	end)
	local heroName = scope:Computed(function(use): string
		local hero = use(selectedHeroInst)
		local def = if hero then HeroData.ById[hero.heroId] else nil
		return if def then Localization.t(use(state.Language), def.nameKey) else "-"
	end)
	local heroLevelText = state:Text(scope, "skill_hero_level", function(use)
		local hero = use(selectedHeroInst)
		return {
			lv = if hero then hero.level else 1,
			supply = if hero then GameClientService.GetHeroSupplyCost(hero) else 0,
		}
	end)

	local function statRow(order: number, icon: string, labelKey: string, value: (use: any, hero: RunHeroInstance) -> string): Frame
		return scope:New "Frame" {
			Name = "Stat_" .. icon,
			Position = UDim2.fromOffset(0, 52 + (order - 1) * 26),
			Size = UDim2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
			[Fusion.Children] = {
				PixelIcon(scope, { Icon = "tiny_" .. icon }),
				PixelText(scope, {
					Name = "Label",
					Position = UDim2.fromOffset(30, 0),
					Size = UDim2.new(0.5, -30, 1, 0),
					Text = state:Text(scope, labelKey),
					TextColor3 = Theme.Colors.InkSoft,
					TextSize = 15,
					TextXAlignment = Enum.TextXAlignment.Left,
				}),
				PixelText(scope, {
					Name = "Value",
					Position = UDim2.fromScale(0.5, 0),
					Size = UDim2.fromScale(0.5, 1),
					FontFace = Theme.Fonts.Heading,
					Text = scope:Computed(function(use): string
						local hero = use(selectedHeroInst)
						return if hero then value(use, hero) else "-"
					end),
					TextSize = 15,
					TextXAlignment = Enum.TextXAlignment.Right,
				}),
			},
		} :: Frame
	end

	local function sectionTitle(text: Fusion.UsedAs<string>, y: number, icon: string?): { Instance }
		return {
			PixelText(scope, {
				Position = UDim2.fromOffset(if icon then 40 else 0, y),
				Size = UDim2.new(1, if icon then -40 else 0, 0, 24),
				FontFace = Theme.Fonts.Heading,
				Text = text,
				TextSize = 16,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			if icon then PixelIcon(scope, { Icon = icon, Position = UDim2.fromOffset(0, y - 7) }) else nil,
		} :: { any }
	end

	local function slotRow(name: string, y: number, views: any): Frame
		return scope:New "Frame" {
			Name = name,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, SLOT),
			BackgroundTransparency = 1,
			[Fusion.Children] = {
				scope:New "UIListLayout" {
					FillDirection = Enum.FillDirection.Horizontal,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 4),
				},
				views,
			},
		} :: Frame
	end

	local leftPage = scope:New "Frame" {
		Name = "LeftPage",
		Position = UDim2.fromOffset(40, 26),
		Size = UDim2.fromOffset(326, 380),
		BackgroundTransparency = 1,
		ZIndex = 2,
		[Fusion.Children] = {
			PixelPanel(scope, {
				Name = "Portrait",
				Frame = "dark_plain",
				Size = UDim2.fromOffset(128, 128),
				Padding = 6,
				Children = scope:New "Frame" {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					[Fusion.Children] = {
						scope:New "ImageLabel" {
							Name = "Scene",
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Image = AssetRegistry.getImageId("m01a_forest_battle_ground"),
							ImageColor3 = Color3.fromHex("#a8a8a8"),
							ImageRectOffset = Vector2.new(120, 60),
							ImageRectSize = Vector2.new(40, 40),
							ResampleMode = Enum.ResamplerMode.Pixelated,
							ZIndex = 1,
						},
						SpritePreview(scope, {
							SpriteId = heroSpriteId,
							Anim = "Idle",
							Facing = "right",
							PixelScale = heroSpriteScale,
						}),
					},
				},
			}),
			scope:New "Frame" {
				Name = "Facts",
				Position = UDim2.fromOffset(142, 0),
				Size = UDim2.new(1, -142, 0, 128),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					PixelText(scope, {
						Name = "HeroName",
						Size = UDim2.new(1, 0, 0, 26),
						FontFace = Theme.Fonts.Title,
						Text = heroName,
						TextSize = 19,
						TextXAlignment = Enum.TextXAlignment.Left,
					}),
					PixelText(scope, {
						Name = "Level",
						Position = UDim2.fromOffset(0, 26),
						Size = UDim2.new(1, 0, 0, 20),
						Text = heroLevelText,
						TextColor3 = Theme.Colors.InkSoft,
						TextSize = 14,
						TextXAlignment = Enum.TextXAlignment.Left,
					}),
					statRow(1, "heart", "hero_stat_hp", function(_use, hero)
						return string.format("%d/%d", hero.currentHp, GameClientService.GetHeroMaxHp(hero))
					end),
					statRow(2, "sword", "hero_stat_atk", function(_use, hero)
						local def = HeroData.ById[hero.heroId]
						local growth = 1 + (hero.level - 1) * CombatConfig.AtkPerLevel
						return if def then tostring(math.round(def.baseStats.atk * growth)) else "-"
					end),
					statRow(3, "target", "hero_stat_range", function(use, hero)
						local def = HeroData.ById[hero.heroId]
						return if def
							then Localization.format(use(state.Language), "hero_stat_range_unit", { n = def.baseStats.range })
							else "-"
					end),
				},
			},
			sectionTitle(normalHeaderText, 142),
			slotRow("NormalRow", 170, normalSlotViews),
			sectionTitle(expanderHeaderText, 258),
			slotRow("ExpanderRow", 286, expanderSlotViews),
		},
	}

	-- Description of the shown book, in the dark box on the right page
	local shownSkill = scope:Computed(function(use): PassiveSkillDef?
		local shown = use(shownBook)
		return if shown then SkillData.ById[shown.skillId] else nil
	end)
	local shownIcon = scope:ForValues(
		scope:Computed(function(use): { string }
			local skill = use(shownSkill)
			return if skill then { skill.id } else {}
		end),
		function(_use, iconScope, skillId: string)
			return PixelIcon(iconScope, {
				SkillId = skillId,
				PixelScale = 3,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
			})
		end
	)
	local isEquipped = scope:Computed(function(use): boolean
		local shown = use(shownBook)
		return shown ~= nil and shown.source ~= "bag"
	end)

	local function onAction()
		local shown = Fusion.peek(shownBook)
		local hero = Fusion.peek(selectedHeroInst)
		if not shown or not hero then
			return
		end
		if shown.source == "bag" then
			local ok, err = state:EquipSkill(hero.instanceId, shown.skillId)
			if ok then
				feedbackText:set("")
			else
				showError(err)
			end
			return
		end
		local ok, overflow = state:UnequipSkill(hero.instanceId, shown.skillId, shown.source == "expander")
		if ok and overflow and #overflow > 0 then
			feedbackIsError:set(false)
			feedbackText:set(Localization.t(Fusion.peek(state.Language), "skill_unequip_notice"))
		else
			feedbackText:set("")
		end
	end

	local rightPage = scope:New "Frame" {
		Name = "RightPage",
		Position = UDim2.fromOffset(450, 26),
		Size = UDim2.fromOffset(334, 380),
		BackgroundTransparency = 1,
		ZIndex = 2,
		[Fusion.Children] = {
			sectionTitle(bagHeaderText, 0, "bag"),
			scope:New "ScrollingFrame" {
				Name = "BagScroll",
				Position = UDim2.fromOffset(0, 32),
				Size = UDim2.new(1, 0, 0, 2 * SLOT + 4),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarThickness = 4,
				ScrollBarImageColor3 = Theme.Colors.InkSoft,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.fromOffset(0, 0),
				[Fusion.Children] = {
					scope:New "UIGridLayout" {
						CellSize = UDim2.fromOffset(SLOT, SLOT),
						CellPadding = UDim2.fromOffset(4, 4),
						FillDirectionMaxCells = BAG_COLUMNS,
						SortOrder = Enum.SortOrder.LayoutOrder,
					},
					bagViews,
				},
			},
			PixelPanel(scope, {
				Name = "SkillInfo",
				Position = UDim2.fromOffset(0, 202),
				Size = UDim2.new(1, -4, 0, 112),
				Padding = 12,
				Children = {
					shownIcon,
					PixelText(scope, {
						Name = "SkillName",
						Position = UDim2.fromOffset(84, 0),
						Size = UDim2.new(1, -84, 0, 24),
						FontFace = Theme.Fonts.Heading,
						Text = scope:Computed(function(use): string
							local skill = use(shownSkill)
							return if skill then getSkillDisplayName(use(state.Language), skill) else ""
						end),
						TextColor3 = Theme.Colors.AccentGold,
						TextSize = 17,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
					}),
					PixelText(scope, {
						Name = "Rarity",
						Size = UDim2.new(1, 0, 0, 24),
						Text = scope:Computed(function(use): string
							local skill = use(shownSkill)
							if not skill then
								return ""
							end
							local lang = use(state.Language)
							local rarity = Localization.t(lang, "rarity_" .. skill.rarity)
							return if skill.isSlotExpander
								then Localization.t(lang, "skill_expander_tag") .. " · " .. rarity
								else rarity
						end),
						TextColor3 = scope:Computed(function(use): Color3
							local skill = use(shownSkill)
							return if skill then Theme.RarityLight[skill.rarity] else Theme.Colors.TextMuted
						end),
						TextSize = 13,
						TextXAlignment = Enum.TextXAlignment.Right,
					}),
					PixelText(scope, {
						Name = "SkillText",
						Position = scope:Computed(function(use)
							return if use(shownSkill) then UDim2.fromOffset(84, 26) else UDim2.fromOffset(0, 0)
						end),
						Size = scope:Computed(function(use)
							return if use(shownSkill) then UDim2.new(1, -84, 1, -26) else UDim2.fromScale(1, 1)
						end),
						Text = scope:Computed(function(use): string
							local skill = use(shownSkill)
							if not skill then
								return Localization.t(use(state.Language), "skill_bag_empty")
							end
							return skill.benefitTh .. (if skill.tradeoffTh then "\n" .. skill.tradeoffTh else "")
						end),
						TextColor3 = Theme.Colors.TextPrimary,
						TextSize = 14,
						TextWrapped = true,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Top,
					}),
				},
			}),
			PixelButton(scope, {
				Name = "SkillActionBtn",
				Icon = "book",
				Text = scope:Computed(function(use): string
					return Localization.t(use(state.Language), if use(isEquipped) then "skill_btn_unequip" else "skill_btn_equip")
				end),
				Variant = scope:Computed(function(use): PixelButton.ButtonVariant
					return if use(isEquipped) then "danger" else "success"
				end),
				Disabled = scope:Computed(function(use): boolean
					return use(shownSkill) == nil
				end),
				Position = UDim2.fromOffset(0, 320),
				Size = UDim2.new(1, -4, 0, 58),
				TextSize = 18,
				OnClick = onAction,
			}),
		},
	}

	local fold = UiSkin.FrameProps(scope, "fold")
	fold.Name = "Fold"
	fold.AnchorPoint = Vector2.new(0.5, 0)
	fold.Position = UDim2.fromScale(0.5, 0)
	fold.Size = UDim2.new(0, 56, 1, 0)

	return scope:New "Frame" {
		Name = "TeamSkillModalRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			scope:New "TextButton" {
				Name = "Scrim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.Colors.ModalScrim,
				BackgroundTransparency = 0.25,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				[Fusion.OnEvent "Activated"] = closeSelf,
			},
			scope:New "Frame" {
				Name = "Dialog",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(BOOK_SIZE.X, BOOK_SIZE.Y),
				BackgroundTransparency = 1,
				ZIndex = 5,
				[Fusion.Children] = {
					FitScale(scope, OUTER_SIZE),
					PixelPanel(scope, {
						Name = "TitleTab",
						Frame = "tab_on",
						Position = UDim2.fromOffset(46, 0),
						Size = UDim2.fromOffset(180, 52),
						Padding = 0,
						ZIndex = 1,
						Children = {
							PixelIcon(scope, { Icon = "book", Position = UDim2.fromOffset(12, 6) }),
							PixelText(scope, {
								Position = UDim2.fromOffset(54, 4),
								Size = UDim2.new(1, -62, 0, 40),
								FontFace = Theme.Fonts.Heading,
								Text = state:Text(scope, "skill_page_title"),
								TextSize = 17,
								TextXAlignment = Enum.TextXAlignment.Left,
							}),
						},
					}),
					scope:New "Frame" {
						Name = "HeroTabs",
						Position = UDim2.new(1, -8, 0, BOOK_TOP + 14),
						Size = UDim2.fromOffset(72, 420),
						BackgroundTransparency = 1,
						ZIndex = 1,
						[Fusion.Children] = {
							scope:New "UIListLayout" {
								FillDirection = Enum.FillDirection.Vertical,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 1),
							},
							heroTabs,
						},
					},
					PixelPanel(scope, {
						Name = "Book",
						Frame = "book",
						Position = UDim2.fromOffset(0, BOOK_TOP),
						Size = UDim2.new(1, 0, 1, -BOOK_TOP),
						Padding = 0,
						ZIndex = 2,
						Children = {
							scope:New(if UiSkin.HasImage("ui_kit") then "ImageLabel" else "Frame")(fold),
							leftPage,
							rightPage,
						},
					}),
					-- Error or notice, over the free space beside the expander slots
					PixelText(scope, {
						Name = "Feedback",
						Position = UDim2.fromOffset(40 + 2 * (SLOT + 4) + 8, BOOK_TOP + 26 + 286),
						Size = UDim2.fromOffset(326 - 2 * (SLOT + 4) - 8, SLOT),
						FontFace = Theme.Fonts.Heading,
						Text = feedbackText,
						TextColor3 = scope:Computed(function(use)
							return if use(feedbackIsError) then Theme.Colors.InkDanger else Theme.Colors.InkSoft
						end),
						TextSize = 13,
						TextWrapped = true,
						TextXAlignment = Enum.TextXAlignment.Left,
						ZIndex = 3,
					}),
					PixelButton(scope, {
						Name = "CloseBtn",
						Icon = "close",
						Variant = "danger",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, 8, 0, BOOK_TOP - 22),
						Size = UDim2.fromOffset(48, 48),
						ZIndex = 4,
						OnClick = closeSelf,
					}),
				},
			},
		},
	} :: Frame
end

return TeamSkillModal
