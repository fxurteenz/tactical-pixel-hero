--!strict
-- Turns whatever was saved into a profile this version of the game can run.
-- Anything missing gets its default; anything that no longer exists in the game is dropped.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local MapGenerator = require(ReplicatedStorage.Shared.Data.MapGenerator)
local RecruitEventData = require(ReplicatedStorage.Shared.Data.RecruitEventData)
local RunMath = require(ReplicatedStorage.Shared.Data.RunMath)
local SkillData = require(ReplicatedStorage.Shared.Data.SkillData)
local GameRules = require(script.Parent.GameRules)

type PlayerProfile = Types.PlayerProfile
type ActiveRunSnapshot = Types.ActiveRunSnapshot

local PHASES = { map = true, battle_prep = true, battle_resolved = true, shop = true, event = true, camp = true }

local ProfileSchema = {}

local function toNumber(value: any, fallback: number, min: number, max: number): number
	if type(value) ~= "number" or value ~= value then
		return fallback
	end
	return math.clamp(value, min, max)
end

local function toCount(value: any, fallback: number, min: number?): number
	return math.floor(toNumber(value, fallback, min or 0, 2 ^ 50))
end

local function toList(value: any): { any }
	return if type(value) == "table" then value else {}
end

local function keepKnown(list: any, known: { [string]: any }): { string }
	local kept: { string } = {}
	for _, id in ipairs(toList(list)) do
		if type(id) == "string" and known[id] then
			table.insert(kept, id)
		end
	end
	return kept
end

local function repairTeam(saved: any): { Types.RunHeroInstance }
	local team: { Types.RunHeroInstance } = {}
	for _, hero in ipairs(toList(saved)) do
		if type(hero) == "table" and type(hero.heroId) == "string" and HeroData.ById[hero.heroId] then
			local inst: Types.RunHeroInstance = {
				instanceId = if type(hero.instanceId) == "string" then hero.instanceId else HttpService:GenerateGUID(false),
				heroId = hero.heroId,
				level = math.min(toCount(hero.level, 1, 1), EconomyConfig.MaxHeroLevel),
				exp = toCount(hero.exp, 0),
				currentHp = 1,
				normalSkills = keepKnown(hero.normalSkills, SkillData.ById),
				expanderSkills = keepKnown(hero.expanderSkills, SkillData.ById),
			}
			local maxHp = RunMath.getHeroMaxHp(inst)
			inst.currentHp = math.min(toCount(hero.currentHp, maxHp, 1), maxHp)
			table.insert(team, inst)
		end
	end
	return team
end

local function repairRun(saved: any): ActiveRunSnapshot?
	if type(saved) ~= "table" or type(saved.seed) ~= "number" then
		return nil
	end
	local team = repairTeam(saved.team)
	if #team == 0 then
		return nil
	end

	-- Only the lists and ids that data changes can break are rebuilt; the rest is kept as saved
	local run: ActiveRunSnapshot = saved
	local nodes = MapGenerator.generateMap1(run.seed).nodesById
	run.team = team
	run.skillBag = keepKnown(run.skillBag, SkillData.ById)
	run.clearedNodeIds = keepKnown(run.clearedNodeIds, nodes)
	run.runGold = toCount(run.runGold, 0)
	run.supplyCap = toCount(run.supplyCap, EconomyConfig.RunStartingSupply, 1)

	local offer = run.recruitOffer
	if offer and not (HeroData.ById[offer.heroId] and RecruitEventData.ById[offer.eventId]) then
		run.recruitOffer = nil
		run.phase = "map"
	end
	if run.shopHeroRoll then
		local choices = keepKnown(run.shopHeroRoll, HeroData.ById)
		run.shopHeroRoll = if #choices > 0 then choices else nil
	end
	if run.shopOffers then
		local offers: { Types.ShopOffer } = {}
		for _, shopOffer in ipairs(run.shopOffers) do
			if shopOffer.itemType ~= "skill" or (shopOffer.refId and SkillData.ById[shopOffer.refId]) then
				table.insert(offers, shopOffer)
			end
		end
		run.shopOffers = offers
	end

	local cleared = run.clearedNodeIds
	if run.standingNodeId and not nodes[run.standingNodeId] then
		run.standingNodeId = nil
	end
	local node = nodes[run.currentNodeId]
	if not node then
		-- The map changed under the player: stand on the last cleared node that still exists
		node = nodes[cleared[#cleared] or "m1_s1_c"]
		run.currentNodeId = node.id
		run.phase = "map"
	end
	run.stageNumber = node.stage

	local pending = run.pendingBattle
	if not PHASES[run.phase] or (run.phase == "shop" and not run.shopOffers) then
		run.phase = "map"
	elseif run.phase == "battle_resolved" and not (pending and pending.replayLog) then
		run.phase = "battle_prep"
	end
	return run
end

function ProfileSchema.repair(saved: any): PlayerProfile
	local profile = GameRules.createFreshProfile()
	if type(saved) ~= "table" then
		return profile
	end
	profile.permanentGold = toCount(saved.permanentGold, profile.permanentGold)
	profile.bestStage = toCount(saved.bestStage, 0)
	profile.totalRuns = toCount(saved.totalRuns, 0)
	for heroId, isUnlocked in pairs(toList(saved.unlockedHeroes) :: any) do
		if isUnlocked == true then
			profile.unlockedHeroes[heroId] = true
		end
	end
	if type(saved.settings) == "table" then
		GameRules.UpdateSettings(profile, {
			bgmVolume = toNumber(saved.settings.bgmVolume, profile.settings.bgmVolume, 0, 1),
			sfxVolume = toNumber(saved.settings.sfxVolume, profile.settings.sfxVolume, 0, 1),
			combatSpeed = saved.settings.combatSpeed,
			language = saved.settings.language,
		})
	end
	profile.activeRun = repairRun(saved.activeRun)
	return profile
end

return ProfileSchema
