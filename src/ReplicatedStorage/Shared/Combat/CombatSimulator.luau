--!strict
-- Real-time auto-battle on the 15x7 field, calculated in one go and returned as a replay log.
-- Pure and deterministic: the same units and placement always give the same fight. No Roblox services,
-- so the server can run it as is; until the server exists, GameClientService runs it.
--
-- Every unit walks towards its nearest opponent (up/down/left/right) and attacks once in range.
-- Heroes: 3 s power burst from their first attack, normal attacks build stacks, full stacks turn the next attack
-- into the ultimate. Enemies have no burst, and only those with `ult` build stacks.
-- Damage counts at the moment of the attack; the replay shows it when the weapon or projectile lands.

local Types = require(script.Parent.Parent.Types)
local CombatConfig = require(script.Parent.Parent.Config.CombatConfig)
local EconomyConfig = require(script.Parent.Parent.Config.EconomyConfig)
local Theme = require(script.Parent.Parent.Config.Theme)
local Targeting = require(script.Parent.Targeting)

type HeroDef = Types.HeroDef
type EnemyDef = Types.EnemyDef
type CombatEvent = Types.CombatEvent
type CombatReplayLog = Types.CombatReplayLog
type CombatUnitInfo = Types.CombatUnitInfo
type UnitCombatSummary = Types.UnitCombatSummary
type ClassId = Types.ClassId

-- "single" = target only, "cross" = target plus up/down/left/right of it, "arc" = 3 tiles in front of the attacker
type Shape = "single" | "cross" | "arc"

type Unit = {
	info: CombatUnitInfo,
	unitId: string,
	side: "hero" | "enemy",
	col: number,
	row: number,
	gridSpan: number,
	hp: number,
	maxHp: number,
	atk: number,
	attackInterval: number,
	moveSpeed: number,
	range: number,
	shape: Shape,
	splashMult: number,
	ambushMult: number,
	burst: { atkMult: number, intervalMult: number, damageTakenMult: number }?,
	burstEndsAt: number?, -- nil until the first attack
	ult: { damageMult: number, splashMult: number }?,
	ultStacks: number,
	stacks: number,
	attackCooldown: number,
	moveCooldown: number,
	target: Unit?,
	damageDealt: number,
	damageTaken: number,
	kills: number,
}

local TICK_SECONDS = 0.05
local EPSILON = 1e-9
local COLS, ROWS = Theme.Stage.GridCols, Theme.Stage.GridRows

local CLASS_SHAPES: { [ClassId]: Shape } = {
	sword = "single",
	gunner = "single",
	mage = "cross",
	assassin = "single",
	tank = "arc",
}

-- Each side tries steps towards the opponent first
local STEP_ORDER: { [string]: { { number } } } = {
	hero = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } },
	enemy = { { -1, 0 }, { 1, 0 }, { 0, 1 }, { 0, -1 } },
}

local CombatSimulator = {}

local function newUnit(info: CombatUnitInfo, stats: {
	atk: number,
	attackInterval: number,
	moveSpeed: number,
	range: number,
}): Unit
	return {
		info = info,
		unitId = info.unitId,
		side = info.side,
		col = info.col,
		row = info.row,
		gridSpan = info.gridSpan,
		hp = info.hp,
		maxHp = info.maxHp,
		atk = stats.atk,
		attackInterval = stats.attackInterval,
		moveSpeed = stats.moveSpeed,
		range = stats.range,
		shape = "single",
		splashMult = 0,
		ambushMult = 1,
		burst = nil,
		burstEndsAt = nil,
		ult = nil,
		ultStacks = info.ultStacks,
		stacks = 0,
		attackCooldown = 0,
		moveCooldown = 0,
		target = nil,
		damageDealt = 0,
		damageTaken = 0,
		kills = 0,
	}
end

export type HeroInput = {
	unitId: string,
	def: HeroDef,
	level: number,
	hp: number,
	maxHp: number,
	col: number,
	row: number,
}

export type EnemyInput = {
	unitId: string,
	def: EnemyDef,
	col: number,
	row: number,
}

local function createHero(input: HeroInput): Unit
	local def = input.def
	local unit = newUnit({
		unitId = input.unitId,
		side = "hero",
		defId = def.id,
		col = input.col,
		row = input.row,
		gridSpan = 1,
		hp = input.hp,
		maxHp = input.maxHp,
		ultStacks = def.baseStats.ultStacks,
	}, {
		atk = def.baseStats.atk * (1 + (input.level - 1) * CombatConfig.AtkPerLevel),
		attackInterval = def.baseStats.attackInterval,
		moveSpeed = def.baseStats.moveSpeed,
		range = def.baseStats.range,
	})
	unit.shape = CLASS_SHAPES[def.classId]
	unit.splashMult = def.combat.normal.splashMult
	unit.ambushMult = def.combat.normal.ambushMult
	unit.burst = def.combat.burst
	unit.ult = def.combat.ult
	return unit
end

local function createEnemy(input: EnemyInput): Unit
	local def = input.def
	local unit = newUnit({
		unitId = input.unitId,
		side = "enemy",
		defId = def.id,
		col = input.col,
		row = input.row,
		gridSpan = def.gridSpan,
		hp = def.maxHp,
		maxHp = def.maxHp,
		ultStacks = if def.ult then def.ultStacks or 0 else 0,
	}, {
		atk = def.atk,
		attackInterval = def.attackInterval,
		moveSpeed = def.moveSpeed,
		range = def.range,
	})
	unit.ult = def.ult
	return unit
end

local function cellIndex(col: number, row: number): number
	return row * COLS + col
end

-- First step of the shortest free path to a tile from which `unit` can hit `target`
local function findStep(unit: Unit, target: Unit, units: { Unit }): (number?, number?)
	local blocked: { [number]: boolean } = {}
	for _, other in ipairs(units) do
		if other.hp > 0 and other ~= unit then
			for c = other.col, other.col + other.gridSpan - 1 do
				for r = other.row, other.row + other.gridSpan - 1 do
					blocked[cellIndex(c, r)] = true
				end
			end
		end
	end

	local function isFree(col: number, row: number): boolean
		for c = col, col + unit.gridSpan - 1 do
			for r = row, row + unit.gridSpan - 1 do
				if c < 0 or c >= COLS or r < 0 or r >= ROWS or blocked[cellIndex(c, r)] then
					return false
				end
			end
		end
		return true
	end

	type Node = { col: number, row: number, gridSpan: number, hp: number, firstCol: number?, firstRow: number? }
	local queue: { Node } = { { col = unit.col, row = unit.row, gridSpan = unit.gridSpan, hp = 1 } }
	local seen: { [number]: boolean } = { [cellIndex(unit.col, unit.row)] = true }
	local head = 1
	while head <= #queue do
		local node = queue[head]
		head += 1
		if Targeting.isInRange(node, target, unit.range) then
			return node.firstCol, node.firstRow
		end
		for _, step in ipairs(STEP_ORDER[unit.side]) do
			local col, row = node.col + step[1], node.row + step[2]
			if isFree(col, row) and not seen[cellIndex(col, row)] then
				seen[cellIndex(col, row)] = true
				table.insert(queue, {
					col = col,
					row = row,
					gridSpan = unit.gridSpan,
					hp = 1,
					firstCol = node.firstCol or col,
					firstRow = node.firstRow or row,
				})
			end
		end
	end
	return nil, nil
end

local function coversAny(unit: Unit, cells: { Targeting.Cell }): boolean
	for _, cell in ipairs(cells) do
		if Targeting.getDistance(unit, { col = cell.col, row = cell.row, hp = 1 }) == 0 then
			return true
		end
	end
	return false
end

-- Everyone hit by one attack, with their damage multiplier; the aimed target comes first
local function getHits(unit: Unit, target: Unit, foes: { Unit }, isUlt: boolean): { { unit: Unit, mult: number } }
	local ult = if isUlt then unit.ult else nil
	local mainMult = if ult then ult.damageMult else 1
	if target.target ~= unit then
		mainMult *= unit.ambushMult -- the target is busy with someone else
	end
	local hits = { { unit = target, mult = mainMult } }

	if unit.shape == "arc" then
		local cells = Targeting.getArcCells(unit, target)
		for _, foe in ipairs(foes) do
			if foe ~= target and coversAny(foe, cells) then
				table.insert(hits, { unit = foe, mult = if ult then ult.damageMult else unit.splashMult })
			end
		end
		return hits
	end

	local centre = Targeting.getNearestCell(unit, target)
	local centreUnit = { col = centre.col, row = centre.row, hp = 1 }
	for _, foe in ipairs(foes) do
		if foe ~= target then
			local nearest = Targeting.getNearestCell(centreUnit, foe)
			local dx, dy = math.abs(nearest.col - centre.col), math.abs(nearest.row - centre.row)
			if ult and ult.splashMult > 0 and math.max(dx, dy) <= 1 then
				table.insert(hits, { unit = foe, mult = ult.splashMult })
			elseif not ult and unit.shape == "cross" and dx + dy <= 1 then
				table.insert(hits, { unit = foe, mult = unit.splashMult })
			end
		end
	end
	return hits
end

function CombatSimulator.run(heroInputs: { HeroInput }, enemyInputs: { EnemyInput }): CombatReplayLog
	local heroes: { Unit }, enemies: { Unit }, units: { Unit } = {}, {}, {}
	for _, input in ipairs(heroInputs) do
		local unit = createHero(input)
		table.insert(heroes, unit)
		table.insert(units, unit)
	end
	for _, input in ipairs(enemyInputs) do
		local unit = createEnemy(input)
		table.insert(enemies, unit)
		table.insert(units, unit)
	end

	local events: { CombatEvent } = {}
	local now = 0
	local lastUltAt = { hero = -math.huge, enemy = -math.huge }

	local function applyDamage(source: Unit, victim: Unit, mult: number, isUlt: boolean)
		local amount = source.atk * mult
		if source.burst and source.burstEndsAt and now < source.burstEndsAt then
			amount *= source.burst.atkMult
		end
		if victim.burst and victim.burstEndsAt and now < victim.burstEndsAt then
			amount *= victim.burst.damageTakenMult
		end
		source.damageDealt += math.min(amount, victim.hp)
		victim.damageTaken += math.min(amount, victim.hp)
		victim.hp -= amount
		table.insert(events, {
			t = now,
			kind = "Damage",
			sourceId = source.unitId,
			targetId = victim.unitId,
			amount = amount,
			hpAfter = math.max(0, victim.hp),
			isUlt = isUlt,
		})
		if victim.hp <= 0 then
			source.kills += 1
			table.insert(events, { t = now, kind = "UnitDied", unitId = victim.unitId })
		end
	end

	local function attack(unit: Unit, target: Unit, foes: { Unit })
		local burst = unit.burst
		if burst and unit.burstEndsAt == nil then
			unit.burstEndsAt = now + CombatConfig.BurstDurationSeconds
			table.insert(events, {
				t = now,
				kind = "BurstStart",
				unitId = unit.unitId,
				duration = CombatConfig.BurstDurationSeconds,
			})
		end
		local interval = unit.attackInterval
		if burst and unit.burstEndsAt and now < unit.burstEndsAt then
			interval *= burst.intervalMult
		end
		unit.attackCooldown = interval

		-- One ultimate at a time per side; a waiting unit keeps attacking and keeps its full stacks
		local isUlt = unit.ultStacks > 0
			and unit.stacks >= unit.ultStacks
			and now - lastUltAt[unit.side] >= CombatConfig.UltimateQueueSeconds - EPSILON
		local hits = getHits(unit, target, foes, isUlt)
		local targetIds: { string } = {}
		for _, hit in ipairs(hits) do
			table.insert(targetIds, hit.unit.unitId)
		end
		table.insert(events, {
			t = now,
			kind = "Attack",
			attackerId = unit.unitId,
			targetIds = targetIds,
			isUlt = isUlt,
			interval = interval,
		})

		if unit.ultStacks > 0 then
			local before = unit.stacks
			if isUlt then
				unit.stacks = 0
				lastUltAt[unit.side] = now
			else
				unit.stacks = math.min(unit.stacks + 1, unit.ultStacks)
			end
			if unit.stacks ~= before then
				table.insert(events, {
					t = now,
					kind = "StackChange",
					unitId = unit.unitId,
					stacks = unit.stacks,
					maxStacks = unit.ultStacks,
				})
			end
		end

		for _, hit in ipairs(hits) do
			applyDamage(unit, hit.unit, hit.mult, isUlt)
		end
	end

	local function getLiving(side: { Unit }): { Unit }
		local living: { Unit } = {}
		for _, unit in ipairs(side) do
			if unit.hp > 0 then
				table.insert(living, unit)
			end
		end
		return living
	end

	local function act(unit: Unit, foes: { Unit })
		unit.attackCooldown -= TICK_SECONDS
		unit.moveCooldown -= TICK_SECONDS
		local target = Targeting.pickTarget(unit, foes, unit.range, unit.target) :: Unit
		unit.target = target

		if not Targeting.isInRange(unit, target, unit.range) then
			if unit.moveCooldown <= 0 then
				local col, row = findStep(unit, target, units)
				if col and row then
					unit.col, unit.row = col, row
					unit.moveCooldown = 1 / unit.moveSpeed
					table.insert(events, {
						t = now,
						kind = "Move",
						unitId = unit.unitId,
						toCol = col,
						toRow = row,
						duration = unit.moveCooldown,
					})
				end
			end
		elseif unit.moveCooldown <= 0 and unit.attackCooldown <= 0 then
			attack(unit, target, foes)
		end
	end

	local reason: "enemies_defeated" | "team_wiped" | "timeout" = "timeout"
	while now < EconomyConfig.CombatTimeLimitSeconds do
		for _, unit in ipairs(units) do
			if unit.hp > 0 then
				local foes = getLiving(if unit.side == "hero" then enemies else heroes)
				if #foes == 0 then
					break
				end
				act(unit, foes)
			end
		end
		now += TICK_SECONDS
		if #getLiving(enemies) == 0 then
			reason = "enemies_defeated"
			break
		elseif #getLiving(heroes) == 0 then
			reason = "team_wiped"
			break
		end
	end

	local infos: { CombatUnitInfo } = {}
	local summary: { UnitCombatSummary } = {}
	for _, unit in ipairs(units) do
		table.insert(infos, unit.info)
		table.insert(summary, {
			unitId = unit.unitId,
			damageDealt = unit.damageDealt,
			damageTaken = unit.damageTaken,
			healingDone = 0,
			kills = unit.kills,
			survived = unit.hp > 0,
			hpAfter = math.max(0, unit.hp),
			maxHp = unit.maxHp,
		})
	end

	return {
		won = reason == "enemies_defeated",
		reason = reason,
		duration = now,
		events = events,
		summary = summary,
		units = infos,
		rewards = nil,
	}
end

return table.freeze(CombatSimulator)
