--!strict
-- How each attack and ultimate looks in the fight replay: hit moments, projectiles, effects, and ultimate timelines.
-- Damage numbers live in HeroData/EnemyData; frame sizes and image IDs live in AssetRegistry.
-- Frame notes are in docs/HEROES_HUMAN.md and docs/MONSTERS_MAP01.md.

-- "target" = feet of the target, "arc" = every tile a wide swing hits, "around" = the 8 tiles around the target,
-- "beam" = from the muzzle to the target, "fly" = travels from the muzzle to the target
export type UltEffectPlace = "target" | "arc" | "around" | "beam" | "fly"

export type UltEffect = { id: string, place: UltEffectPlace, scale: number }

export type UltStep = {
	frame: number, -- 0-based column in the Ultimate row
	ms: number,
	dim: number, -- darkness of the field, 0..1
	shake: number?, -- art pixels
	hit: number?, -- share of the damage that lands when this step starts; the shares add up to 1
	fx: { [string]: number }?, -- effect key -> 0-based effect frame
}

export type AttackVfx = {
	hitFrames: { number }, -- Attack frames (from 1) where the hit or shot happens; several = damage split evenly
	muzzle: Vector2?, -- art pixels from the feet, facing right
	projectile: { id: string, speed: number, scale: number }?, -- speed in stage pixels per second
	hitEffect: { id: string, scale: number }?,
	ult: { effects: { [string]: UltEffect }, steps: { UltStep } }?,
}

local BySprite: { [string]: AttackVfx } = {
	hero_human_sword = {
		hitFrames = { 3 },
		ult = {
			effects = {
				greatsword = { id = "fx_human_sword_ult_greatsword", place = "target" :: UltEffectPlace, scale = 0.62 },
			},
			steps = {
				{ frame = 0, ms = 120, dim = 0.35 },
				{ frame = 1, ms = 120, dim = 0.5 },
				{ frame = 2, ms = 150, dim = 0.55, fx = { greatsword = 0 } },
				{ frame = 2, ms = 90, dim = 0.55, fx = { greatsword = 1 } },
				{ frame = 3, ms = 60, dim = 0.2, hit = 1, fx = { greatsword = 2 } },
				{ frame = 3, ms = 170, dim = 0.55, shake = 5, fx = { greatsword = 2 } },
				{ frame = 4, ms = 90, dim = 0.55, shake = 4, fx = { greatsword = 3 } },
				{ frame = 4, ms = 90, dim = 0.5, shake = 3, fx = { greatsword = 4 } },
				{ frame = 5, ms = 100, dim = 0.35, shake = 1, fx = { greatsword = 5 } },
				{ frame = 5, ms = 100, dim = 0.2, fx = { greatsword = 6 } },
				{ frame = 5, ms = 110, dim = 0.1, fx = { greatsword = 7 } },
			},
		},
	},
	hero_human_gunner = {
		hitFrames = { 2 },
		muzzle = Vector2.new(18, -10),
		projectile = { id = "fx_human_gunner_bullet", speed = 320, scale = 0.64 },
		ult = {
			effects = {
				beam = { id = "fx_human_gunner_ult_beam", place = "beam" :: UltEffectPlace, scale = 0.62 },
				hawk = { id = "fx_human_gunner_ult_hawk", place = "fly" :: UltEffectPlace, scale = 0.62 },
				hit = { id = "fx_human_gunner_ult_hit", place = "target" :: UltEffectPlace, scale = 0.62 },
			},
			steps = {
				{ frame = 0, ms = 120, dim = 0.35 },
				{ frame = 1, ms = 130, dim = 0.5 },
				{ frame = 2, ms = 220, dim = 0.55, shake = 1 },
				{ frame = 3, ms = 60, dim = 0.55, shake = 2, fx = { beam = 0 } },
				{ frame = 3, ms = 80, dim = 0.55, shake = 3, fx = { beam = 1, hawk = 0 } },
				{ frame = 3, ms = 70, dim = 0.55, shake = 3, fx = { beam = 2, hawk = 1 } },
				{ frame = 3, ms = 50, dim = 0.2, hit = 1, fx = { beam = 2, hit = 0 } },
				{ frame = 3, ms = 160, dim = 0.55, shake = 5, fx = { beam = 1, hit = 1 } },
				{ frame = 4, ms = 90, dim = 0.55, shake = 4, fx = { beam = 3, hit = 2 } },
				{ frame = 4, ms = 90, dim = 0.5, shake = 3, fx = { beam = 4, hit = 3 } },
				{ frame = 5, ms = 100, dim = 0.35, shake = 1, fx = { beam = 5, hit = 4 } },
				{ frame = 5, ms = 100, dim = 0.2, fx = { hit = 5 } },
				{ frame = 5, ms = 110, dim = 0.1, fx = { hit = 6 } },
			},
		},
	},
	hero_human_mage = {
		hitFrames = { 3 },
		muzzle = Vector2.new(22, -18),
		projectile = { id = "fx_human_mage_orb", speed = 170, scale = 0.64 },
		ult = {
			effects = {
				skyfall = { id = "fx_human_mage_ult_skyfall", place = "target" :: UltEffectPlace, scale = 0.62 },
			},
			steps = {
				{ frame = 0, ms = 120, dim = 0.35 },
				{ frame = 1, ms = 150, dim = 0.5, fx = { skyfall = 0 } },
				{ frame = 2, ms = 130, dim = 0.55, fx = { skyfall = 0 } },
				{ frame = 2, ms = 170, dim = 0.55, shake = 2, fx = { skyfall = 1 } },
				{ frame = 3, ms = 60, dim = 0.2, hit = 1, fx = { skyfall = 2 } },
				{ frame = 3, ms = 170, dim = 0.55, shake = 6, fx = { skyfall = 2 } },
				{ frame = 3, ms = 100, dim = 0.55, shake = 5, fx = { skyfall = 3 } },
				{ frame = 4, ms = 100, dim = 0.55, shake = 3, fx = { skyfall = 4 } },
				{ frame = 4, ms = 100, dim = 0.4, shake = 1, fx = { skyfall = 5 } },
				{ frame = 5, ms = 130, dim = 0.2, fx = { skyfall = 6 } },
			},
		},
	},
	hero_human_assassin = {
		hitFrames = { 2, 3 },
		ult = {
			effects = {
				shadows = { id = "fx_human_assassin_ult_shadows", place = "target" :: UltEffectPlace, scale = 0.62 },
			},
			steps = {
				{ frame = 0, ms = 140, dim = 0.4 },
				{ frame = 1, ms = 110, dim = 0.55, fx = { shadows = 0 } },
				{ frame = 2, ms = 80, dim = 0.55, shake = 2, hit = 0.25, fx = { shadows = 1 } },
				{ frame = 3, ms = 80, dim = 0.55, shake = 2, hit = 0.25, fx = { shadows = 2 } },
				{ frame = 3, ms = 90, dim = 0.55, fx = { shadows = 2 } },
				{ frame = 4, ms = 60, dim = 0.2, hit = 0.5, fx = { shadows = 3 } },
				{ frame = 4, ms = 190, dim = 0.55, shake = 5, fx = { shadows = 3 } },
				{ frame = 4, ms = 90, dim = 0.55, shake = 4, fx = { shadows = 4 } },
				{ frame = 5, ms = 100, dim = 0.45, shake = 2, fx = { shadows = 5 } },
				{ frame = 5, ms = 120, dim = 0.2, fx = { shadows = 6 } },
			},
		},
	},
	hero_human_tank = {
		hitFrames = { 3 },
		ult = {
			effects = {
				greathammer = { id = "fx_human_tank_ult_greathammer", place = "target" :: UltEffectPlace, scale = 0.62 },
				quake = { id = "fx_human_tank_ult_quake", place = "arc" :: UltEffectPlace, scale = 0.5 },
			},
			steps = {
				{ frame = 0, ms = 130, dim = 0.35 },
				{ frame = 1, ms = 140, dim = 0.5, shake = 1 },
				{ frame = 2, ms = 140, dim = 0.55, fx = { greathammer = 0 } },
				{ frame = 2, ms = 80, dim = 0.55, shake = 1, fx = { greathammer = 1 } },
				{ frame = 3, ms = 60, dim = 0.2, hit = 1, fx = { greathammer = 2 } },
				{ frame = 3, ms = 190, dim = 0.55, shake = 7, fx = { greathammer = 2 } },
				{ frame = 4, ms = 100, dim = 0.55, shake = 6, fx = { greathammer = 3 } },
				{ frame = 4, ms = 80, dim = 0.55, shake = 4, fx = { greathammer = 4, quake = 0 } },
				{ frame = 4, ms = 90, dim = 0.55, shake = 6, fx = { greathammer = 5, quake = 1 } },
				{ frame = 5, ms = 100, dim = 0.55, shake = 5, fx = { greathammer = 6, quake = 2 } },
				{ frame = 5, ms = 100, dim = 0.4, shake = 3, fx = { quake = 3 } },
				{ frame = 5, ms = 100, dim = 0.25, shake = 1, fx = { quake = 4 } },
				{ frame = 5, ms = 110, dim = 0.1, fx = { quake = 5 } },
			},
		},
	},
	mob_m01_monkey = {
		hitFrames = { 2 },
		muzzle = Vector2.new(22, -13),
		projectile = { id = "fx_mob_m01_monkey_bullet", speed = 260, scale = 0.55 },
		hitEffect = { id = "fx_mob_m01_monkey_hit", scale = 0.5 },
	},
	mob_m01_pigeon = {
		hitFrames = { 2 },
		hitEffect = { id = "fx_mob_m01_pigeon_hit", scale = 0.5 },
	},
	mob_m01_mosquito = {
		hitFrames = { 2 },
		hitEffect = { id = "fx_mob_m01_mosquito_hit", scale = 0.5 },
	},
	mob_m01_krahang = {
		hitFrames = { 2 },
		muzzle = Vector2.new(22, -18),
		projectile = { id = "fx_mob_m01_krahang_gust", speed = 130, scale = 0.5 },
		hitEffect = { id = "fx_mob_m01_krahang_hit", scale = 0.5 },
		ult = {
			effects = {
				tray = { id = "fx_mob_m01_krahang_ult_tray", place = "fly" :: UltEffectPlace, scale = 0.5 },
				storm = { id = "fx_mob_m01_krahang_ult_storm", place = "target" :: UltEffectPlace, scale = 0.62 },
			},
			steps = {
				{ frame = 0, ms = 130, dim = 0.35 },
				{ frame = 1, ms = 130, dim = 0.5 },
				{ frame = 2, ms = 190, dim = 0.55, fx = { storm = 0 } },
				{ frame = 3, ms = 70, dim = 0.55, shake = 1, fx = { tray = 0, storm = 0 } },
				{ frame = 3, ms = 70, dim = 0.55, shake = 2, fx = { tray = 1, storm = 1 } },
				{ frame = 3, ms = 70, dim = 0.55, shake = 3, fx = { tray = 2, storm = 1 } },
				{ frame = 4, ms = 60, dim = 0.2, hit = 1, fx = { storm = 2 } },
				{ frame = 4, ms = 180, dim = 0.55, shake = 6, fx = { storm = 2 } },
				{ frame = 4, ms = 120, dim = 0.55, shake = 6, fx = { storm = 3 } },
				{ frame = 4, ms = 100, dim = 0.55, shake = 5, fx = { storm = 4 } },
				{ frame = 4, ms = 90, dim = 0.55, shake = 5, fx = { storm = 3 } },
				{ frame = 4, ms = 100, dim = 0.55, shake = 4, fx = { storm = 4 } },
				{ frame = 5, ms = 110, dim = 0.35, shake = 2, fx = { storm = 5 } },
				{ frame = 5, ms = 120, dim = 0.15, fx = { storm = 6 } },
			},
		},
	},
	mob_m01_tani = {
		hitFrames = { 2 },
		hitEffect = { id = "fx_mob_m01_tani_hit", scale = 0.5 },
		ult = {
			effects = {
				tree = { id = "fx_mob_m01_tani_ult_tree", place = "target" :: UltEffectPlace, scale = 0.62 },
				leaf = { id = "fx_mob_m01_tani_ult_leaf", place = "around" :: UltEffectPlace, scale = 0.42 },
			},
			steps = {
				{ frame = 0, ms = 130, dim = 0.35 },
				{ frame = 1, ms = 130, dim = 0.5 },
				{ frame = 2, ms = 170, dim = 0.55, fx = { tree = 0 } },
				{ frame = 2, ms = 190, dim = 0.55, shake = 1, fx = { tree = 1 } },
				{ frame = 3, ms = 60, dim = 0.2, hit = 1, fx = { tree = 2 } },
				{ frame = 3, ms = 180, dim = 0.55, shake = 6, fx = { tree = 2, leaf = 0 } },
				{ frame = 4, ms = 110, dim = 0.55, shake = 6, fx = { tree = 3, leaf = 1 } },
				{ frame = 4, ms = 90, dim = 0.55, shake = 4, fx = { tree = 3, leaf = 2 } },
				{ frame = 4, ms = 110, dim = 0.5, shake = 3, fx = { tree = 4, leaf = 3 } },
				{ frame = 5, ms = 110, dim = 0.35, shake = 1, fx = { tree = 5, leaf = 4 } },
				{ frame = 5, ms = 120, dim = 0.15, fx = { tree = 6, leaf = 5 } },
			},
		},
	},
}

-- Used by sprites without their own entry (placeholder races and bosses)
local DEFAULT: AttackVfx = {
	hitFrames = { 2 },
}

local CombatVfxData = {}

function CombatVfxData.get(spriteId: string): AttackVfx
	return BySprite[spriteId] or DEFAULT
end

return table.freeze(CombatVfxData)
