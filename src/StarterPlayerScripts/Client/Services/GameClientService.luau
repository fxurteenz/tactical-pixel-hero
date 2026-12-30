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
local EnemyData = require(ReplicatedStorage.Shared.Data.EnemyData)
local CombatSimulator = require(ReplicatedStorage.Shared.Combat.CombatSimulator)
local MapGenerator = require(ReplicatedStorage.Shared.Data.MapGenerator)

type PlayerProfile = Types.PlayerProfile
type ActiveRunSnapshot = Types.ActiveRunSnapshot
type RunHeroInstance = Types.RunHeroInstance
type PlayerSettings = Types.PlayerSettings
type PlayerSettingsPatch = Types.PlayerSettingsPatch
type TopUpPackId = Types.TopUpPackId
type CombatPlacement = Types.CombatPlacement
type MapNodeDef = Types.MapNodeDef
type StageDef = Types.StageDef
type CombatReplayLog = Types.CombatReplayLog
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
	local clearedStages = MapGenerator.getFurthestStage(MapGenerator.generateMap1(run.seed), run)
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
	run.standingNodeId = run.currentNodeId
	local furthest = MapGenerator.getFurthestStage(MapGenerator.generateMap1(run.seed), run)
	_mockProfile.bestStage = math.max(_mockProfile.bestStage, furthest)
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

	if run.phase == "battle_resolved" then
		return { ok = false, errorCode = "IN_COMBAT" }
	end

	local statuses = MapGenerator.getNodeStatuses(graph, run)
	if statuses[nodeId] ~= "open" and statuses[nodeId] ~= "current" then
		return { ok = false, errorCode = "NODE_NOT_OPEN" }
	end

	if run.currentNodeId ~= node.id then
		run.pendingBattle = nil -- placements kept for a retry belong to the other stage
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

-- Walks back (or forward again) to any cleared node, so another lane can be taken from there.
-- Cleared nodes are never played again and never pay again.
function GameClientService.WalkToClearedNode(nodeId: string): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	if run.phase == "battle_resolved" then
		return { ok = false, errorCode = "IN_COMBAT" }
	end
	local node = MapGenerator.generateMap1(run.seed).nodesById[nodeId]
	if not node or not table.find(run.clearedNodeIds, nodeId) then
		return { ok = false, errorCode = "NODE_NOT_CLEARED" }
	end
	run.standingNodeId = node.id
	run.currentNodeId = node.id
	run.stageNumber = node.stage
	run.phase = "map"
	run.pendingBattle = nil
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

function GameClientService.ReturnToMap(): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	if run.phase == "battle_resolved" then
		return { ok = false, errorCode = "IN_COMBAT" }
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

-- Placement rules from ARCHITECTURE_CONTRACT 5.2; returns an error code, or nil when the placement is allowed
local function validatePlacements(run: ActiveRunSnapshot, placements: { CombatPlacement }): string?
	if #placements == 0 then
		return "NO_UNITS_DEPLOYED"
	end
	local supplyUsed = 0
	local usedHeroes: { [string]: boolean } = {}
	local usedCells: { [string]: boolean } = {}
	for _, p in ipairs(placements) do
		if p.col ~= math.floor(p.col) or p.row ~= math.floor(p.row) then
			return "INVALID_PLACEMENT"
		end
		if p.col < 0 or p.col > Theme.Stage.HeroMaxCol or p.row < 0 or p.row >= Theme.Stage.GridRows then
			return "INVALID_PLACEMENT"
		end
		local cellKey = p.col .. "_" .. p.row
		if usedHeroes[p.instanceId] or usedCells[cellKey] then
			return "INVALID_PLACEMENT"
		end
		usedHeroes[p.instanceId] = true
		usedCells[cellKey] = true

		local inst = findHeroInstance(run, p.instanceId)
		if not inst then
			return "HERO_NOT_FOUND"
		end
		supplyUsed += GameClientService.GetHeroSupplyCost(inst)
	end
	if supplyUsed > run.supplyCap then
		return "SUPPLY_EXCEEDED"
	end
	return nil
end

local function grantExp(inst: RunHeroInstance, amount: number)
	inst.exp += amount
	local expNeeded = inst.level * 40
	while inst.exp >= expNeeded and inst.level < EconomyConfig.MaxHeroLevel do
		inst.exp -= expNeeded
		inst.level += 1
		expNeeded = inst.level * 40
	end
end

local function runSimulation(
	run: ActiveRunSnapshot,
	stageDef: StageDef,
	placements: { CombatPlacement }
): CombatReplayLog
	local heroes: { CombatSimulator.HeroInput } = {}
	for _, p in ipairs(placements) do
		local inst = findHeroInstance(run, p.instanceId)
		local def = if inst then HeroData.ById[inst.heroId] else nil
		if inst and def then
			table.insert(heroes, {
				unitId = inst.instanceId,
				def = def,
				level = inst.level,
				hp = inst.currentHp,
				maxHp = GameClientService.GetHeroMaxHp(inst),
				col = p.col,
				row = p.row,
			})
		end
	end
	local enemies: { CombatSimulator.EnemyInput } = {}
	for i, spawn in ipairs(stageDef.enemies) do
		local def = EnemyData.ById[spawn.enemyId]
		if def then
			table.insert(enemies, { unitId = "enemy_" .. i, def = def, col = spawn.col, row = spawn.row })
		end
	end

	local log = CombatSimulator.run(heroes, enemies)
	if log.won then
		local expPerHero: { [string]: number } = {}
		for _, p in ipairs(placements) do
			expPerHero[p.instanceId] = stageDef.rewardExp
		end
		log.rewards = { runGold = stageDef.rewardGold, expPerHero = expPerHero }
	end
	return log
end

-- Decides the whole fight at once and stores it, so leaving mid-fight replays the same fight.
-- HP, gold and EXP change in CompleteBattle, after the player has watched it.
function GameClientService.SubmitBattlePlacement(
	placements: { CombatPlacement }
): ApiResult<{ replayLog: CombatReplayLog, profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	if run.phase ~= "battle_prep" then
		return { ok = false, errorCode = "NOT_IN_BATTLE_PREP" }
	end
	local stageDef = StageData.getStage(run.stageNumber)
	if stageDef.isBossStage then
		return { ok = false, errorCode = "BOSS_NOT_READY" } -- bosses are not designed yet; the mock dialog handles them
	end
	local errorCode = validatePlacements(run, placements)
	if errorCode then
		return { ok = false, errorCode = errorCode }
	end

	local preBattleHp: { [string]: number } = {}
	for _, inst in ipairs(run.team) do
		preBattleHp[inst.instanceId] = inst.currentHp
	end
	local placementById: { [string]: { col: number, row: number } } = {}
	for _, p in ipairs(placements) do
		placementById[p.instanceId] = { col = p.col, row = p.row }
	end

	local log = runSimulation(run, stageDef, placements)
	run.pendingBattle = {
		stageSeed = run.seed + run.stageNumber,
		preBattleHp = preBattleHp,
		placements = placementById,
		replayLog = log,
	}
	run.phase = "battle_resolved"

	return {
		ok = true,
		data = { replayLog = deepCopy(log), profile = deepCopy(_mockProfile) },
	}
end

-- Applies a won fight and returns to the map. After a loss the player retries (RetryAfterDefeat) or ends the run.
function GameClientService.CompleteBattle(): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	local log = if run.pendingBattle then run.pendingBattle.replayLog else nil
	if run.phase ~= "battle_resolved" or not log then
		return { ok = false, errorCode = "NO_BATTLE_RESULT" }
	end
	if not log.won then
		return { ok = false, errorCode = "BATTLE_LOST" }
	end

	local rewards = log.rewards
	if rewards then
		run.runGold += rewards.runGold
	end
	for _, summary in ipairs(log.summary) do
		local inst = findHeroInstance(run, summary.unitId)
		if inst then
			if rewards then
				grantExp(inst, rewards.expPerHero[inst.instanceId] or 0)
			end
			local maxHp = GameClientService.GetHeroMaxHp(inst)
			inst.currentHp = if summary.survived
				then math.clamp(math.round(summary.hpAfter), 1, maxHp)
				else math.round(maxHp * EconomyConfig.FallenHeroReturnHpRatio)
		end
	end

	markCurrentNodeCleared(run)
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

-- Same stage again with the HP from before the fight; the player may rearrange first
function GameClientService.RetryAfterDefeat(currency: "permanent_gold" | "robux"): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	local pending = run.pendingBattle
	local log = if pending then pending.replayLog else nil
	if run.phase ~= "battle_resolved" or not pending or not log or log.won then
		return { ok = false, errorCode = "NOT_DEFEATED" }
	end
	if currency == "robux" then
		return { ok = false, errorCode = "PRODUCT_ID_NOT_CONFIGURED" }
	end
	if _mockProfile.permanentGold < EconomyConfig.RetryPermanentGoldCost then
		return { ok = false, errorCode = "INSUFFICIENT_GOLD" }
	end

	_mockProfile.permanentGold -= EconomyConfig.RetryPermanentGoldCost
	for _, inst in ipairs(run.team) do
		inst.currentHp = pending.preBattleHp[inst.instanceId] or inst.currentHp
	end
	pending.replayLog = nil
	run.phase = "battle_prep"
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

-- Boss stages only, until the bosses are designed
function GameClientService.MockCompleteBattle(
	won: boolean,
	placements: { CombatPlacement }
): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	local errorCode = validatePlacements(run, placements)
	if errorCode then
		return { ok = false, errorCode = errorCode }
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
			grantExp(inst, stageDef.rewardExp)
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
