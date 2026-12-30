--!strict
-- Screen 4: RouteMapScreen (Map 1 — 15-Stage Branching Path on 960x224 scrollable canvas).
-- Uses Map01Assets.Sizes/Rects for m01_map_bg, ui_map_nodes (24x24, 5 kinds x 4 states), and ui_map_path (16x8),
-- with crisp MoodBoard Wireframe Fallback when AssetRegistry IDs are still empty.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Map01Assets = require(ReplicatedStorage.Shared.Config.Map01Assets)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local MapGenerator = require(ReplicatedStorage.Shared.Data.MapGenerator)

local ClientRoot = script.Parent.Parent.Parent
local AudioService = require(ClientRoot.Services.AudioService)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local ShortScreen = require(UIRoot.ShortScreen)
local RunTopBar = require(UIRoot.Components.RunTopBar)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local SceneBackdrop = require(UIRoot.Components.SceneBackdrop)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type MapNodeDef = Types.MapNodeDef
type MapNodeKind = Types.MapNodeKind
type MapNodeStatus = Types.MapNodeStatus

export type RouteMapParams = {
	AppState: AppStateInstance,
	OnBackToMenu: () -> (),
	OnOpenTeamSkill: () -> (),
	OnOpenSettings: () -> (),
	OnSelectNode: (node: MapNodeDef) -> (),
}

local NODE_ICONS: { [MapNodeKind]: string } = {
	fight = "⚔",
	shop = "🛒",
	event = "?",
	camp = "⛺",
	boss = "💀",
}

local NODE_KIND_COLORS: { [MapNodeKind]: Color3 } = {
	fight = Theme.Colors.AccentOrange,
	shop = Theme.Colors.AccentGold,
	event = Theme.Colors.AccentCyan,
	camp = Theme.Colors.Success,
	boss = Theme.Colors.Danger,
}

local MAP_SCALE = 1.65 -- Renders 960x224 at 1584x370px (sharp & comfortable on PC and landscape mobile)
local MAP_W = math.round(960 * MAP_SCALE)
local MAP_H = math.round(224 * MAP_SCALE)
local MAP_FRAME_PADDING = 18

local function RouteMapScreen(scope: Scope, params: RouteMapParams): Frame
	local state = params.AppState

	local mapStatuses = scope:Computed(function(use): { [string]: MapNodeStatus }
		local graph = use(state.CurrentMapGraph)
		local run = use(state.ActiveRun)
		if not graph or not run then
			return {}
		end
		return MapGenerator.getNodeStatuses(graph, run)
	end)

	local isMapCompleted = scope:Computed(function(use)
		local graph = use(state.CurrentMapGraph)
		local run = use(state.ActiveRun)
		return graph ~= nil and run ~= nil and MapGenerator.getFurthestStage(graph, run) >= 15
	end)

	-- Cleared node the team stands on, shown with the "you are here" marker
	local standingNodeId = scope:Computed(function(use): string?
		local run = use(state.ActiveRun)
		return if run and run.phase == "map" then MapGenerator.getStandingNodeId(run) else nil
	end)

	local mapBgId = AssetRegistry.getImageId("m01_map_bg")
	local mapNodesImgId = AssetRegistry.getImageId("ui_map_nodes")
	local mapPathImgId = AssetRegistry.getImageId("ui_map_path")

	local graphNow = Fusion.peek(state.CurrentMapGraph)
	local runNow = Fusion.peek(state.ActiveRun)

	local canvasChildren: { any } = {}

	-- Background: Real m01_map_bg OR 3-Zone MoodBoard Wireframe Landscape
	if mapBgId ~= "" then
		table.insert(
			canvasChildren,
			scope:New "ImageLabel" {
				Name = "MapBackground",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = mapBgId,
				ResampleMode = Enum.ResamplerMode.Pixelated,
				ZIndex = 1,
			}
		)
	else
		-- 3 Sub-zones matching Stages 1-5 (Forest), 6-10 (Town), 11-15 (Drought)
		local zones = {
			{ name = "ZoneForest", x = 0, w = 1 / 3, color = Color3.fromHex("#364d36"), key = "zone_m01a_forest" },
			{ name = "ZoneTown", x = 1 / 3, w = 1 / 3, color = Color3.fromHex("#544b48"), key = "zone_m01b_town" },
			{ name = "ZoneDrought", x = 2 / 3, w = 1 / 3, color = Color3.fromHex("#755138"), key = "zone_m01c_drought" },
		}
		for idx, z in ipairs(zones) do
			table.insert(
				canvasChildren,
				scope:New "Frame" {
					Name = z.name,
					Position = UDim2.fromScale(z.x, 0),
					Size = UDim2.fromScale(z.w, 1),
					BackgroundColor3 = z.color,
					BorderSizePixel = 0,
					ZIndex = 1,
					[Fusion.Children] = {
						scope:New "TextLabel" {
							Position = UDim2.fromOffset(12, 8),
							Size = UDim2.new(1, -24, 0, 22),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Heading,
							Text = state:Text(scope, z.key),
							TextColor3 = Theme.Colors.TextPrimary,
							TextTransparency = 0.45,
							TextSize = 14,
							TextXAlignment = Enum.TextXAlignment.Left,
						},
						if idx > 1
							then scope:New "Frame" {
								Size = UDim2.new(0, 2, 1, 0),
								BackgroundColor3 = Theme.Colors.BorderDark,
								BackgroundTransparency = 0.45,
								BorderSizePixel = 0,
							}
							else nil,
					},
				}
			)
		end
	end

	-- Render Path Edges & Nodes from the seeded deterministic MapGraph
	if graphNow then
		for _, node in ipairs(graphNow.allNodes) do
			local p1 = node.pos * MAP_SCALE
			for _, nextId in ipairs(node.nextIds) do
				local target = graphNow.nodesById[nextId]
				if target then
					local p2 = target.pos * MAP_SCALE
					local delta = p2 - p1
					local dist = delta.Magnitude
					local mid = (p1 + p2) * 0.5
					local angle = math.deg(math.atan2(delta.Y, delta.X))

					local edgeColor = scope:Computed(function(use)
						local st = use(mapStatuses)
						local s1 = st[node.id]
						local s2 = st[target.id]
						if s1 == "cleared" and s2 == "cleared" then
							return Theme.Colors.Success
						elseif use(standingNodeId) == node.id and s2 == "open" then
							return Theme.Colors.AccentGold
						end
						return Theme.Colors.BorderLight
					end)

					local edgeAlpha = scope:Computed(function(use)
						local st = use(mapStatuses)
						local s1 = st[node.id]
						local s2 = st[target.id]
						if (use(standingNodeId) == node.id and s2 == "open") or (s1 == "cleared" and s2 == "cleared") then
							return 0.05
						end
						return 0.55
					end)

					if mapPathImgId ~= "" then
						table.insert(
							canvasChildren,
							scope:New "ImageLabel" {
								Name = "Edge_" .. node.id .. "_" .. target.id,
								AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.fromOffset(math.round(mid.X), math.round(mid.Y)),
								Size = UDim2.fromOffset(math.round(dist), math.round(8 * MAP_SCALE)),
								Rotation = angle,
								BackgroundTransparency = 1,
								Image = mapPathImgId,
								ImageColor3 = edgeColor,
								ImageTransparency = edgeAlpha,
								ResampleMode = Enum.ResamplerMode.Pixelated,
								ScaleType = Enum.ScaleType.Tile,
								TileSize = UDim2.fromOffset(math.round(16 * MAP_SCALE), math.round(8 * MAP_SCALE)),
								ZIndex = 4,
							}
						)
					else
						table.insert(
							canvasChildren,
							scope:New "Frame" {
								Name = "Edge_" .. node.id .. "_" .. target.id,
								AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.fromOffset(math.round(mid.X), math.round(mid.Y)),
								Size = UDim2.fromOffset(math.round(dist), 4),
								Rotation = angle,
								BackgroundColor3 = edgeColor,
								BackgroundTransparency = edgeAlpha,
								BorderSizePixel = 0,
								ZIndex = 4,
							}
						)
					end
				end
			end
		end

		-- Render Interactive Nodes
		for _, node in ipairs(graphNow.allNodes) do
			local px = math.round(node.pos.X * MAP_SCALE)
			local py = math.round(node.pos.Y * MAP_SCALE)
			local nodeSize = math.round((if node.kind == "boss" then 34 else 28) * MAP_SCALE)

			local statusVal = scope:Computed(function(use): MapNodeStatus
				return use(mapStatuses)[node.id] or "locked"
			end)

			local isClickable = scope:Computed(function(use)
				local s = use(statusVal)
				return s == "open" or s == "current"
			end)

			local isStanding = scope:Computed(function(use): boolean
				return use(standingNodeId) == node.id
			end)

			local nodeStageText = state:Text(scope, "map_stage_short", function()
				return { n = node.stage }
			end)

			local nodeVisual: Instance
			if mapNodesImgId ~= "" then
				nodeVisual = scope:New "ImageLabel" {
					Name = "NodeIcon",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Image = mapNodesImgId,
					ResampleMode = Enum.ResamplerMode.Pixelated,
					ImageRectOffset = scope:Computed(function(use)
						local rectKey = node.kind .. "_" .. (if use(isStanding) then "current" else use(statusVal))
						local rect = Map01Assets.Rects.ui_map_nodes[rectKey] or Map01Assets.Rects.ui_map_nodes.fight_locked
						return rect.Min
					end),
					ImageRectSize = Vector2.new(24, 24),
				}
			else
				nodeVisual = scope:New "Frame" {
					Name = "NodeTile",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = scope:Computed(function(use)
						local s = use(statusVal)
						if s == "cleared" then
							return Theme.Colors.SuccessDark
						elseif s == "open" or s == "current" then
							return NODE_KIND_COLORS[node.kind]
						end
						return Theme.Colors.BgDeep
					end),
					BorderSizePixel = 0,
					[Fusion.Children] = {
						scope:New "UIStroke" {
							Thickness = scope:Computed(function(use)
								local s = use(statusVal)
								return if s == "open" or s == "current" then 3 else 2
							end),
							Color = scope:Computed(function(use)
								local s = use(statusVal)
								if s == "open" or s == "current" then
									return Theme.Colors.TextPrimary
								elseif s == "cleared" then
									return Theme.Colors.Success
								end
								return Theme.Colors.BorderDefault
							end),
						},
						scope:New "TextLabel" {
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							FontFace = Theme.Fonts.Title,
							Text = scope:Computed(function(use)
								return if use(statusVal) == "cleared" then "✓" else NODE_ICONS[node.kind]
							end),
							TextColor3 = scope:Computed(function(use)
								local s = use(statusVal)
								if s == "locked" then
									return Theme.Colors.TextMuted
								elseif s == "cleared" then
									return Theme.Colors.TextPrimary
								end
								return Theme.Colors.TextDark
							end),
							TextSize = if node.kind == "boss" then 24 else 19,
						},
					},
				}
			end

			table.insert(
				canvasChildren,
				scope:New "TextButton" {
					Name = "Node_" .. node.id,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(px, py),
					Size = UDim2.fromOffset(nodeSize, nodeSize),
					BackgroundTransparency = 1,
					Text = "",
					AutoButtonColor = false,
					ZIndex = 10,
					[Fusion.OnEvent "Activated"] = function()
						if Fusion.peek(isClickable) then
							AudioService.playSfx("click")
							params.OnSelectNode(node)
						elseif Fusion.peek(statusVal) == "cleared" then
							-- Walk back without playing it again; its other lane opens
							state:WalkToClearedNode(node.id)
						else
							AudioService.playSfx("error")
						end
					end,
					[Fusion.Children] = {
						nodeVisual,
						-- Stage number pill below node
						scope:New "TextLabel" {
							Name = "StageTag",
							AnchorPoint = Vector2.new(0.5, 0),
							Position = UDim2.new(0.5, 0, 1, 3),
							Size = UDim2.fromOffset(58, 16),
							BackgroundColor3 = Theme.Colors.BackdropDark,
							BackgroundTransparency = 0.25,
							BorderSizePixel = 0,
							FontFace = Theme.Fonts.Mono,
							Text = nodeStageText,
							TextColor3 = scope:Computed(function(use)
								local s = use(statusVal)
								if s == "open" or s == "current" or use(isStanding) then
									return Theme.Colors.AccentGold
								elseif s == "cleared" then
									return Theme.Colors.Success
								end
								return Theme.Colors.TextMuted
							end),
							TextSize = 11,
						},
					},
				}
			)
		end
	end

	local isShortScreen = ShortScreen(scope)
	local stageNumber = if runNow then runNow.stageNumber else 1
	local zoneScene = if stageNumber <= 5 then "m01a_forest" elseif stageNumber <= 10 then "m01b_town" else "m01c_drought"

	-- Compute initial horizontal scroll position centered near player's current frontier
	local targetScrollX = 0
	if runNow then
		local standingId = MapGenerator.getStandingNodeId(runNow)
		local standingNode = if graphNow and standingId then graphNow.nodesById[standingId] else nil
		local frontierStage = math.min(if standingNode then standingNode.stage + 1 else 1, 15)
		local frontierPx = (46 + (frontierStage - 1) * 62) * MAP_SCALE
		targetScrollX = math.max(0, math.round(frontierPx - 260))
	end

	-- Where the map is taller than its frame (phones), start with the next open stages in view
	local mapScroll = scope:New "ScrollingFrame" {
		Name = "MapScroll",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.BackdropDark,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.XY,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Theme.Colors.AccentGold,
		CanvasSize = UDim2.fromOffset(MAP_W, MAP_H),
		[Fusion.Children] = {
			scope:New "Frame" {
				Name = "MapCanvas",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.fromOffset(MAP_W, MAP_H),
				BackgroundTransparency = 1,
				[Fusion.Children] = canvasChildren,
			},
		},
	} :: ScrollingFrame

	local function getFocusY(): number
		local sum, count = 0, 0
		if graphNow then
			local statuses = Fusion.peek(mapStatuses)
			for _, node in ipairs(graphNow.allNodes) do
				local status = statuses[node.id]
				if status == "open" or status == "current" then
					sum += node.pos.Y * MAP_SCALE
					count += 1
				end
			end
		end
		return if count > 0 then sum / count else MAP_H / 2
	end

	local sizeConn: RBXScriptConnection? = nil
	-- Set once the window has a size: a CanvasPosition set before CanvasSize is clamped back to 0
	local function focusFrontier()
		local windowHeight = mapScroll.AbsoluteWindowSize.Y
		if windowHeight <= 0 then
			return
		end
		if sizeConn then
			sizeConn:Disconnect()
			sizeConn = nil
		end
		local maxY = math.max(0, MAP_H - windowHeight)
		local y = math.clamp(getFocusY() - windowHeight / 2, 0, maxY)
		mapScroll.CanvasPosition = Vector2.new(targetScrollX, math.round(y))
	end
	sizeConn = mapScroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(focusFrontier)
	table.insert(scope, function()
		if sizeConn then
			sizeConn:Disconnect()
		end
	end)

	return scope:New "Frame" {
		Name = "RouteMapScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.BackdropDark,
		[Fusion.Children] = {
			SceneBackdrop(scope, { Scene = zoneScene, Dim = 0.72 }),
			RunTopBar(scope, {
				AppState = state,
				BackLabelKey = "run_menu_btn",
				OnBack = params.OnBackToMenu,
				OnOpenTeamSkill = params.OnOpenTeamSkill,
				OnOpenSettings = params.OnOpenSettings,
			}),
			-- Center Map Viewport Panel
			scope:New "Frame" {
				Name = "MapBody",
				Position = UDim2.new(0, 0, 0, Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2),
				Size = scope:Computed(function(use)
					local footerSpace = if use(isShortScreen) then 26 else 76
					return UDim2.new(1, 0, 1, -(Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2 + footerSpace))
				end),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UIPadding" {
						PaddingLeft = UDim.new(0, 16),
						PaddingRight = UDim.new(0, 16),
						PaddingTop = UDim.new(0, 4),
						PaddingBottom = UDim.new(0, 4),
					},
					PixelPanel(scope, {
						Name = "MapViewportFrame",
						Frame = "panel",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(1, 1),
						Padding = MAP_FRAME_PADDING,
						Overlay = scope:New "UISizeConstraint" { MaxSize = Vector2.new(math.huge, MAP_H + 2 * MAP_FRAME_PADDING + 8) },
						Children = {
							mapScroll,
						},
					}),
				},
			},
			-- Bottom Legend / Completion Banner (leaves room above Studio DevDebugBar)
			scope:New "TextLabel" {
				Name = "MapFooter",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = scope:Computed(function(use)
					return UDim2.new(0.5, 0, 1, if use(isShortScreen) then -3 else -50)
				end),
				Size = UDim2.new(1, -32, 0, 22),
				BackgroundTransparency = 1,
				FontFace = Theme.Fonts.Body,
				Text = scope:Computed(function(use)
					local lang = use(state.Language)
					return if use(isMapCompleted)
						then Localization.t(lang, "map_completed_banner")
						else Localization.t(lang, "map_legend")
				end),
				TextColor3 = scope:Computed(function(use)
					return if use(isMapCompleted) then Theme.Colors.Success else Theme.Colors.TextSecondary
				end),
				TextSize = 13,
			},
		},
	} :: Frame
end

return RouteMapScreen
