--!strict
-- Settings Modal: BGM Volume, SFX Volume, Default Battle Speed (1x/2x), and Reactive TH/EN Language Switch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local PixelDialog = require(UIRoot.Components.PixelDialog)
local PixelButton = require(UIRoot.Components.PixelButton)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance

local VOLUME_STEPS = { 0, 0.25, 0.5, 0.75, 1 }

local function buildVolumeRow(
	scope: Scope,
	labelText: Fusion.UsedAs<string>,
	currentVolume: Fusion.Computed<number>,
	layoutOrder: number,
	onSelect: (number) -> ()
): Frame
	local buttons: { any } = {
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 4),
		},
	}

	for i, vol in ipairs(VOLUME_STEPS) do
		local pctLabel = tostring(math.round(vol * 100)) .. "%"
		table.insert(
			buttons,
			PixelButton(scope, {
				Name = "Vol_" .. pctLabel,
				Text = pctLabel,
				Variant = scope:Computed(function(use)
					local nearest = math.round(use(currentVolume) * 4) / 4
					return if nearest == vol then "primary" else "ghost"
				end),
				Size = UDim2.fromOffset(52, 44),
				TextSize = 12,
				LayoutOrder = i,
				OnClick = function()
					onSelect(vol)
				end,
			})
		)
	end

	return scope:New "Frame" {
		Name = "VolumeRow_" .. tostring(layoutOrder),
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		LayoutOrder = layoutOrder,
		[Fusion.Children] = {
			scope:New "TextLabel" {
				Name = "Label",
				Size = UDim2.new(0.42, 0, 1, 0),
				BackgroundTransparency = 1,
				FontFace = Theme.Fonts.Heading,
				Text = labelText,
				TextColor3 = Theme.Colors.Ink,
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Left,
			},
			scope:New "Frame" {
				Name = "Steps",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.new(0.58, 0, 1, 0),
				BackgroundTransparency = 1,
				[Fusion.Children] = buttons,
			},
		},
	} :: Frame
end

local function SettingsModal(scope: Scope, state: AppStateInstance, closeSelf: () -> ()): Frame
	local bgmVal = scope:Computed(function(use)
		return use(state.Settings).bgmVolume
	end)
	local sfxVal = scope:Computed(function(use)
		return use(state.Settings).sfxVolume
	end)
	local speedVal = scope:Computed(function(use)
		return use(state.Settings).combatSpeed
	end)

	return PixelDialog(scope, {
		Name = "SettingsModalRoot",
		Title = state:Text(scope, "settings_title"),
		RibbonColor = "blue",
		Size = Vector2.new(540, 316),
		OnDismiss = closeSelf,
		Children = {
			scope:New "UIListLayout" {
				FillDirection = Enum.FillDirection.Vertical,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 12),
			},
			buildVolumeRow(scope, state:Text(scope, "settings_bgm"), bgmVal, 2, function(v)
				state:UpdateSettings({ bgmVolume = v })
			end),
			buildVolumeRow(scope, state:Text(scope, "settings_sfx"), sfxVal, 3, function(v)
				state:UpdateSettings({ sfxVolume = v })
			end),
			-- Default Combat Speed Row
			scope:New "Frame" {
				Name = "SpeedRow",
				Size = UDim2.new(1, 0, 0, 44),
				BackgroundTransparency = 1,
				LayoutOrder = 4,
				[Fusion.Children] = {
					scope:New "TextLabel" {
						Name = "Label",
						Size = UDim2.new(0.5, 0, 1, 0),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Heading,
						Text = state:Text(scope, "settings_speed"),
						TextColor3 = Theme.Colors.Ink,
						TextSize = 15,
						TextXAlignment = Enum.TextXAlignment.Left,
					},
					scope:New "Frame" {
						Name = "SpeedChoices",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.fromScale(1, 0.5),
						Size = UDim2.new(0.45, 0, 1, 0),
						BackgroundTransparency = 1,
						[Fusion.Children] = {
							scope:New "UIListLayout" {
								FillDirection = Enum.FillDirection.Horizontal,
								HorizontalAlignment = Enum.HorizontalAlignment.Right,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 8),
							},
							PixelButton(scope, {
								Name = "Speed1x",
								Text = "1x",
								Variant = scope:Computed(function(use)
									return if use(speedVal) == 1 then "primary" else "ghost"
								end),
								Size = UDim2.fromOffset(88, 44),
								LayoutOrder = 1,
								OnClick = function()
									state:UpdateSettings({ combatSpeed = 1 })
								end,
							}),
							PixelButton(scope, {
								Name = "Speed2x",
								Text = "2x",
								Variant = scope:Computed(function(use)
									return if use(speedVal) == 2 then "primary" else "ghost"
								end),
								Size = UDim2.fromOffset(88, 44),
								LayoutOrder = 2,
								OnClick = function()
									state:UpdateSettings({ combatSpeed = 2 })
								end,
							}),
						},
					},
				},
			},
			-- Reactive Language Row (TH / EN)
			scope:New "Frame" {
				Name = "LanguageRow",
				Size = UDim2.new(1, 0, 0, 44),
				BackgroundTransparency = 1,
				LayoutOrder = 5,
				[Fusion.Children] = {
					scope:New "TextLabel" {
						Name = "Label",
						Size = UDim2.new(0.5, 0, 1, 0),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Heading,
						Text = state:Text(scope, "settings_language"),
						TextColor3 = Theme.Colors.Ink,
						TextSize = 15,
						TextXAlignment = Enum.TextXAlignment.Left,
					},
					scope:New "Frame" {
						Name = "LangChoices",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.fromScale(1, 0.5),
						Size = UDim2.new(0.45, 0, 1, 0),
						BackgroundTransparency = 1,
						[Fusion.Children] = {
							scope:New "UIListLayout" {
								FillDirection = Enum.FillDirection.Horizontal,
								HorizontalAlignment = Enum.HorizontalAlignment.Right,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 8),
							},
							PixelButton(scope, {
								Name = "LangTH",
								Text = state:Text(scope, "settings_lang_th"),
								Variant = scope:Computed(function(use)
									return if use(state.Language) == "th" then "primary" else "ghost"
								end),
								Size = UDim2.fromOffset(88, 44),
								LayoutOrder = 1,
								OnClick = function()
									state:UpdateSettings({ language = "th" })
								end,
							}),
							PixelButton(scope, {
								Name = "LangEN",
								Text = state:Text(scope, "settings_lang_en"),
								Variant = scope:Computed(function(use)
									return if use(state.Language) == "en" then "primary" else "ghost"
								end),
								Size = UDim2.fromOffset(88, 44),
								LayoutOrder = 2,
								OnClick = function()
									state:UpdateSettings({ language = "en" })
								end,
							}),
						},
					},
				},
			},
		},
	})
end

return SettingsModal
