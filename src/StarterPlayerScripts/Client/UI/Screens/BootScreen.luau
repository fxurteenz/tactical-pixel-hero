--!strict
-- Screen 0: Boot & Preload Screen.
-- Loads player profile, preloads AssetRegistry via ContentProvider:PreloadAsync,
-- shows walking pixel sprite + progress bar, then transitions directly into MainMenuScreen.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance

export type BootScreenParams = {
	AppState: AppStateInstance,
	OnBootComplete: () -> (),
}

local function BootScreen(scope: Scope, params: BootScreenParams): Frame
	local state = params.AppState
	local progressVal = scope:Value(0.05)
	local statusKey = scope:Value("boot_init_env")
	local preloadDone = scope:Value(0)
	local preloadTotal = scope:Value(1)

	local smoothProgress = scope:Spring(progressVal, 18, 1)

	local statusText = scope:Computed(function(use)
		local lang = use(state.Language)
		local key = use(statusKey)
		if key == "boot_preloading_assets" then
			return Localization.format(lang, key, {
				done = use(preloadDone),
				total = use(preloadTotal),
			})
		end
		return Localization.t(lang, key)
	end)

	local cancelled = false
	table.insert(scope, function()
		cancelled = true
	end)

	-- Asynchronous boot sequence
	task.spawn(function()
		task.wait(0.18)
		if cancelled then
			return
		end

		statusKey:set("boot_loading_profile")
		progressVal:set(0.30)
		state:LoadProfile()
		task.wait(0.18)
		if cancelled then
			return
		end

		local assetIds = AssetRegistry.getPreloadIds()
		local total = math.max(1, #assetIds)
		preloadTotal:set(total)
		preloadDone:set(0)
		statusKey:set("boot_preloading_assets")

		if #assetIds > 0 then
			for i, assetId in ipairs(assetIds) do
				if cancelled then
					return
				end
				pcall(function()
					ContentProvider:PreloadAsync({ assetId })
				end)
				preloadDone:set(i)
				progressVal:set(0.30 + (i / total) * 0.65)
			end
		else
			-- Wireframe mode pacing so team can inspect BootScreen cleanly
			preloadTotal:set(4)
			for step = 1, 4 do
				if cancelled then
					return
				end
				preloadDone:set(step)
				progressVal:set(0.30 + (step / 4) * 0.65)
				task.wait(0.12)
			end
		end

		if cancelled then
			return
		end
		statusKey:set("boot_ready")
		progressVal:set(1)
		task.wait(0.22)
		if not cancelled then
			params.OnBootComplete()
		end
	end)

	return scope:New "Frame" {
		Name = "BootScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.BgDeep,
		BorderSizePixel = 0,
		ZIndex = 20,
		[Fusion.Children] = {
			scope:New "Frame" {
				Name = "CenterColumn",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(420, 260),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Vertical,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 12),
					},
					scope:New "TextLabel" {
						Name = "GameLogo",
						Size = UDim2.new(1, 0, 0, 38),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Title,
						Text = state:Text(scope, "game_title"),
						TextColor3 = Theme.Colors.AccentGold,
						TextSize = 34,
						LayoutOrder = 1,
					},
					scope:New "TextLabel" {
						Name = "Subtitle",
						Size = UDim2.new(1, 0, 0, 20),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Body,
						Text = state:Text(scope, "game_subtitle"),
						TextColor3 = Theme.Colors.TextSecondary,
						TextSize = 14,
						LayoutOrder = 2,
					},
					-- Walking hero pixel sprite
					scope:New "Frame" {
						Name = "WalkSpriteSlot",
						Size = UDim2.fromOffset(96, 86),
						BackgroundTransparency = 1,
						LayoutOrder = 3,
						[Fusion.Children] = {
							SpritePreview(scope, {
								SpriteId = "hero_human_warrior",
								Anim = "Walk",
								Facing = "right",
								PixelScale = 2.4,
							}),
						},
					},
					-- Pixel progress bar
					scope:New "Frame" {
						Name = "ProgressTrack",
						Size = UDim2.fromOffset(340, 20),
						BackgroundColor3 = Theme.Colors.BackdropDark,
						BorderSizePixel = 0,
						LayoutOrder = 4,
						[Fusion.Children] = {
							scope:New "UIStroke" {
								Thickness = 2,
								Color = Theme.Colors.BorderLight,
							},
							scope:New "Frame" {
								Name = "Fill",
								Size = scope:Computed(function(use)
									return UDim2.fromScale(math.clamp(use(smoothProgress), 0, 1), 1)
								end),
								BackgroundColor3 = Theme.Colors.AccentCyan,
								BorderSizePixel = 0,
							},
						},
					},
					scope:New "TextLabel" {
						Name = "StatusText",
						Size = UDim2.new(1, 0, 0, 22),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Mono,
						Text = statusText,
						TextColor3 = Theme.Colors.TextSecondary,
						TextSize = 13,
						LayoutOrder = 5,
					},
				},
			},
		},
	} :: Frame
end

return BootScreen
