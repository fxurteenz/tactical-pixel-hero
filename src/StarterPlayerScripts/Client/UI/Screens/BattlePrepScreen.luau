--!strict
-- Screen 6: BattlePrepScreen (Tactical 7x7 Team Deployment before Combat).
-- Features:
--   - Renders 480x224 Stage with 15x7 18x18 Grid via BattleStageView on StageLayer
--   - Dual Input: Drag-and-Drop (with OverlayLayer Drag Ghost + live Attack Range highlight) AND Tap-to-Place/Move
--   - Real-time Supply Cap validation (respects Featherweight 1-supply skill immediately)
--   - Tap any Enemy/Boss on right side (c=8..14) to inspect HP/ATK/Range/Description
--   - Bottom Hero Team Dock + quick Skill modal button + "⚔ Start Battle!" CTA.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local StageData = require(ReplicatedStorage.Shared.Data.StageData)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Targeting = require(ReplicatedStorage.Shared.Combat.Targeting)

local ClientRoot = script.Parent.Parent.Parent
local StageScaler = require(ClientRoot.Engine2D.StageScaler)
local SpritePlayer = require(ClientRoot.Engine2D.SpritePlayer)
local BattleStageView = require(ClientRoot.Engine2D.BattleStageView)
local GameClientService = require(ClientRoot.Services.GameClientService)
local AudioService = require(ClientRoot.Services.AudioService)

local UIRoot = script.Parent.Parent
local AppState = require(UIRoot.AppState)
local ShortScreen = require(UIRoot.ShortScreen)
local RunTopBar = require(UIRoot.Components.RunTopBar)
local PixelPanel = require(UIRoot.Components.PixelPanel)
local PixelButton = require(UIRoot.Components.PixelButton)
local SpritePreview = require(UIRoot.Components.SpritePreview)

type Scope = Fusion.Scope<typeof(Fusion)>
type AppStateInstance = AppState.AppStateInstance
type StageScalerInstance = StageScaler.StageScalerInstance
type RunHeroInstance = Types.RunHeroInstance
type CombatPlacement = Types.CombatPlacement
type EnemyDef = Types.EnemyDef

export type BattlePrepParams = {
	AppState: AppStateInstance,
	StageScaler: StageScalerInstance,
	OverlayLayer: ScreenGui,
	StageNumber: number,
	OnBackToMap: () -> (),
	OnOpenTeamSkill: (heroInstanceId: string?) -> (),
	OnOpenSettings: () -> (),
	OnStartBattle: (placements: { CombatPlacement }) -> (),
}

-- Tiles the hero can hit from (col, row), diagonals included; same rule as the fight
local function computeRangeCells(heroId: string, col: number, row: number): { { col: number, row: number } }
	local def = HeroData.ById[heroId]
	if not def then
		return {}
	end
	return Targeting.getCellsInRange(col, row, def.baseStats.range, Theme.Stage.GridCols, Theme.Stage.GridRows)
end

local function BattlePrepScreen(scope: Scope, params: BattlePrepParams): Frame
	local state = params.AppState
	local stageDef = StageData.getStage(params.StageNumber)

	-- Auto-deploy starter hero #1 at (col=5, row=3) so player sees immediate tactical preview
	local initialPlacements: { CombatPlacement } = {}
	local runInit = Fusion.peek(state.ActiveRun)
	local lastPlacements = if runInit and runInit.pendingBattle then runInit.pendingBattle.placements else nil
	if runInit and lastPlacements then
		-- Retrying after a defeat: start from the placement that lost
		for _, inst in ipairs(runInit.team) do
			local cell = lastPlacements[inst.instanceId]
			if cell then
				table.insert(initialPlacements, { instanceId = inst.instanceId, col = cell.col, row = cell.row })
			end
		end
	elseif runInit and runInit.team[1] then
		table.insert(initialPlacements, {
			instanceId = runInit.team[1].instanceId,
			col = 5,
			row = 3,
		})
	end

	local placementsVal = scope:Value(initialPlacements)
	local selectedHeroIdVal = scope:Value(nil :: string?)
	local inspectedEnemyVal = scope:Value(nil :: EnemyDef?)
	local warningTextVal = scope:Value("")

	local teamList = scope:Computed(function(use): { RunHeroInstance }
		local run = use(state.ActiveRun)
		return if run then run.team else {}
	end)

	local supplyCap = scope:Computed(function(use): number
		local run = use(state.ActiveRun)
		return if run then run.supplyCap else 5
	end)

	local supplyUsed = scope:Computed(function(use): number
		local placements = use(placementsVal)
		local team = use(teamList)
		local byId: { [string]: RunHeroInstance } = {}
		for _, h in ipairs(team) do
			byId[h.instanceId] = h
		end
		local total = 0
		for _, p in ipairs(placements) do
			local inst = byId[p.instanceId]
			if inst then
				total += GameClientService.GetHeroSupplyCost(inst)
			end
		end
		return total
	end)

	local canStartBattle = scope:Computed(function(use): boolean
		local placements = use(placementsVal)
		return #placements >= 1 and use(supplyUsed) <= use(supplyCap)
	end)

	-- Placement helpers
	local function findPlacementByHero(list: { CombatPlacement }, instanceId: string): (number?, CombatPlacement?)
		for i, p in ipairs(list) do
			if p.instanceId == instanceId then
				return i, p
			end
		end
		return nil, nil
	end

	local function findPlacementAtCell(list: { CombatPlacement }, col: number, row: number): (number?, CombatPlacement?)
		for i, p in ipairs(list) do
			if p.col == col and p.row == row then
				return i, p
			end
		end
		return nil, nil
	end

	local function findTeamHero(instanceId: string): RunHeroInstance?
		for _, h in ipairs(Fusion.peek(teamList)) do
			if h.instanceId == instanceId then
				return h
			end
		end
		return nil
	end

	local function benchHero(instanceId: string)
		local list = table.clone(Fusion.peek(placementsVal))
		local idx = findPlacementByHero(list, instanceId)
		if idx then
			table.remove(list, idx)
			placementsVal:set(list)
			warningTextVal:set("")
			AudioService.playSfx("click")
		end
	end

	local function tryPlaceOrSwap(instanceId: string, col: number, row: number): boolean
		local list = table.clone(Fusion.peek(placementsVal))
		local existingIdx, existingP = findPlacementByHero(list, instanceId)
		local occupantIdx, occupantP = findPlacementAtCell(list, col, row)

		if existingIdx and existingP then
			-- Already deployed: moving or swapping costs 0 extra supply
			if occupantIdx and occupantP and occupantIdx ~= existingIdx then
				local oldCol, oldRow = existingP.col, existingP.row
				list[existingIdx] = { instanceId = existingP.instanceId, col = col, row = row }
				list[occupantIdx] = { instanceId = occupantP.instanceId, col = oldCol, row = oldRow }
			else
				list[existingIdx] = { instanceId = existingP.instanceId, col = col, row = row }
			end
			placementsVal:set(list)
			warningTextVal:set("")
			AudioService.playSfx("confirm")
			return true
		end

		-- Deploying from bench: validate Supply Cap
		local heroInst = findTeamHero(instanceId)
		if not heroInst then
			return false
		end
		local addCost = GameClientService.GetHeroSupplyCost(heroInst)
		local removeCost = 0
		if occupantIdx and occupantP then
			local occInst = findTeamHero(occupantP.instanceId)
			if occInst then
				removeCost = GameClientService.GetHeroSupplyCost(occInst)
			end
		end

		local cap = Fusion.peek(supplyCap)
		local nextUsed = Fusion.peek(supplyUsed) + addCost - removeCost
		if nextUsed > cap then
			local lang = Fusion.peek(state.Language)
			warningTextVal:set(Localization.format(lang, "prep_supply_full", {
				used = nextUsed,
				cap = cap,
			}))
			AudioService.playSfx("error")
			return false
		end

		if occupantIdx then
			list[occupantIdx] = { instanceId = instanceId, col = col, row = row }
		else
			table.insert(list, { instanceId = instanceId, col = col, row = row })
		end
		placementsVal:set(list)
		warningTextVal:set("")
		AudioService.playSfx("confirm")
		return true
	end

	-- Drag-and-Drop State (renders Ghost inside OverlayLayer DisplayOrder=40)
	local draggingHeroId: string? = nil
	local dragStartPos: Vector2? = nil
	local isDragActive = false
	local dragGhost: Frame? = nil
	local dragGhostSprite: SpritePlayer.SpritePlayerInstance? = nil
	local stageHandle: BattleStageView.BattlePrepStageHandle

	local function destroyDragGhost()
		if dragGhostSprite then
			dragGhostSprite:Destroy()
			dragGhostSprite = nil
		end
		if dragGhost then
			dragGhost:Destroy()
			dragGhost = nil
		end
	end

	local function clearDragGhost()
		destroyDragGhost()
		draggingHeroId = nil
		dragStartPos = nil
		isDragActive = false
	end

	local function refreshStageHighlights(hoverCol: number?, hoverRow: number?)
		local activeHeroInstId = draggingHeroId or Fusion.peek(selectedHeroIdVal)
		if activeHeroInstId then
			local inst = findTeamHero(activeHeroInstId)
			if inst then
				local col = hoverCol
				local row = hoverRow
				if not col or not row then
					local _, p = findPlacementByHero(Fusion.peek(placementsVal), activeHeroInstId)
					if p then
						col, row = p.col, p.row
					end
				end
				if col and row then
					stageHandle:SetHighlights(
						{ col = col, row = row },
						computeRangeCells(inst.heroId, col, row),
						true
					)
				else
					stageHandle:SetHighlights(nil, nil, true)
				end
				return
			end
		end
		stageHandle:SetHighlights(nil, nil, false)
	end

	local function createDragGhost(instanceId: string, pos: Vector2)
		destroyDragGhost()
		local inst = findTeamHero(instanceId)
		local def = if inst then HeroData.ById[inst.heroId] else nil
		local spec = if def then AssetRegistry.getSpriteSpec(def.spriteId) else nil

		local ghost = Instance.new("Frame")
		ghost.Name = "HeroDragGhost"
		ghost.AnchorPoint = Vector2.new(0.5, 0.5)
		ghost.Position = UDim2.fromOffset(pos.X, pos.Y)
		ghost.Size = UDim2.fromOffset(58, 58)
		ghost.BackgroundColor3 = if spec then spec.wireframeColor else Theme.Colors.AccentGold
		ghost.BackgroundTransparency = 0.20
		ghost.BorderSizePixel = 0
		ghost.ZIndex = 90
		ghost.Parent = params.OverlayLayer
		dragGhost = ghost

		if spec and spec.imageId ~= "" then
			ghost.BackgroundTransparency = 1
			local sprite = SpritePlayer.new(ghost, spec)
			sprite:SetScale(2)
			dragGhostSprite = sprite
			return
		end

		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = Theme.Colors.AccentGold
		st.Parent = ghost

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Theme.Fonts.Mono
		lbl.Text = if spec then spec.wireframeLabel else "HERO"
		lbl.TextColor3 = Theme.Colors.TextPrimary
		lbl.TextSize = 16
		lbl.Parent = ghost
	end

	local function beginHeroDrag(instanceId: string, startPos: Vector2)
		draggingHeroId = instanceId
		dragStartPos = startPos
		isDragActive = false
		selectedHeroIdVal:set(instanceId)
		inspectedEnemyVal:set(nil)
		refreshStageHighlights(nil, nil)
	end

	-- Mount 2D Battle Stage on StageLayer (StageRoot 480x224)
	stageHandle = BattleStageView.MountBattlePrepStage(params.StageScaler, stageDef, {
		OnHeroCellTap = function(col: number, row: number)
			inspectedEnemyVal:set(nil)
			local selId = Fusion.peek(selectedHeroIdVal)
			if selId then
				if tryPlaceOrSwap(selId, col, row) then
					refreshStageHighlights(col, row)
				end
			else
				local _, occ = findPlacementAtCell(Fusion.peek(placementsVal), col, row)
				if occ then
					selectedHeroIdVal:set(occ.instanceId)
					refreshStageHighlights(col, row)
				end
			end
		end,
		OnDeployedHeroDragStart = function(instanceId: string, startPos: Vector2)
			beginHeroDrag(instanceId, startPos)
		end,
		OnEnemyTap = function(enemy: EnemyDef)
			selectedHeroIdVal:set(nil)
			inspectedEnemyVal:set(enemy)
			refreshStageHighlights(nil, nil)
			AudioService.playSfx("click")
		end,
	})

	-- Global Pointer Tracking for smooth Drag-and-Drop across Stage + Team Dock
	local moveConn = UserInputService.InputChanged:Connect(function(input: InputObject)
		if not draggingHeroId or not dragStartPos then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		if not isDragActive and (pos - dragStartPos).Magnitude >= 8 then
			isDragActive = true
			createDragGhost(draggingHeroId, pos)
		end
		if isDragActive and dragGhost then
			dragGhost.Position = UDim2.fromOffset(pos.X, pos.Y)
			local hc, hr = stageHandle:HitTestHeroCell(pos)
			refreshStageHighlights(hc, hr)
		end
	end)

	local endConn = UserInputService.InputEnded:Connect(function(input: InputObject)
		if not draggingHeroId then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local heroId = draggingHeroId
		local wasDragging = isDragActive
		local dropPos = Vector2.new(input.Position.X, input.Position.Y)
		clearDragGhost()

		if wasDragging then
			local hc, hr = stageHandle:HitTestHeroCell(dropPos)
			if hc and hr then
				tryPlaceOrSwap(heroId, hc, hr)
			else
				-- Dropped outside the 7x7 hero grid -> return hero to bench
				benchHero(heroId)
			end
		end
		refreshStageHighlights(nil, nil)
	end)

	-- Sync Stage Hero Sprites reactively whenever placements or team change
	local function syncStageNow()
		stageHandle:SyncHeroes(Fusion.peek(placementsVal), Fusion.peek(teamList))
		refreshStageHighlights(nil, nil)
	end
	syncStageNow()

	scope:Observer(placementsVal):onChange(syncStageNow)
	scope:Observer(teamList):onChange(syncStageNow)
	scope:Observer(selectedHeroIdVal):onChange(function()
		refreshStageHighlights(nil, nil)
	end)

	table.insert(scope, function()
		moveConn:Disconnect()
		endConn:Disconnect()
		clearDragGhost()
		stageHandle:Destroy()
	end)

	-- Selected Hero Bench Button visibility
	local isSelectedDeployed = scope:Computed(function(use): boolean
		local selId = use(selectedHeroIdVal)
		if not selId then
			return false
		end
		local idx = findPlacementByHero(use(placementsVal), selId)
		return idx ~= nil
	end)

	-- Enemy Inspection Banner Text
	local enemyInfoBannerText = scope:Computed(function(use): string
		local enemy = use(inspectedEnemyVal)
		if not enemy then
			return ""
		end
		local lang = use(state.Language)
		local prefix = if enemy.isBoss then (Localization.t(lang, "prep_boss_tag") .. " ") else ""
		local baseLine = Localization.format(lang, "prep_enemy_info", {
			name = Localization.t(lang, enemy.nameKey),
			hp = enemy.maxHp,
			atk = enemy.atk,
			range = enemy.range,
		})
		return prefix .. baseLine .. " — " .. Localization.t(lang, enemy.descKey)
	end)

	-- Bottom Team Dock Cards (1..8 heroes)
	local benchCards = scope:ForValues(teamList, function(_use, cardScope, heroInst: RunHeroInstance)
		local heroDef = HeroData.ById[heroInst.heroId]
		local maxHp = GameClientService.GetHeroMaxHp(heroInst)
		local hpRatio = math.clamp(heroInst.currentHp / math.max(1, maxHp), 0, 1)
		local cost = GameClientService.GetHeroSupplyCost(heroInst)

		local isDeployed = cardScope:Computed(function(u)
			return findPlacementByHero(u(placementsVal), heroInst.instanceId) ~= nil
		end)

		local isSelected = cardScope:Computed(function(u)
			return u(selectedHeroIdVal) == heroInst.instanceId
		end)

		local heroName = cardScope:Computed(function(u)
			local lang = u(state.Language)
			return if heroDef then Localization.t(lang, heroDef.nameKey) else heroInst.heroId
		end)

		return cardScope:New "TextButton" {
			Name = "DockHero_" .. heroInst.instanceId,
			Size = UDim2.fromOffset(124, 68),
			BackgroundColor3 = cardScope:Computed(function(u)
				if u(isSelected) then
					return Theme.Colors.PanelSurface
				end
				return if u(isDeployed) then Theme.Colors.PanelSurfaceAlt else Theme.Colors.BgDeep
			end),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			[Fusion.OnEvent "InputBegan"] = function(input: InputObject)
				-- A finger sliding onto this card mid-drag also fires InputBegan, with state Change
				if input.UserInputState ~= Enum.UserInputState.Begin then
					return
				end
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					beginHeroDrag(heroInst.instanceId, Vector2.new(input.Position.X, input.Position.Y))
				end
			end,
			[Fusion.Children] = {
				cardScope:New "UIStroke" {
					Thickness = 2,
					Color = cardScope:Computed(function(u)
						if u(isSelected) then
							return Theme.Colors.AccentGold
						end
						return if u(isDeployed) then Theme.Colors.Success else Theme.Colors.BorderDefault
					end),
				},
				cardScope:New "UIPadding" {
					PaddingTop = UDim.new(0, 4),
					PaddingBottom = UDim.new(0, 4),
					PaddingLeft = UDim.new(0, 6),
					PaddingRight = UDim.new(0, 6),
				},
				-- Mini Sprite
				cardScope:New "Frame" {
					Size = UDim2.fromOffset(36, 36),
					Position = UDim2.fromOffset(0, 2),
					BackgroundColor3 = Theme.Colors.BackdropDark,
					BorderSizePixel = 0,
					[Fusion.Children] = {
						SpritePreview(cardScope, {
							SpriteId = if heroDef then heroDef.spriteId else "hero_human_sword",
							Anim = "Idle",
							Facing = "right",
							PixelScale = 1.0,
							FitArea = if heroDef then AssetRegistry.getBodySize(heroDef.spriteId) else nil,
						}),
					},
				},
				-- Name + Supply + Lv
				cardScope:New "TextLabel" {
					Position = UDim2.fromOffset(42, 0),
					Size = UDim2.new(1, -42, 0, 18),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Heading,
					Text = heroName,
					TextColor3 = Theme.Colors.TextPrimary,
					TextSize = 11,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
				},
				cardScope:New "TextLabel" {
					Position = UDim2.fromOffset(42, 18),
					Size = UDim2.new(1, -42, 0, 14),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Mono,
					Text = string.format("Lv.%d · S:%d", heroInst.level, cost),
					TextColor3 = Theme.Colors.AccentCyan,
					TextSize = 10,
					TextXAlignment = Enum.TextXAlignment.Left,
				},
				-- HP Bar
				cardScope:New "Frame" {
					Position = UDim2.fromOffset(42, 34),
					Size = UDim2.new(1, -42, 0, 5),
					BackgroundColor3 = Theme.Colors.BorderDark,
					BorderSizePixel = 0,
					[Fusion.Children] = {
						cardScope:New "Frame" {
							Size = UDim2.fromScale(hpRatio, 1),
							BackgroundColor3 = Theme.Colors.Success,
							BorderSizePixel = 0,
						},
					},
				},
				-- Bottom Status + Quick Skill Shortcut
				cardScope:New "TextLabel" {
					AnchorPoint = Vector2.new(0, 1),
					Position = UDim2.fromScale(0, 1),
					Size = UDim2.new(0.56, 0, 0, 18),
					BackgroundTransparency = 1,
					FontFace = Theme.Fonts.Heading,
					Text = cardScope:Computed(function(u)
						local lang = u(state.Language)
						return if u(isDeployed)
							then Localization.t(lang, "prep_deployed_badge")
							else Localization.t(lang, "prep_bench_badge")
					end),
					TextColor3 = cardScope:Computed(function(u)
						return if u(isDeployed) then Theme.Colors.Success else Theme.Colors.TextMuted
					end),
					TextSize = 10,
					TextXAlignment = Enum.TextXAlignment.Left,
				},
				cardScope:New "TextButton" {
					Name = "QuickSkillBtn",
					AnchorPoint = Vector2.new(1, 1),
					Position = UDim2.fromScale(1, 1),
					Size = UDim2.fromOffset(44, 18),
					BackgroundColor3 = Theme.Colors.PanelSurface,
					BorderSizePixel = 0,
					FontFace = Theme.Fonts.Mono,
					Text = string.format("★ %d", #heroInst.normalSkills + #heroInst.expanderSkills),
					TextColor3 = Theme.Colors.AccentGold,
					TextSize = 10,
					[Fusion.OnEvent "Activated"] = function()
						params.OnOpenTeamSkill(heroInst.instanceId)
					end,
				},
			},
		}
	end)

	-- Short screens (phones in landscape): the dock sits at the bottom edge and the hint gives way,
	-- so both leave the 7x7 grid tappable. Warnings and enemy info still show.
	local isShortScreen = ShortScreen(scope)

	return scope:New "Frame" {
		Name = "BattlePrepScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[Fusion.Children] = {
			RunTopBar(scope, {
				AppState = state,
				BackLabelKey = "run_map_btn",
				SupplyUsed = supplyUsed,
				OnBack = params.OnBackToMap,
				OnOpenTeamSkill = function()
					params.OnOpenTeamSkill(Fusion.peek(selectedHeroIdVal))
				end,
				OnOpenSettings = params.OnOpenSettings,
			}),
			-- Enemy Inspect Banner OR Supply Warning Pill right under TopBar
			PixelPanel(scope, {
				Name = "InfoBanner",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, Theme.Layout.TopBarHeight + Theme.Layout.SafeMarginY * 2 + 2),
				Size = UDim2.new(0.76, 0, 0, 32),
				Visible = scope:Computed(function(use)
					return not use(isShortScreen) or use(warningTextVal) ~= "" or use(inspectedEnemyVal) ~= nil
				end),
				BackgroundColor3 = Theme.Colors.BackdropDark,
				BackgroundTransparency = 0.14,
				BorderColor3 = scope:Computed(function(use)
					if use(warningTextVal) ~= "" then
						return Theme.Colors.Danger
					elseif use(inspectedEnemyVal) ~= nil then
						return Theme.Colors.AccentOrange
					end
					return Theme.Colors.BorderDefault
				end),
				Padding = 6,
				Children = {
					scope:New "TextLabel" {
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						FontFace = Theme.Fonts.Body,
						Text = scope:Computed(function(use)
							if use(warningTextVal) ~= "" then
								return use(warningTextVal)
							end
							if use(inspectedEnemyVal) ~= nil then
								return use(enemyInfoBannerText)
							end
							return Localization.t(use(state.Language), "prep_tap_hint")
						end),
						TextColor3 = scope:Computed(function(use)
							if use(warningTextVal) ~= "" then
								return Theme.Colors.Danger
							elseif use(inspectedEnemyVal) ~= nil then
								return Theme.Colors.AccentGold
							end
							return Theme.Colors.TextSecondary
						end),
						TextSize = 12,
						TextTruncate = Enum.TextTruncate.AtEnd,
					},
				},
			}),
			-- Bottom Team Dock & Fight CTA (positioned cleanly above Studio DevDebugBar)
			PixelPanel(scope, {
				Name = "BottomDock",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = scope:Computed(function(use)
					return UDim2.new(0.5, 0, 1, if use(isShortScreen) then -2 else -52)
				end),
				Size = scope:Computed(function(use)
					return UDim2.new(1, -24, 0, if use(isShortScreen) then 72 else 84)
				end),
				BackgroundColor3 = Theme.Colors.PanelBg,
				BackgroundTransparency = 0.08,
				BorderColor3 = Theme.Colors.BorderLight,
				Padding = 2,
				Children = {
					-- Scrollable Team Cards (left/center)
					scope:New "ScrollingFrame" {
						Name = "TeamDockScroll",
						Position = UDim2.fromOffset(6, 0),
						Size = UDim2.new(1, -286, 1, 0),
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ScrollingDirection = Enum.ScrollingDirection.X,
						ScrollBarThickness = 4,
						AutomaticCanvasSize = Enum.AutomaticSize.X,
						CanvasSize = UDim2.fromOffset(0, 0),
						[Fusion.Children] = {
							scope:New "UIListLayout" {
								FillDirection = Enum.FillDirection.Horizontal,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 8),
							},
							benchCards,
						},
					},
					-- Right Action Buttons: Optional Bench Button + Prominent Fight CTA
					scope:New "Frame" {
						Name = "FightActions",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -6, 0.5, 0),
						Size = UDim2.fromOffset(264, 62),
						BackgroundTransparency = 1,
						[Fusion.Children] = {
							scope:New "UIListLayout" {
								FillDirection = Enum.FillDirection.Horizontal,
								HorizontalAlignment = Enum.HorizontalAlignment.Right,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 8),
							},
							scope:New "Frame" {
								Name = "BenchBtnWrap",
								Size = UDim2.fromOffset(102, 50),
								BackgroundTransparency = 1,
								Visible = isSelectedDeployed,
								LayoutOrder = 1,
								[Fusion.Children] = {
									PixelButton(scope, {
										Name = "BenchHeroBtn",
										Text = state:Text(scope, "prep_remove_hero"),
										Variant = "secondary",
										Size = UDim2.fromScale(1, 1),
										TextSize = 12,
										OnClick = function()
											local selId = Fusion.peek(selectedHeroIdVal)
											if selId then
												benchHero(selId)
												selectedHeroIdVal:set(nil)
											end
										end,
									}),
								},
							},
							PixelButton(scope, {
								Name = "StartBattleBtn",
								Text = scope:Computed(function(use)
									local lang = use(state.Language)
									return if use(canStartBattle)
										then Localization.t(lang, "prep_start_battle")
										else Localization.t(lang, "prep_need_hero")
								end),
								Variant = "primary",
								Disabled = scope:Computed(function(use)
									return not use(canStartBattle)
								end),
								Size = UDim2.fromOffset(152, 54),
								MinHeight = 48,
								TextSize = 16,
								LayoutOrder = 2,
								OnClick = function()
									params.OnStartBattle(Fusion.peek(placementsVal))
								end,
							}),
						},
					},
				},
			}),
		},
	} :: Frame
end

return BattlePrepScreen
