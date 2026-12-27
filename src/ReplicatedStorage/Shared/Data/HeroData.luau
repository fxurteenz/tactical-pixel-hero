--!strict
-- Full 25-Hero Catalog (5 Races x 5 Classes) matching docs/สรุประบบเกม/สรุประบบเกม.md.
-- Human race (4 free starters + Giant at 200 Permanent Gold) is MVP; Races 2-5 are structured placeholders.

local Types = require(script.Parent.Parent.Types)
local EconomyConfig = require(script.Parent.Parent.Config.EconomyConfig)

type RaceId = Types.RaceId
type ClassId = Types.ClassId
type HeroDef = Types.HeroDef
type GridOffset = Types.GridOffset
type HeroBaseStats = Types.HeroBaseStats

local RACES: { RaceId } = { "human", "race_2", "race_3", "race_4", "race_5" }
local CLASSES: { ClassId } = { "warrior", "mage", "gunner", "lancer", "giant" }

local CLASS_BASE_STATS: { [ClassId]: HeroBaseStats } = {
	warrior = {
		maxHp = 130,
		atk = 18,
		attackInterval = 1.0,
		moveSpeed = 1.6,
		range = 1,
		ultStacks = 5,
		supplyCost = EconomyConfig.DefaultHeroSupplyCost,
	},
	mage = {
		maxHp = 80,
		atk = 22,
		attackInterval = 1.25,
		moveSpeed = 1.4,
		range = 3,
		ultStacks = 4,
		supplyCost = EconomyConfig.DefaultHeroSupplyCost,
	},
	gunner = {
		maxHp = 90,
		atk = 19,
		attackInterval = 1.1,
		moveSpeed = 1.5,
		range = 5,
		ultStacks = 5,
		supplyCost = EconomyConfig.DefaultHeroSupplyCost,
	},
	lancer = {
		maxHp = 110,
		atk = 17,
		attackInterval = 1.05,
		moveSpeed = 1.6,
		range = 2,
		ultStacks = 5,
		supplyCost = EconomyConfig.DefaultHeroSupplyCost,
	},
	giant = {
		maxHp = 180,
		atk = 20,
		attackInterval = 1.5,
		moveSpeed = 1.2,
		range = 1,
		ultStacks = 4,
		supplyCost = EconomyConfig.DefaultHeroSupplyCost,
	},
}

-- Mini pattern grid offsets relative to Hero at (col=1, row=1) in a 7x3 preview grid
local CLASS_PATTERNS: { [ClassId]: { GridOffset } } = {
	warrior = {
		{ dx = 1, dy = 0, isPrimary = true },
	},
	giant = {
		{ dx = 1, dy = -1, isPrimary = true },
		{ dx = 1, dy = 0, isPrimary = true },
		{ dx = 1, dy = 1, isPrimary = true },
	},
	lancer = {
		{ dx = 1, dy = 0, isPrimary = true },
		{ dx = 2, dy = 0, isPrimary = true },
	},
	mage = {
		{ dx = 3, dy = 0, isPrimary = true },
		{ dx = 2, dy = 0, isPrimary = false },
		{ dx = 4, dy = 0, isPrimary = false },
		{ dx = 3, dy = -1, isPrimary = false },
		{ dx = 3, dy = 1, isPrimary = false },
	},
	gunner = {
		{ dx = 1, dy = 0, isPrimary = false },
		{ dx = 2, dy = 0, isPrimary = false },
		{ dx = 3, dy = 0, isPrimary = false },
		{ dx = 4, dy = 0, isPrimary = false },
		{ dx = 5, dy = 0, isPrimary = true },
	},
}

local RACE_SPRITE_PREFIX: { [RaceId]: string } = {
	human = "human",
	race_2 = "race2",
	race_3 = "race3",
	race_4 = "race4",
	race_5 = "race5",
}

local ById: { [string]: HeroDef } = {}
local ByRace: { [RaceId]: { HeroDef } } = {
	human = {},
	race_2 = {},
	race_3 = {},
	race_4 = {},
	race_5 = {},
}
local AllList: { HeroDef } = {}

for _, raceId in ipairs(RACES) do
	local isHuman = raceId == "human"
	for _, classId in ipairs(CLASSES) do
		local id = raceId .. "_" .. classId
		local isStarterFree = isHuman and classId ~= "giant"
		local spriteId = "hero_" .. RACE_SPRITE_PREFIX[raceId] .. "_" .. classId
		local nameKey = isHuman and ("hero_" .. id .. "_name") or "hero_placeholder_name"

		local def: HeroDef = {
			id = id,
			race = raceId,
			classId = classId,
			nameKey = nameKey,
			spriteId = spriteId,
			unlockCost = isStarterFree and 0 or EconomyConfig.PermanentHeroCost,
			isStarterFree = isStarterFree,
			isImplemented = isHuman,
			baseStats = CLASS_BASE_STATS[classId],
			patternPreview = CLASS_PATTERNS[classId],
			burstDescKey = "burst_" .. classId,
			ultDescKey = "ult_" .. classId,
			raceTraitKey = isHuman and "trait_human" or "trait_placeholder",
		}

		ById[id] = def
		table.insert(ByRace[raceId], def)
		table.insert(AllList, def)
	end
end

local HeroData = {
	Races = RACES,
	Classes = CLASSES,
	ById = ById,
	ByRace = ByRace,
	All = AllList,
	TotalCount = #AllList,
}

function HeroData.getDefaultUnlockedMap(): { [string]: boolean }
	local unlocked: { [string]: boolean } = {}
	for _, hero in ipairs(AllList) do
		if hero.isStarterFree then
			unlocked[hero.id] = true
		end
	end
	return unlocked
end

function HeroData.countUnlocked(unlockedMap: { [string]: boolean }): number
	local count = 0
	for _, hero in ipairs(AllList) do
		if unlockedMap[hero.id] then
			count += 1
		end
	end
	return count
end

function HeroData.hasPurchasableLockedHero(unlockedMap: { [string]: boolean }): boolean
	for _, hero in ipairs(AllList) do
		if hero.isImplemented and not unlockedMap[hero.id] then
			return true
		end
	end
	return false
end

return HeroData
