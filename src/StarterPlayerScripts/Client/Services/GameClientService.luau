--!strict
-- Client <-> Server API Abstraction Layer (Milestone 1 + Milestone 2).
-- Runs an in-memory Mock Backend implementing exact Server validation rules from ARCHITECTURE_CONTRACT.md:
--   - Deterministic Map 1 node traversal (MapGenerator)
--   - Passive Skill 2+2 slot expander rules with safe overflow return to bag
--   - Supply Cap computation (including Featherweight cost reduction)
--   - Studio-only Dev helpers for rapid UI/UX testing.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local SkillData = require(ReplicatedStorage.Shared.Data.SkillData)
local StageData = require(ReplicatedStorage.Shared.Data.StageData)
local MapGenerator = require(ReplicatedStorage.Shared.Data.MapGenerator)

type PlayerProfile = Types.PlayerProfile
type ActiveRunSnapshot = Types.ActiveRunSnapshot
type RunHeroInstance = Types.RunHeroInstance
type PlayerSettings = Types.PlayerSettings
type PlayerSettingsPatch = Types.PlayerSettingsPatch
type TopUpPackId = Types.TopUpPackId
type CombatPlacement = Types.CombatPlacement
type MapNodeDef = Types.MapNodeDef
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
	local seed = 424242
	local graph = MapGenerator.generateMap1(seed)
	local cleared: { string } = {}
	-- Walk a valid connected path from stage 1 through stage 6
	local cur = graph.nodesByStage[1][1]
	for _ = 1, 6 do
		table.insert(cleared, cur.id)
		local nextId = cur.nextIds[1]
		if nextId and graph.nodesById[nextId] then
			cur = graph.nodesById[nextId]
		else
			break
		end
	end

	local heroDef = HeroData.ById[starterHeroId] or HeroData.ById["human_sword"]
	local mageDef = HeroData.ById["human_mage"]
	local gunnerDef = HeroData.ById["human_gunner"]

	return {
		runId = HttpService:GenerateGUID(false),
		seed = seed,
		mapIndex = 1,
		stageNumber = 7,
		phase = "map",
		currentNodeId = cleared[#cleared] or "m1_s1_c",
		clearedNodeIds = cleared,
		runGold = 18,
		supplyCap = 6,
		team = {
			{
				instanceId = "inst_1",
				heroId = heroDef.id,
				level = 3,
				exp = 40,
				currentHp = math.floor(heroDef.baseStats.maxHp * 0.80),
				normalSkills = { "shoulder_to_shoulder" },
				expanderSkills = {},
			},
			{
				instanceId = "inst_2",
				heroId = mageDef.id,
				level = 2,
				exp = 15,
				currentHp = math.floor(mageDef.baseStats.maxHp * 0.65),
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
		skillBag = { "small_fang", "heavy_pouch", "featherweight", "relentless_bite" },
		shopOffers = nil,
		pendingBattle = nil,
	}
end

local _mockProfile: PlayerProfile = createFreshProfile()
local _devSkillCursor = 0

local GameClientService = {}

function GameClientService.GetHeroMaxHp(inst: RunHeroInstance): number
	local def = HeroData.ById[inst.heroId]
	local base = if def then def.baseStats.maxHp else 100
	return math.round(base * (1 + (inst.level - 1) * CombatConfig.HpPerLevel))
end

function GameClientService.GetHeroSupplyCost(inst: RunHeroInstance): number
	local def = HeroData.ById[inst.heroId]
	local base = if def then def.baseStats.supplyCost else EconomyConfig.DefaultHeroSupplyCost
	for _, skillId in ipairs(inst.normalSkills) do
		if skillId == "featherweight" then
			return 1
		end
	end
	return base
end

function GameClientService.GetHeroMaxNormalSlots(inst: RunHeroInstance): number
	return math.min(
		EconomyConfig.MaxNormalSkillSlots,
		EconomyConfig.BaseSkillSlots + #inst.expanderSkills
	)
end

function GameClientService.ComputeAbandonReward(run: ActiveRunSnapshot): number
	local clearedStages = #run.clearedNodeIds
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
		currentNodeId = "m1_s1_c",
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
	local clearedStage = #run.clearedNodeIds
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

	if RunService:IsStudio() then
		_mockProfile.permanentGold += foundPack.permanentGold
		return {
			ok = true,
			data = { profile = deepCopy(_mockProfile) },
		}
	end

	return { ok = false, errorCode = "PRODUCT_ID_NOT_CONFIGURED" }
end

-- =========================================================================
-- Milestone 2 Run Loop API (Map Traversal, 2+2 Skills, Camp, Mock Battle)
-- =========================================================================

local function findHeroInstance(run: ActiveRunSnapshot, instanceId: string): RunHeroInstance?
	for _, hero in ipairs(run.team) do
		if hero.instanceId == instanceId then
			return hero
		end
	end
	return nil
end

local function markCurrentNodeCleared(run: ActiveRunSnapshot)
	if not table.find(run.clearedNodeIds, run.currentNodeId) then
		table.insert(run.clearedNodeIds, run.currentNodeId)
	end
	local clearedCount = #run.clearedNodeIds
	if clearedCount > _mockProfile.bestStage then
		_mockProfile.bestStage = clearedCount
	end
	run.phase = "map"
	run.pendingBattle = nil
end

function GameClientService.SelectMapNode(nodeId: string): ApiResult<{ node: MapNodeDef, profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end

	local graph = MapGenerator.generateMap1(run.seed)
	local node = graph.nodesById[nodeId]
	if not node then
		return { ok = false, errorCode = "INVALID_NODE" }
	end

	local statuses = MapGenerator.getNodeStatuses(graph, run)
	if statuses[nodeId] ~= "open" and statuses[nodeId] ~= "current" then
		return { ok = false, errorCode = "NODE_NOT_OPEN" }
	end

	run.currentNodeId = node.id
	run.stageNumber = node.stage

	if node.kind == "fight" or node.kind == "boss" then
		run.phase = "battle_prep"
	elseif node.kind == "shop" then
		run.phase = "shop"
	elseif node.kind == "event" then
		run.phase = "event"
	elseif node.kind == "camp" then
		run.phase = "camp"
	end

	return {
		ok = true,
		data = {
			node = deepCopy(node),
			profile = deepCopy(_mockProfile),
		},
	}
end

function GameClientService.ReturnToMap(): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	run.phase = "map"
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

function GameClientService.EquipSkill(heroInstanceId: string, skillId: string): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	if run.phase == "battle_resolved" then
		return { ok = false, errorCode = "IN_COMBAT" }
	end

	local heroInst = findHeroInstance(run, heroInstanceId)
	if not heroInst then
		return { ok = false, errorCode = "HERO_NOT_FOUND" }
	end
	local heroDef = HeroData.ById[heroInst.heroId]
	local skillDef = SkillData.ById[skillId]
	if not heroDef or not skillDef then
		return { ok = false, errorCode = "SKILL_NOT_FOUND" }
	end

	local bagIdx = table.find(run.skillBag, skillId)
	if not bagIdx then
		return { ok = false, errorCode = "SKILL_NOT_IN_BAG" }
	end

	if skillDef.requiredClass and skillDef.requiredClass ~= heroDef.classId then
		return { ok = false, errorCode = "CLASS_RESTRICTED:" .. skillDef.requiredClass }
	end

	-- No duplicate skill name on the same hero
	if table.find(heroInst.normalSkills, skillId) or table.find(heroInst.expanderSkills, skillId) then
		return { ok = false, errorCode = "DUPLICATE_SKILL" }
	end

	if skillDef.isSlotExpander then
		if #heroInst.expanderSkills >= EconomyConfig.MaxExpanderSkillSlots then
			return { ok = false, errorCode = "EXPANDER_SLOTS_FULL" }
		end
		table.remove(run.skillBag, bagIdx)
		table.insert(heroInst.expanderSkills, skillId)
	else
		local maxNormal = GameClientService.GetHeroMaxNormalSlots(heroInst)
		if #heroInst.normalSkills >= maxNormal then
			return { ok = false, errorCode = "NORMAL_SLOTS_FULL" }
		end
		table.remove(run.skillBag, bagIdx)
		table.insert(heroInst.normalSkills, skillId)
	end

	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

function GameClientService.UnequipSkill(
	heroInstanceId: string,
	skillId: string,
	isExpander: boolean
): ApiResult<{ returnedOverflow: { string }, profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	if run.phase == "battle_resolved" then
		return { ok = false, errorCode = "IN_COMBAT" }
	end

	local heroInst = findHeroInstance(run, heroInstanceId)
	if not heroInst then
		return { ok = false, errorCode = "HERO_NOT_FOUND" }
	end

	local list = if isExpander then heroInst.expanderSkills else heroInst.normalSkills
	local idx = table.find(list, skillId)
	if not idx then
		return { ok = false, errorCode = "SKILL_NOT_EQUIPPED" }
	end

	table.remove(list, idx)
	table.insert(run.skillBag, skillId)

	-- Contract rule: removing a slot expander automatically returns overflow normal skills to skillBag
	local returnedOverflow: { string } = {}
	if isExpander then
		local newMax = GameClientService.GetHeroMaxNormalSlots(heroInst)
		while #heroInst.normalSkills > newMax do
			local overflowId = table.remove(heroInst.normalSkills)
			if overflowId then
				table.insert(run.skillBag, overflowId)
				table.insert(returnedOverflow, overflowId)
			end
		end
	end

	return {
		ok = true,
		data = {
			returnedOverflow = returnedOverflow,
			profile = deepCopy(_mockProfile),
		},
	}
end

function GameClientService.RestAtCamp(): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end

	for _, hero in ipairs(run.team) do
		local maxHp = GameClientService.GetHeroMaxHp(hero)
		local healAmt = math.round(maxHp * 0.35)
		hero.currentHp = math.min(maxHp, hero.currentHp + healAmt)
	end

	markCurrentNodeCleared(run)
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

function GameClientService.ResolveMockNonCombatNode(grantType: "skill" | "gold"): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end

	if grantType == "skill" then
		_devSkillCursor = (_devSkillCursor % #SkillData.All) + 1
		local skill = SkillData.All[_devSkillCursor]
		if skill then
			table.insert(run.skillBag, skill.id)
		end
	elseif grantType == "gold" then
		run.runGold += 8
	end

	markCurrentNodeCleared(run)
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

function GameClientService.MockCompleteBattle(
	won: boolean,
	placements: { CombatPlacement }
): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end

	-- Validate placements & supply cap identically to Server Contract
	if #placements == 0 then
		return { ok = false, errorCode = "NO_UNITS_DEPLOYED" }
	end
	local supplyUsed = 0
	for _, p in ipairs(placements) do
		if p.col < 0 or p.col > Theme.Stage.HeroMaxCol or p.row < 0 or p.row >= Theme.Stage.GridRows then
			return { ok = false, errorCode = "INVALID_PLACEMENT" }
		end
		local inst = findHeroInstance(run, p.instanceId)
		if not inst then
			return { ok = false, errorCode = "HERO_NOT_FOUND" }
		end
		supplyUsed += GameClientService.GetHeroSupplyCost(inst)
	end
	if supplyUsed > run.supplyCap then
		return { ok = false, errorCode = "SUPPLY_EXCEEDED" }
	end

	if not won then
		run.phase = "battle_prep"
		return {
			ok = true,
			data = { profile = deepCopy(_mockProfile) },
		}
	end

	local stageDef = StageData.getStage(run.stageNumber)
	run.runGold += stageDef.rewardGold

	-- Award EXP to deployed heroes & apply small mock battle chip damage so Camp/HP bar are visible
	for _, p in ipairs(placements) do
		local inst = findHeroInstance(run, p.instanceId)
		if inst then
			inst.exp += stageDef.rewardExp
			local expNeeded = inst.level * 40
			while inst.exp >= expNeeded and inst.level < EconomyConfig.MaxHeroLevel do
				inst.exp -= expNeeded
				inst.level += 1
				expNeeded = inst.level * 40
			end
			local maxHp = GameClientService.GetHeroMaxHp(inst)
			inst.currentHp = math.max(math.round(maxHp * 0.25), inst.currentHp - math.round(maxHp * 0.12))
		end
	end

	markCurrentNodeCleared(run)
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

-- =========================================================================
-- Studio-Only Dev Helpers (DevDebugBar)
-- =========================================================================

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
		_mockProfile.activeRun = createMockSavedRun("human_sword")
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

function GameClientService.DevAddRandomSkillToBag(): ApiResult<{ profile: PlayerProfile }>
	if not RunService:IsStudio() or not _mockProfile.activeRun then
		return { ok = false, errorCode = "DEV_ONLY" }
	end
	-- Prioritize key test skills first: Heavy Pouch (expander), Featherweight (supply 1), Overburdened (expander), Relentless Bite (sword-only)
	local priority = { "heavy_pouch", "featherweight", "overburdened", "relentless_bite", "shoulder_to_shoulder", "small_fang", "first_aid" }
	_devSkillCursor = (_devSkillCursor % #priority) + 1
	table.insert(_mockProfile.activeRun.skillBag, priority[_devSkillCursor])
	return { ok = true, data = { profile = deepCopy(_mockProfile) } }
end

function GameClientService.DevAddHeroToTeam(): ApiResult<{ profile: PlayerProfile }>
	if not RunService:IsStudio() or not _mockProfile.activeRun then
		return { ok = false, errorCode = "DEV_ONLY" }
	end
	local run = _mockProfile.activeRun
	if #run.team >= EconomyConfig.MaxTeamSize then
		return { ok = false, errorCode = "TEAM_FULL" }
	end
	local pool = { "human_mage", "human_gunner", "human_assassin", "human_tank", "human_sword" }
	local nextHeroId = pool[(#run.team % #pool) + 1]
	local def = HeroData.ById[nextHeroId]
	if def then
		table.insert(run.team, {
			instanceId = HttpService:GenerateGUID(false),
			heroId = def.id,
			level = 1,
			exp = 0,
			currentHp = def.baseStats.maxHp,
			normalSkills = {},
			expanderSkills = {},
		})
	end
	return { ok = true, data = { profile = deepCopy(_mockProfile) } }
end

return GameClientService
