--!strict
-- Milestone 2 Node Interaction Modal:
--   - "camp": Real +35% HP team rest & advance
--   - "shop" / "event": M2 Mock reward & advance (replaced by full Shop/Event screens in M3)
--   - "battle_outcome": Mock Win/Defeat dialog, boss stages only until the bosses are designed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local StageData = require(ReplicatedStorage.Shared.Data.StageData)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelDialog = require(UIRoot.Components.PixelDialog)
local PixelIcon = require(UIRoot.Components.PixelIcon)
local PixelText = require(UIRoot.Components.PixelText)
local Ribbon = require(UIRoot.Components.Ribbon)
local PixelButton = require(UIRoot.Components.PixelButton)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type CombatPlacement = Types.CombatPlacement

export type RunNodeModalParams = {
	AppState: AppStateInstance,
	Kind: "camp" | "shop" | "event" | "battle_outcome",
	StageNumber: number?,
	Placements: { CombatPlacement }?,
	OnCompletedToMap: () -> (),
}

local function RunNodeModal(scope: Scope, params: RunNodeModalParams, closeSelf: () -> ()): Frame
	local state = params.AppState
	local kind = params.Kind
	local stageNum = params.StageNumber or 1
	local stageDef = StageData.getStage(stageNum)
	local deployedCount = if params.Placements then #params.Placements else 1

	local titleKey = if kind == "camp"
		then "node_camp_title"
		elseif kind == "shop" then "node_shop_title"
		elseif kind == "event" then "node_event_title"
		else "node_battle_title"

	local descText = scope:Computed(function(use)
		local lang = use(state.Language)
		if kind == "battle_outcome" then
			return Localization.format(lang, "node_battle_desc", {
				count = deployedCount,
				stage = stageNum,
			})
		end
		local descKey = if kind == "camp"
			then "node_camp_desc"
			elseif kind == "shop" then "node_shop_desc"
			else "node_event_desc"
		return Localization.t(lang, descKey)
	end)

	local icon = if kind == "camp"
		then "potion_team"
		elseif kind == "shop" then "bag"
		elseif kind == "event" then "scroll"
		else "sword"
	local ribbonColor: Ribbon.RibbonColor = if kind == "camp"
		then "green"
		elseif kind == "shop" then "purple"
		elseif kind == "event" then "blue"
		else "red"

	local actionButtons: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		},
	}

	if kind == "camp" then
		table.insert(
			actionButtons,
			PixelButton(scope, {
				Name = "CampRestBtn",
				Text = state:Text(scope, "node_camp_action"),
				Variant = "success",
				Size = UDim2.new(1, 0, 0, 46),
				LayoutOrder = 1,
				OnClick = function()
					state:RestAtCamp()
					closeSelf()
					params.OnCompletedToMap()
				end,
			})
		)
	elseif kind == "shop" then
		table.insert(
			actionButtons,
			PixelButton(scope, {
				Name = "ShopMockBtn",
				Text = state:Text(scope, "node_shop_claim"),
				Variant = "gold",
				Size = UDim2.new(1, 0, 0, 46),
				LayoutOrder = 1,
				OnClick = function()
					state:ResolveMockNonCombatNode("skill")
					closeSelf()
					params.OnCompletedToMap()
				end,
			})
		)
	elseif kind == "event" then
		table.insert(
			actionButtons,
			PixelButton(scope, {
				Name = "EventMockBtn",
				Text = state:Text(scope, "node_event_gold"),
				Variant = "primary",
				Size = UDim2.new(1, 0, 0, 46),
				LayoutOrder = 1,
				OnClick = function()
					state:ResolveMockNonCombatNode("gold")
					closeSelf()
					params.OnCompletedToMap()
				end,
			})
		)
	else
		local winLabel = state:Text(scope, "node_battle_win", function()
			return { gold = stageDef.rewardGold, exp = stageDef.rewardExp }
		end)
		table.insert(
			actionButtons,
			PixelButton(scope, {
				Name = "MockWinBtn",
				Text = winLabel,
				Variant = "success",
				Size = UDim2.new(1, 0, 0, 46),
				LayoutOrder = 1,
				OnClick = function()
					local ok = state:MockCompleteBattle(true, params.Placements or {})
					if ok then
						closeSelf()
						params.OnCompletedToMap()
					end
				end,
			})
		)
		table.insert(
			actionButtons,
			PixelButton(scope, {
				Name = "MockLoseBtn",
				Text = state:Text(scope, "node_battle_lose"),
				Variant = "danger",
				Size = UDim2.new(1, 0, 0, 44),
				LayoutOrder = 2,
				OnClick = function()
					state:MockCompleteBattle(false, params.Placements or {})
					closeSelf()
				end,
			})
		)
	end

	return PixelDialog(scope, {
		Name = "RunNodeModalRoot",
		Title = state:Text(scope, titleKey),
		RibbonColor = ribbonColor,
		RibbonWidth = 380,
		Size = Vector2.new(520, if kind == "battle_outcome" then 296 else 246),
		OnDismiss = closeSelf,
		Children = {
			PixelPanel(scope, {
				Name = "IconSlot",
				Frame = "slot",
				Size = UDim2.fromOffset(92, 92),
				Padding = 0,
				Children = PixelIcon(scope, {
					Icon = icon,
					PixelScale = 4,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
				}),
			}),
			PixelText(scope, {
				Name = "Desc",
				Position = UDim2.fromOffset(108, 0),
				Size = UDim2.new(1, -108, 0, 92),
				Text = descText,
				TextSize = 16,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			scope:New "Frame" {
				Name = "Actions",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, if kind == "battle_outcome" then 106 else 50),
				BackgroundTransparency = 1,
				[Fusion.Children] = actionButtons,
			},
		},
	})
end

return RunNodeModal
