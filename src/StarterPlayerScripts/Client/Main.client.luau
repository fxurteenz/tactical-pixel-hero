--!strict
-- Single Client Entry Point (LocalScript in StarterPlayerScripts/Client/Main).
-- Initializes 2D Landscape environment, StageScaler (480x224 / 288x200), Fusion 0.3 AppState,
-- ScreenManager, all Milestone 1 screens & modals, and Studio-only DevDebugBar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)

local Client = script.Parent
local EnvironmentSetup = require(Client.Services.EnvironmentSetup)
local GameClientService = require(Client.Services.GameClientService)
local StageScaler = require(Client.Engine2D.StageScaler)
local ScreenManager = require(Client.Engine2D.ScreenManager)

local AppState = require(Client.UI.AppState)
local DevDebugBar = require(Client.UI.Components.DevDebugBar)

local SettingsModal = require(Client.UI.Modals.SettingsModal)
local CurrencyShopModal = require(Client.UI.Modals.CurrencyShopModal)
local ConfirmModal = require(Client.UI.Modals.ConfirmModal)
local HeroDetailModal = require(Client.UI.Modals.HeroDetailModal)

local BootScreen = require(Client.UI.Screens.BootScreen)
local MainMenuScreen = require(Client.UI.Screens.MainMenuScreen)
local HeroBrowserScreen = require(Client.UI.Screens.HeroBrowserScreen)
local RunEntryStubScreen = require(Client.UI.Screens.RunEntryStubScreen)

-- 1. Lock 2D Landscape viewport & build 5 ScreenGui layers (DisplayOrder 10..50)
local layers = EnvironmentSetup.init()

-- 2. Initialize 2D StageScaler (480x224 centered, 288x200 safe view, dark backdrop for >2.4:1)
local stageScaler = StageScaler.new(layers.StageLayer)

-- Wireframe backdrop decor inside StageRoot (replaced with real pixel scene art later)
do
	local gridHint = Instance.new("Frame")
	gridHint.Name = "LobbyWireframeDecor"
	gridHint.Size = UDim2.fromScale(1, 1)
	gridHint.BackgroundColor3 = Theme.Colors.BgDeep
	gridHint.BorderSizePixel = 0
	gridHint.ZIndex = Theme.StageZIndex.Ground
	gridHint.Parent = stageScaler.StageRoot

	local border = Instance.new("UIStroke")
	border.Thickness = 2
	border.Color = Theme.Colors.PanelSurface
	border.Parent = gridHint
end

-- 3. Create Fusion 0.3 Root Scope, AppState, and ScreenManager
local rootScope = Fusion.scoped(Fusion)
local appState = AppState.new(rootScope)
local screenManager = ScreenManager.new(
	rootScope,
	layers.ScreenUILayer,
	layers.ModalLayer,
	layers.TransitionLayer
)

-- 4. Register Modals
screenManager:RegisterModal("Settings", function(modalScope, _params, closeSelf)
	return SettingsModal(modalScope, appState, closeSelf)
end)

screenManager:RegisterModal("CurrencyShop", function(modalScope, _params, closeSelf)
	return CurrencyShopModal(modalScope, appState, closeSelf)
end)

screenManager:RegisterModal("Confirm", function(modalScope, params: Types.ConfirmModalProps, closeSelf)
	return ConfirmModal(modalScope, params, closeSelf)
end)

screenManager:RegisterModal("HeroDetail", function(modalScope, params: HeroDetailModal.HeroDetailModalParams, closeSelf)
	return HeroDetailModal(modalScope, params, closeSelf)
end)

-- Helper navigation callbacks shared across screens
local function openSettings()
	screenManager:OpenModal("Settings")
end

local function openCurrencyShop()
	screenManager:OpenModal("CurrencyShop")
end

local function goToMainMenu(useFade: boolean?)
	screenManager:GoTo("MainMenu", nil, if useFade ~= nil then useFade else true)
end

local function goToHeroBrowser(mode: Types.HeroBrowserMode)
	screenManager:GoTo("HeroBrowser", { Mode = mode }, true)
end

local function requestAbandonRun()
	local run = Fusion.peek(appState.ActiveRun)
	if not run then
		return
	end
	local lang = Fusion.peek(appState.Language)
	local reward = GameClientService.ComputeAbandonReward(run)

	screenManager:OpenModal("Confirm", {
		title = Localization.t(lang, "confirm_abandon_title"),
		message = Localization.format(lang, "confirm_abandon_msg", {
			map = run.mapIndex,
			stage = run.stageNumber,
			reward = reward,
		}),
		confirmText = Localization.format(lang, "confirm_abandon_ok", { reward = reward }),
		cancelText = Localization.t(lang, "modal_cancel"),
		isDanger = true,
		onConfirm = function()
			appState:AbandonRun()
		end,
	})
end

-- 5. Register Screens (0 -> 3 + Milestone 1 Handoff Stub)
screenManager:RegisterScreen("Boot", function(screenScope, _params)
	return BootScreen(screenScope, {
		AppState = appState,
		OnBootComplete = function()
			goToMainMenu(true)
		end,
	})
end)

screenManager:RegisterScreen("MainMenu", function(screenScope, _params)
	return MainMenuScreen(screenScope, {
		AppState = appState,
		OnNewRun = function()
			goToHeroBrowser("starter_select")
		end,
		OnContinueRun = function()
			local ok = appState:ResumeRun()
			if ok then
				screenManager:GoTo("RunEntryStub", nil, true)
			end
		end,
		OnOpenRoster = function()
			goToHeroBrowser("roster")
		end,
		OnOpenSettings = openSettings,
		OnOpenShop = openCurrencyShop,
		OnRequestAbandon = requestAbandonRun,
	})
end)

screenManager:RegisterScreen("HeroBrowser", function(screenScope, params: { Mode: Types.HeroBrowserMode }?)
	local mode: Types.HeroBrowserMode = if params and params.Mode then params.Mode else "roster"
	return HeroBrowserScreen(screenScope, {
		AppState = appState,
		Mode = mode,
		OnBack = function()
			goToMainMenu(true)
		end,
		OnOpenShop = openCurrencyShop,
		OnOpenHeroDetail = function(hero: Types.HeroDef)
			screenManager:OpenModal("HeroDetail", {
				AppState = appState,
				Hero = hero,
				Mode = mode,
				OnRequestUnlock = function(targetHero: Types.HeroDef, displayName: string)
					local lang = Fusion.peek(appState.Language)
					screenManager:OpenModal("Confirm", {
						title = Localization.t(lang, "confirm_buy_hero_title"),
						message = Localization.format(lang, "confirm_buy_hero_msg", {
							cost = targetHero.unlockCost,
							name = displayName,
						}),
						confirmText = Localization.format(lang, "confirm_buy_hero_ok", {
							cost = targetHero.unlockCost,
						}),
						cancelText = Localization.t(lang, "modal_cancel"),
						isDanger = false,
						onConfirm = function()
							appState:PurchaseHero(targetHero.id)
						end,
					})
				end,
				OnStartRunWithHero = function(heroId: string)
					local ok = appState:StartNewRun(heroId)
					if ok then
						screenManager:GoTo("RunEntryStub", nil, true)
					end
				end,
			})
		end,
	})
end)

screenManager:RegisterScreen("RunEntryStub", function(screenScope, _params)
	return RunEntryStubScreen(screenScope, {
		AppState = appState,
		OnBackToMenu = function()
			goToMainMenu(true)
		end,
	})
end)

-- 6. Mount Studio-Only Dev Debug Bar in OverlayLayer
local devBar = DevDebugBar(rootScope, {
	AppState = appState,
	OnResetNavigate = function()
		if screenManager:GetCurrentScreen() ~= "MainMenu" then
			goToMainMenu(false)
		end
	end,
})
if devBar then
	devBar.Parent = layers.OverlayLayer
end

-- 7. Launch at Screen 0 (Boot & Preload)
screenManager:GoTo("Boot", nil, false)
