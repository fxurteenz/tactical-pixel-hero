--!strict
-- Client <-> Server API Abstraction Layer.
-- Milestone 1 runs an in-memory Mock Backend implementing the EXACT Server validation rules
-- from docs/ARCHITECTURE_CONTRACT.md, plus Studio-only Dev helpers for testing every UI state.
-- In Milestone 2-4, swap internals to RemoteFunction/RemoteEvent calls without touching any UI screen.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)

type PlayerProfile = Types.PlayerProfile
type ActiveRunSnapshot = Types.ActiveRunSnapshot
type PlayerSettings = Types.PlayerSettings
type PlayerSettingsPatch = Types.PlayerSettingsPatch
type TopUpPackId = Types.TopUpPackId
type ApiResult<T> = Types.ApiResult<T>

local function deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy: any = {}
	for k, v in pairs(value :: any) do
		copy[deepCopy(k)] = deepCopy(v)
	end
	return copy :: T
end

local function createFreshProfile(): PlayerProfile
	return {
		schemaVersion = 1,
		permanentGold = EconomyConfig.StartingPermanentGold,
		unlockedHeroes = HeroData.getDefaultUnlockedMap(),
		bestStage = 0,
		totalRuns = 0,
		settings = {
			bgmVolume = 0.7,
			sfxVolume = 0.8,
			combatSpeed = 1,
			language = "th",
		},
		activeRun = nil,
	}
end

local function createMockSavedRun(starterHeroId: string): ActiveRunSnapshot
	local heroDef = HeroData.ById[starterHeroId] or HeroData.ById["human_warrior"]
	local mageDef = HeroData.ById["human_mage"]
	local gunnerDef = HeroData.ById["human_gunner"]
	return {
		runId = HttpService:GenerateGUID(false),
		seed = math.random(100000, 999999),
		mapIndex = 1,
		stageNumber = 7,
		phase = "map",
		currentNodeId = "m1_n7_a",
		clearedNodeIds = { "m1_n1", "m1_n2", "m1_n3", "m1_n4", "m1_n5", "m1_n6" },
		runGold = 18,
		supplyCap = 6,
		team = {
			{
				instanceId = "inst_1",
				heroId = heroDef.id,
				level = 3,
				exp = 40,
				currentHp = math.floor(heroDef.baseStats.maxHp * 0.85),
				normalSkills = { "shoulder_to_shoulder" },
				expanderSkills = {},
			},
			{
				instanceId = "inst_2",
				heroId = mageDef.id,
				level = 2,
				exp = 15,
				currentHp = mageDef.baseStats.maxHp,
				normalSkills = { "ready_stance" },
				expanderSkills = {},
			},
			{
				instanceId = "inst_3",
				heroId = gunnerDef.id,
				level = 2,
				exp = 10,
				currentHp = gunnerDef.baseStats.maxHp,
				normalSkills = {},
				expanderSkills = {},
			},
		},
		skillBag = { "small_fang" },
		shopOffers = nil,
		pendingBattle = nil,
	}
end

local _mockProfile: PlayerProfile = createFreshProfile()

local GameClientService = {}

function GameClientService.ComputeAbandonReward(run: ActiveRunSnapshot): number
	local clearedStages = math.max(0, run.stageNumber - 1)
	local bossesCleared = 0
	if clearedStages >= 8 then
		bossesCleared += 1
	end
	if clearedStages >= 15 then
		bossesCleared += 1
	end
	return clearedStages * EconomyConfig.PermanentGoldPerStage
		+ bossesCleared * EconomyConfig.PermanentGoldPerBoss
end

function GameClientService.LoadProfile(): ApiResult<PlayerProfile>
	return {
		ok = true,
		data = deepCopy(_mockProfile),
	}
end

function GameClientService.PurchasePermanentHero(heroId: string): ApiResult<{ profile: PlayerProfile }>
	local heroDef = HeroData.ById[heroId]
	if not heroDef then
		return { ok = false, errorCode = "HERO_NOT_FOUND" }
	end
	if not heroDef.isImplemented then
		return { ok = false, errorCode = "HERO_NOT_IMPLEMENTED" }
	end
	if _mockProfile.unlockedHeroes[heroId] then
		return { ok = false, errorCode = "HERO_ALREADY_OWNED" }
	end
	if _mockProfile.permanentGold < heroDef.unlockCost then
		return { ok = false, errorCode = "INSUFFICIENT_GOLD" }
	end

	_mockProfile.permanentGold -= heroDef.unlockCost
	_mockProfile.unlockedHeroes[heroId] = true

	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

function GameClientService.StartNewRun(starterHeroId: string): ApiResult<{ activeRun: ActiveRunSnapshot, profile: PlayerProfile }>
	if _mockProfile.activeRun ~= nil then
		return { ok = false, errorCode = "ACTIVE_RUN_EXISTS" }
	end
	local heroDef = HeroData.ById[starterHeroId]
	if not heroDef or not heroDef.isImplemented then
		return { ok = false, errorCode = "HERO_NOT_IMPLEMENTED" }
	end
	if not _mockProfile.unlockedHeroes[starterHeroId] then
		return { ok = false, errorCode = "HERO_NOT_OWNED" }
	end

	local newRun: ActiveRunSnapshot = {
		runId = HttpService:GenerateGUID(false),
		seed = math.random(100000, 999999),
		mapIndex = 1,
		stageNumber = 1,
		phase = "map",
		currentNodeId = "m1_n1",
		clearedNodeIds = {},
		runGold = EconomyConfig.RunStartingGold,
		supplyCap = EconomyConfig.RunStartingSupply,
		team = {
			{
				instanceId = HttpService:GenerateGUID(false),
				heroId = starterHeroId,
				level = 1,
				exp = 0,
				currentHp = heroDef.baseStats.maxHp,
				normalSkills = {},
				expanderSkills = {},
			},
		},
		skillBag = {},
		shopOffers = nil,
		pendingBattle = nil,
	}

	_mockProfile.activeRun = newRun
	_mockProfile.totalRuns += 1

	return {
		ok = true,
		data = {
			activeRun = deepCopy(newRun),
			profile = deepCopy(_mockProfile),
		},
	}
end

function GameClientService.ResumeRun(): ApiResult<{ activeRun: ActiveRunSnapshot }>
	if _mockProfile.activeRun == nil then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	return {
		ok = true,
		data = { activeRun = deepCopy(_mockProfile.activeRun) },
	}
end

function GameClientService.AbandonRun(): ApiResult<{ permanentGoldEarned: number, profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if run == nil then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end

	local earned = GameClientService.ComputeAbandonReward(run)
	local clearedStage = math.max(0, run.stageNumber - 1)
	if clearedStage > _mockProfile.bestStage then
		_mockProfile.bestStage = clearedStage
	end

	_mockProfile.permanentGold += earned
	_mockProfile.activeRun = nil

	return {
		ok = true,
		data = {
			permanentGoldEarned = earned,
			profile = deepCopy(_mockProfile),
		},
	}
end

function GameClientService.UpdateSettings(patch: PlayerSettingsPatch): ApiResult<{ settings: PlayerSettings }>
	local s = _mockProfile.settings
	if patch.bgmVolume ~= nil then
		s.bgmVolume = math.clamp(patch.bgmVolume, 0, 1)
	end
	if patch.sfxVolume ~= nil then
		s.sfxVolume = math.clamp(patch.sfxVolume, 0, 1)
	end
	if patch.combatSpeed == 1 or patch.combatSpeed == 2 then
		s.combatSpeed = patch.combatSpeed
	end
	if patch.language == "th" or patch.language == "en" then
		s.language = patch.language
	end

	return {
		ok = true,
		data = { settings = deepCopy(s) },
	}
end

function GameClientService.PromptTopUp(packId: TopUpPackId): ApiResult<{ profile: PlayerProfile }>
	local foundPack = nil
	for _, pack in ipairs(EconomyConfig.TopUpPacks) do
		if pack.id == packId then
			foundPack = pack
			break
		end
	end
	if not foundPack then
		return { ok = false, errorCode = "INVALID_PACK" }
	end

	-- In production: call MarketplaceService:PromptProductPurchase(Players.LocalPlayer, foundPack.developerProductId)
	-- In Studio Mock M1: simulate ProcessReceipt awarding Permanent Gold immediately.
	if RunService:IsStudio() then
		_mockProfile.permanentGold += foundPack.permanentGold
		return {
			ok = true,
			data = { profile = deepCopy(_mockProfile) },
		}
	end

	return { ok = false, errorCode = "PRODUCT_ID_NOT_CONFIGURED" }
end

-- Studio-only Dev Helpers (used exclusively by DevDebugBar)
function GameClientService.DevAddPermanentGold(amount: number): ApiResult<{ profile: PlayerProfile }>
	if not RunService:IsStudio() then
		return { ok = false, errorCode = "DEV_ONLY" }
	end
	_mockProfile.permanentGold = math.max(0, _mockProfile.permanentGold + amount)
	return { ok = true, data = { profile = deepCopy(_mockProfile) } }
end

function GameClientService.DevToggleMockActiveRun(): ApiResult<{ profile: PlayerProfile }>
	if not RunService:IsStudio() then
		return { ok = false, errorCode = "DEV_ONLY" }
	end
	if _mockProfile.activeRun ~= nil then
		_mockProfile.activeRun = nil
	else
		_mockProfile.activeRun = createMockSavedRun("human_warrior")
		_mockProfile.bestStage = math.max(_mockProfile.bestStage, 6)
	end
	return { ok = true, data = { profile = deepCopy(_mockProfile) } }
end

function GameClientService.DevResetProfile(): ApiResult<{ profile: PlayerProfile }>
	if not RunService:IsStudio() then
		return { ok = false, errorCode = "DEV_ONLY" }
	end
	_mockProfile = createFreshProfile()
	return { ok = true, data = { profile = deepCopy(_mockProfile) } }
end

return GameClientService
