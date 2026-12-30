--!strict
-- Central Asset Registry (Single Source of Truth for ALL Roblox rbxassetid://).
-- Keys under `Images` match Map01Assets.luau 1:1.
-- Leave `""` while in Wireframe mode; fill `rbxassetid://...` once uploaded to Roblox.

local Types = require(script.Parent.Parent.Types)

type SpriteSheetSpec = Types.SpriteSheetSpec
type AnimClipSpec = Types.AnimClipSpec
type EffectSheetSpec = Types.EffectSheetSpec

local STANDARD_HERO_ANIMS: { [Types.AnimName]: AnimClipSpec } = {
	Idle = { row = 0, startCol = 0, frames = 4, fps = 6, loop = true },
	Walk = { row = 1, startCol = 0, frames = 4, fps = 10, loop = true },
	Attack = { row = 2, startCol = 0, frames = 4, fps = 12, loop = false },
	Burst = { row = 3, startCol = 0, frames = 4, fps = 10, loop = true },
	Ultimate = { row = 4, startCol = 0, frames = 6, fps = 12, loop = false },
	Hit = { row = 5, startCol = 0, frames = 1, fps = 10, loop = false },
	Die = { row = 5, startCol = 1, frames = 3, fps = 8, loop = false },
}

-- Human sheets already use the 6-row layout, but rows 3 (Burst) and 5 (Hit/Die) are not drawn yet.
-- Leaving those clips out makes SpritePlayer fall back to Idle instead of showing empty frames.
local HUMAN_HERO_ANIMS: { [Types.AnimName]: AnimClipSpec } = {
	Idle = STANDARD_HERO_ANIMS.Idle,
	Walk = STANDARD_HERO_ANIMS.Walk,
	Attack = STANDARD_HERO_ANIMS.Attack,
	Ultimate = STANDARD_HERO_ANIMS.Ultimate,
}

local function makeHeroSprite(
	id: string,
	colorHex: string,
	label: string,
	imageId: string?
): SpriteSheetSpec
	return {
		id = id,
		imageId = imageId or "",
		frameSize = Vector2.new(32, 32),
		gridScale = 18 / 32,
		defaultFacing = "right",
		anchor = Vector2.new(0.5, 1),
		wireframeColor = Color3.fromHex(colorHex),
		wireframeLabel = label,
		animations = STANDARD_HERO_ANIMS,
	}
end

-- Battle grid sizes: a normal hero body (28 px) fits one 18 px cell; the tank stays a little larger than a cell
local HERO_GRID_SCALE = 0.64
local TANK_GRID_SCALE = 0.5

-- Final human art: assets/heroes/human/hero_human_{class}.png
local function makeHumanSprite(
	classId: Types.ClassId,
	colorHex: string,
	label: string,
	frameSize: Vector2,
	bodySize: Vector2,
	imageId: string?
): SpriteSheetSpec
	return {
		id = "hero_human_" .. classId,
		imageId = imageId or "",
		frameSize = frameSize,
		bodySize = bodySize,
		gridScale = if classId == "tank" then TANK_GRID_SCALE else HERO_GRID_SCALE,
		defaultFacing = "right",
		anchor = Vector2.new(0.5, 1),
		wireframeColor = Color3.fromHex(colorHex),
		wireframeLabel = label,
		animations = HUMAN_HERO_ANIMS,
	}
end

local function makeEffect(id: string, frameSize: Vector2, frames: number, anchorPx: Vector2, imageId: string?): EffectSheetSpec
	return {
		id = id,
		imageId = imageId or "",
		frameSize = frameSize,
		frames = frames,
		anchorPx = anchorPx,
	}
end

local function makeEnemySprite(
	id: string,
	colorHex: string,
	label: string,
	frameSize: Vector2,
	imageId: string?
): SpriteSheetSpec
	return {
		id = id,
		imageId = imageId or "",
		frameSize = frameSize,
		gridScale = (if frameSize.X > 32 then 36 else 18) / frameSize.X, -- boss 2x2 cells, others 1
		defaultFacing = "right",
		anchor = Vector2.new(0.5, 1),
		wireframeColor = Color3.fromHex(colorHex),
		wireframeLabel = label,
		animations = STANDARD_HERO_ANIMS,
	}
end

-- Map 1 monster sheets: rows 3 (Burst) and 5 (Hit/Die) are not drawn; only Tani and Krahang have row 4 (Ultimate)
local MONSTER_ANIMS: { [Types.AnimName]: AnimClipSpec } = {
	Idle = STANDARD_HERO_ANIMS.Idle,
	Walk = STANDARD_HERO_ANIMS.Walk,
	Attack = STANDARD_HERO_ANIMS.Attack,
}

-- Final monster art: assets/monsters/map01/mob_m01_{name}.png
local function makeMonsterSprite(
	name: string,
	colorHex: string,
	label: string,
	bodySize: Vector2,
	gridScale: number,
	hasUltimate: boolean,
	imageId: string?
): SpriteSheetSpec
	return {
		id = "mob_m01_" .. name,
		imageId = imageId or "",
		frameSize = Vector2.new(96, 72),
		bodySize = bodySize,
		gridScale = gridScale,
		defaultFacing = "right",
		anchor = Vector2.new(0.5, 1),
		wireframeColor = Color3.fromHex(colorHex),
		wireframeLabel = label,
		animations = if hasUltimate then HUMAN_HERO_ANIMS else MONSTER_ANIMS,
	}
end

-- Map 1 image IDs (exact 27 keys matching Map01Assets.Sizes)
local Images: { [string]: string } = {
	m01_map_bg = "rbxassetid://122243500631449",
	m01a_forest_battle_edge_back = "rbxassetid://97350350537223",
	m01a_forest_battle_edge_front = "rbxassetid://76516617621231",
	m01a_forest_battle_ground = "rbxassetid://88251812803619",
	m01a_forest_props = "rbxassetid://74668346485837",
	m01a_forest_walk_edge_bottom = "rbxassetid://96276039951845",
	m01a_forest_walk_edge_top = "rbxassetid://136075231632930",
	m01a_forest_walk_ground = "rbxassetid://122505634506654",
	m01b_town_battle_edge_back = "rbxassetid://131654125203694",
	m01b_town_battle_edge_front = "rbxassetid://92132885209922",
	m01b_town_battle_ground = "rbxassetid://124569932977480",
	m01b_town_boss_ground = "rbxassetid://93428478971477",
	m01b_town_props = "rbxassetid://139808058030952",
	m01b_town_walk_edge_bottom = "rbxassetid://95413641458574",
	m01b_town_walk_edge_top = "rbxassetid://119418659632605",
	m01b_town_walk_ground = "rbxassetid://121159266062335",
	m01c_drought_battle_edge_back = "rbxassetid://123877817178643",
	m01c_drought_battle_edge_front = "rbxassetid://73480694986165",
	m01c_drought_battle_ground = "rbxassetid://131444517424529",
	m01c_drought_boss_ground = "rbxassetid://136408988979249",
	m01c_drought_props = "rbxassetid://86277598561071",
	m01c_drought_walk_edge_bottom = "rbxassetid://86316963891927",
	m01c_drought_walk_edge_top = "rbxassetid://134511477101629",
	m01c_drought_walk_ground = "rbxassetid://138744868008960",
	ui_grid_cells = "rbxassetid://84816708877430",
	ui_map_nodes = "rbxassetid://83208310669778",
	ui_map_path = "rbxassetid://73891825613105",
}

-- UI sheets in assets/ui; UiSheet.luau says where each frame, icon and skill book sits
local UiImages: { [string]: string } = {
	ui_kit = "rbxassetid://136251917653104",
	ui_icons = "rbxassetid://107022631436550",
	ui_skills = "rbxassetid://128469887786680",
	ui_paper = "rbxassetid://139494719326196",
}

-- All 25 Hero Spritesheets (5 Races x 5 Classes)
local Sprites: { [string]: SpriteSheetSpec } = {
	-- Race 1: Human (MVP)
	hero_human_sword = makeHumanSprite("sword", "#d65a4f", "SWD", Vector2.new(80, 56), Vector2.new(30, 26), "rbxassetid://71562023450773"),
	hero_human_gunner = makeHumanSprite("gunner", "#e8a848", "GUN", Vector2.new(80, 56), Vector2.new(28, 28), "rbxassetid://110185650496951"),
	hero_human_mage = makeHumanSprite("mage", "#6d7be8", "MAG", Vector2.new(80, 56), Vector2.new(28, 28), "rbxassetid://116702426177989"),
	hero_human_assassin = makeHumanSprite("assassin", "#58c4b8", "ASN", Vector2.new(80, 56), Vector2.new(28, 26), "rbxassetid://82764137311192"),
	hero_human_tank = makeHumanSprite("tank", "#a87048", "TNK", Vector2.new(128, 72), Vector2.new(44, 42), "rbxassetid://124749135858951"),

	-- Race 2 (Placeholder)
	hero_race2_sword = makeHeroSprite("hero_race2_sword", "#56b86a", "R2S"),
	hero_race2_mage = makeHeroSprite("hero_race2_mage", "#4ca88c", "R2M"),
	hero_race2_gunner = makeHeroSprite("hero_race2_gunner", "#8cc458", "R2G"),
	hero_race2_assassin = makeHeroSprite("hero_race2_assassin", "#3c8478", "R2A"),
	hero_race2_tank = makeHeroSprite("hero_race2_tank", "#6e8a50", "R2T"),

	-- Race 3 (Placeholder)
	hero_race3_sword = makeHeroSprite("hero_race3_sword", "#c46848", "R3S"),
	hero_race3_mage = makeHeroSprite("hero_race3_mage", "#d68448", "R3M"),
	hero_race3_gunner = makeHeroSprite("hero_race3_gunner", "#e8b448", "R3G"),
	hero_race3_assassin = makeHeroSprite("hero_race3_assassin", "#b84c40", "R3A"),
	hero_race3_tank = makeHeroSprite("hero_race3_tank", "#8a4838", "R3T"),

	-- Race 4 (Placeholder)
	hero_race4_sword = makeHeroSprite("hero_race4_sword", "#8c5c98", "R4S"),
	hero_race4_mage = makeHeroSprite("hero_race4_mage", "#a868b8", "R4M"),
	hero_race4_gunner = makeHeroSprite("hero_race4_gunner", "#70648a", "R4G"),
	hero_race4_assassin = makeHeroSprite("hero_race4_assassin", "#74c8d8", "R4A"),
	hero_race4_tank = makeHeroSprite("hero_race4_tank", "#5c4c78", "R4T"),

	-- Race 5 (Placeholder)
	hero_race5_sword = makeHeroSprite("hero_race5_sword", "#ecc048", "R5S"),
	hero_race5_mage = makeHeroSprite("hero_race5_mage", "#dcc8ac", "R5M"),
	hero_race5_gunner = makeHeroSprite("hero_race5_gunner", "#a87028", "R5G"),
	hero_race5_assassin = makeHeroSprite("hero_race5_assassin", "#9c3440", "R5A"),
	hero_race5_tank = makeHeroSprite("hero_race5_tank", "#36446e", "R5T"),

	-- Map 1 Monsters (96x72) & Bosses (48x48 placeholders)
	mob_m01_monkey = makeMonsterSprite("monkey", "#8c705c", "MNK", Vector2.new(44, 30), 0.5, false, "rbxassetid://100219245917448"),
	mob_m01_tani = makeMonsterSprite("tani", "#4c9850", "TNI", Vector2.new(51, 41), 0.43, true, "rbxassetid://127103353380002"),
	mob_m01_pigeon = makeMonsterSprite("pigeon", "#94a4c0", "PGN", Vector2.new(43, 38), 0.43, false, "rbxassetid://74261063952288"),
	mob_m01_mosquito = makeMonsterSprite("mosquito", "#a83048", "MSQ", Vector2.new(39, 37), 0.5, false, "rbxassetid://80825181550287"),
	mob_m01_krahang = makeMonsterSprite("krahang", "#cc8c60", "KRH", Vector2.new(58, 41), 0.43, true, "rbxassetid://121940511066681"),
	boss_m01_alpha_scorpion = makeEnemySprite("boss_m01_alpha_scorpion", "#b84438", "B08", Vector2.new(48, 48)),
	boss_m01_buffalo = makeEnemySprite("boss_m01_buffalo", "#663858", "B15", Vector2.new(48, 48)),
}

-- Attack and ultimate effects (assets/heroes/human/fx_human_*.png); attach points are in docs/HEROES_HUMAN.md
local Effects: { [string]: EffectSheetSpec } = {
	fx_human_gunner_bullet = makeEffect("fx_human_gunner_bullet", Vector2.new(16, 8), 1, Vector2.new(8, 4), "rbxassetid://128880898270591"),
	fx_human_gunner_ult_beam = makeEffect("fx_human_gunner_ult_beam", Vector2.new(132, 56), 6, Vector2.new(0, 28), "rbxassetid://139140060107232"),
	fx_human_gunner_ult_hawk = makeEffect("fx_human_gunner_ult_hawk", Vector2.new(112, 112), 4, Vector2.new(108, 58), "rbxassetid://87983467706550"),
	fx_human_gunner_ult_hit = makeEffect("fx_human_gunner_ult_hit", Vector2.new(128, 160), 7, Vector2.new(64, 104), "rbxassetid://136514494038578"),
	fx_human_mage_orb = makeEffect("fx_human_mage_orb", Vector2.new(16, 16), 1, Vector2.new(8, 8), "rbxassetid://139779638808334"),
	fx_human_mage_ult_skyfall = makeEffect("fx_human_mage_ult_skyfall", Vector2.new(144, 176), 7, Vector2.new(72, 140), "rbxassetid://74827613545705"),
	fx_human_sword_ult_greatsword = makeEffect("fx_human_sword_ult_greatsword", Vector2.new(128, 192), 8, Vector2.new(64, 152), "rbxassetid://106044040248793"),
	fx_human_assassin_ult_shadows = makeEffect("fx_human_assassin_ult_shadows", Vector2.new(144, 144), 7, Vector2.new(72, 112), "rbxassetid://136566380509787"),
	fx_human_tank_ult_greathammer = makeEffect("fx_human_tank_ult_greathammer", Vector2.new(144, 176), 7, Vector2.new(72, 128), "rbxassetid://96677016906854"),
	fx_human_tank_ult_quake = makeEffect("fx_human_tank_ult_quake", Vector2.new(48, 88), 6, Vector2.new(24, 76), "rbxassetid://103932707984433"),

	-- Map 1 monsters (assets/monsters/map01/fx_mob_m01_*.png); attach points are in docs/MONSTERS_MAP01.md
	fx_mob_m01_monkey_bullet = makeEffect("fx_mob_m01_monkey_bullet", Vector2.new(16, 8), 1, Vector2.new(8, 4), "rbxassetid://84274529591270"),
	fx_mob_m01_monkey_hit = makeEffect("fx_mob_m01_monkey_hit", Vector2.new(32, 32), 4, Vector2.new(16, 16), "rbxassetid://119151739728016"),
	fx_mob_m01_tani_hit = makeEffect("fx_mob_m01_tani_hit", Vector2.new(48, 48), 5, Vector2.new(24, 26), "rbxassetid://105672633277601"),
	fx_mob_m01_pigeon_hit = makeEffect("fx_mob_m01_pigeon_hit", Vector2.new(40, 40), 4, Vector2.new(20, 21), "rbxassetid://136888477344814"),
	fx_mob_m01_mosquito_hit = makeEffect("fx_mob_m01_mosquito_hit", Vector2.new(40, 40), 4, Vector2.new(24, 22), "rbxassetid://124124390312214"),
	fx_mob_m01_krahang_gust = makeEffect("fx_mob_m01_krahang_gust", Vector2.new(32, 32), 4, Vector2.new(16, 16), "rbxassetid://92068348076611"),
	fx_mob_m01_krahang_hit = makeEffect("fx_mob_m01_krahang_hit", Vector2.new(40, 40), 4, Vector2.new(20, 20), "rbxassetid://110975951746471"),
	fx_mob_m01_tani_ult_tree = makeEffect("fx_mob_m01_tani_ult_tree", Vector2.new(144, 176), 7, Vector2.new(72, 140), "rbxassetid://98338565553022"),
	fx_mob_m01_tani_ult_leaf = makeEffect("fx_mob_m01_tani_ult_leaf", Vector2.new(48, 88), 6, Vector2.new(24, 76), "rbxassetid://136897757734103"),
	fx_mob_m01_krahang_ult_tray = makeEffect("fx_mob_m01_krahang_ult_tray", Vector2.new(64, 64), 4, Vector2.new(32, 32), "rbxassetid://106805811928588"),
	fx_mob_m01_krahang_ult_storm = makeEffect("fx_mob_m01_krahang_ult_storm", Vector2.new(144, 176), 7, Vector2.new(72, 140), "rbxassetid://112146404810399"),
}

local AssetRegistry = {
	Images = Images,
	UiImages = UiImages,
	Sprites = Sprites,
	Effects = Effects,
}

function AssetRegistry.getImageId(key: string): string
	return Images[key] or UiImages[key] or ""
end

function AssetRegistry.getSpriteSpec(spriteId: string): SpriteSheetSpec?
	return Sprites[spriteId]
end

-- Size in art pixels of the drawn character, without the empty room kept for weapon swings
function AssetRegistry.getBodySize(spriteId: string): Vector2
	local spec = Sprites[spriteId]
	if not spec then
		return Vector2.new(32, 32)
	end
	return spec.bodySize or spec.frameSize
end

function AssetRegistry.getEffectSpec(effectId: string): EffectSheetSpec?
	return Effects[effectId]
end

function AssetRegistry.getPreloadIds(): { string }
	local ids: { string } = {}
	for _, id in pairs(UiImages) do
		if id ~= "" then
			table.insert(ids, id)
		end
	end
	for _, id in pairs(Images) do
		if id ~= "" then
			table.insert(ids, id)
		end
	end
	for _, spec in pairs(Sprites) do
		if spec.imageId ~= "" then
			table.insert(ids, spec.imageId)
		end
	end
	for _, spec in pairs(Effects) do
		if spec.imageId ~= "" then
			table.insert(ids, spec.imageId)
		end
	end
	return ids
end

return AssetRegistry
