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
				Size = UDim2.new(0.47, 0, 1, 0),
				BackgroundColor3 = Theme.Colors.PanelSurfaceAlt,
				BorderColor3 = if pack.isBestValue then Theme.Colors.AccentGold else Theme.Colors.BorderDefault,
				Padding = 12,
				LayoutOrder = index,
				Children = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Vertical,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					},
					scope:New "TextLabel" {
						Name = "BestValueBadge",
						Size = UDim2.new(0.75, 0, 0, 20),
						BackgroundColor3 = Theme.Colors.AccentGold,
						BorderSizePixel = 0,
						FontFace = Theme.Fonts.Heading,
						Text = state:Text(scope, "shop_best_value"),
						TextColor3 = Theme.Colors.TextDark,
						TextSize = 12,
						Visible = pack.isBestValue,
						LayoutOrder = 1,
					},
					scope:New "TextLabel" {
						Name = "GoldAmount",
						Size = UDim2.new(1, 0, 0, 32),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Title,
						Text = goldLabel,
						TextColor3 = Theme.Colors.AccentGold,
						TextSize = 20,
						LayoutOrder = 2,
					},
					PixelButton(scope, {
						Name = "BuyPackBtn",
						Text = priceLabel,
						Variant = if pack.isBestValue then "gold" else "success",
						Size = UDim2.new(1, 0, 0, 44),
						LayoutOrder = 3,
						OnClick = function()
							state:PromptTopUp(pack.id)
						end,
					}),
				},
			})
		)
	end

	return scope:New "Frame" {
		Name = "CurrencyShopModalRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			scope:New "TextButton" {
				Name = "Scrim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.Colors.ModalScrim,
				BackgroundTransparency = 0.35,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				[Fusion.OnEvent "Activated"] = closeSelf,
			},
			PixelPanel(scope, {
				Name = "Dialog",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(480, 310),
				BackgroundColor3 = Theme.Colors.PanelBg,
				BorderColor3 = Theme.Colors.AccentGold,
				Padding = 16,
				ZIndex = 5,
				Children = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Vertical,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 10),
					},
					scope:New "Frame" {
						Name = "Header",
						Size = UDim2.new(1, 0, 0, 44),
						BackgroundTransparency = 1,
						LayoutOrder = 1,
						[Fusion.Children] = {
							scope:New "TextLabel" {
								Name = "Title",
								Size = UDim2.new(1, -90, 1, 0),
								BackgroundTransparency = 1,
								FontFace = Theme.Fonts.Title,
								Text = state:Text(scope, "shop_title"),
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
								Size = UDim2.fromOffset(80, 40),
								MinHeight = 40,
								TextSize = 14,
								OnClick = closeSelf,
							}),
						},
					},
					scope:New "Frame" {
						Name = "PacksContainer",
						Size = UDim2.new(1, 0, 0, 146),
						BackgroundTransparency = 1,
						LayoutOrder = 2,
						[Fusion.Children] = packCards,
					},
					scope:New "TextLabel" {
						Name = "ComplianceNote",
						Size = UDim2.new(1, 0, 0, 44),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Body,
						Text = state:Text(scope, "shop_compliance_note"),
						TextColor3 = Theme.Colors.TextSecondary,
						TextSize = 12,
						TextWrapped = true,
						LayoutOrder = 3,
					},
					scope:New "TextLabel" {
						Name = "StudioMockNote",
						Size = UDim2.new(1, 0, 0, 18),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Mono,
						Text = state:Text(scope, "shop_mock_notice"),
						TextColor3 = Theme.Colors.AccentCyan,
						TextSize = 11,
						Visible = RunService:IsStudio(),
						LayoutOrder = 4,
					},
				},
			}),
		},
	} :: Frame
end

return CurrencyShopModal
