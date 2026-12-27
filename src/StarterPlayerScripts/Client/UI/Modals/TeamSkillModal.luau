--!strict
-- Team & Passive Skill Management Modal (2 base slots + up to 2 Slot Expander slots = max 4 normal slots).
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
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local SkillData = require(ReplicatedStorage.Shared.Data.SkillData)

local ClientRoot = script.Parent.Parent.Parent
local GameClientService = require(ClientRoot.Services.GameClientService)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type RunHeroInstance = Types.RunHeroInstance
type PassiveSkillDef = Types.PassiveSkillDef

export type TeamSkillModalParams = {
	AppState: AppStateInstance,
	InitialHeroInstanceId: string?,
}

local RARITY_COLORS: { [Types.SkillRarity]: Color3 } = {
	common = Theme.Colors.BorderLight,
	rare = Theme.Colors.AccentCyan,
	epic = Theme.Colors.AccentPurple,
	legendary = Theme.Colors.AccentGold,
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

	-- Left Column: Team Roster Cards
	local teamCards = scope:ForValues(teamList, function(_use, itemScope, heroInst: RunHeroInstance)
		local heroDef = HeroData.ById[heroInst.heroId]
		local maxHp = GameClientService.GetHeroMaxHp(heroInst)
		local supplyCost = GameClientService.GetHeroSupplyCost(heroInst)

		local isSelected = itemScope:Computed(function(u)
			local sel = u(selectedHeroInst)
			return sel ~= nil and sel.instanceId == heroInst.instanceId
		end)

		local heroTitle = itemScope:Computed(function(u)
			local lang = u(state.Language)
			return if heroDef then Localization.t(lang, heroDef.nameKey) else heroInst.heroId
		end)

		local metaLine = itemScope:Computed(function(u)
			return Localization.format(u(state.Language), "skill_hero_meta", {
				lv = heroInst.level,
				hp = heroInst.currentHp,
				maxHp = maxHp,
				supply = supplyCost,
			})
		end)

		return itemScope:New "TextButton" {
			Name = "TeamHero_" .. heroInst.instanceId,
			Size = UDim2.new(1, -4, 0, 58),
			BackgroundColor3 = itemScope:Computed(function(u)
				return if u(isSelected) then Theme.Colors.PanelSurface else Theme.Colors.BgDeep
			end),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			[Fusion.OnEvent "Activated"] = function()
				selectedInstanceId:set(heroInst.instanceId)
				feedbackText:set("")
			end,
			[Fusion.Children] = {
				itemScope:New "UIStroke" {
					Thickness = 2,
					Color = itemScope:Computed(function(u)
						return if u(isSelected) then Theme.Colors.AccentGold else Theme.Colors.BorderDefault
					end),
				},
				itemScope:New "UIPadding" {
					PaddingLeft = UDim.new(0, 6),
					PaddingRight = UDim.new(0, 6),
					PaddingTop = UDim.new(0, 4),
					PaddingBottom = UDim.new(0, 4),
				},
				itemScope:New "Frame" {
					Name = "Icon",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromScale(0, 0.5),
					Size = UDim2.fromOffset(42, 42),
					BackgroundColor3 = Theme.Colors.BackdropDark,
					BorderSizePixel = 0,
					[Fusion.Children] = {
						SpritePreview(itemScope, {
							SpriteId = if heroDef then heroDef.spriteId else "hero_human_sword",
							Anim = "Idle",
							Facing = "right",
							PixelScale = 1.2,
							FitArea = if heroDef then AssetRegistry.getBodySize(heroDef.spriteId) else nil,
						}),
					},
				},
				itemScope:New "Frame" {
					Name = "Meta",
					Position = UDim2.fromOffset(50, 0),
					Size = UDim2.new(1, -50, 1, 0),
					BackgroundTransparency = 1,
					[Fusion.Children] = {
						itemScope:New "TextLabel" {
							Size = UDim2.new(1, 0, 0, 22),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Heading,
							Text = heroTitle,
							TextColor3 = Theme.Colors.TextPrimary,
							TextSize = 14,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTruncate = Enum.TextTruncate.AtEnd,
						},
						itemScope:New "TextLabel" {
							Position = UDim2.fromOffset(0, 24),
							Size = UDim2.new(1, 0, 0, 18),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Mono,
							Text = metaLine,
							TextColor3 = Theme.Colors.AccentCyan,
							TextScaled = true,
							TextXAlignment = Enum.TextXAlignment.Left,
							[Fusion.Children] = itemScope:New "UITextSizeConstraint" { MinTextSize = 8, MaxTextSize = 11 },
						},
					},
				},
			},
		}
	end)

	-- Normal Equipped Slots (reactive 2..4 slots)
	local normalSlotsData = scope:Computed(function(use): { { slotIdx: number, skillId: string? } }
		local heroInst = use(selectedHeroInst)
		local slots: { { slotIdx: number, skillId: string? } } = {}
		if not heroInst then
			return slots
		end
		local maxSlots = GameClientService.GetHeroMaxNormalSlots(heroInst)
		for i = 1, maxSlots do
			table.insert(slots, {
				slotIdx = i,
				skillId = heroInst.normalSkills[i],
			})
		end
		return slots
	end)

	local normalSlotViews = scope:ForValues(normalSlotsData, function(_use, slotScope, entry)
		local skillDef = if entry.skillId then SkillData.ById[entry.skillId] else nil
		local borderColor = if skillDef then (RARITY_COLORS[skillDef.rarity] or Theme.Colors.BorderLight) else Theme.Colors.BorderDefault

		return slotScope:New "Frame" {
			Name = "NormalSlot_" .. tostring(entry.slotIdx),
			Size = UDim2.new(0.25, -6, 1, 0),
			BackgroundColor3 = if skillDef then Theme.Colors.PanelSurfaceAlt else Theme.Colors.BgDeep,
			BorderSizePixel = 0,
			LayoutOrder = entry.slotIdx,
			[Fusion.Children] = {
				slotScope:New "UIStroke" {
					Thickness = 2,
					Color = borderColor,
				},
				slotScope:New "UIPadding" {
					PaddingTop = UDim.new(0, 4),
					PaddingBottom = UDim.new(0, 4),
					PaddingLeft = UDim.new(0, 6),
					PaddingRight = UDim.new(0, 6),
				},
				slotScope:New "TextLabel" {
					Name = "SlotName",
					Size = UDim2.new(1, 0, 0, 26),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Heading,
					Text = slotScope:Computed(function(u)
						local lang = u(state.Language)
						if skillDef then
							return getSkillDisplayName(lang, skillDef)
						end
						return Localization.t(lang, "skill_slot_empty")
					end),
					TextColor3 = if skillDef then Theme.Colors.TextPrimary else Theme.Colors.TextMuted,
					TextSize = 12,
					TextWrapped = true,
				},
				if skillDef
					then PixelButton(slotScope, {
						Name = "UnequipBtn",
						Text = state:Text(slotScope, "skill_btn_unequip"),
						Variant = "danger",
						AnchorPoint = Vector2.new(0.5, 1),
						Position = UDim2.fromScale(0.5, 1),
						Size = UDim2.new(1, 0, 0, 28),
						MinHeight = 28,
						TextSize = 11,
						OnClick = function()
							local curHero = Fusion.peek(selectedHeroInst)
							if curHero and entry.skillId then
								state:UnequipSkill(curHero.instanceId, entry.skillId, false)
								feedbackText:set("")
							end
						end,
					})
					else nil,
			},
		}
	end)

	-- Dedicated Slot-Expander Slots (always 2)
	local expanderSlotsData = scope:Computed(function(use): { { slotIdx: number, skillId: string? } }
		local heroInst = use(selectedHeroInst)
		local slots: { { slotIdx: number, skillId: string? } } = {}
		for i = 1, 2 do
			table.insert(slots, {
				slotIdx = i,
				skillId = if heroInst then heroInst.expanderSkills[i] else nil,
			})
		end
		return slots
	end)

	local expanderSlotViews = scope:ForValues(expanderSlotsData, function(_use, slotScope, entry)
		local skillDef = if entry.skillId then SkillData.ById[entry.skillId] else nil

		return slotScope:New "Frame" {
			Name = "ExpanderSlot_" .. tostring(entry.slotIdx),
			Size = UDim2.new(0.5, -4, 1, 0),
			BackgroundColor3 = if skillDef then Theme.Colors.PanelSurface else Theme.Colors.BgDeep,
			BorderSizePixel = 0,
			LayoutOrder = entry.slotIdx,
			[Fusion.Children] = {
				slotScope:New "UIStroke" {
					Thickness = 2,
					Color = if skillDef then Theme.Colors.AccentGold else Theme.Colors.BorderDefault,
				},
				slotScope:New "UIPadding" {
					PaddingLeft = UDim.new(0, 8),
					PaddingRight = UDim.new(0, 6),
				},
				slotScope:New "TextLabel" {
					Name = "ExpanderName",
					Size = UDim2.new(1, -64, 1, 0),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Heading,
					Text = slotScope:Computed(function(u)
						local lang = u(state.Language)
						if skillDef then
							return "★ " .. getSkillDisplayName(lang, skillDef)
						end
						return Localization.t(lang, "skill_slot_empty")
					end),
					TextColor3 = if skillDef then Theme.Colors.AccentGold else Theme.Colors.TextMuted,
					TextSize = 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
				},
				if skillDef
					then PixelButton(slotScope, {
						Name = "UnequipExpBtn",
						Text = state:Text(slotScope, "skill_btn_unequip"),
						Variant = "danger",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.fromScale(1, 0.5),
						Size = UDim2.fromOffset(58, 30),
						MinHeight = 30,
						TextSize = 11,
						OnClick = function()
							local curHero = Fusion.peek(selectedHeroInst)
							if curHero and entry.skillId then
								local ok, overflow = state:UnequipSkill(curHero.instanceId, entry.skillId, true)
								if ok and overflow and #overflow > 0 then
									feedbackIsError:set(false)
									feedbackText:set(Localization.t(Fusion.peek(state.Language), "skill_unequip_notice"))
								else
									feedbackText:set("")
								end
							end
						end,
					})
					else nil,
			},
		}
	end)

	-- Skill Bag Cards
	local bagViews = scope:ForValues(skillBagList, function(_use, bagScope, entry)
		local skillDef = SkillData.ById[entry.skillId]
		if not skillDef then
			return bagScope:New "Frame" { Size = UDim2.fromOffset(0, 0), Visible = false }
		end
		local borderColor = RARITY_COLORS[skillDef.rarity] or Theme.Colors.BorderDefault

		local titleLine = bagScope:Computed(function(u)
			local lang = u(state.Language)
			local name = getSkillDisplayName(lang, skillDef)
			if skillDef.isSlotExpander then
				return "[" .. Localization.t(lang, "skill_expander_tag") .. "] " .. name
			end
			return name
		end)

		local descLine = skillDef.benefitTh
			.. (if skillDef.tradeoffTh then ("  |  " .. skillDef.tradeoffTh) else "")

		return bagScope:New "Frame" {
			Name = "BagSkill_" .. tostring(entry.bagIndex),
			Size = UDim2.new(1, -6, 0, 56),
			BackgroundColor3 = Theme.Colors.PanelSurfaceAlt,
			BorderSizePixel = 0,
			LayoutOrder = entry.bagIndex,
			[Fusion.Children] = {
				bagScope:New "UIStroke" {
					Thickness = 2,
					Color = borderColor,
				},
				bagScope:New "UIPadding" {
					PaddingLeft = UDim.new(0, 8),
					PaddingRight = UDim.new(0, 8),
					PaddingTop = UDim.new(0, 4),
					PaddingBottom = UDim.new(0, 4),
				},
				bagScope:New "Frame" {
					Size = UDim2.new(1, -86, 1, 0),
					BackgroundTransparency = 1,
					[Fusion.Children] = {
						bagScope:New "TextLabel" {
							Size = UDim2.new(1, 0, 0, 20),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Heading,
							Text = titleLine,
							TextColor3 = if skillDef.isSlotExpander then Theme.Colors.AccentGold else Theme.Colors.TextPrimary,
							TextSize = 13,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTruncate = Enum.TextTruncate.AtEnd,
						},
						bagScope:New "TextLabel" {
							Position = UDim2.fromOffset(0, 20),
							Size = UDim2.new(1, 0, 0, 26),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Body,
							Text = descLine,
							TextColor3 = Theme.Colors.TextSecondary,
							TextSize = 11,
							TextWrapped = true,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextYAlignment = Enum.TextYAlignment.Top,
						},
					},
				},
				PixelButton(bagScope, {
					Name = "EquipBtn",
					Text = state:Text(bagScope, "skill_btn_equip"),
					Variant = if skillDef.isSlotExpander then "gold" else "success",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(1, 0.5),
					Size = UDim2.fromOffset(76, 38),
					MinHeight = 38,
					TextSize = 12,
					OnClick = function()
						local curHero = Fusion.peek(selectedHeroInst)
						if curHero then
							local ok, err = state:EquipSkill(curHero.instanceId, skillDef.id)
							if ok then
								feedbackText:set("")
							else
								showError(err)
							end
						end
					end,
				}),
			},
		}
	end)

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

	local teamHeaderText = state:Text(scope, "skill_team_list", function(use)
		return { count = #use(teamList) }
	end)

	return scope:New "Frame" {
		Name = "TeamSkillModalRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			scope:New "TextButton" {
				Name = "Scrim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.Colors.ModalScrim,
				BackgroundTransparency = 0.30,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				[Fusion.OnEvent "Activated"] = closeSelf,
			},
			PixelPanel(scope, {
				Name = "Dialog",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.48),
				Size = UDim2.new(0.90, 0, 0.84, 0),
				BackgroundColor3 = Theme.Colors.PanelBg,
				BorderColor3 = Theme.Colors.AccentGold,
				Padding = 14,
				ZIndex = 5,
				Children = {
					scope:New "UISizeConstraint" {
						MinSize = Vector2.new(540, 320),
						MaxSize = Vector2.new(860, 480),
					},
					-- Header
					scope:New "Frame" {
						Name = "Header",
						Size = UDim2.new(1, 0, 0, 42),
						BackgroundTransparency = 1,
						[Fusion.Children] = {
							scope:New "TextLabel" {
								Size = UDim2.new(1, -96, 1, 0),
								BackgroundTransparency = 1,
								FontFace = Theme.Fonts.Title,
								Text = state:Text(scope, "skill_modal_title"),
								TextColor3 = Theme.Colors.AccentGold,
								TextSize = 20,
								TextXAlignment = Enum.TextXAlignment.Left,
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
					-- Split Body: Left Team List (34%) | Right Slots + Bag (66%)
					scope:New "Frame" {
						Name = "Body",
						Position = UDim2.fromOffset(0, 50),
						Size = UDim2.new(1, 0, 1, -50),
						BackgroundTransparency = 1,
						[Fusion.Children] = {
							-- Left: Team List
							PixelPanel(scope, {
								Name = "TeamColumn",
								Size = UDim2.new(0.34, -6, 1, 0),
								BackgroundColor3 = Theme.Colors.BgDeep,
								Padding = 8,
								Children = {
									scope:New "TextLabel" {
										Size = UDim2.new(1, 0, 0, 20),
										BackgroundTransparency = 1,
										FontFace = Theme.Fonts.Heading,
										Text = teamHeaderText,
										TextColor3 = Theme.Colors.TextSecondary,
										TextSize = 12,
										TextXAlignment = Enum.TextXAlignment.Left,
									},
									scope:New "ScrollingFrame" {
										Name = "TeamScroll",
										Position = UDim2.fromOffset(0, 24),
										Size = UDim2.new(1, 0, 1, -24),
										BackgroundTransparency = 1,
										BorderSizePixel = 0,
										ScrollBarThickness = 4,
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
												Padding = UDim.new(0, 6),
											},
											teamCards,
										},
									},
								},
							}),
							-- Right: Normal Slots (2..4) + Expander Slots (2) + Bag
							scope:New "Frame" {
								Name = "SkillColumn",
								AnchorPoint = Vector2.new(1, 0),
								Position = UDim2.fromScale(1, 0),
								Size = UDim2.new(0.66, -6, 1, 0),
								BackgroundTransparency = 1,
								[Fusion.Children] = {
									-- Top: Equipped Slots Panel
									PixelPanel(scope, {
										Name = "EquippedPanel",
										Size = UDim2.new(1, 0, 0, 168),
										BackgroundColor3 = Theme.Colors.BgDeep,
										Padding = 8,
										Children = {
											scope:New "TextLabel" {
												Size = UDim2.new(1, 0, 0, 18),
												BackgroundTransparency = 1,
												FontFace = Theme.Fonts.Heading,
												Text = normalHeaderText,
												TextColor3 = Theme.Colors.TextPrimary,
												TextSize = 12,
												TextXAlignment = Enum.TextXAlignment.Left,
											},
											scope:New "Frame" {
												Name = "NormalRow",
												Position = UDim2.fromOffset(0, 20),
												Size = UDim2.new(1, 0, 0, 66),
												BackgroundTransparency = 1,
												[Fusion.Children] = {
													scope:New "UIListLayout" {
														FillDirection = Enum.FillDirection.Horizontal,
														SortOrder = Enum.SortOrder.LayoutOrder,
														Padding = UDim.new(0, 8),
													},
													normalSlotViews,
												},
											},
											scope:New "TextLabel" {
												Position = UDim2.fromOffset(0, 92),
												Size = UDim2.new(1, 0, 0, 18),
												BackgroundTransparency = 1,
												FontFace = Theme.Fonts.Heading,
												Text = expanderHeaderText,
												TextColor3 = Theme.Colors.AccentGold,
												TextSize = 12,
												TextXAlignment = Enum.TextXAlignment.Left,
											},
											scope:New "Frame" {
												Name = "ExpanderRow",
												Position = UDim2.fromOffset(0, 112),
												Size = UDim2.new(1, 0, 0, 38),
												BackgroundTransparency = 1,
												[Fusion.Children] = {
													scope:New "UIListLayout" {
														FillDirection = Enum.FillDirection.Horizontal,
														SortOrder = Enum.SortOrder.LayoutOrder,
														Padding = UDim.new(0, 8),
													},
													expanderSlotViews,
												},
											},
										},
									}),
									-- Inline Feedback Strip
									scope:New "TextLabel" {
										Name = "Feedback",
										Position = UDim2.fromOffset(0, 172),
										Size = UDim2.new(1, 0, 0, 18),
										BackgroundTransparency = 1,
										FontFace = Theme.Fonts.Heading,
										Text = feedbackText,
										TextColor3 = scope:Computed(function(use)
											return if use(feedbackIsError) then Theme.Colors.Danger else Theme.Colors.AccentCyan
										end),
										TextSize = 12,
										TextXAlignment = Enum.TextXAlignment.Left,
									},
									-- Bottom: Skill Bag
									PixelPanel(scope, {
										Name = "BagPanel",
										Position = UDim2.fromOffset(0, 194),
										Size = UDim2.new(1, 0, 1, -194),
										BackgroundColor3 = Theme.Colors.BgDeep,
										Padding = 8,
										Children = {
											scope:New "TextLabel" {
												Size = UDim2.new(1, 0, 0, 18),
												BackgroundTransparency = 1,
												FontFace = Theme.Fonts.Heading,
												Text = bagHeaderText,
												TextColor3 = Theme.Colors.TextSecondary,
												TextSize = 12,
												TextXAlignment = Enum.TextXAlignment.Left,
											},
											scope:New "TextLabel" {
												Name = "EmptyBagMsg",
												Position = UDim2.fromOffset(0, 26),
												Size = UDim2.new(1, 0, 1, -26),
												BackgroundTransparency = 1,
												FontFace = Theme.Fonts.Body,
												Text = state:Text(scope, "skill_bag_empty"),
												TextColor3 = Theme.Colors.TextMuted,
												TextSize = 13,
												TextWrapped = true,
												Visible = scope:Computed(function(use)
													return #use(skillBagList) == 0
												end),
											},
											scope:New "ScrollingFrame" {
												Name = "BagScroll",
												Position = UDim2.fromOffset(0, 22),
												Size = UDim2.new(1, 0, 1, -22),
												BackgroundTransparency = 1,
												BorderSizePixel = 0,
												ScrollBarThickness = 4,
												AutomaticCanvasSize = Enum.AutomaticSize.Y,
												CanvasSize = UDim2.fromOffset(0, 0),
												Visible = scope:Computed(function(use)
													return #use(skillBagList) > 0
												end),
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
														Padding = UDim.new(0, 6),
													},
													bagViews,
												},
											},
										},
									}),
								},
							},
						},
					},
				},
			}),
		},
	} :: Frame
end

return TeamSkillModal
