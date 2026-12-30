--!strict
-- Numbers worked out from a run. The server decides with them and the UI shows them, so both use this file.

local Types = require(script.Parent.Parent.Types)
local CombatConfig = require(script.Parent.Parent.Config.CombatConfig)
local EconomyConfig = require(script.Parent.Parent.Config.EconomyConfig)
local HeroData = require(script.Parent.HeroData)
local MapGenerator = require(script.Parent.MapGenerator)

type ActiveRunSnapshot = Types.ActiveRunSnapshot
type RunHeroInstance = Types.RunHeroInstance
type HeroDef = Types.HeroDef

local RunMath = {}

function RunMath.getHeroMaxHp(inst: RunHeroInstance): number
	local def = HeroData.ById[inst.heroId]
	local base = if def then def.baseStats.maxHp else 100
	return math.round(base * (1 + (inst.level - 1) * CombatConfig.HpPerLevel))
end

function RunMath.getHeroSupplyCost(inst: RunHeroInstance): number
	if table.find(inst.normalSkills, "featherweight") then
		return 1
	end
	local def = HeroData.ById[inst.heroId]
	return if def then def.baseStats.supplyCost else EconomyConfig.DefaultHeroSupplyCost
end

function RunMath.getHeroMaxNormalSlots(inst: RunHeroInstance): number
	return math.min(EconomyConfig.MaxNormalSkillSlots, EconomyConfig.BaseSkillSlots + #inst.expanderSkills)
end

function RunMath.computeAbandonReward(run: ActiveRunSnapshot): number
	local clearedStages = MapGenerator.getFurthestStage(MapGenerator.generateMap1(run.seed), run)
	local bossesCleared = 0
	if clearedStages >= 8 then
		bossesCleared += 1
	end
	if clearedStages >= 15 then
		bossesCleared += 1
	end
	return clearedStages * EconomyConfig.PermanentGoldPerStage + bossesCleared * EconomyConfig.PermanentGoldPerBoss
end

-- Heroes that exist in the game and are not in the team yet
function RunMath.getMissingHeroes(run: ActiveRunSnapshot): { HeroDef }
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

return RunMath
