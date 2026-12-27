--!strict
-- Central Asset Registry (Single Source of Truth for ALL Roblox rbxassetid://).
-- Keys under `Images` match Map01Assets.luau 1:1.
-- Leave `""` while in Wireframe mode; fill `rbxassetid://...` once uploaded to Roblox.

local Types = require(script.Parent.Parent.Types)

type SpriteSheetSpec = Types.SpriteSheetSpec
type AnimClipSpec = Types.AnimClipSpec

local STANDARD_HERO_ANIMS: { [Types.AnimName]: AnimClipSpec } = {
	Idle = { row = 0, startCol = 0, frames = 4, fps = 6, loop = true },
	Walk = { row = 1, startCol = 0, frames = 4, fps = 10, loop = true },
	Attack = { row = 2, startCol = 0, frames = 4, fps = 12, loop = false },
	Burst = { row = 3, startCol = 0, frames = 4, fps = 10, loop = true },
	Ultimate = { row = 4, startCol = 0, frames = 6, fps = 12, loop = false },
	Hit = { row = 5, startCol = 0, frames = 1, fps = 10, loop = false },
	Die = { row = 5, startCol = 1, frames = 3, fps = 8, loop = false },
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
		defaultFacing = "right",
		anchor = Vector2.new(0.5, 1),
		wireframeColor = Color3.fromHex(colorHex),
		wireframeLabel = label,
		animations = STANDARD_HERO_ANIMS,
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
		defaultFacing = "right",
		anchor = Vector2.new(0.5, 1),
		wireframeColor = Color3.fromHex(colorHex),
		wireframeLabel = label,
		animations = STANDARD_HERO_ANIMS,
	}
end

-- Map 1 image IDs (exact 27 keys matching Map01Assets.Sizes)
local Images: { [string]: string } = {
	m01_map_bg = "",
	m01a_forest_battle_edge_back = "",
	m01a_forest_battle_edge_front = "",
	m01a_forest_battle_ground = "",
	m01a_forest_props = "",
	m01a_forest_walk_edge_bottom = "",
	m01a_forest_walk_edge_top = "",
	m01a_forest_walk_ground = "",
	m01b_town_battle_edge_back = "",
	m01b_town_battle_edge_front = "",
	m01b_town_battle_ground = "",
	m01b_town_boss_ground = "",
	m01b_town_props = "",
	m01b_town_walk_edge_bottom = "",
	m01b_town_walk_edge_top = "",
	m01b_town_walk_ground = "",
	m01c_drought_battle_edge_back = "",
	m01c_drought_battle_edge_front = "",
	m01c_drought_battle_ground = "",
	m01c_drought_boss_ground = "",
	m01c_drought_props = "",
	m01c_drought_walk_edge_bottom = "",
	m01c_drought_walk_edge_top = "",
	m01c_drought_walk_ground = "",
	ui_grid_cells = "",
	ui_map_nodes = "",
	ui_map_path = "",
}

-- All 25 Hero Spritesheets (5 Races x 5 Classes)
local Sprites: { [string]: SpriteSheetSpec } = {
	-- Race 1: Human (MVP)
	hero_human_warrior = makeHeroSprite("hero_human_warrior", "#d65a4f", "WAR"),
	hero_human_mage = makeHeroSprite("hero_human_mage", "#6d7be8", "MAG"),
	hero_human_gunner = makeHeroSprite("hero_human_gunner", "#e8a848", "GUN"),
	hero_human_lancer = makeHeroSprite("hero_human_lancer", "#58c4b8", "LAN"),
	hero_human_giant = makeHeroSprite("hero_human_giant", "#a87048", "GNT"),

	-- Race 2 (Placeholder)
	hero_race2_warrior = makeHeroSprite("hero_race2_warrior", "#56b86a", "R2W"),
	hero_race2_mage = makeHeroSprite("hero_race2_mage", "#4ca88c", "R2M"),
	hero_race2_gunner = makeHeroSprite("hero_race2_gunner", "#8cc458", "R2G"),
	hero_race2_lancer = makeHeroSprite("hero_race2_lancer", "#3c8478", "R2L"),
	hero_race2_giant = makeHeroSprite("hero_race2_giant", "#6e8a50", "R2T"),

	-- Race 3 (Placeholder)
	hero_race3_warrior = makeHeroSprite("hero_race3_warrior", "#c46848", "R3W"),
	hero_race3_mage = makeHeroSprite("hero_race3_mage", "#d68448", "R3M"),
	hero_race3_gunner = makeHeroSprite("hero_race3_gunner", "#e8b448", "R3G"),
	hero_race3_lancer = makeHeroSprite("hero_race3_lancer", "#b84c40", "R3L"),
	hero_race3_giant = makeHeroSprite("hero_race3_giant", "#8a4838", "R3T"),

	-- Race 4 (Placeholder)
	hero_race4_warrior = makeHeroSprite("hero_race4_warrior", "#8c5c98", "R4W"),
	hero_race4_mage = makeHeroSprite("hero_race4_mage", "#a868b8", "R4M"),
	hero_race4_gunner = makeHeroSprite("hero_race4_gunner", "#70648a", "R4G"),
	hero_race4_lancer = makeHeroSprite("hero_race4_lancer", "#74c8d8", "R4L"),
	hero_race4_giant = makeHeroSprite("hero_race4_giant", "#5c4c78", "R4T"),

	-- Race 5 (Placeholder)
	hero_race5_warrior = makeHeroSprite("hero_race5_warrior", "#ecc048", "R5W"),
	hero_race5_mage = makeHeroSprite("hero_race5_mage", "#dcc8ac", "R5M"),
	hero_race5_gunner = makeHeroSprite("hero_race5_gunner", "#a87028", "R5G"),
	hero_race5_lancer = makeHeroSprite("hero_race5_lancer", "#9c3440", "R5L"),
	hero_race5_giant = makeHeroSprite("hero_race5_giant", "#36446e", "R5T"),

	-- Map 1 Monsters (32x32) & Bosses (48x48)
	mob_m01_gecko = makeEnemySprite("mob_m01_gecko", "#78a858", "GCK", Vector2.new(32, 32)),
	mob_m01_scorpion = makeEnemySprite("mob_m01_scorpion", "#c07048", "SCP", Vector2.new(32, 32)),
	mob_m01_locust = makeEnemySprite("mob_m01_locust", "#88a448", "LCT", Vector2.new(32, 32)),
	mob_m01_vulture = makeEnemySprite("mob_m01_vulture", "#8c7068", "VLT", Vector2.new(32, 32)),
	mob_m01_snake = makeEnemySprite("mob_m01_snake", "#a48450", "SNK", Vector2.new(32, 32)),
	mob_m01_hound = makeEnemySprite("mob_m01_hound", "#9c5c48", "HND", Vector2.new(32, 32)),
	boss_m01_alpha_scorpion = makeEnemySprite("boss_m01_alpha_scorpion", "#b84438", "B08", Vector2.new(48, 48)),
	boss_m01_buffalo = makeEnemySprite("boss_m01_buffalo", "#663858", "B15", Vector2.new(48, 48)),
}

local AssetRegistry = {
	Images = Images,
	Sprites = Sprites,
}

function AssetRegistry.getImageId(key: string): string
	return Images[key] or ""
end

function AssetRegistry.getSpriteSpec(spriteId: string): SpriteSheetSpec?
	return Sprites[spriteId]
end

function AssetRegistry.getPreloadIds(): { string }
	local ids: { string } = {}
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
	return ids
end

return AssetRegistry
