--!strict
-- Imperative 2D Stage Renderer mounted inside StageScaler.StageRoot (480x224 scaled by min(W/288, H/200)).
-- Implements exact coordinates & layering from docs/README.md and Map01Assets.luau:
--   - Walk scene: WalkGround (240x224 tile) -> EdgeTop (480x88 @ y=0) -> Y-Sorted Team (y=115..145) -> EdgeBottom (480x76 @ y=148)
--   - Battle scene: Ground (480x224) -> EdgeBack -> Grid 15x7 (18x18 @ 105,46) -> Y-Sorted Units -> EdgeFront.
-- Automatically switches between uploaded Pixel Art (AssetRegistry) and MoodBoard Wireframe Fallback.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Map01Assets = require(ReplicatedStorage.Shared.Config.Map01Assets)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local EnemyData = require(ReplicatedStorage.Shared.Data.EnemyData)

local ClientRoot = script.Parent.Parent
local StageScaler = require(ClientRoot.Engine2D.StageScaler)
local SpritePlayer = require(ClientRoot.Engine2D.SpritePlayer)
local GameClientService = require(ClientRoot.Services.GameClientService)

type StageDef = Types.StageDef
type RunHeroInstance = Types.RunHeroInstance
type CombatPlacement = Types.CombatPlacement
type EnemyDef = Types.EnemyDef
type StageScalerInstance = StageScaler.StageScalerInstance
type SpritePlayerInstance = SpritePlayer.SpritePlayerInstance

export type BattlePrepCallbacks = {
	OnHeroCellTap: (col: number, row: number) -> (),
	OnDeployedHeroDragStart: (instanceId: string, startPos: Vector2) -> (),
	OnEnemyTap: (enemy: EnemyDef) -> (),
}

export type BattlePrepStageHandle = {
	SyncHeroes: (self: BattlePrepStageHandle, placements: { CombatPlacement }, team: { RunHeroInstance }) -> (),
	SetHighlights: (
		self: BattlePrepStageHandle,
		selectedCell: { col: number, row: number }?,
		rangeCells: { { col: number, row: number } }?,
		canPlaceMode: boolean
	) -> (),
	HitTestHeroCell: (self: BattlePrepStageHandle, screenPos: Vector2) -> (number?, number?),
	Destroy: (self: BattlePrepStageHandle) -> (),
}

local ZONE_WIREFRAME_COLORS: { [string]: { ground: Color3, edgeTop: Color3, edgeBottom: Color3, heroSide: Color3, enemySide: Color3 } } = {
	m01a_forest = {
		ground = Color3.fromHex("#4a6b48"),
		edgeTop = Color3.fromHex("#2f4a32"),
		edgeBottom = Color3.fromHex("#243b28"),
		heroSide = Color3.fromHex("#3f5c4a"),
		enemySide = Color3.fromHex("#5c4a3f"),
	},
	m01b_town = {
		ground = Color3.fromHex("#7c6e60"),
		edgeTop = Color3.fromHex("#524844"),
		edgeBottom = Color3.fromHex("#3d3534"),
		heroSide = Color3.fromHex("#5c5a68"),
		enemySide = Color3.fromHex("#785648"),
	},
	m01c_drought = {
		ground = Color3.fromHex("#a67852"),
		edgeTop = Color3.fromHex("#734a34"),
		edgeBottom = Color3.fromHex("#593626"),
		heroSide = Color3.fromHex("#7d6250"),
		enemySide = Color3.fromHex("#9c523c"),
	},
}

local BattleStageView = {}

local function applyAtlasRect(img: ImageLabel, rect: Rect)
	img.ImageRectOffset = rect.Min
	img.ImageRectSize = rect.Max - rect.Min
end

-- =========================================================================
-- 1. Walk Transition 2D Parallax Renderer (480x224, loops 240px / 480px)
-- =========================================================================

function BattleStageView.MountWalkScene(
	stageScaler: StageScalerInstance,
	stageDef: StageDef,
	team: { RunHeroInstance }
): () -> ()
	local palette = ZONE_WIREFRAME_COLORS[stageDef.sceneKey] or ZONE_WIREFRAME_COLORS.m01a_forest
	local container = Instance.new("Frame")
	container.Name = "WalkSceneContainer"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.ClipsDescendants = true
	container.ZIndex = 10
	container.Parent = stageScaler.StageRoot

	local groundId = AssetRegistry.getImageId(stageDef.sceneKey .. "_walk_ground")
	local edgeTopId = AssetRegistry.getImageId(stageDef.sceneKey .. "_walk_edge_top")
	local edgeBottomId = AssetRegistry.getImageId(stageDef.sceneKey .. "_walk_edge_bottom")

	local function createScrollingLayer(
		name: string,
		imageId: string,
		imgSize: Vector2,
		yImgPx: number,
		zIndex: number,
		fallbackColor: Color3,
		stripeColor: Color3
	): GuiObject
		if imageId ~= "" then
			local img = Instance.new("ImageLabel")
			img.Name = name
			img.BackgroundTransparency = 1
			img.Image = imageId
			img.ResampleMode = Enum.ResamplerMode.Pixelated
			img.ScaleType = Enum.ScaleType.Tile
			img.ZIndex = zIndex
			img.Parent = container
			return img
		end

		-- Wireframe scrolling fallback (2x width tiled stripes so scrolling is clearly visible)
		local strip = Instance.new("Frame")
		strip.Name = name
		strip.BackgroundColor3 = fallbackColor
		strip.BorderSizePixel = 0
		strip.ZIndex = zIndex
		strip.Parent = container

		for i = 0, 15 do
			local mark = Instance.new("Frame")
			mark.Size = UDim2.new(1 / 16, -4, 0.35, 0)
			mark.Position = UDim2.new(i / 16, 2, if i % 2 == 0 then 0.12 else 0.52, 0)
			mark.BackgroundColor3 = stripeColor
			mark.BackgroundTransparency = 0.55
			mark.BorderSizePixel = 0
			mark.Parent = strip
		end

		return strip
	end

	local groundLayer = createScrollingLayer(
		"WalkGround",
		groundId,
		Vector2.new(240, 224),
		0,
		Theme.StageZIndex.Ground,
		palette.ground,
		palette.edgeTop
	)
	local topEdgeLayer = createScrollingLayer(
		"WalkEdgeTop",
		edgeTopId,
		Vector2.new(480, 88),
		0,
		Theme.StageZIndex.EdgeBack,
		palette.edgeTop,
		Theme.Colors.BorderDark
	)
	local bottomEdgeLayer = createScrollingLayer(
		"WalkEdgeBottom",
		edgeBottomId,
		Vector2.new(480, 76),
		148,
		Theme.StageZIndex.EdgeFront,
		palette.edgeBottom,
		Theme.Colors.BorderDark
	)

	-- Mount marching Team Sprites in center (feet y = 115..145 per docs/README.md)
	local sprites: { { holder: Frame, player: SpritePlayerInstance, imgPos: Vector2 } } = {}
	-- Two columns by three rows; larger bodies walk in the back row so they don't hide the others
	local count = math.min(#team, 6)
	local marchers = table.move(team, 1, count, 1, {})
	local function getBodyHeight(inst: RunHeroInstance): number
		local def = HeroData.ById[inst.heroId]
		return if def then AssetRegistry.getBodySize(def.spriteId).Y else 0
	end
	local marchOrder: { [RunHeroInstance]: number } = {}
	for i, inst in ipairs(marchers) do
		marchOrder[inst] = i
	end
	table.sort(marchers, function(a, b)
		local aHeight, bHeight = getBodyHeight(a), getBodyHeight(b)
		if aHeight ~= bHeight then
			return aHeight > bHeight
		end
		return marchOrder[a] < marchOrder[b]
	end)
	local function getMarchX(i: number): number
		return -((i - 1) % 2) * 46 - math.floor((i - 1) / 2) * 18
	end
	local minX = 0
	for i = 1, count do
		minX = math.min(minX, getMarchX(i))
	end

	for i = 1, count do
		local heroInst = marchers[i]
		local heroDef = HeroData.ById[heroInst.heroId]
		local spec = if heroDef then AssetRegistry.getSpriteSpec(heroDef.spriteId) else nil
		if spec then
			local rowOffset = math.floor((i - 1) / 2)
			local footY = 120 + rowOffset * 11 -- 120, 131, 142 (strictly inside 115..145)
			local footX = Theme.Stage.FullSize.X / 2 + getMarchX(i) - minX / 2

			local holder = Instance.new("Frame")
			holder.Name = "WalkHero_" .. tostring(i)
			holder.AnchorPoint = Vector2.new(0.5, 1)
			holder.Size = UDim2.fromOffset(1, 1)
			holder.BackgroundTransparency = 1
			holder.ZIndex = Theme.StageZIndex.UnitsBase + rowOffset * 10 + i
			holder.Parent = container

			local player = SpritePlayer.new(holder, spec)
			player:SetFacing("right")
			player:Play("Walk")
			table.insert(sprites, { holder = holder, player = player, imgPos = Vector2.new(footX, footY) })
		end
	end

	local scrollPx = 0
	local SCROLL_SPEED_PX = 56 -- image pixels per second

	local function applyScrollAndScale(scale: number)
		local gOff = -(scrollPx % 240)
		local eOff = -(scrollPx % 480)

		groundLayer.Position = UDim2.fromOffset(math.round(gOff * scale), 0)
		groundLayer.Size = UDim2.fromOffset(math.round(720 * scale), math.round(224 * scale))
		if groundLayer:IsA("ImageLabel") then
			groundLayer.TileSize = stageScaler:GetTileSize(Vector2.new(240, 224))
		end

		topEdgeLayer.Position = UDim2.fromOffset(math.round(eOff * scale), 0)
		topEdgeLayer.Size = UDim2.fromOffset(math.round(960 * scale), math.round(88 * scale))
		if topEdgeLayer:IsA("ImageLabel") then
			topEdgeLayer.TileSize = stageScaler:GetTileSize(Vector2.new(480, 88))
		end

		bottomEdgeLayer.Position = UDim2.fromOffset(math.round(eOff * scale), math.round(148 * scale))
		bottomEdgeLayer.Size = UDim2.fromOffset(math.round(960 * scale), math.round(76 * scale))
		if bottomEdgeLayer:IsA("ImageLabel") then
			bottomEdgeLayer.TileSize = stageScaler:GetTileSize(Vector2.new(480, 76))
		end

		for _, entry in ipairs(sprites) do
			entry.holder.Position = UDim2.fromOffset(
				math.round(entry.imgPos.X * scale),
				math.round(entry.imgPos.Y * scale)
			)
			entry.player:SetScale(scale)
		end
	end

	local unbindScale = stageScaler:OnScaleChanged(applyScrollAndScale)
	local stepConn = RunService.RenderStepped:Connect(function(dt: number)
		scrollPx += dt * SCROLL_SPEED_PX
		applyScrollAndScale(stageScaler:GetScale())
	end)

	return function()
		stepConn:Disconnect()
		unbindScale()
		for _, entry in ipairs(sprites) do
			entry.player:Destroy()
		end
		container:Destroy()
	end
end

-- =========================================================================
-- 2. Battle Prep 15x7 Stage Renderer (480x224, Grid 18x18 @ 105, 46)
-- =========================================================================

-- Ground, edges and boss crater, shared by BattlePrep and the fight replay
local function mountField(container: Frame, stageDef: StageDef)
	local palette = ZONE_WIREFRAME_COLORS[stageDef.sceneKey] or ZONE_WIREFRAME_COLORS.m01a_forest

	-- 1. Ground Layer (ZIndex 10)
	local groundKey = stageDef.bossGroundKey or (stageDef.sceneKey .. "_battle_ground")
	local groundId = AssetRegistry.getImageId(groundKey)
	if groundId ~= "" then
		local groundImg = Instance.new("ImageLabel")
		groundImg.Name = "BattleGround"
		groundImg.Size = UDim2.fromScale(1, 1)
		groundImg.BackgroundTransparency = 1
		groundImg.Image = groundId
		groundImg.ResampleMode = Enum.ResamplerMode.Pixelated
		groundImg.ZIndex = Theme.StageZIndex.Ground
		groundImg.Parent = container
	else
		local groundFrame = Instance.new("Frame")
		groundFrame.Name = "BattleGroundWireframe"
		groundFrame.Size = UDim2.fromScale(1, 1)
		groundFrame.BackgroundColor3 = palette.ground
		groundFrame.BorderSizePixel = 0
		groundFrame.ZIndex = Theme.StageZIndex.Ground
		groundFrame.Parent = container

		-- Subtle edge top/bottom wireframe strips
		local topStrip = Instance.new("Frame")
		topStrip.Size = UDim2.fromScale(1, 48 / 224)
		topStrip.BackgroundColor3 = palette.edgeTop
		topStrip.BorderSizePixel = 0
		topStrip.Parent = groundFrame

		local botStrip = Instance.new("Frame")
		botStrip.AnchorPoint = Vector2.new(0, 1)
		botStrip.Position = UDim2.fromScale(0, 1)
		botStrip.Size = UDim2.fromScale(1, 52 / 224)
		botStrip.BackgroundColor3 = palette.edgeBottom
		botStrip.BorderSizePixel = 0
		botStrip.Parent = groundFrame

		-- Boss crater marker centered at (312, 110) per docs/README.md
		if stageDef.isBossStage then
			local crater = Instance.new("Frame")
			crater.Name = "BossCrater"
			crater.AnchorPoint = Vector2.new(0.5, 0.5)
			crater.Position = UDim2.fromScale(312 / 480, 110 / 224)
			crater.Size = UDim2.fromScale(72 / 480, 56 / 224)
			crater.BackgroundColor3 = Theme.Colors.DangerDark
			crater.BackgroundTransparency = 0.55
			crater.BorderSizePixel = 0
			crater.Parent = groundFrame
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 2
			stroke.Color = Theme.Colors.Danger
			stroke.Transparency = 0.35
			stroke.Parent = crater
		end
	end

	-- 2. Edge Back (ZIndex 20) & Edge Front (ZIndex 300) when real assets are uploaded
	local edgeBackId = AssetRegistry.getImageId(stageDef.sceneKey .. "_battle_edge_back")
	if edgeBackId ~= "" then
		local eb = Instance.new("ImageLabel")
		eb.Name = "EdgeBack"
		eb.Size = UDim2.fromScale(1, 1)
		eb.BackgroundTransparency = 1
		eb.Image = edgeBackId
		eb.ResampleMode = Enum.ResamplerMode.Pixelated
		eb.ZIndex = Theme.StageZIndex.EdgeBack
		eb.Parent = container
	end

	local edgeFrontId = AssetRegistry.getImageId(stageDef.sceneKey .. "_battle_edge_front")
	if edgeFrontId ~= "" then
		local ef = Instance.new("ImageLabel")
		ef.Name = "EdgeFront"
		ef.Size = UDim2.fromScale(1, 1)
		ef.BackgroundTransparency = 1
		ef.Image = edgeFrontId
		ef.ResampleMode = Enum.ResamplerMode.Pixelated
		ef.ZIndex = Theme.StageZIndex.EdgeFront
		ef.Active = false
		ef.Parent = container
	end
end

BattleStageView.MountField = mountField

function BattleStageView.MountBattlePrepStage(
	stageScaler: StageScalerInstance,
	stageDef: StageDef,
	callbacks: BattlePrepCallbacks
): BattlePrepStageHandle
	local palette = ZONE_WIREFRAME_COLORS[stageDef.sceneKey] or ZONE_WIREFRAME_COLORS.m01a_forest
	local container = Instance.new("Frame")
	container.Name = "BattlePrepStage"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.ClipsDescendants = true
	container.ZIndex = 10
	container.Parent = stageScaler.StageRoot

	mountField(container, stageDef)

	-- 3. Grid Layer (15x7 @ 105, 46, cell 18x18, ZIndex 30)
	local gridCellsImageId = AssetRegistry.getImageId("ui_grid_cells")
	local bonusSet: { [string]: boolean } = {}
	for _, tile in ipairs(stageDef.bonusExpTiles) do
		bonusSet[tile.col .. "_" .. tile.row] = true
	end

	type CellVisual = {
		col: number,
		row: number,
		button: TextButton,
		atlasImg: ImageLabel?,
		stroke: UIStroke?,
		bonusTag: TextLabel?,
	}
	local gridCells: { [string]: CellVisual } = {}

	for r = 0, Theme.Stage.GridRows - 1 do
		for c = 0, Theme.Stage.GridCols - 1 do
			local key = c .. "_" .. r
			local isHeroSide = (c <= Theme.Stage.HeroMaxCol)
			local isEnemySide = (c >= Theme.Stage.EnemyMinCol)
			local isBonus = isHeroSide and (bonusSet[key] == true)

			local btn = Instance.new("TextButton")
			btn.Name = "Cell_" .. key
			btn.Text = ""
			btn.AutoButtonColor = false
			btn.BorderSizePixel = 0
			btn.ZIndex = Theme.StageZIndex.GridCells
			btn.Active = isHeroSide
			btn.Parent = container

			local atlasImg: ImageLabel? = nil
			local stroke: UIStroke? = nil
			if gridCellsImageId ~= "" then
				btn.BackgroundTransparency = 1
				local img = Instance.new("ImageLabel")
				img.Size = UDim2.fromScale(1, 1)
				img.BackgroundTransparency = 1
				img.Image = gridCellsImageId
				img.ResampleMode = Enum.ResamplerMode.Pixelated
				local rectName = if isBonus then "bonus" elseif isEnemySide then "enemy" else "normal"
				applyAtlasRect(img, Map01Assets.Rects.ui_grid_cells[rectName])
				img.Parent = btn
				atlasImg = img
			else
				if isHeroSide then
					btn.BackgroundColor3 = if isBonus then Color3.fromHex("#3a6e7a") else palette.heroSide
					btn.BackgroundTransparency = 0.42
				elseif isEnemySide then
					btn.BackgroundColor3 = palette.enemySide
					btn.BackgroundTransparency = 0.55
				else
					-- Center neutral divider column (c = 7)
					btn.BackgroundColor3 = Theme.Colors.BackdropDark
					btn.BackgroundTransparency = 0.78
				end

				local st = Instance.new("UIStroke")
				st.Thickness = 1
				st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				st.Color = if isBonus
					then Theme.Colors.AccentCyan
					elseif isHeroSide then Theme.Colors.BorderLight
					elseif isEnemySide then Theme.Colors.Danger
					else Theme.Colors.BorderDark
				st.Transparency = if isHeroSide then 0.25 else 0.65
				st.Parent = btn
				stroke = st
			end

			local bonusTag: TextLabel? = nil
			if isBonus then
				local lbl = Instance.new("TextLabel")
				lbl.Name = "BonusTag"
				lbl.Size = UDim2.fromScale(1, 0.4)
				lbl.Position = UDim2.fromScale(0, 0.04)
				lbl.BackgroundTransparency = 1
				lbl.FontFace = Theme.Fonts.Mono
				lbl.Text = "+EXP"
				lbl.TextColor3 = Theme.Colors.AccentCyan
				lbl.TextScaled = true
				lbl.ZIndex = 2
				lbl.Parent = btn
				bonusTag = lbl
			end

			if isHeroSide then
				btn.Activated:Connect(function()
					callbacks.OnHeroCellTap(c, r)
				end)
			end

			gridCells[key] = {
				col = c,
				row = r,
				button = btn,
				atlasImg = atlasImg,
				stroke = stroke,
				bonusTag = bonusTag,
			}
		end
	end

	-- 4. Enemy Units (Static during BattlePrep, facing left, clickable to inspect)
	type UnitVisual = {
		holder: Frame,
		player: SpritePlayerInstance,
		hitButton: TextButton,
		col: number,
		row: number,
		span: number,
		gridScale: number,
		isBoss: boolean,
	}
	local enemyVisuals: { UnitVisual } = {}

	for idx, spawn in ipairs(stageDef.enemies) do
		local enemyDef = EnemyData.ById[spawn.enemyId]
		local spec = if enemyDef then AssetRegistry.getSpriteSpec(enemyDef.spriteId) else nil
		if enemyDef and spec then
			local holder = Instance.new("Frame")
			holder.Name = "Enemy_" .. tostring(idx)
			holder.AnchorPoint = Vector2.new(0.5, 1)
			holder.Size = UDim2.fromOffset(1, 1)
			holder.BackgroundTransparency = 1
			holder.ZIndex = stageScaler:GetUnitZIndex(spawn.row + enemyDef.gridSpan - 1, idx)
			holder.Parent = container

			local player = SpritePlayer.new(holder, spec)
			player:SetFacing("left")
			player:Play("Idle")

			-- Mini HP bar above enemy
			local hpTrack = Instance.new("Frame")
			hpTrack.Name = "HpBar"
			hpTrack.AnchorPoint = Vector2.new(0.5, 1)
			hpTrack.Position = UDim2.new(0.5, 0, 0, -2)
			hpTrack.Size = UDim2.new(0.85, 0, 0, if enemyDef.isBoss then 7 else 4)
			hpTrack.BackgroundColor3 = Theme.Colors.BorderDark
			hpTrack.BorderSizePixel = 0
			hpTrack.ZIndex = 8
			hpTrack.Parent = player:GetBody()

			-- Dark outline keeps the bar readable on the orange enemy tiles
			local hpStroke = Instance.new("UIStroke")
			hpStroke.Thickness = 1
			hpStroke.Color = Theme.Colors.BorderDark
			hpStroke.Parent = hpTrack

			local hpFill = Instance.new("Frame")
			hpFill.Size = UDim2.fromScale(1, 1)
			hpFill.BackgroundColor3 = Theme.Colors.Danger
			hpFill.BorderSizePixel = 0
			hpFill.Parent = hpTrack

			-- Tap-to-inspect button, exactly the enemy's own cell(s) so neighbors stay tappable
			local hitBtn = Instance.new("TextButton")
			hitBtn.Name = "InspectBtn"
			hitBtn.AnchorPoint = Vector2.new(0.5, 1)
			hitBtn.BackgroundTransparency = 1
			hitBtn.Text = ""
			hitBtn.ZIndex = 10
			hitBtn.Parent = holder
			hitBtn.Activated:Connect(function()
				callbacks.OnEnemyTap(enemyDef)
			end)

			table.insert(enemyVisuals, {
				holder = holder,
				player = player,
				hitButton = hitBtn,
				col = spawn.col,
				row = spawn.row,
				span = enemyDef.gridSpan,
				gridScale = spec.gridScale or 1,
				isBoss = enemyDef.isBoss,
			})
		end
	end

	-- 5. Deployed Hero Units (rebuilt cleanly via SyncHeroes)
	local heroVisuals: { UnitVisual } = {}

	local function positionUnitVisual(u: UnitVisual, scale: number)
		local origin = Theme.Stage.GridOrigin
		local cell = Theme.Stage.CellSize
		-- Foot sits horizontally centered across span cells, near bottom edge of bottom-most row
		local centerX = origin.X + (u.col + u.span * 0.5) * cell
		local footLift = 2
		local footY = origin.Y + (u.row + u.span) * cell - footLift
		u.holder.Position = UDim2.fromOffset(math.round(centerX * scale), math.round(footY * scale))
		u.player:SetScale(scale * u.gridScale)
		local hitPx = math.round(u.span * cell * scale)
		u.hitButton.Position = UDim2.new(0.5, 0, 1, math.round(footLift * scale))
		u.hitButton.Size = UDim2.fromOffset(hitPx, hitPx)
	end

	local function applyLayout(scale: number)
		local cellPx = math.round(Theme.Stage.CellSize * scale)
		for _, cell in pairs(gridCells) do
			cell.button.Position = stageScaler:GridCellToPosition(cell.col, cell.row)
			cell.button.Size = UDim2.fromOffset(cellPx, cellPx)
		end
		for _, e in ipairs(enemyVisuals) do
			positionUnitVisual(e, scale)
		end
		for _, h in ipairs(heroVisuals) do
			positionUnitVisual(h, scale)
		end
	end

	local unbindScale = stageScaler:OnScaleChanged(applyLayout)

	local handle: any = {}

	function handle:SyncHeroes(placements: { CombatPlacement }, team: { RunHeroInstance })
		for _, h in ipairs(heroVisuals) do
			h.player:Destroy()
			h.holder:Destroy()
		end
		table.clear(heroVisuals)

		local teamById: { [string]: RunHeroInstance } = {}
		for _, inst in ipairs(team) do
			teamById[inst.instanceId] = inst
		end

		local scale = stageScaler:GetScale()
		for idx, p in ipairs(placements) do
			local inst = teamById[p.instanceId]
			local heroDef = if inst then HeroData.ById[inst.heroId] else nil
			local spec = if heroDef then AssetRegistry.getSpriteSpec(heroDef.spriteId) else nil
			if inst and heroDef and spec then
				local holder = Instance.new("Frame")
				holder.Name = "Hero_" .. inst.instanceId
				holder.AnchorPoint = Vector2.new(0.5, 1)
				holder.Size = UDim2.fromOffset(1, 1)
				holder.BackgroundTransparency = 1
				holder.ZIndex = stageScaler:GetUnitZIndex(p.row, 5 + idx)
				holder.Parent = container

				local player = SpritePlayer.new(holder, spec)
				player:SetFacing("right")
				player:Play("Idle")

				-- Mini HP bar showing persistent HP carried across stages
				local maxHp = GameClientService.GetHeroMaxHp(inst)
				local hpRatio = math.clamp(inst.currentHp / math.max(1, maxHp), 0, 1)

				local hpTrack = Instance.new("Frame")
				hpTrack.Name = "HpBar"
				hpTrack.AnchorPoint = Vector2.new(0.5, 1)
				hpTrack.Position = UDim2.new(0.5, 0, 0, -2)
				hpTrack.Size = UDim2.new(0.85, 0, 0, 4)
				hpTrack.BackgroundColor3 = Theme.Colors.BorderDark
				hpTrack.BorderSizePixel = 0
				hpTrack.ZIndex = 8
				hpTrack.Parent = player:GetBody()

				local hpFill = Instance.new("Frame")
				hpFill.Size = UDim2.fromScale(hpRatio, 1)
				hpFill.BackgroundColor3 = Theme.Colors.Success
				hpFill.BorderSizePixel = 0
				hpFill.Parent = hpTrack

				-- Drag / Tap handle, exactly the hero's own cell so neighbors stay tappable
				local dragBtn = Instance.new("TextButton")
				dragBtn.Name = "DragHandle"
				dragBtn.AnchorPoint = Vector2.new(0.5, 1)
				dragBtn.BackgroundTransparency = 1
				dragBtn.Text = ""
				dragBtn.ZIndex = 10
				dragBtn.Parent = holder

				dragBtn.InputBegan:Connect(function(input: InputObject)
					-- A finger sliding onto this hero mid-drag also fires InputBegan, with state Change
					if input.UserInputState ~= Enum.UserInputState.Begin then
						return
					end
					if
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					then
						callbacks.OnDeployedHeroDragStart(
							inst.instanceId,
							Vector2.new(input.Position.X, input.Position.Y)
						)
					end
				end)

				local vis: UnitVisual = {
					holder = holder,
					player = player,
					hitButton = dragBtn,
					col = p.col,
					row = p.row,
					span = 1,
					gridScale = spec.gridScale or 1,
					isBoss = false,
				}
				positionUnitVisual(vis, scale)
				table.insert(heroVisuals, vis)
			end
		end
	end

	function handle:SetHighlights(
		selectedCell: { col: number, row: number }?,
		rangeCells: { { col: number, row: number } }?,
		canPlaceMode: boolean
	)
		local rangeSet: { [string]: boolean } = {}
		if rangeCells then
			for _, rc in ipairs(rangeCells) do
				rangeSet[rc.col .. "_" .. rc.row] = true
			end
		end

		for key, cell in pairs(gridCells) do
			local isHeroSide = (cell.col <= Theme.Stage.HeroMaxCol)
			local isEnemySide = (cell.col >= Theme.Stage.EnemyMinCol)
			local isBonus = isHeroSide and (bonusSet[key] == true)
			local isSelected = selectedCell ~= nil
				and selectedCell.col == cell.col
				and selectedCell.row == cell.row
			local isInRange = (rangeSet[key] == true)

			if cell.atlasImg then
				local rectName = "normal"
				if isSelected then
					rectName = "selected"
				elseif isInRange then
					rectName = "range"
				elseif isBonus then
					rectName = "bonus"
				elseif isEnemySide then
					rectName = "enemy"
				end
				applyAtlasRect(cell.atlasImg, Map01Assets.Rects.ui_grid_cells[rectName])
			else
				if isSelected then
					cell.button.BackgroundColor3 = Theme.Colors.AccentGold
					cell.button.BackgroundTransparency = 0.25
					if cell.stroke then
						cell.stroke.Color = Theme.Colors.AccentGold
						cell.stroke.Transparency = 0
					end
				elseif isInRange then
					cell.button.BackgroundColor3 = Theme.Colors.AccentOrange
					cell.button.BackgroundTransparency = 0.35
					if cell.stroke then
						cell.stroke.Color = Theme.Colors.AccentGold
						cell.stroke.Transparency = 0.1
					end
				elseif isHeroSide then
					cell.button.BackgroundColor3 = if isBonus then Color3.fromHex("#3a6e7a") else palette.heroSide
					cell.button.BackgroundTransparency = if canPlaceMode then 0.26 else 0.45
					if cell.stroke then
						cell.stroke.Color = if canPlaceMode
							then Theme.Colors.AccentCyan
							elseif isBonus then Theme.Colors.AccentCyan
							else Theme.Colors.BorderLight
						cell.stroke.Transparency = if canPlaceMode then 0.05 else 0.3
					end
				elseif isEnemySide then
					cell.button.BackgroundColor3 = palette.enemySide
					cell.button.BackgroundTransparency = 0.55
					if cell.stroke then
						cell.stroke.Color = Theme.Colors.Danger
						cell.stroke.Transparency = 0.65
					end
				else
					cell.button.BackgroundColor3 = Theme.Colors.BackdropDark
					cell.button.BackgroundTransparency = 0.78
					if cell.stroke then
						cell.stroke.Color = Theme.Colors.BorderDark
						cell.stroke.Transparency = 0.65
					end
				end
			end
		end
	end

	function handle:HitTestHeroCell(screenPos: Vector2): (number?, number?)
		for _, cell in pairs(gridCells) do
			if cell.col <= Theme.Stage.HeroMaxCol then
				local p = cell.button.AbsolutePosition
				local s = cell.button.AbsoluteSize
				if
					screenPos.X >= p.X
					and screenPos.X <= p.X + s.X
					and screenPos.Y >= p.Y
					and screenPos.Y <= p.Y + s.Y
				then
					return cell.col, cell.row
				end
			end
		end
		return nil, nil
	end

	function handle:Destroy()
		unbindScale()
		for _, e in ipairs(enemyVisuals) do
			e.player:Destroy()
		end
		for _, h in ipairs(heroVisuals) do
			h.player:Destroy()
		end
		container:Destroy()
	end

	return handle :: BattlePrepStageHandle
end

return BattleStageView
