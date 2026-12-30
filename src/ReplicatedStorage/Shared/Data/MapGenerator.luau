--!strict
-- Seeded Deterministic 15-Stage Branching Route Map Generator for Map 1 (960x224).
-- Same activeRun.seed ALWAYS produces the identical node graph across disconnects/rejoins.

local Types = require(script.Parent.Parent.Types)

type MapNodeKind = Types.MapNodeKind
type MapNodeDef = Types.MapNodeDef
type MapGraph = Types.MapGraph
type ActiveRunSnapshot = Types.ActiveRunSnapshot
type MapNodeStatus = Types.MapNodeStatus

local MapGenerator = {}

local TOTAL_STAGES = 15
local START_X = 46
local STEP_X = 62 -- 46 + 14*62 = 914 (fits cleanly inside 960px map width)
local Y_CENTER = 112
local Y_TOP = 64
local Y_BOTTOM = 160

local function pickBranchKind(rng: Random, stage: number, lane: number): MapNodeKind
	-- Guarantee balanced tactical choices across the 15-stage Map 1 run
	if stage == 2 then
		return "event" -- a second hero on either lane: stages 3 and up are tuned for a team
	end
	if stage == 4 or stage == 11 then
		return if lane == -1 then "shop" else "fight"
	end
	if stage == 7 or stage == 14 then
		return if lane == -1 then "camp" else "fight"
	end
	if stage == 5 or stage == 12 then
		return if lane == -1 then "fight" else "event"
	end

	-- Risk vs Safe branch on other branching columns
	if lane == -1 then
		return "fight"
	end
	local roll = rng:NextNumber()
	if roll < 0.40 then
		return "fight"
	elseif roll < 0.65 then
		return "event"
	elseif roll < 0.85 then
		return "shop"
	else
		return "camp"
	end
end

function MapGenerator.generateMap1(seed: number): MapGraph
	local rng = Random.new(seed)
	local nodesById: { [string]: MapNodeDef } = {}
	local nodesByStage: { { MapNodeDef } } = {}
	local allNodes: { MapNodeDef } = {}

	-- Stages that merge to 1 single node: 1 (Start), 8 (Mid Boss), 15 (Final Boss)
	local function isSingleStage(stage: number): boolean
		return stage == 1 or stage == 8 or stage == 15
	end

	for stage = 1, TOTAL_STAGES do
		local stageNodes: { MapNodeDef } = {}
		local x = START_X + (stage - 1) * STEP_X

		if isSingleStage(stage) then
			local kind: MapNodeKind = if stage == 1 then "fight" else "boss"
			local node: MapNodeDef = {
				id = string.format("m1_s%d_c", stage),
				stage = stage,
				lane = 0,
				kind = kind,
				pos = Vector2.new(x, Y_CENTER),
				nextIds = {},
			}
			table.insert(stageNodes, node)
		else
			local topKind = pickBranchKind(rng, stage, -1)
			local bottomKind = pickBranchKind(rng, stage, 1)
			-- Slight organic vertical jitter seeded deterministically
			local jitterTop = rng:NextInteger(-6, 6)
			local jitterBot = rng:NextInteger(-6, 6)

			local topNode: MapNodeDef = {
				id = string.format("m1_s%d_t", stage),
				stage = stage,
				lane = -1,
				kind = topKind,
				pos = Vector2.new(x, Y_TOP + jitterTop),
				nextIds = {},
			}
			local bottomNode: MapNodeDef = {
				id = string.format("m1_s%d_b", stage),
				stage = stage,
				lane = 1,
				kind = bottomKind,
				pos = Vector2.new(x, Y_BOTTOM + jitterBot),
				nextIds = {},
			}
			table.insert(stageNodes, topNode)
			table.insert(stageNodes, bottomNode)
		end

		nodesByStage[stage] = stageNodes
		for _, node in ipairs(stageNodes) do
			nodesById[node.id] = node
			table.insert(allNodes, node)
		end
	end

	-- Connect stage s -> stage s+1 cleanly without messy crossing spam
	for stage = 1, TOTAL_STAGES - 1 do
		local curList = nodesByStage[stage]
		local nextList = nodesByStage[stage + 1]

		if #curList == 1 then
			for _, nxt in ipairs(nextList) do
				table.insert(curList[1].nextIds, nxt.id)
			end
		elseif #nextList == 1 then
			for _, cur in ipairs(curList) do
				table.insert(cur.nextIds, nextList[1].id)
			end
		else
			-- 2 -> 2: always connect same lane, plus deterministic occasional crossover
			table.insert(curList[1].nextIds, nextList[1].id)
			table.insert(curList[2].nextIds, nextList[2].id)
			if rng:NextNumber() < 0.45 then
				if rng:NextNumber() < 0.5 then
					table.insert(curList[1].nextIds, nextList[2].id)
				else
					table.insert(curList[2].nextIds, nextList[1].id)
				end
			end
		end
	end

	return {
		mapIndex = 1,
		seed = seed,
		nodesById = nodesById,
		nodesByStage = nodesByStage,
		allNodes = allNodes,
	}
end

-- The cleared node the team stands on; its next nodes are the open ones. nil before stage 1 is cleared.
function MapGenerator.getStandingNodeId(run: ActiveRunSnapshot): string?
	local standing = run.standingNodeId
	if standing and table.find(run.clearedNodeIds, standing) then
		return standing
	end
	return run.clearedNodeIds[#run.clearedNodeIds]
end

-- Highest stage cleared. Not the number of cleared nodes: walking back can clear both lanes of a stage.
function MapGenerator.getFurthestStage(graph: MapGraph, run: ActiveRunSnapshot): number
	local furthest = 0
	for _, id in ipairs(run.clearedNodeIds) do
		local node = graph.nodesById[id]
		if node then
			furthest = math.max(furthest, node.stage)
		end
	end
	return furthest
end

function MapGenerator.getNodeStatuses(graph: MapGraph, run: ActiveRunSnapshot): { [string]: MapNodeStatus }
	local clearedSet: { [string]: boolean } = {}
	for _, id in ipairs(run.clearedNodeIds) do
		clearedSet[id] = true
	end

	local openSet: { [string]: boolean } = {}
	local standingId = MapGenerator.getStandingNodeId(run)
	if not standingId then
		-- Fresh run: Stage 1 node is open
		for _, n in ipairs(graph.nodesByStage[1] or {}) do
			openSet[n.id] = true
		end
	else
		local standingNode = graph.nodesById[standingId]
		if standingNode then
			for _, nextId in ipairs(standingNode.nextIds) do
				openSet[nextId] = true
			end
		end
	end

	local statuses: { [string]: MapNodeStatus } = {}
	for _, node in ipairs(graph.allNodes) do
		if node.id == run.currentNodeId and run.phase ~= "map" then
			statuses[node.id] = "current"
		elseif clearedSet[node.id] then
			statuses[node.id] = "cleared"
		elseif openSet[node.id] then
			statuses[node.id] = "open"
		else
			statuses[node.id] = "locked"
		end
	end

	return statuses
end

return MapGenerator
