--!strict
-- Map 1 Stage Definitions (Stages 1..15) aligned with docs/README.md:
--   Stages 1-5:  m01a_forest  (Forest Outskirts)
--   Stages 6-10: m01b_town    (Decaying Town, Stage 8 = Boss)
--   Stages 11-15: m01c_drought (Scorched City, Stage 15 = Boss Hundred-Eyed Buffalo)

local Types = require(script.Parent.Parent.Types)

type StageDef = Types.StageDef
type StageEnemySpawn = Types.StageEnemySpawn

local function getZoneForStage(stage: number): ("m01a_forest" | "m01b_town" | "m01c_drought", string)
	if stage <= 5 then
		return "m01a_forest", "zone_m01a_forest"
	elseif stage <= 10 then
		return "m01b_town", "zone_m01b_town"
	else
		return "m01c_drought", "zone_m01c_drought"
	end
end

local ENCOUNTER_TEMPLATES: { [number]: { StageEnemySpawn } } = {
	[1] = {
		{ enemyId = "mob_m01_gecko", col = 9, row = 3 },
	},
	[2] = {
		{ enemyId = "mob_m01_gecko", col = 9, row = 2 },
		{ enemyId = "mob_m01_locust", col = 9, row = 4 },
	},
	[3] = {
		{ enemyId = "mob_m01_gecko", col = 8, row = 3 },
		{ enemyId = "mob_m01_scorpion", col = 12, row = 2 },
	},
	[4] = {
		{ enemyId = "mob_m01_locust", col = 8, row = 2 },
		{ enemyId = "mob_m01_locust", col = 8, row = 4 },
		{ enemyId = "mob_m01_scorpion", col = 12, row = 3 },
	},
	[5] = {
		{ enemyId = "mob_m01_gecko", col = 8, row = 3 },
		{ enemyId = "mob_m01_vulture", col = 11, row = 2 },
		{ enemyId = "mob_m01_scorpion", col = 12, row = 4 },
	},
	[6] = {
		{ enemyId = "mob_m01_hound", col = 8, row = 2 },
		{ enemyId = "mob_m01_snake", col = 11, row = 4 },
		{ enemyId = "mob_m01_vulture", col = 12, row = 2 },
	},
	[7] = {
		{ enemyId = "mob_m01_hound", col = 8, row = 2 },
		{ enemyId = "mob_m01_gecko", col = 8, row = 4 },
		{ enemyId = "mob_m01_snake", col = 11, row = 3 },
		{ enemyId = "mob_m01_scorpion", col = 14, row = 6 },
	},
	-- Stage 8: Mid-Map Boss (2x2 spanning cols 11..12, rows 2..3 near boss crater (312, 110))
	[8] = {
		{ enemyId = "boss_m01_alpha_scorpion", col = 11, row = 2 },
		{ enemyId = "mob_m01_gecko", col = 8, row = 0 },
		{ enemyId = "mob_m01_gecko", col = 8, row = 6 },
	},
	[9] = {
		{ enemyId = "mob_m01_hound", col = 8, row = 3 },
		{ enemyId = "mob_m01_vulture", col = 11, row = 0 },
		{ enemyId = "mob_m01_snake", col = 11, row = 6 },
	},
	[10] = {
		{ enemyId = "mob_m01_hound", col = 8, row = 2 },
		{ enemyId = "mob_m01_hound", col = 8, row = 4 },
		{ enemyId = "mob_m01_vulture", col = 11, row = 3 },
		{ enemyId = "mob_m01_scorpion", col = 14, row = 2 },
	},
	[11] = {
		{ enemyId = "mob_m01_hound", col = 8, row = 0 },
		{ enemyId = "mob_m01_snake", col = 9, row = 3 },
		{ enemyId = "mob_m01_vulture", col = 11, row = 6 },
		{ enemyId = "mob_m01_scorpion", col = 14, row = 3 },
	},
	[12] = {
		{ enemyId = "mob_m01_hound", col = 8, row = 2 },
		{ enemyId = "mob_m01_gecko", col = 8, row = 4 },
		{ enemyId = "mob_m01_snake", col = 11, row = 2 },
		{ enemyId = "mob_m01_vulture", col = 11, row = 4 },
	},
	[13] = {
		{ enemyId = "mob_m01_hound", col = 8, row = 2 },
		{ enemyId = "mob_m01_hound", col = 8, row = 4 },
		{ enemyId = "mob_m01_snake", col = 11, row = 3 },
		{ enemyId = "mob_m01_scorpion", col = 14, row = 0 },
		{ enemyId = "mob_m01_scorpion", col = 14, row = 6 },
	},
	[14] = {
		{ enemyId = "mob_m01_hound", col = 8, row = 0 },
		{ enemyId = "mob_m01_gecko", col = 8, row = 3 },
		{ enemyId = "mob_m01_hound", col = 8, row = 6 },
		{ enemyId = "mob_m01_vulture", col = 11, row = 2 },
		{ enemyId = "mob_m01_snake", col = 11, row = 4 },
	},
	-- Stage 15: Map 1 Final Boss (Hundred-Eyed Buffalo 2x2)
	[15] = {
		{ enemyId = "boss_m01_buffalo", col = 11, row = 2 },
		{ enemyId = "mob_m01_hound", col = 8, row = 0 },
		{ enemyId = "mob_m01_hound", col = 8, row = 6 },
		{ enemyId = "mob_m01_scorpion", col = 14, row = 4 },
	},
}

local StageData = {}

function StageData.getStage(stageNumber: number): StageDef
	local clamped = math.clamp(stageNumber, 1, 15)
	local sceneKey, zoneNameKey = getZoneForStage(clamped)
	local isBoss = (clamped == 8 or clamped == 15)

	local bossGroundKey: string? = nil
	if clamped == 8 then
		bossGroundKey = "m01b_town_boss_ground"
	elseif clamped == 15 then
		bossGroundKey = "m01c_drought_boss_ground"
	end

	-- Select stages include a Bonus EXP tile on the Hero 7x7 side
	local bonusTiles: { { col: number, row: number } } = {}
	if clamped % 3 == 0 or isBoss then
		table.insert(bonusTiles, { col = 5, row = 3 })
	elseif clamped % 2 == 0 then
		table.insert(bonusTiles, { col = 3, row = 2 })
	end

	return {
		stage = clamped,
		mapIndex = 1,
		sceneKey = sceneKey,
		zoneNameKey = zoneNameKey,
		isBossStage = isBoss,
		bossGroundKey = bossGroundKey,
		enemies = ENCOUNTER_TEMPLATES[clamped] or ENCOUNTER_TEMPLATES[1],
		bonusExpTiles = bonusTiles,
		rewardGold = if isBoss then 12 else 8,
		rewardExp = if isBoss then 60 else (20 + clamped * 4),
	}
end

return StageData
