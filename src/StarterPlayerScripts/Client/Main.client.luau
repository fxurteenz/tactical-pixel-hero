--!strict
-- Single Client Entry Point (LocalScript in StarterPlayerScripts/Client/Main).
-- Wires Milestone 1 (Boot -> MainMenu -> HeroBrowser + HeroDetailModal)
-- Milestone 2 (RouteMap -> WalkTransition -> BattlePrep 7x7 + TeamSkillModal 2+2), and the Battle replay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local StageData = require(ReplicatedStorage.Shared.Data.StageData)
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
local TeamSkillModal = require(Client.UI.Modals.TeamSkillModal)
local RunNodeModal = require(Client.UI.Modals.RunNodeModal)
local ShopModal = require(Client.UI.Modals.ShopModal)
local RecruitEventModal = require(Client.UI.Modals.RecruitEventModal)

local BootScreen = require(Client.UI.Screens.BootScreen)
local MainMenuScreen = require(Client.UI.Screens.MainMenuScreen)
local HeroBrowserScreen = require(Client.UI.Screens.HeroBrowserScreen)
local RouteMapScreen = require(Client.UI.Screens.RouteMapScreen)
local WalkTransitionScreen = require(Client.UI.Screens.WalkTransitionScreen)
local BattlePrepScreen = require(Client.UI.Screens.BattlePrepScreen)
local BattleScreen = require(Client.UI.Screens.BattleScreen)

-- 1. Lock 2D Landscape viewport & build 5 ScreenGui layers (DisplayOrder 10..50)
local layers = EnvironmentSetup.init()

-- 2. Initialize 2D StageScaler (480x224 centered, 288x200 safe view, dark backdrop for >2.4:1)
local stageScaler = StageScaler.new(layers.StageLayer)

-- Lobby Wireframe backdrop decor inside StageRoot (sits at Ground ZIndex below Walk/Battle stages)
do
	local gridHint = Instance.new("Frame")
	gridHint.Name = "LobbyWireframeDecor"
	gridHint.Size = UDim2.fromScale(1, 1)
	gridHint.BackgroundColor3 = Theme.Colors.BgDeep
	gridHint.BorderSizePixel = 0
	gridHint.ZIndex = 1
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

-- 4. Register Modals (M1 + M2)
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

screenManager:RegisterModal("TeamSkill", function(modalScope, params: TeamSkillModal.TeamSkillModalParams, closeSelf)
	return TeamSkillModal(modalScope, params, closeSelf)
end)

screenManager:RegisterModal("RunNode", function(modalScope, params: RunNodeModal.RunNodeModalParams, closeSelf)
	return RunNodeModal(modalScope, params, closeSelf)
end)

screenManager:RegisterModal("Shop", function(modalScope, params: ShopModal.ShopModalParams, closeSelf)
	return ShopModal(modalScope, params, closeSelf)
end)

screenManager:RegisterModal("RecruitEvent", function(modalScope, params: RecruitEventModal.RecruitEventModalParams, closeSelf)
	return RecruitEventModal(modalScope, params, closeSelf)
end)

-- Shared navigation helpers
local function openSettings()
	screenManager:OpenModal("Settings")
end

local function openCurrencyShop()
	screenManager:OpenModal("CurrencyShop")
end

local function openTeamSkill(heroInstanceId: string?)
	screenManager:OpenModal("TeamSkill", {
		AppState = appState,
		InitialHeroInstanceId = heroInstanceId,
	})
end

local function goToMainMenu(useFade: boolean?)
	screenManager:GoTo("MainMenu", nil, if useFade ~= nil then useFade else true)
end

local function goToHeroBrowser(mode: Types.HeroBrowserMode)
	screenManager:GoTo("HeroBrowser", { Mode = mode }, true)
end

-- The shop lies over the map: after a won fight, at a shop node, and when an open shop is resumed
local goToRouteMap: (useFade: boolean?) -> ()
function goToRouteMap(useFade: boolean?)
	screenManager:GoTo("RouteMap", nil, if useFade ~= nil then useFade else true)
	local run = Fusion.peek(appState.ActiveRun)
	if run and run.phase == "shop" and screenManager:GetCurrentScreen() == "RouteMap" then
		screenManager:OpenModal("Shop", {
			AppState = appState,
			OnOpenTeamSkill = function()
				openTeamSkill(nil)
			end,
			OnLeft = function()
				goToRouteMap(false)
			end,
		})
	end
end

local function goToBattlePrep(stageNumber: number)
	screenManager:GoTo("BattlePrep", { StageNumber = stageNumber }, true)
end

local function goToBattle(stageNumber: number, replayLog: Types.CombatReplayLog)
	screenManager:GoTo("Battle", { StageNumber = stageNumber, ReplayLog = replayLog }, true)
end

local function goToWalkTransition(stageNumber: number)
	screenManager:GoTo("WalkTransition", { StageNumber = stageNumber }, true)
end

local function enterActiveRun()
	local run = Fusion.peek(appState.ActiveRun)
	if not run then
		goToMainMenu(true)
		return
	end
	local savedLog = if run.pendingBattle then run.pendingBattle.replayLog else nil
	if run.phase == "battle_resolved" and savedLog then
		goToBattle(run.stageNumber, savedLog) -- left mid-fight: same placement, same fight
	elseif run.phase == "battle_prep" then
		goToBattlePrep(run.stageNumber)
	else
		goToRouteMap(true)
	end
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

-- 5. Register Screens (Milestone 1: 0->3 + Milestone 2: 4->6)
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
				enterActiveRun()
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
						goToRouteMap(true)
					end
				end,
			})
		end,
	})
end)

screenManager:RegisterScreen("RouteMap", function(screenScope, _params)
	return RouteMapScreen(screenScope, {
		AppState = appState,
		OnBackToMenu = function()
			goToMainMenu(true)
		end,
		OnOpenTeamSkill = function()
			openTeamSkill(nil)
		end,
		OnOpenSettings = openSettings,
		OnSelectNode = function(node: Types.MapNodeDef)
			local ok, selectedNode = appState:SelectMapNode(node.id)
			if not ok or not selectedNode then
				return
			end
			if selectedNode.kind == "fight" or selectedNode.kind == "boss" then
				goToWalkTransition(selectedNode.stage)
			elseif selectedNode.kind == "shop" then
				goToRouteMap(false)
			elseif selectedNode.kind == "event" and Fusion.peek(appState.ActiveRun).recruitOffer then
				screenManager:OpenModal("RecruitEvent", {
					AppState = appState,
					OnCompletedToMap = function()
						goToRouteMap(false)
					end,
				})
			elseif selectedNode.kind == "camp" or selectedNode.kind == "event" then
				screenManager:OpenModal("RunNode", {
					AppState = appState,
					Kind = selectedNode.kind,
					StageNumber = selectedNode.stage,
					OnCompletedToMap = function()
						goToRouteMap(false)
					end,
				})
			end
		end,
	})
end)

screenManager:RegisterScreen("WalkTransition", function(screenScope, params: { StageNumber: number }?)
	local stageNum = if params and params.StageNumber then params.StageNumber else 1
	return WalkTransitionScreen(screenScope, {
		AppState = appState,
		StageScaler = stageScaler,
		StageNumber = stageNum,
		OnFinished = function()
			goToBattlePrep(stageNum)
		end,
	})
end)

screenManager:RegisterScreen("BattlePrep", function(screenScope, params: { StageNumber: number }?)
	local stageNum = if params and params.StageNumber then params.StageNumber else 1
	return BattlePrepScreen(screenScope, {
		AppState = appState,
		StageScaler = stageScaler,
		OverlayLayer = layers.OverlayLayer,
		StageNumber = stageNum,
		OnBackToMap = function()
			appState:ReturnToMap()
			goToRouteMap(true)
		end,
		OnOpenTeamSkill = openTeamSkill,
		OnOpenSettings = openSettings,
		OnStartBattle = function(placements: { Types.CombatPlacement })
			if not StageData.getStage(stageNum).isBossStage then
				local replayLog = appState:SubmitBattlePlacement(placements)
				if replayLog then
					goToBattle(stageNum, replayLog)
				end
				return
			end
			-- Bosses are not designed yet, so their stages keep the mock result dialog
			screenManager:OpenModal("RunNode", {
				AppState = appState,
				Kind = "battle_outcome",
				StageNumber = stageNum,
				Placements = placements,
				OnCompletedToMap = function()
					goToRouteMap(true)
				end,
			})
		end,
	})
end)

screenManager:RegisterScreen("Battle", function(screenScope, params: { StageNumber: number, ReplayLog: Types.CombatReplayLog })
	return BattleScreen(screenScope, {
		AppState = appState,
		StageScaler = stageScaler,
		StageNumber = params.StageNumber,
		ReplayLog = params.ReplayLog,
		OnBackToMap = function()
			goToRouteMap(true)
		end,
		OnRetry = function()
			goToBattlePrep(params.StageNumber)
		end,
		OnExitToMenu = function()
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
