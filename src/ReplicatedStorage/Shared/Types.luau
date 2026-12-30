--!strict
-- Shared Luau Type Contracts across Client, Server, and 2D Engine.
-- Matches docs/ARCHITECTURE_CONTRACT.md.

export type Language = "th" | "en"
export type AnimName = "Idle" | "Walk" | "Attack" | "Burst" | "Ultimate" | "Hit" | "Die"
export type Facing = "right" | "left"

export type AnimClipSpec = {
	row: number,
	startCol: number?,
	frames: number,
	fps: number,
	loop: boolean,
}

export type SpriteSheetSpec = {
	id: string,
	imageId: string,
	frameSize: Vector2,
	bodySize: Vector2?, -- drawn body inside the frame (bottom-center); nil = whole frame
	gridScale: number?, -- extra scale on the battle grid so the body fits its 18 px cell; nil = 1
	defaultFacing: Facing,
	anchor: Vector2,
	wireframeColor: Color3,
	wireframeLabel: string,
	animations: { [AnimName]: AnimClipSpec },
}

export type EffectSheetSpec = {
	id: string,
	imageId: string,
	frameSize: Vector2,
	frames: number, -- one row, left to right
	anchorPx: Vector2, -- pixel inside the frame that sits on the attach point
}

export type RaceId = "human" | "race_2" | "race_3" | "race_4" | "race_5"
export type ClassId = "sword" | "gunner" | "mage" | "assassin" | "tank"

export type GridOffset = {
	dx: number,
	dy: number,
	isPrimary: boolean?,
}

export type HeroBaseStats = {
	maxHp: number,
	atk: number,
	attackInterval: number,
	moveSpeed: number,
	range: number,
	ultStacks: number,
	supplyCost: number,
}

export type HeroCombatSpec = {
	normal: {
		splashMult: number, -- damage on extra tiles (x normal damage); 0 = target only
		ambushMult: number, -- damage when the target is busy fighting another hero; 1 = no bonus
	},
	burst: { -- multipliers during the opening power burst
		atkMult: number,
		intervalMult: number,
		damageTakenMult: number,
	},
	ult: {
		damageMult: number, -- x atk on the main target (every hit tile for tank)
		splashMult: number, -- x atk on the 8 tiles around the target; 0 = none
	},
}

export type HeroDef = {
	id: string,
	race: RaceId,
	classId: ClassId,
	nameKey: string,
	spriteId: string,
	unlockCost: number,
	isStarterFree: boolean,
	isImplemented: boolean,
	baseStats: HeroBaseStats,
	combat: HeroCombatSpec,
	patternPreview: { GridOffset },
	burstDescKey: string,
	ultDescKey: string,
	raceTraitKey: string,
}

export type SkillRarity = "common" | "rare" | "epic" | "legendary"
export type SkillCategory =
	"position"
	| "cycle"
	| "sustain"
	| "class"
	| "race_team"
	| "economy_risk"
	| "slot_expander"

export type PassiveSkillDef = {
	id: string,
	nameTh: string,
	nameEn: string,
	benefitTh: string,
	tradeoffTh: string?,
	category: SkillCategory,
	rarity: SkillRarity,
	shopPrice: number,
	isSlotExpander: boolean,
	requiredClass: ClassId?,
	isTeamAuraUnique: boolean,
	isMvp: boolean,
}

export type RunPhase = "map" | "battle_prep" | "battle_resolved" | "shop" | "event" | "camp"

export type RunHeroInstance = {
	instanceId: string,
	heroId: string,
	level: number,
	exp: number,
	currentHp: number,
	normalSkills: { string },
	expanderSkills: { string },
}

export type ShopOffer = {
	offerId: string,
	itemType: "skill" | "team_heal" | "full_heal" | "supply" | "hero_roll",
	refId: string?,
	price: number,
	locked: boolean,
	purchased: boolean,
}

export type RecruitOffer = {
	nodeId: string,
	eventId: string, -- RecruitEventData
	heroId: string,
}

export type CombatPlacement = {
	instanceId: string,
	col: number,
	row: number,
}

export type CombatEvent =
	| { t: number, kind: "Move", unitId: string, toCol: number, toRow: number, duration: number }
	| { t: number, kind: "BurstStart", unitId: string, duration: number }
	| { t: number, kind: "Attack", attackerId: string, targetIds: { string }, isUlt: boolean, interval: number }
	| { t: number, kind: "Damage", sourceId: string, targetId: string, amount: number, hpAfter: number, isUlt: boolean }
	| { t: number, kind: "Heal", sourceId: string, targetId: string, amount: number, hpAfter: number }
	| { t: number, kind: "StackChange", unitId: string, stacks: number, maxStacks: number }
	| { t: number, kind: "UnitDied", unitId: string }

export type UnitCombatSummary = {
	unitId: string,
	damageDealt: number,
	damageTaken: number,
	healingDone: number,
	kills: number,
	survived: boolean,
	hpAfter: number,
	maxHp: number,
}

export type CombatUnitInfo = {
	unitId: string,
	side: "hero" | "enemy",
	defId: string, -- HeroDef.id or EnemyDef.id
	col: number,
	row: number,
	gridSpan: number,
	hp: number,
	maxHp: number,
	ultStacks: number, -- 0 = no ultimate
}

export type CombatReplayLog = {
	won: boolean,
	reason: "enemies_defeated" | "team_wiped" | "timeout",
	duration: number,
	events: { CombatEvent },
	summary: { UnitCombatSummary },
	units: { CombatUnitInfo }, -- everyone at the start of the fight, heroes first
	rewards: {
		runGold: number,
		expPerHero: { [string]: number },
	}?,
}

export type PendingBattleState = {
	stageSeed: number,
	preBattleHp: { [string]: number },
	placements: { [string]: { col: number, row: number } }?,
	replayLog: CombatReplayLog?,
}

export type ActiveRunSnapshot = {
	runId: string,
	seed: number,
	mapIndex: number,
	stageNumber: number,
	phase: RunPhase,
	currentNodeId: string,
	clearedNodeIds: { string },
	standingNodeId: string?, -- cleared node the team stands on; nil = the last one cleared
	runGold: number,
	supplyCap: number,
	team: { RunHeroInstance },
	skillBag: { string },
	shopOffers: { ShopOffer }?,
	shopHeroRoll: { string }?, -- hero ids of a paid roll that is still waiting for the player's pick
	recruitOffer: RecruitOffer?, -- hero waiting at the current event node; nil = nobody new to meet
	metEventIds: { string }?,
	pendingBattle: PendingBattleState?,
}

export type MapNodeKind = "fight" | "shop" | "event" | "camp" | "boss"
export type MapNodeStatus = "locked" | "open" | "cleared" | "current"

export type MapNodeDef = {
	id: string,
	stage: number,
	lane: number, -- 0 = center, -1 = top, 1 = bottom
	kind: MapNodeKind,
	pos: Vector2, -- pixel coords inside 960x224 m01_map_bg
	nextIds: { string },
}

export type MapGraph = {
	mapIndex: number,
	seed: number,
	nodesById: { [string]: MapNodeDef },
	nodesByStage: { { MapNodeDef } },
	allNodes: { MapNodeDef },
}

export type EnemyDef = {
	id: string,
	nameKey: string,
	descKey: string,
	spriteId: string,
	isBoss: boolean,
	gridSpan: number, -- 1 for normal 1x1, 2 for boss 2x2
	maxHp: number,
	atk: number,
	attackInterval: number, -- seconds between attacks
	moveSpeed: number, -- tiles per second
	range: number,
	ultStacks: number?, -- normal attacks needed before an ultimate; nil = no ultimate
	ult: { damageMult: number, splashMult: number }?, -- x atk on the target, x atk on the 8 tiles around it
}

export type StageEnemySpawn = {
	enemyId: string,
	col: number, -- 8..14
	row: number, -- 0..6
}

export type StageDef = {
	stage: number,
	mapIndex: number,
	sceneKey: "m01a_forest" | "m01b_town" | "m01c_drought",
	zoneNameKey: string,
	isBossStage: boolean,
	bossGroundKey: string?,
	enemies: { StageEnemySpawn },
	bonusExpTiles: { { col: number, row: number } },
	rewardGold: number,
	rewardExp: number,
}

export type PlayerSettings = {
	bgmVolume: number,
	sfxVolume: number,
	combatSpeed: number,
	language: Language,
}

export type PlayerSettingsPatch = {
	bgmVolume: number?,
	sfxVolume: number?,
	combatSpeed: number?,
	language: Language?,
}

export type PlayerProfile = {
	schemaVersion: number,
	permanentGold: number,
	unlockedHeroes: { [string]: boolean },
	bestStage: number,
	totalRuns: number,
	settings: PlayerSettings,
	activeRun: ActiveRunSnapshot?,
}

export type TopUpPackId = "pack_100" | "pack_250"

export type ApiResult<T> = {
	ok: boolean,
	data: T?,
	errorCode: string?,
}

export type ScreenName = "Boot" | "MainMenu" | "HeroBrowser" | "RouteMap" | "WalkTransition" | "BattlePrep" | "Battle"
export type HeroBrowserMode = "roster" | "starter_select"
export type ModalName = "Settings" | "CurrencyShop" | "Confirm" | "HeroDetail" | "TeamSkill" | "RunNode" | "Shop" | "RecruitEvent"

export type ConfirmModalProps = {
	title: string,
	message: string,
	confirmText: string,
	cancelText: string,
	isDanger: boolean?,
	onConfirm: () -> (),
	onCancel: (() -> ())?,
}

return {}
