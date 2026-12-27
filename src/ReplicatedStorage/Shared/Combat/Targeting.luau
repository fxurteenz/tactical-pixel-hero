--!strict
-- Shared targeting rules: who a unit aims at, how far it reaches, and which way it aims.
-- Pure functions with no Roblox services, so the server fight simulator and the client use the same rules.
--
-- Range counts a diagonal step as 1 tile, so units hit and shoot diagonally. Movement stays up/down/left/right.
-- Target order: fewest tiles away, then shortest straight line, then lowest HP, then column and row.

export type TargetUnit = {
	col: number, -- top-left tile
	row: number,
	gridSpan: number?, -- 1 = one tile (default), 2 = 2x2 boss
	hp: number,
}

export type Aim = {
	facing: "left" | "right",
	-- Clockwise degrees (GuiObject.Rotation) for art drawn facing right, applied after the left/right flip
	rotation: number,
}

local Targeting = {}

-- Gap between two spans on one axis; 0 when they share a column or row
local function axisGap(a: number, aSpan: number, b: number, bSpan: number): number
	return math.max(b - (a + aSpan - 1), a - (b + bSpan - 1), 0)
end

local function getGaps(a: TargetUnit, b: TargetUnit): (number, number)
	local aSpan, bSpan = a.gridSpan or 1, b.gridSpan or 1
	return axisGap(a.col, aSpan, b.col, bSpan), axisGap(a.row, aSpan, b.row, bSpan)
end

-- Distance in tiles between the closest tiles of two units
function Targeting.getDistance(a: TargetUnit, b: TargetUnit): number
	local dx, dy = getGaps(a, b)
	return math.max(dx, dy)
end

function Targeting.isInRange(unit: TargetUnit, target: TargetUnit, range: number): boolean
	return Targeting.getDistance(unit, target) <= range
end

local function isCloser(unit: TargetUnit, a: TargetUnit, b: TargetUnit): boolean
	local ax, ay = getGaps(unit, a)
	local bx, by = getGaps(unit, b)
	local aTiles, bTiles = math.max(ax, ay), math.max(bx, by)
	if aTiles ~= bTiles then
		return aTiles < bTiles
	end
	local aLine, bLine = ax * ax + ay * ay, bx * bx + by * by
	if aLine ~= bLine then
		return aLine < bLine
	end
	if a.hp ~= b.hp then
		return a.hp < b.hp
	end
	if a.col ~= b.col then
		return a.col < b.col
	end
	return a.row < b.row
end

-- Nearest living opponent, or nil when none is left. If the result is out of range, the unit walks towards it.
-- Pass currentTarget to keep it while it is in range and nobody is fewer tiles away, so units don't flicker
-- between two equally near opponents.
function Targeting.pickTarget<T>(
	unit: TargetUnit,
	opponents: { T & TargetUnit },
	range: number,
	currentTarget: (T & TargetUnit)?
): (T & TargetUnit)?
	local best: (T & TargetUnit)? = nil
	for _, opponent in ipairs(opponents) do
		if opponent.hp > 0 and (best == nil or isCloser(unit, opponent, best)) then
			best = opponent
		end
	end

	if best and currentTarget and currentTarget.hp > 0 then
		local currentTiles = Targeting.getDistance(unit, currentTarget)
		if currentTiles <= range and currentTiles <= Targeting.getDistance(unit, best) then
			return currentTarget
		end
	end
	return best
end

-- Facing and tilt for projectiles and beams, from centre to centre
function Targeting.getAim(unit: TargetUnit, target: TargetUnit): Aim
	local unitHalf, targetHalf = (unit.gridSpan or 1) / 2, (target.gridSpan or 1) / 2
	local dx = (target.col + targetHalf) - (unit.col + unitHalf)
	local dy = (target.row + targetHalf) - (unit.row + unitHalf)
	if dx < 0 then
		return { facing = "left", rotation = math.deg(math.atan2(-dy, -dx)) }
	end
	return { facing = "right", rotation = math.deg(math.atan2(dy, dx)) }
end

-- Tiles a one-tile unit at (col, row) can hit on a cols x rows board, without its own tile
function Targeting.getCellsInRange(
	col: number,
	row: number,
	range: number,
	cols: number,
	rows: number
): { { col: number, row: number } }
	local cells: { { col: number, row: number } } = {}
	for c = math.max(0, col - range), math.min(cols - 1, col + range) do
		for r = math.max(0, row - range), math.min(rows - 1, row + range) do
			if c ~= col or r ~= row then
				table.insert(cells, { col = c, row = r })
			end
		end
	end
	return cells
end

return table.freeze(Targeting)
