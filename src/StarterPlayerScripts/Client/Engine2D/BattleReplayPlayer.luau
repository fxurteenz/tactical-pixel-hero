--!strict
-- Plays a CombatReplayLog on the 480x224 stage: walking, attacks, projectiles, ultimates, HP bars, damage numbers.
-- The log already holds the result, so nothing here decides who wins.
--
-- Everything runs on one battle clock (seconds x speed). A blow counts in the log when the attack starts, but its
-- damage shows when the weapon or projectile lands; a unit falls once the last blow aimed at it has landed.
-- Positions are in stage pixels and are scaled every frame, so resizing the window mid-fight is safe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Map01Assets = require(ReplicatedStorage.Shared.Config.Map01Assets)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local EnemyData = require(ReplicatedStorage.Shared.Data.EnemyData)
local Targeting = require(ReplicatedStorage.Shared.Combat.Targeting)

local Engine2D = script.Parent
local StageScaler = require(Engine2D.StageScaler)
local SpritePlayer = require(Engine2D.SpritePlayer)
local BattleStageView = require(Engine2D.BattleStageView)
local CombatVfxData = require(Engine2D.CombatVfxData)
local ObjectPool = require(Engine2D.ObjectPool)
local UnitStatusBar = require(Engine2D.UnitStatusBar)

type StageDef = Types.StageDef
type CombatEvent = Types.CombatEvent
type CombatReplayLog = Types.CombatReplayLog
type CombatUnitInfo = Types.CombatUnitInfo
type EffectSheetSpec = Types.EffectSheetSpec
type AttackVfx = CombatVfxData.AttackVfx
type UltStep = CombatVfxData.UltStep
type SpritePlayerInstance = SpritePlayer.SpritePlayerInstance
type StageScalerInstance = StageScaler.StageScalerInstance

export type BattleReplayHandle = {
	SetSpeed: (self: BattleReplayHandle, speed: number) -> (),
	Destroy: (self: BattleReplayHandle) -> (),
}

type UnitView = {
	info: CombatUnitInfo,
	vfx: AttackVfx,
	gridScale: number,
	bodyHeight: number, -- stage pixels
	holder: Frame,
	player: SpritePlayerInstance,
	barAnchor: Frame,
	barGap: number,
	bar: UnitStatusBar.UnitStatusBarInstance,
	subOrder: number,
	col: number, -- tile the unit stands on or walks to
	row: number,
	pos: Vector2, -- feet
	walk: { from: Vector2, to: Vector2, startAt: number, duration: number }?,
	isWalking: boolean,
	idleAt: number?,
	facing: "left" | "right",
	hp: number, -- as shown
	incoming: number, -- blows aimed at this unit that have not landed yet
	isDead: boolean, -- in the log
	fellAt: number?, -- on screen
	push: Vector2, -- knock-back, fades out
	tintUntil: number,
	burstUntil: number,
	nextSparkAt: number,
	ultimate: Ultimate?, -- the one that controls this unit's pose
}

type Strike = { target: UnitView, amount: number }

type EffectView = { label: ImageLabel, spec: EffectSheetSpec }

type Ultimate = {
	caster: UnitView,
	target: UnitView,
	strikes: { Strike },
	steps: { UltStep },
	effects: { [string]: CombatVfxData.UltEffect },
	arcCells: { Targeting.Cell },
	elapsed: number, -- ms on the ultimate's own timeline
	rate: number, -- timeline ms per battle second
	stepIndex: number,
	views: { [string]: { EffectView } },
	flyStart: number,
	flyEnd: number,
}

type Projectile = {
	view: EffectView,
	from: Vector2,
	target: UnitView,
	startAt: number,
	duration: number,
	scale: number,
	onLand: () -> (),
}

type OneShot = { view: EffectView, target: UnitView, startAt: number, scale: number }

type Particle = { frame: Frame, pos: Vector2, velocity: Vector2, gravity: number, size: number, diesAt: number }

type DamageNumber = { label: TextLabel, pos: Vector2, startAt: number, size: number }

local FOOT_LIFT = 2
local ATTACK_FPS = 12
local EFFECT_FPS = 12
local FALL_SECONDS = 0.5
local NUMBER_SECONDS = 0.7
local END_PAUSE_SECONDS = 0.8
local MAX_PARTICLES = 90
local SHAKE_STRENGTH = 0.5
local MAX_FRAME_SECONDS = 0.1

local HERO_BLOOD = Theme.Colors.Danger
local MONSTER_BLOOD = Color3.fromHex("#58c460")
local HIT_TINT = Color3.fromHex("#ff8c78")
local NUMBER_ON_ENEMY = Color3.fromHex("#fff08c")
local NUMBER_ON_HERO = Color3.fromHex("#ffb0a0")

local Z = Theme.StageZIndex
local Z_DIM = Z.UnitsBase - 10
local Z_PARTICLES = Z.VFX + 5
local Z_EFFECTS = Z.VFX + 20
local Z_BARS = Z.VFX + 60
-- Art px between the bar and the head; negative = over the hair
local BAR_GAP = 0
local BAR_GAP_CROWDED = -4 -- a unit stands right behind: drop the bar so its feet stay visible
local Z_FLASH = Z.VFX + 70
local Z_NUMBERS = Z.VFX + 80

local function getFootPosition(col: number, row: number, span: number): Vector2
	local origin, cell = Theme.Stage.GridOrigin, Theme.Stage.CellSize
	return Vector2.new(origin.X + (col + span / 2) * cell, origin.Y + (row + span) * cell - FOOT_LIFT)
end

local function lerp(a: Vector2, b: Vector2, t: number): Vector2
	return a + (b - a) * t
end

local BattleReplayPlayer = {}

function BattleReplayPlayer.Mount(
	stageScaler: StageScalerInstance,
	stageDef: StageDef,
	log: CombatReplayLog,
	speed: number,
	onFinished: () -> ()
): BattleReplayHandle
	local rng = Random.new(stageDef.stage)
	local clock = 0
	local scale = stageScaler:GetScale()

	local container = Instance.new("Frame")
	container.Name = "BattleReplayStage"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.ZIndex = 10
	container.Parent = stageScaler.StageRoot

	BattleStageView.MountField(container, stageDef)

	local function createOverlay(name: string, color: Color3, zIndex: number): Frame
		local overlay = Instance.new("Frame")
		overlay.Name = name
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = color
		overlay.BackgroundTransparency = 1
		overlay.BorderSizePixel = 0
		overlay.ZIndex = zIndex
		overlay.Parent = container
		return overlay
	end
	local dimOverlay = createOverlay("UltimateDim", Theme.Colors.BackdropDark, Z_DIM)
	local flashOverlay = createOverlay("UltimateFlash", Theme.Colors.TextPrimary, Z_FLASH)

	-- Faint grid, so distances stay readable without competing with the fight
	local gridCells: { { image: ImageLabel, col: number, row: number } } = {}
	local gridImageId = AssetRegistry.getImageId("ui_grid_cells")
	if gridImageId ~= "" then
		for col = 0, Theme.Stage.GridCols - 1 do
			for row = 0, Theme.Stage.GridRows - 1 do
				local rect = Map01Assets.Rects.ui_grid_cells[if col >= Theme.Stage.EnemyMinCol then "enemy" else "normal"]
				local image = Instance.new("ImageLabel")
				image.Name = "Cell"
				image.BackgroundTransparency = 1
				image.Image = gridImageId
				image.ImageTransparency = 0.55
				image.ImageRectOffset = rect.Min
				image.ImageRectSize = rect.Max - rect.Min
				image.ResampleMode = Enum.ResamplerMode.Pixelated
				image.ZIndex = Z.GridCells
				image.Parent = container
				table.insert(gridCells, { image = image, col = col, row = row })
			end
		end
	end

	-- =====================================================================
	-- Pools and small visuals
	-- =====================================================================

	local effectPool = ObjectPool.new(function(): ImageLabel
		local label = Instance.new("ImageLabel")
		label.Name = "Effect"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.BorderSizePixel = 0
		label.BackgroundColor3 = Theme.Colors.AccentCyan
		label.ResampleMode = Enum.ResamplerMode.Pixelated
		label.Parent = container
		return label
	end)
	local particlePool = ObjectPool.new(function(): Frame
		local frame = Instance.new("Frame")
		frame.Name = "Particle"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BorderSizePixel = 0
		frame.ZIndex = Z_PARTICLES
		frame.Parent = container
		return frame
	end)
	local numberPool = ObjectPool.new(function(): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = "DamageNumber"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Size = UDim2.fromOffset(1, 1)
		label.BackgroundTransparency = 1
		label.TextWrapped = false
		label.FontFace = Theme.Fonts.Title
		label.TextStrokeColor3 = Theme.Colors.BorderDark
		label.TextStrokeTransparency = 0
		label.ZIndex = Z_NUMBERS
		label.Parent = container
		return label
	end)

	local particles: { Particle } = {}
	local numbers: { DamageNumber } = {}
	local projectiles: { Projectile } = {}
	local oneShots: { OneShot } = {}
	local ultimates: { Ultimate } = {}

	local function acquireEffect(effectId: string, zIndex: number): EffectView?
		local spec = AssetRegistry.getEffectSpec(effectId)
		if not spec then
			return nil
		end
		local label = effectPool:Acquire()
		label.Image = spec.imageId
		label.ZIndex = zIndex
		return { label = label, spec = spec }
	end

	-- Puts the effect's anchor pixel on `at`, turned `angle` radians. `width` crops the picture (beams).
	local function placeEffect(
		view: EffectView,
		at: Vector2,
		frame: number,
		artScale: number,
		angle: number?,
		width: number?
	)
		local spec, label = view.spec, view.label
		local size = Vector2.new(width or spec.frameSize.X, spec.frameSize.Y)
		local turn = angle or 0
		-- Turning left keeps the art upright: mirror it, then turn by what is left
		local isMirrored = math.abs(turn) > math.pi / 2 + 1e-6
		local rotation = if isMirrored then turn - math.pi else turn
		local offset = size / 2 - spec.anchorPx
		if isMirrored then
			offset = Vector2.new(-offset.X, offset.Y)
		end
		local cos, sin = math.cos(rotation), math.sin(rotation)
		local centre = at + Vector2.new(offset.X * cos - offset.Y * sin, offset.X * sin + offset.Y * cos) * artScale

		label.Position = UDim2.fromOffset(math.round(centre.X * scale), math.round(centre.Y * scale))
		label.Rotation = math.deg(rotation)

		if spec.imageId == "" then
			-- Art not uploaded yet: a small block for things that fly or hit, nothing for the big ultimate pictures
			local isSmall = spec.frameSize.Y <= 64
			label.BackgroundTransparency = if isSmall then 0.25 else 1
			local block = math.max(1, math.round(4 * scale))
			label.Size = UDim2.fromOffset(block, math.max(1, math.round(2 * scale)))
			return
		end

		label.BackgroundTransparency = 1
		label.Size = UDim2.fromOffset(math.round(size.X * artScale * scale), math.round(size.Y * artScale * scale))
		local x = math.clamp(frame, 0, spec.frames - 1) * spec.frameSize.X
		if isMirrored then
			label.ImageRectOffset = Vector2.new(x + size.X, 0)
			label.ImageRectSize = Vector2.new(-size.X, size.Y)
		else
			label.ImageRectOffset = Vector2.new(x, 0)
			label.ImageRectSize = size
		end
	end

	local function addParticle(pos: Vector2, velocity: Vector2, gravity: number, seconds: number, size: number, color: Color3)
		if #particles >= MAX_PARTICLES then
			return
		end
		local frame = particlePool:Acquire()
		frame.BackgroundColor3 = color
		table.insert(particles, {
			frame = frame,
			pos = pos,
			velocity = velocity,
			gravity = gravity,
			size = size,
			diesAt = clock + seconds,
		})
	end

	-- =====================================================================
	-- Units
	-- =====================================================================

	local units: { UnitView } = {}
	local unitsById: { [string]: UnitView } = {}

	local function getBodyCentre(unit: UnitView): Vector2
		return unit.pos + unit.push - Vector2.new(0, unit.bodyHeight * 0.5)
	end

	local function getMuzzle(unit: UnitView): Vector2
		local muzzle = unit.vfx.muzzle or Vector2.new(8, -12)
		local direction = if unit.facing == "left" then -1 else 1
		return unit.pos + Vector2.new(muzzle.X * direction, muzzle.Y) * unit.gridScale
	end

	local function updateSpriteSpeed(unit: UnitView, clipRate: number)
		unit.player:SetSpeedMultiplier(speed * clipRate)
	end

	local function playIdle(unit: UnitView)
		unit.isWalking = false
		unit.idleAt = nil
		updateSpriteSpeed(unit, 1)
		unit.player:Play("Idle")
	end

	for index, info in ipairs(log.units) do
		local def = if info.side == "hero" then HeroData.ById[info.defId] else EnemyData.ById[info.defId]
		local spec = if def then AssetRegistry.getSpriteSpec(def.spriteId) else nil
		if def and spec then
			local gridScale = spec.gridScale or 1
			local facing: "left" | "right" = if info.side == "hero" then "right" else "left"

			local holder = Instance.new("Frame")
			holder.Name = "Unit_" .. info.unitId
			holder.AnchorPoint = Vector2.new(0.5, 1)
			holder.Size = UDim2.fromOffset(1, 1)
			holder.BackgroundTransparency = 1
			holder.Parent = container

			local player = SpritePlayer.new(holder, spec)
			player:SetFacing(facing)
			player:SetSpeedMultiplier(speed)
			player:Play("Idle")

			local barAnchor = Instance.new("Frame")
			barAnchor.Name = "StatusBar_" .. info.unitId
			barAnchor.AnchorPoint = Vector2.new(0.5, 1)
			barAnchor.Size = UDim2.fromOffset(1, 1)
			barAnchor.BackgroundTransparency = 1
			barAnchor.ZIndex = Z_BARS
			barAnchor.Parent = container

			local bar = UnitStatusBar.new(barAnchor, {
				side = info.side,
				hp = info.hp,
				maxHp = info.maxHp,
				maxStacks = info.ultStacks,
				isBoss = info.gridSpan > 1,
			})
			bar:SetSpeedMultiplier(speed)

			local unit: UnitView = {
				info = info,
				vfx = CombatVfxData.get(def.spriteId),
				gridScale = gridScale,
				bodyHeight = AssetRegistry.getBodySize(def.spriteId).Y * gridScale,
				holder = holder,
				player = player,
				barAnchor = barAnchor,
				barGap = BAR_GAP,
				bar = bar,
				subOrder = index % 10,
				col = info.col,
				row = info.row,
				pos = getFootPosition(info.col, info.row, info.gridSpan),
				walk = nil,
				isWalking = false,
				idleAt = nil,
				facing = facing,
				hp = info.hp,
				incoming = 0,
				isDead = false,
				fellAt = nil,
				push = Vector2.zero,
				tintUntil = 0,
				burstUntil = 0,
				nextSparkAt = 0,
				ultimate = nil,
			}
			table.insert(units, unit)
			unitsById[info.unitId] = unit
		end
	end

	local function setFacing(unit: UnitView, dx: number)
		if math.abs(dx) < 0.5 then
			return -- straight up or down: keep looking the same way
		end
		unit.facing = if dx < 0 then "left" else "right"
		unit.player:SetFacing(unit.facing)
	end

	local function tryFall(unit: UnitView)
		if not unit.isDead or unit.incoming > 0 or unit.fellAt then
			return
		end
		unit.fellAt = clock
		unit.barAnchor.Visible = false
		unit.ultimate = nil
		unit.player:ShowFrame("Idle", 0)
	end

	-- =====================================================================
	-- Landing blows
	-- =====================================================================

	local function land(attacker: UnitView, strike: Strike, share: number, isUlt: boolean)
		local target = strike.target
		local amount = strike.amount * share
		target.incoming -= 1
		target.hp = math.max(0, target.hp - amount)
		target.bar:SetHp(target.hp)

		local centre = getBodyCentre(target)
		local away = if centre.X >= attacker.pos.X then 1 else -1
		target.push = Vector2.new(away * (if isUlt then 6 else 2.5), 0)
		target.tintUntil = clock + (if isUlt then 0.18 else 0.1)
		target.player:SetTint(HIT_TINT)

		-- Blood drops are gone before they reach the ground (content rule: nothing stays on the floor)
		local isHero = target.info.side == "hero"
		for _ = 1, if isUlt then 7 else 3 do
			addParticle(
				centre,
				Vector2.new(away * rng:NextNumber(8, 45), rng:NextNumber(-60, -20)),
				220,
				rng:NextNumber(0.25, 0.4),
				if rng:NextNumber() < 0.3 then 2 else 1,
				if isHero then HERO_BLOOD else MONSTER_BLOOD
			)
		end

		local label = numberPool:Acquire()
		label.Text = tostring(math.max(1, math.round(amount)))
		label.TextColor3 = if isHero then NUMBER_ON_HERO else NUMBER_ON_ENEMY
		label.TextTransparency = 0
		label.TextStrokeTransparency = 0
		table.insert(numbers, {
			label = label,
			pos = target.pos - Vector2.new(rng:NextNumber(-4, 4), target.bodyHeight + 7),
			startAt = clock,
			size = if isUlt then 12 else 8,
		})

		local hitEffect = attacker.vfx.hitEffect
		if hitEffect and not isUlt then
			local view = acquireEffect(hitEffect.id, Z_EFFECTS)
			if view then
				table.insert(oneShots, { view = view, target = target, startAt = clock, scale = hitEffect.scale })
			end
		end

		tryFall(target)
	end

	-- Small to-do list on the battle clock, so everything follows 1x/2x
	local pending: { { at: number, run: () -> () } } = {}

	local function runDue()
		while true do
			local nextIndex: number? = nil
			for i, item in ipairs(pending) do
				if item.at <= clock and (nextIndex == nil or item.at < pending[nextIndex].at) then
					nextIndex = i
				end
			end
			if not nextIndex then
				return
			end
			local item = table.remove(pending, nextIndex)
			if item then
				item.run()
			end
		end
	end

	-- =====================================================================
	-- Attacks
	-- =====================================================================

	local function startAttack(unit: UnitView, strikes: { Strike }, interval: number)
		local hitFrames = unit.vfx.hitFrames
		local share = 1 / #hitFrames
		for _, strike in ipairs(strikes) do
			strike.target.incoming += #hitFrames
		end

		-- Fast attackers play the clip faster, so it ends before their next attack
		local clipRate = math.max(1, 4 / ATTACK_FPS / (interval * 0.95))
		unit.isWalking = false
		unit.idleAt = nil
		updateSpriteSpeed(unit, clipRate)
		unit.player:Play("Attack", function()
			playIdle(unit)
		end)

		for _, hitFrame in ipairs(hitFrames) do
			table.insert(pending, {
				at = clock + (hitFrame - 1) / ATTACK_FPS / clipRate,
				run = function()
					local function landAll()
						for _, strike in ipairs(strikes) do
							land(unit, strike, share, false)
						end
					end
					local projectile = unit.vfx.projectile
					local view = if projectile then acquireEffect(projectile.id, Z_EFFECTS) else nil
					if not projectile or not view then
						landAll()
						return
					end
					local from = getMuzzle(unit)
					local distance = (getBodyCentre(strikes[1].target) - from).Magnitude
					table.insert(projectiles, {
						view = view,
						from = from,
						target = strikes[1].target,
						startAt = clock,
						duration = math.clamp(distance / projectile.speed, 0.05, 0.5),
						scale = projectile.scale,
						onLand = landAll,
					})
				end,
			})
		end
	end

	-- =====================================================================
	-- Ultimates
	-- =====================================================================

	local function startUltimate(unit: UnitView, strikes: { Strike }, interval: number)
		local spec = unit.vfx.ult
		if not spec then
			startAttack(unit, strikes, interval)
			return
		end

		local hitCount, lastHitMs, total = 0, 0, 0
		local flyStart: number?, flyEnd = nil, 0
		for _, step in ipairs(spec.steps) do
			if step.hit then
				hitCount += 1
				lastHitMs = total
			end
			for key in pairs(step.fx or {}) do
				if spec.effects[key].place == "fly" then
					flyStart = flyStart or total
					flyEnd = total + step.ms
				end
			end
			total += step.ms
		end
		for _, strike in ipairs(strikes) do
			strike.target.incoming += hitCount
		end

		local target = strikes[1].target
		unit.isWalking = false
		unit.idleAt = nil
		local ultimate: Ultimate = {
			caster = unit,
			target = target,
			strikes = strikes,
			steps = spec.steps,
			effects = spec.effects,
			arcCells = Targeting.getArcCells(
				{ col = unit.col, row = unit.row, hp = 1 },
				{ col = target.col, row = target.row, gridSpan = target.info.gridSpan, hp = 1 }
			),
			elapsed = 0,
			-- Speed up when the blow would otherwise land after the unit's next attack
			rate = 1000 * math.max(1, lastHitMs / 1000 / (interval * 0.9)),
			stepIndex = 0,
			views = {},
			flyStart = flyStart or 0,
			flyEnd = flyEnd,
		}
		unit.ultimate = ultimate
		table.insert(ultimates, ultimate)
	end

	local function getUltimateSpots(ultimate: Ultimate, place: CombatVfxData.UltEffectPlace): { Vector2 }
		local target = ultimate.target
		if place == "arc" then
			local spots: { Vector2 } = {}
			for _, cell in ipairs(ultimate.arcCells) do
				table.insert(spots, getFootPosition(cell.col, cell.row, 1))
			end
			return spots
		elseif place == "around" then
			local spots: { Vector2 } = {}
			for dx = -1, 1 do
				for dy = -1, 1 do
					if dx ~= 0 or dy ~= 0 then
						table.insert(spots, target.pos + Vector2.new(dx, dy) * Theme.Stage.CellSize)
					end
				end
			end
			return spots
		end
		return { target.pos }
	end

	local function updateUltimateEffects(ultimate: Ultimate, step: UltStep)
		local shown = step.fx or {}
		for key, views in pairs(ultimate.views) do
			if shown[key] == nil then
				for _, view in ipairs(views) do
					effectPool:Release(view.label)
				end
				ultimate.views[key] = nil
			end
		end

		for key, frame in pairs(shown) do
			local effect = ultimate.effects[key]
			local spots = getUltimateSpots(ultimate, effect.place)
			local views = ultimate.views[key]
			if not views then
				views = {}
				for _ in ipairs(spots) do
					local view = acquireEffect(effect.id, Z_EFFECTS)
					if view then
						table.insert(views, view)
					end
				end
				ultimate.views[key] = views
			end

			local from = getMuzzle(ultimate.caster)
			local path = getBodyCentre(ultimate.target) - from
			local angle = math.atan2(path.Y, path.X)
			for i, view in ipairs(views) do
				if effect.place == "fly" then
					local progress = (ultimate.elapsed - ultimate.flyStart) / math.max(1, ultimate.flyEnd - ultimate.flyStart)
					placeEffect(view, lerp(from, from + path, math.clamp(progress, 0, 1)), frame, effect.scale, angle)
				elseif effect.place == "beam" then
					local width = math.clamp(math.round(path.Magnitude / effect.scale), 8, view.spec.frameSize.X)
					placeEffect(view, from, frame, effect.scale, angle, width)
				else
					placeEffect(view, spots[i], frame, effect.scale)
				end
			end
		end
	end

	local function updateUltimate(ultimate: Ultimate, dt: number): boolean
		ultimate.elapsed += dt * ultimate.rate
		local caster = ultimate.caster
		local ownsPose = caster.ultimate == ultimate

		local index, endsAt = 0, 0
		for i, step in ipairs(ultimate.steps) do
			endsAt += step.ms
			index = i
			if ultimate.elapsed < endsAt then
				break
			end
		end

		-- Every step entered since the last frame, so a slow frame never skips a blow
		while ultimate.stepIndex < index do
			ultimate.stepIndex += 1
			local step = ultimate.steps[ultimate.stepIndex]
			if ownsPose then
				caster.player:ShowFrame("Ultimate", step.frame)
			end
			if step.hit then
				for _, strike in ipairs(ultimate.strikes) do
					land(caster, strike, step.hit, true)
				end
			end
		end

		if ultimate.elapsed >= endsAt then
			for _, views in pairs(ultimate.views) do
				for _, view in ipairs(views) do
					effectPool:Release(view.label)
				end
			end
			if caster.ultimate == ultimate then
				caster.ultimate = nil
				playIdle(caster)
			end
			return false
		end
		updateUltimateEffects(ultimate, ultimate.steps[index])
		return true
	end

	-- =====================================================================
	-- Log events
	-- =====================================================================

	local eventIndex = 1

	local function handleEvent(event: CombatEvent)
		if event.kind == "Move" then
			local unit = unitsById[event.unitId]
			if unit then
				local to = getFootPosition(event.toCol, event.toRow, unit.info.gridSpan)
				setFacing(unit, to.X - unit.pos.X)
				unit.walk = { from = unit.pos, to = to, startAt = event.t, duration = event.duration }
				unit.col, unit.row = event.toCol, event.toRow
				unit.idleAt = nil
				unit.ultimate = nil
				if not unit.isWalking then
					unit.isWalking = true
					updateSpriteSpeed(unit, 1)
					unit.player:Play("Walk")
				end
			end
		elseif event.kind == "BurstStart" then
			local unit = unitsById[event.unitId]
			if unit then
				unit.burstUntil = event.t + event.duration
				unit.bar:SetBurst(true)
			end
		elseif event.kind == "StackChange" then
			local unit = unitsById[event.unitId]
			if unit then
				unit.bar:SetStacks(event.stacks)
			end
		elseif event.kind == "Attack" then
			-- The simulator writes the stack change and one Damage event per target right after the Attack
			local strikes: { Strike } = {}
			while eventIndex <= #log.events do
				local following = log.events[eventIndex]
				if following.kind == "Damage" and following.sourceId == event.attackerId then
					local target = unitsById[following.targetId]
					if target then
						table.insert(strikes, { target = target, amount = following.amount })
					end
				elseif following.kind == "UnitDied" then
					local fallen = unitsById[following.unitId]
					if fallen then
						fallen.isDead = true
					end
				elseif following.kind == "StackChange" and following.unitId == event.attackerId then
					local attacker = unitsById[following.unitId]
					if attacker then
						attacker.bar:SetStacks(following.stacks)
					end
				else
					break
				end
				eventIndex += 1
			end

			local unit = unitsById[event.attackerId]
			if unit and #strikes > 0 then
				unit.ultimate = nil
				setFacing(unit, strikes[1].target.pos.X - unit.pos.X)
				if event.isUlt then
					startUltimate(unit, strikes, event.interval)
				else
					startAttack(unit, strikes, event.interval)
				end
			end
		elseif event.kind == "Damage" then
			-- Damage without an attack (burn, reflect); none yet, but the log allows it
			local source, target = unitsById[event.sourceId], unitsById[event.targetId]
			if source and target then
				target.incoming += 1
				land(source, { target = target, amount = event.amount }, 1, false)
			end
		elseif event.kind == "Heal" then
			local target = unitsById[event.targetId]
			if target then
				target.hp = math.min(target.info.maxHp, target.hp + event.amount)
				target.bar:SetHp(target.hp)
			end
		elseif event.kind == "UnitDied" then
			local unit = unitsById[event.unitId]
			if unit then
				unit.isDead = true
				tryFall(unit)
			end
		end
	end

	-- =====================================================================
	-- Frame update
	-- =====================================================================

	-- Is another unit standing in the row behind this one, where the bar would hide its feet?
	local function isUnitBehind(unit: UnitView): boolean
		for _, other in ipairs(units) do
			local offset = unit.pos - other.pos
			if other ~= unit and not other.fellAt and math.abs(offset.X) < 14 and offset.Y > 8 and offset.Y < 28 then
				return true
			end
		end
		return false
	end

	local function updateUnit(unit: UnitView, dt: number)
		local fellAt = unit.fellAt
		if fellAt then
			-- Classic pixel-game exit: blink, then gone (the fall clip is not drawn yet)
			local elapsed = clock - fellAt
			unit.holder.Visible = elapsed < FALL_SECONDS and math.floor(elapsed / 0.07) % 2 == 0
		end

		local walk = unit.walk
		if walk then
			local progress = math.clamp((clock - walk.startAt) / walk.duration, 0, 1)
			unit.pos = lerp(walk.from, walk.to, progress)
			if progress >= 1 then
				unit.walk = nil
				unit.idleAt = walk.startAt + walk.duration + 0.12
			end
		elseif unit.isWalking and unit.idleAt and clock >= unit.idleAt and not fellAt then
			playIdle(unit)
		end

		if unit.tintUntil > 0 and clock >= unit.tintUntil then
			unit.tintUntil = 0
			unit.player:SetTint(nil)
		end
		unit.push *= math.max(0, 1 - dt * 10)

		if unit.burstUntil > 0 then
			if clock >= unit.burstUntil then
				unit.burstUntil = 0
				unit.bar:SetBurst(false)
			elseif clock >= unit.nextSparkAt and not fellAt then
				-- Power burst: sparks rise around the hero (the burst clip is not drawn yet)
				unit.nextSparkAt = clock + 0.07
				addParticle(
					unit.pos + Vector2.new(rng:NextNumber(-9, 9), rng:NextNumber(-4, 1)),
					Vector2.new(0, rng:NextNumber(-34, -20)),
					0,
					0.45,
					1,
					if rng:NextNumber() < 0.5 then Theme.Colors.AccentGold else Theme.Colors.AccentCyan
				)
			end
		end

		local feet = unit.pos + unit.push
		unit.holder.Position = UDim2.fromOffset(math.round(feet.X * scale), math.round(feet.Y * scale))
		local rowFromFeet = (unit.pos.Y + FOOT_LIFT - Theme.Stage.GridOrigin.Y) / Theme.Stage.CellSize - 1
		unit.holder.ZIndex = stageScaler:GetUnitZIndex(math.round(rowFromFeet), unit.subOrder)
		local targetGap = if isUnitBehind(unit) then BAR_GAP_CROWDED else BAR_GAP
		unit.barGap += (targetGap - unit.barGap) * math.min(1, dt * 12)
		unit.barAnchor.Position = UDim2.fromOffset(
			math.round(unit.pos.X * scale),
			math.round((unit.pos.Y - unit.bodyHeight - unit.barGap) * scale)
		)
	end

	local function updateEffects(dt: number)
		for i = #projectiles, 1, -1 do
			local shot = projectiles[i]
			local progress = (clock - shot.startAt) / shot.duration
			if progress >= 1 then
				table.remove(projectiles, i)
				effectPool:Release(shot.view.label)
				shot.onLand()
			else
				local path = getBodyCentre(shot.target) - shot.from
				local frame = math.floor((clock - shot.startAt) * EFFECT_FPS) % shot.view.spec.frames
				placeEffect(shot.view, shot.from + path * progress, frame, shot.scale, math.atan2(path.Y, path.X))
			end
		end

		for i = #oneShots, 1, -1 do
			local shot = oneShots[i]
			local frame = math.floor((clock - shot.startAt) * EFFECT_FPS)
			if frame >= shot.view.spec.frames then
				table.remove(oneShots, i)
				effectPool:Release(shot.view.label)
			else
				placeEffect(shot.view, getBodyCentre(shot.target), frame, shot.scale)
			end
		end

		for i = #particles, 1, -1 do
			local particle = particles[i]
			if clock >= particle.diesAt then
				table.remove(particles, i)
				particlePool:Release(particle.frame)
			else
				particle.velocity += Vector2.new(0, particle.gravity * dt)
				particle.pos += particle.velocity * dt
				local size = math.max(1, math.round(particle.size * scale))
				particle.frame.Size = UDim2.fromOffset(size, size)
				particle.frame.Position =
					UDim2.fromOffset(math.round(particle.pos.X * scale), math.round(particle.pos.Y * scale))
			end
		end

		for i = #numbers, 1, -1 do
			local number = numbers[i]
			local progress = (clock - number.startAt) / NUMBER_SECONDS
			if progress >= 1 then
				table.remove(numbers, i)
				numberPool:Release(number.label)
			else
				local rise = 9 * (1 - (1 - progress) ^ 2)
				number.label.TextSize = math.round(number.size * scale)
				number.label.Position =
					UDim2.fromOffset(math.round(number.pos.X * scale), math.round((number.pos.Y - rise) * scale))
				local fade = math.max(0, (progress - 0.6) / 0.4)
				number.label.TextTransparency = fade
				number.label.TextStrokeTransparency = fade
			end
		end
	end

	local function updateUltimates(dt: number)
		local dim, shake, isFlash = 0, 0, false
		for i = #ultimates, 1, -1 do
			local ultimate = ultimates[i]
			if updateUltimate(ultimate, dt) then
				local step = ultimate.steps[ultimate.stepIndex]
				dim = math.max(dim, step.dim)
				shake = math.max(shake, step.shake or 0)
				isFlash = isFlash or (step.hit or 0) >= 0.5 -- one flash per ultimate, also for multi-hit ones
			else
				table.remove(ultimates, i)
			end
		end

		-- Ease towards the wanted darkness, so ultimates that follow each other don't flicker
		local current = 1 - dimOverlay.BackgroundTransparency
		dimOverlay.BackgroundTransparency = 1 - (current + (dim - current) * math.min(1, dt * 14))
		flashOverlay.BackgroundTransparency = if isFlash then 0.7 else 1
		local reach = shake * SHAKE_STRENGTH * scale
		container.Position = UDim2.fromOffset(
			math.round(rng:NextNumber(-reach, reach)),
			math.round(rng:NextNumber(-reach, reach) / 2)
		)
	end

	local finishAt: number? = nil

	local function step(frameSeconds: number)
		local dt = math.min(frameSeconds, MAX_FRAME_SECONDS) * speed
		clock += dt
		while eventIndex <= #log.events and log.events[eventIndex].t <= clock do
			local event = log.events[eventIndex]
			eventIndex += 1
			handleEvent(event)
		end
		runDue()
		updateUltimates(dt)
		updateEffects(dt)
		for _, unit in ipairs(units) do
			updateUnit(unit, dt)
		end

		local isQuiet = eventIndex > #log.events
			and clock >= log.duration
			and #pending == 0
			and #projectiles == 0
			and #ultimates == 0
		if isQuiet and not finishAt then
			finishAt = clock + END_PAUSE_SECONDS
		end
	end

	local unbindScale = stageScaler:OnScaleChanged(function(newScale: number)
		scale = newScale
		local cellPx = math.round(Theme.Stage.CellSize * scale)
		for _, cell in ipairs(gridCells) do
			cell.image.Position = stageScaler:GridCellToPosition(cell.col, cell.row)
			cell.image.Size = UDim2.fromOffset(cellPx, cellPx)
		end
		for _, unit in ipairs(units) do
			unit.player:SetScale(scale * unit.gridScale)
			unit.bar:SetScale(scale)
			updateUnit(unit, 0)
		end
	end)

	local isFinished = false
	local connection = RunService.RenderStepped:Connect(function(frameSeconds: number)
		step(frameSeconds)
		if finishAt and clock >= finishAt and not isFinished then
			isFinished = true
			onFinished()
		end
	end)

	local handle = {}

	function handle.SetSpeed(_self: BattleReplayHandle, newSpeed: number)
		speed = newSpeed
		for _, unit in ipairs(units) do
			unit.player:SetSpeedMultiplier(speed)
			unit.bar:SetSpeedMultiplier(speed)
		end
	end

	function handle.Destroy(_self: BattleReplayHandle)
		connection:Disconnect()
		unbindScale()
		for _, unit in ipairs(units) do
			unit.player:Destroy()
			unit.bar:Destroy()
		end
		effectPool:Destroy()
		particlePool:Destroy()
		numberPool:Destroy()
		container:Destroy()
	end

	return handle
end

return BattleReplayPlayer
