--!strict
-- Permanent Currency Top-Up Modal (100 = 49 Robux, 250 = 99 Robux).
-- Strictly compliant with Roblox Paid Random Items policy (permanent currency only).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)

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

local function CurrencyShopModal(scope: Scope, state: AppStateInstance, closeSelf: () -> ()): Frame
	local packCards: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 14),
		},
	}

	for index, pack in ipairs(EconomyConfig.TopUpPacks) do
		local goldLabel = state:Text(scope, "shop_pack_gold", function()
			return { gold = pack.permanentGold }
		end)
		local priceLabel = state:Text(scope, "shop_pack_price", function()
			return { robux = pack.robuxPrice }
		end)

		table.insert(
			packCards,
			PixelPanel(scope, {
				Name = "Pack_" .. pack.id,
				Frame = if pack.isBestValue then "card_on" else "card",
				Size = UDim2.new(0.5, -7, 1, 0),
				Padding = 14,
				LayoutOrder = index,
				Children = {
					PixelIcon(scope, {
						Icon = "star",
						PixelScale = 4,
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, if pack.isBestValue then 14 else 6),
					}),
					PixelText(scope, {
						Name = "GoldAmount",
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.new(0, 0, 1, -50),
						Size = UDim2.new(1, 0, 0, 26),
						FontFace = Theme.Fonts.Title,
						Text = goldLabel,
						TextSize = 19,
					}),
					PixelButton(scope, {
						Name = "BuyPackBtn",
						Text = priceLabel,
						Variant = if pack.isBestValue then "gold" else "success",
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.fromScale(0, 1),
						Size = UDim2.new(1, 0, 0, 46),
						OnClick = function()
							state:PromptTopUp(pack.id)
						end,
					}),
				},
				Overlay = if pack.isBestValue
					then Ribbon(scope, {
						Name = "BestValueBadge",
						Text = state:Text(scope, "shop_best_value"),
						Color = "red",
						TextSize = 14,
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, -14),
						Size = UDim2.fromOffset(150, 40),
					})
					else nil,
			})
		)
	end

	return PixelDialog(scope, {
		Name = "CurrencyShopModalRoot",
		Title = state:Text(scope, "shop_title"),
		RibbonColor = "purple",
		Size = Vector2.new(520, 368),
		OnDismiss = closeSelf,
		Children = {
			scope:New "Frame" {
				Name = "PacksContainer",
				Position = UDim2.fromOffset(0, 12),
				Size = UDim2.new(1, 0, 0, 190),
				BackgroundTransparency = 1,
				[Fusion.Children] = packCards,
			},
			PixelText(scope, {
				Name = "ComplianceNote",
				Position = UDim2.fromOffset(0, 210),
				Size = UDim2.new(1, 0, 0, 44),
				Text = state:Text(scope, "shop_compliance_note"),
				TextColor3 = Theme.Colors.InkSoft,
				TextSize = 13,
				TextWrapped = true,
			}),
			PixelText(scope, {
				Name = "StudioMockNote",
				Position = UDim2.fromOffset(0, 256),
				Size = UDim2.new(1, 0, 0, 18),
				Text = state:Text(scope, "shop_mock_notice"),
				TextColor3 = Theme.Colors.InkSoft,
				TextSize = 12,
				Visible = RunService:IsStudio(),
			}),
		},
	})
end

return CurrencyShopModal
