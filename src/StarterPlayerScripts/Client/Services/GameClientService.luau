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
local RecruitEventData = require(ReplicatedStorage.Shared.Data.RecruitEventData)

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
type ShopOffer = Types.ShopOffer
type HeroDef = Types.HeroDef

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
	local furthest = MapGenerator.getFurthestStage(MapGenerator.generateMap1(run.seed), run)
	_mockProfile.bestStage = math.max(_mockProfile.bestStage, furthest)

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

-- Same run and node = same numbers, so leaving and coming back never rerolls anything
local function getNodeRng(run: ActiveRunSnapshot, node: MapNodeDef, salt: number): Random
	return Random.new(run.seed * 7 + node.stage * 100 + (node.lane + 1) * 10 + salt)
end

-- Heroes that exist in the game and are not in the team yet
local function getMissingHeroes(run: ActiveRunSnapshot): { HeroDef }
	local inTeam: { [string]: boolean } = {}
	for _, inst in ipairs(run.team) do
		inTeam[inst.heroId] = true
	end
	local missing: { HeroDef } = {}
	for _, def in ipairs(HeroData.All) do
		if def.isImplemented and not inTeam[def.id] then
			table.insert(missing, def)
		end
	end
	return missing
end

function GameClientService.GetMissingHeroIds(run: ActiveRunSnapshot): { string }
	local ids: { string } = {}
	for _, def in ipairs(getMissingHeroes(run)) do
		table.insert(ids, def.id)
	end
	return ids
end

local function shuffle<T>(list: { T }, rng: Random)
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

-- A recruit joins with full HP at the level of the weakest teammate
local function addHeroToTeam(run: ActiveRunSnapshot, heroId: string): boolean
	local def = HeroData.ById[heroId]
	if not def or #run.team >= EconomyConfig.MaxTeamSize then
		return false
	end
	local level = EconomyConfig.MaxHeroLevel
	for _, inst in ipairs(run.team) do
		level = math.min(level, inst.level)
	end
	local inst: RunHeroInstance = {
		instanceId = HttpService:GenerateGUID(false),
		heroId = def.id,
		level = level,
		exp = 0,
		currentHp = def.baseStats.maxHp,
		normalSkills = {},
		expanderSkills = {},
	}
	inst.currentHp = GameClientService.GetHeroMaxHp(inst)
	table.insert(run.team, inst)
	return true
end

local function rollSkillId(rng: Random): string
	local total = 0
	for _, skill in ipairs(SkillData.All) do
		total += EconomyConfig.ShopRarityWeights[skill.rarity]
	end
	local roll = rng:NextNumber() * total
	for _, skill in ipairs(SkillData.All) do
		roll -= EconomyConfig.ShopRarityWeights[skill.rarity]
		if roll <= 0 then
			return skill.id
		end
	end
	return SkillData.All[#SkillData.All].id
end

-- Fills the shelves for this node. Skills the player locked last time stay in front.
local function openShop(run: ActiveRunSnapshot, node: MapNodeDef)
	local rng = getNodeRng(run, node, 1)
	local offers: { ShopOffer } = {}
	for _, old in ipairs(run.shopOffers or {}) do
		if old.itemType == "skill" and old.locked and not old.purchased then
			table.insert(offers, old)
		end
	end
	local function add(itemType: any, refId: string?, price: number)
		table.insert(offers, {
			offerId = node.id .. "_" .. #offers + 1,
			itemType = itemType,
			refId = refId,
			price = price,
			locked = false,
			purchased = false,
		})
	end
	for _ = #offers + 1, EconomyConfig.ShopSkillCount do
		local skillId = rollSkillId(rng)
		add("skill", skillId, SkillData.ById[skillId].shopPrice)
	end
	add("team_heal", nil, EconomyConfig.ShopTeamHealCost)
	add("full_heal", nil, EconomyConfig.ShopFullHealCost)
	add("supply", nil, EconomyConfig.ShopSupplyCost)
	add("hero_roll", nil, EconomyConfig.ShopHeroRollCost)
	run.shopOffers = offers
	run.shopHeroRoll = nil
	run.phase = "shop"
end

local function prepareRecruit(run: ActiveRunSnapshot, node: MapNodeDef)
	run.recruitOffer = nil
	local missing = getMissingHeroes(run)
	if #missing == 0 or #run.team >= EconomyConfig.MaxTeamSize then
		return
	end
	-- One order per stage, whoever is in the team: the lanes take from opposite ends, so they show different heroes
	local order: { HeroDef } = {}
	for _, def in ipairs(HeroData.All) do
		if def.isImplemented then
			table.insert(order, def)
		end
	end
	shuffle(order, Random.new(run.seed * 7 + node.stage * 100))
	local hero = missing[1]
	for i = 1, #order do
		local def = order[if node.lane < 0 then i else #order + 1 - i]
		if table.find(missing, def) then
			hero = def
			break
		end
	end
	local met = run.metEventIds or {}
	local event = RecruitEventData.pick(hero.classId, getNodeRng(run, node, 2), met)
	run.recruitOffer = { nodeId = node.id, eventId = event.id, heroId = hero.id }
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
		if run.phase ~= "shop" or not run.shopOffers then
			openShop(run, node)
		end
	elseif node.kind == "event" then
		run.phase = "event"
		prepareRecruit(run, node)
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

-- =========================================================================
-- Run Shop (after every won fight, and at shop nodes) and Recruit Events
-- =========================================================================

local function findOffer(run: ActiveRunSnapshot, offerId: string): ShopOffer?
	for _, offer in ipairs(run.shopOffers or {}) do
		if offer.offerId == offerId then
			return offer
		end
	end
	return nil
end

-- `targetInstanceId` is needed for "full_heal" only. A paid "hero_roll" waits in run.shopHeroRoll for PickRolledHero.
function GameClientService.BuyShopOffer(offerId: string, targetInstanceId: string?): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run then
		return { ok = false, errorCode = "NO_ACTIVE_RUN" }
	end
	if run.phase ~= "shop" then
		return { ok = false, errorCode = "NOT_IN_SHOP" }
	end
	if run.shopHeroRoll then
		return { ok = false, errorCode = "HERO_PICK_PENDING" }
	end
	local offer = findOffer(run, offerId)
	if not offer then
		return { ok = false, errorCode = "OFFER_NOT_FOUND" }
	end
	if offer.purchased then
		return { ok = false, errorCode = "ALREADY_PURCHASED" }
	end
	if run.runGold < offer.price then
		return { ok = false, errorCode = "INSUFFICIENT_GOLD" }
	end

	if offer.itemType == "skill" and offer.refId then
		table.insert(run.skillBag, offer.refId)
		offer.locked = false
	elseif offer.itemType == "team_heal" then
		local healed = false
		for _, inst in ipairs(run.team) do
			local maxHp = GameClientService.GetHeroMaxHp(inst)
			healed = healed or inst.currentHp < maxHp
			inst.currentHp = math.min(maxHp, inst.currentHp + math.round(maxHp * EconomyConfig.ShopTeamHealRatio))
		end
		if not healed then
			return { ok = false, errorCode = "HP_FULL" }
		end
	elseif offer.itemType == "full_heal" then
		local inst = if targetInstanceId then findHeroInstance(run, targetInstanceId) else nil
		if not inst then
			return { ok = false, errorCode = "HERO_NOT_FOUND" }
		end
		local maxHp = GameClientService.GetHeroMaxHp(inst)
		if inst.currentHp >= maxHp then
			return { ok = false, errorCode = "HP_FULL" }
		end
		inst.currentHp = maxHp
	elseif offer.itemType == "supply" then
		run.supplyCap += 1
	elseif offer.itemType == "hero_roll" then
		local missing = getMissingHeroes(run)
		if #missing == 0 or #run.team >= EconomyConfig.MaxTeamSize then
			return { ok = false, errorCode = "NO_NEW_HERO" }
		end
		local node = MapGenerator.generateMap1(run.seed).nodesById[run.currentNodeId]
		shuffle(missing, getNodeRng(run, node, 3))
		local choices: { string } = {}
		for i = 1, math.min(#missing, EconomyConfig.ShopHeroRollChoices) do
			table.insert(choices, missing[i].id)
		end
		run.shopHeroRoll = choices
	end

	run.runGold -= offer.price
	offer.purchased = true
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

function GameClientService.PickRolledHero(heroId: string): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run or not run.shopHeroRoll or not table.find(run.shopHeroRoll, heroId) then
		return { ok = false, errorCode = "HERO_NOT_OFFERED" }
	end
	if not addHeroToTeam(run, heroId) then
		return { ok = false, errorCode = "TEAM_FULL" }
	end
	run.shopHeroRoll = nil
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

-- A locked skill is still on the shelf at the next shop
function GameClientService.ToggleShopLock(offerId: string): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	local offer = if run then findOffer(run, offerId) else nil
	if not offer or offer.itemType ~= "skill" or offer.purchased then
		return { ok = false, errorCode = "OFFER_NOT_FOUND" }
	end
	offer.locked = not offer.locked
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

function GameClientService.LeaveShop(): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	if not run or run.phase ~= "shop" then
		return { ok = false, errorCode = "NOT_IN_SHOP" }
	end
	if run.shopHeroRoll then
		return { ok = false, errorCode = "HERO_PICK_PENDING" }
	end
	markCurrentNodeCleared(run) -- already cleared when the shop follows a fight
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

-- Pays the event's price and takes the hero in, or walks past. Either way the node is done.
function GameClientService.ResolveRecruitEvent(accept: boolean): ApiResult<{ profile: PlayerProfile }>
	local run = _mockProfile.activeRun
	local offer = if run then run.recruitOffer else nil
	if not run or run.phase ~= "event" or not offer or offer.nodeId ~= run.currentNodeId then
		return { ok = false, errorCode = "NO_EVENT" }
	end
	local event = RecruitEventData.ById[offer.eventId]
	if accept then
		if run.runGold < event.goldCost then
			return { ok = false, errorCode = "INSUFFICIENT_GOLD" }
		end
		if #run.team >= EconomyConfig.MaxTeamSize then
			return { ok = false, errorCode = "TEAM_FULL" }
		end
		run.runGold -= event.goldCost
		for _, inst in ipairs(run.team) do
			local cost = math.round(GameClientService.GetHeroMaxHp(inst) * event.hpCostRatio)
			inst.currentHp = math.max(1, inst.currentHp - cost)
		end
		addHeroToTeam(run, offer.heroId)
	end
	local met = run.metEventIds or {}
	table.insert(met, event.id)
	run.metEventIds = met
	run.recruitOffer = nil
	markCurrentNodeCleared(run)
	return {
		ok = true,
		data = { profile = deepCopy(_mockProfile) },
	}
end

-- Clears a won fight's node and opens the shop that follows it
local function finishWonFight(run: ActiveRunSnapshot)
	markCurrentNodeCleared(run)
	local node = MapGenerator.generateMap1(run.seed).nodesById[run.currentNodeId]
	if node then
		openShop(run, node)
	end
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

-- Applies a won fight and opens the shop. After a loss the player retries (RetryAfterDefeat) or ends the run.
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

	finishWonFight(run)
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

	finishWonFight(run)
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
	local missing = getMissingHeroes(run)
	local nextHeroId = if missing[1] then missing[1].id else HeroData.All[(#run.team % 5) + 1].id
	addHeroToTeam(run, nextHeroId)
	return { ok = true, data = { profile = deepCopy(_mockProfile) } }
end

return GameClientService
