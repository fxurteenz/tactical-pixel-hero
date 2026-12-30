--!strict
-- Map 1 Enemy Catalog (5 normal monsters + 2 bosses). Monster numbers come from fight simulation
-- against the human heroes; art, effects and balance notes are in docs/MONSTERS_MAP01.md.

local Types = require(script.Parent.Parent.Types)

type EnemyDef = Types.EnemyDef

local ENEMIES: { EnemyDef } = {
	{
		id = "mob_m01_monkey",
		nameKey = "enemy_monkey_name",
		descKey = "enemy_monkey_desc",
		spriteId = "mob_m01_monkey",
		isBoss = false,
		gridSpan = 1,
		maxHp = 100,
		atk = 10,
		attackInterval = 0.9,
		moveSpeed = 1.2,
		range = 4,
	},
	{
		id = "mob_m01_tani",
		nameKey = "enemy_tani_name",
		descKey = "enemy_tani_desc",
		spriteId = "mob_m01_tani",
		isBoss = false,
		gridSpan = 1,
		maxHp = 220,
		atk = 12,
		attackInterval = 1.5,
		moveSpeed = 1.5,
		range = 1,
		ultStacks = 2,
		ult = { damageMult = 1.8, splashMult = 0.9 },
	},
	{
		id = "mob_m01_pigeon",
		nameKey = "enemy_pigeon_name",
		descKey = "enemy_pigeon_desc",
		spriteId = "mob_m01_pigeon",
		isBoss = false,
		gridSpan = 1,
		maxHp = 160,
		atk = 20,
		attackInterval = 1.9,
		moveSpeed = 1.3,
		range = 1,
	},
	{
		id = "mob_m01_mosquito",
		nameKey = "enemy_mosquito_name",
		descKey = "enemy_mosquito_desc",
		spriteId = "mob_m01_mosquito",
		isBoss = false,
		gridSpan = 1,
		maxHp = 110,
		atk = 11,
		attackInterval = 0.6,
		moveSpeed = 2.0,
		range = 1,
	},
	{
		id = "mob_m01_krahang",
		nameKey = "enemy_krahang_name",
		descKey = "enemy_krahang_desc",
		spriteId = "mob_m01_krahang",
		isBoss = false,
		gridSpan = 1,
		maxHp = 190,
		atk = 10,
		attackInterval = 1.2,
		moveSpeed = 1.6,
		range = 2,
		ultStacks = 3,
		ult = { damageMult = 2.2, splashMult = 0 },
	},
	-- Bosses are still the first drafts: names, numbers and art are not designed yet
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
