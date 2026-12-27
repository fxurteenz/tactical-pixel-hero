--!strict
-- Map 1 Enemy Catalog (6 normal monsters + 2 bosses) aligned with docs/MoodBoard.md & สรุประบบเกม.md.

local Types = require(script.Parent.Parent.Types)

type EnemyDef = Types.EnemyDef

local ENEMIES: { EnemyDef } = {
	{
		id = "mob_m01_gecko",
		nameKey = "enemy_gecko_name",
		descKey = "enemy_gecko_desc",
		spriteId = "mob_m01_gecko",
		isBoss = false,
		gridSpan = 1,
		maxHp = 75,
		atk = 12,
		attackInterval = 1.2,
		moveSpeed = 1.4,
		range = 1,
	},
	{
		id = "mob_m01_scorpion",
		nameKey = "enemy_scorpion_name",
		descKey = "enemy_scorpion_desc",
		spriteId = "mob_m01_scorpion",
		isBoss = false,
		gridSpan = 1,
		maxHp = 60,
		atk = 14,
		attackInterval = 1.2,
		moveSpeed = 1.4,
		range = 4,
	},
	{
		id = "mob_m01_locust",
		nameKey = "enemy_locust_name",
		descKey = "enemy_locust_desc",
		spriteId = "mob_m01_locust",
		isBoss = false,
		gridSpan = 1,
		maxHp = 65,
		atk = 13,
		attackInterval = 1.2,
		moveSpeed = 1.4,
		range = 1,
	},
	{
		id = "mob_m01_vulture",
		nameKey = "enemy_vulture_name",
		descKey = "enemy_vulture_desc",
		spriteId = "mob_m01_vulture",
		isBoss = false,
		gridSpan = 1,
		maxHp = 85,
		atk = 15,
		attackInterval = 1.2,
		moveSpeed = 1.4,
		range = 2,
	},
	{
		id = "mob_m01_snake",
		nameKey = "enemy_snake_name",
		descKey = "enemy_snake_desc",
		spriteId = "mob_m01_snake",
		isBoss = false,
		gridSpan = 1,
		maxHp = 90,
		atk = 16,
		attackInterval = 1.2,
		moveSpeed = 1.4,
		range = 2,
	},
	{
		id = "mob_m01_hound",
		nameKey = "enemy_hound_name",
		descKey = "enemy_hound_desc",
		spriteId = "mob_m01_hound",
		isBoss = false,
		gridSpan = 1,
		maxHp = 105,
		atk = 17,
		attackInterval = 1.2,
		moveSpeed = 1.4,
		range = 1,
	},
	{
		id = "boss_m01_alpha_scorpion",
		nameKey = "boss_m01_d8_name",
		descKey = "boss_m01_d8_desc",
		spriteId = "boss_m01_alpha_scorpion",
		isBoss = true,
		gridSpan = 2,
		maxHp = 340,
		atk = 24,
		attackInterval = 1.2,
		moveSpeed = 1.4,
		range = 2,
	},
	{
		id = "boss_m01_buffalo",
		nameKey = "boss_m01_d15_name",
		descKey = "boss_m01_d15_desc",
		spriteId = "boss_m01_buffalo",
		isBoss = true,
		gridSpan = 2,
		maxHp = 520,
		atk = 30,
		attackInterval = 1.2,
		moveSpeed = 1.4,
		range = 1,
	},
}

local ById: { [string]: EnemyDef } = {}
for _, enemy in ipairs(ENEMIES) do
	ById[enemy.id] = enemy
end

return {
	ById = ById,
	All = ENEMIES,
}
