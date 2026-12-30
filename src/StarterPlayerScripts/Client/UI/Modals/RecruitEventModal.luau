--!strict
-- "Meet a scattered hero" event: the scene, what the stranger says, and two choices with their price.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local RecruitEventData = require(ReplicatedStorage.Shared.Data.RecruitEventData)
local StageData = require(ReplicatedStorage.Shared.Data.StageData)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelButton = require(UIRoot.Components.PixelButton)
local PixelDialog = require(UIRoot.Components.PixelDialog)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelText = require(UIRoot.Components.PixelText)
local SceneBackdrop = require(UIRoot.Components.SceneBackdrop)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>

export type RecruitEventModalParams = {
	AppState: AppState.AppStateInstance,
	OnCompletedToMap: () -> (),
}

local DIALOG_SIZE = Vector2.new(880, 440)
local PICTURE = Vector2.new(412, 278)

local function RecruitEventModal(scope: Scope, params: RecruitEventModalParams, closeSelf: () -> ()): Frame
	local state = params.AppState
	-- The offer stays the same for as long as the dialog is open
	local run = Fusion.peek(state.ActiveRun)
	local offer = if run then run.recruitOffer else nil
	assert(run and offer, "RecruitEvent opened without an offer")
	local event = RecruitEventData.ById[offer.eventId]
	local hero = HeroData.ById[offer.heroId]
	local prefix = "event_" .. event.id
	local textX = PICTURE.X + 20

	local canPay = scope:Computed(function(use): boolean
		local r = use(state.ActiveRun)
		return r ~= nil and r.runGold >= event.goldCost
	end)

	local function resolve(accept: boolean)
		if state:ResolveRecruitEvent(accept) then
			closeSelf()
			params.OnCompletedToMap()
		end
	end

	return PixelDialog(scope, {
		Name = "RecruitEventModalRoot",
		Title = state:Text(scope, prefix .. "_title"),
		RibbonColor = "red",
		RibbonWidth = 340,
		Size = DIALOG_SIZE,
		OnDismiss = closeSelf, -- decides nothing: the player can come back to this node
		Children = {
			PixelPanel(scope, {
				Name = "Picture",
				Frame = "dark_plain",
				Size = UDim2.fromOffset(PICTURE.X, PICTURE.Y),
				Padding = 6,
				ClipsDescendants = true,
				Children = SceneBackdrop(scope, {
					Scene = StageData.getStage(run.stageNumber).sceneKey,
					Dim = 0.15,
					Children = SpritePreview(scope, {
						SpriteId = hero.spriteId,
						Anim = "Idle",
						Facing = "left",
						PixelScale = 4,
						FitArea = AssetRegistry.getBodySize(hero.spriteId),
					}),
				}),
			}),
			PixelText(scope, {
				Name = "Desc",
				Position = UDim2.fromOffset(textX, 0),
				Size = UDim2.new(1, -textX, 0, 148),
				Text = state:Text(scope, prefix .. "_desc"),
				TextSize = 19,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
			}),
			PixelPanel(scope, {
				Name = "Quote",
				Position = UDim2.fromOffset(textX, 158),
				Size = UDim2.new(1, -textX, 0, 120),
				Padding = 14,
				Children = {
					PixelText(scope, {
						Name = "Speaker",
						Size = UDim2.new(1, 0, 0, 22),
						FontFace = Theme.Fonts.Heading,
						Text = state:Text(scope, "event_stranger"),
						TextColor3 = Theme.Colors.AccentGold,
						TextSize = 16,
						TextXAlignment = Enum.TextXAlignment.Left,
					}),
					PixelText(scope, {
						Name = "Line",
						Position = UDim2.fromOffset(0, 26),
						Size = UDim2.new(1, 0, 1, -26),
						Text = state:Text(scope, prefix .. "_quote"),
						TextColor3 = Theme.Colors.TextPrimary,
						TextSize = 18,
						TextWrapped = true,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Top,
					}),
				},
			}),
			PixelButton(scope, {
				Name = "EventAcceptBtn",
				Icon = "helm",
				Text = state:Text(scope, prefix .. "_accept"),
				SubText = scope:Computed(function(use): string
					local lang = use(state.Language)
					local heroName = Localization.t(lang, hero.nameKey)
					if event.hpCostRatio > 0 then
						return Localization.format(lang, "event_cost_hp", { pct = event.hpCostRatio * 100, hero = heroName })
					elseif not use(canPay) then
						local r = use(state.ActiveRun)
						return Localization.format(lang, "event_cost_poor", {
							gold = event.goldCost,
							have = if r then r.runGold else 0,
						})
					end
					return Localization.format(lang, "event_cost_gold", { gold = event.goldCost, hero = heroName })
				end),
				Variant = "success",
				Disabled = scope:Computed(function(use): boolean
					return not use(canPay)
				end),
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(0.55, -6, 0, 72),
				TextSize = 17,
				OnClick = function()
					resolve(true)
				end,
			}),
			PixelButton(scope, {
				Name = "EventPassBtn",
				Icon = "boot",
				Text = state:Text(scope, prefix .. "_pass"),
				SubText = state:Text(scope, "event_pass_free"),
				Variant = "secondary",
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.fromScale(1, 1),
				Size = UDim2.new(0.45, -6, 0, 72),
				TextSize = 17,
				OnClick = function()
					resolve(false)
				end,
			}),
		},
	})
end

return RecruitEventModal
