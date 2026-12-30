--!strict
-- HP bar + ultimate stack gauge floating above one unit in the fight.
-- Imperative (like the rest of the 2D stage) so the replay can drive it from CombatEvents.
--
-- `parent` is a 1x1 px transparent Frame kept just above the unit's head (VFX ZIndex band);
-- the bar is centred on it and grows upwards. The caller moves it, this file only draws.
--
--   local bar = UnitStatusBar.new(anchor, { side = "hero", hp = 140, maxHp = 140, maxStacks = 3, isBoss = false })
--   bar:SetScale(stageScaler:GetScale())   -- screen px per art px, again on every resize
--   bar:SetHp(event.hpAfter)               -- "Damage" / "Heal"
--   bar:SetStacks(event.stacks)            -- "StackChange"
--   bar:SetBurst(true)                     -- outline glows during the power burst
--   bar:SetSpeedMultiplier(2)              -- 2x replay speeds up the bar's own tweens

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)

export type Side = "hero" | "enemy"

export type UnitStatusBarOpts = {
	side: Side,
	hp: number,
	maxHp: number,
	maxStacks: number, -- 0 = no ultimate, so no gauge
	isBoss: boolean, -- wider bar over a 2x2 unit
}

export type UnitStatusBarInstance = {
	SetHp: (self: UnitStatusBarInstance, hp: number) -> (),
	SetStacks: (self: UnitStatusBarInstance, stacks: number) -> (),
	SetBurst: (self: UnitStatusBarInstance, active: boolean) -> (),
	SetScale: (self: UnitStatusBarInstance, stageScale: number) -> (),
	SetSpeedMultiplier: (self: UnitStatusBarInstance, mult: number) -> (),
	Destroy: (self: UnitStatusBarInstance) -> (),
}

-- Sizes in art pixels. 16 wide leaves a gap between neighbours on the 18 px grid.
local WIDTH = 16
local BOSS_WIDTH = 34
local HP_HEIGHT = 2
local BOSS_HP_HEIGHT = 3
local STACK_HEIGHT = 1
local OUTLINE = 0.5 -- thin, so the bar hides as little as possible of the unit standing behind it

local HP_COLORS: { [Side]: Color3 } = {
	hero = Theme.Colors.Success,
	enemy = Theme.Colors.Danger,
}
local TRAIL_COLOR = Theme.Colors.TextPrimary
local EMPTY_COLOR = Theme.Colors.PanelSurfaceAlt
local STACK_COLOR = Theme.Colors.AccentGold
local READY_COLOR = Theme.Colors.TextPrimary
local BURST_COLOR = Theme.Colors.AccentCyan

local UnitStatusBar = {}
UnitStatusBar.__index = UnitStatusBar

local function makeFrame(name: string, parent: Instance, color: Color3, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	frame.Parent = parent
	return frame
end

function UnitStatusBar.new(parent: GuiObject, opts: UnitStatusBarOpts): UnitStatusBarInstance
	local self = setmetatable({}, UnitStatusBar) :: any
	self._isBoss = opts.isBoss
	self._maxHp = math.max(1, opts.maxHp)
	self._ratio = 1
	self._stacks = 0
	self._needed = math.max(0, opts.maxStacks)
	self._scale = 3
	self._speed = 1
	self._segments = {} :: { Frame }
	self._readyTweens = {} :: { Tween }
	self._trailTween = nil :: Tween?

	-- The dark backing doubles as the outline and the gap between the two rows
	local root = makeFrame("UnitStatusBar", parent, Theme.Colors.BorderDark, parent.ZIndex)
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.Position = UDim2.fromScale(0.5, 0.5)
	self._root = root

	-- Sits around the bar so the burst reads even at phone size
	local glow = Instance.new("UIStroke")
	glow.Name = "BurstGlow"
	glow.Color = BURST_COLOR
	glow.Enabled = false
	glow.Parent = root
	self._glow = glow

	local track = makeFrame("HpTrack", root, EMPTY_COLOR, 1)
	self._track = track
	self._trail = makeFrame("HpTrail", track, TRAIL_COLOR, 2)
	self._fill = makeFrame("HpFill", track, HP_COLORS[opts.side], 3)

	local gauge = makeFrame("Stacks", root, Theme.Colors.BorderDark, 1)
	gauge.BackgroundTransparency = 1
	self._gauge = gauge

	for i = 1, self._needed do
		table.insert(self._segments, makeFrame("Stack" .. i, gauge, EMPTY_COLOR, 2))
	end

	self:_layout()
	self:_paintStacks()
	self:SetHp(opts.hp)
	self._trail.Size = UDim2.fromScale(self._ratio, 1) -- no damage flash on spawn

	return self :: UnitStatusBarInstance
end

function UnitStatusBar:_layout()
	local s = self._scale
	local outline = math.max(1, math.round(OUTLINE * s))
	local width = math.round((if self._isBoss then BOSS_WIDTH else WIDTH) * s)
	local hpHeight = math.max(3, math.round((if self._isBoss then BOSS_HP_HEIGHT else HP_HEIGHT) * s))
	local stackHeight = if self._needed > 0 then math.max(2, math.round(STACK_HEIGHT * s)) else 0
	local inner = width - outline * 2
	local height = outline * 2 + hpHeight + (if stackHeight > 0 then outline + stackHeight else 0)

	self._root.Size = UDim2.fromOffset(width, height)
	self._track.Position = UDim2.fromOffset(outline, outline)
	self._track.Size = UDim2.fromOffset(inner, hpHeight)

	self._gauge.Visible = stackHeight > 0
	self._gauge.Position = UDim2.fromOffset(outline, outline * 2 + hpHeight)
	self._gauge.Size = UDim2.fromOffset(inner, stackHeight)

	local gap = math.max(1, math.round(s * 0.5))
	for i, segment in ipairs(self._segments) do
		-- Round both edges so uneven splits (6 stacks) still fill the bar exactly
		local left = math.round((i - 1) * (inner + gap) / self._needed)
		local right = math.round(i * (inner + gap) / self._needed) - gap
		segment.Position = UDim2.fromOffset(left, 0)
		segment.Size = UDim2.fromOffset(math.max(1, right - left), stackHeight)
	end

	self._glow.Thickness = math.max(1, math.round(s * 0.75))
end

function UnitStatusBar:_paintStacks()
	for _, tween in ipairs(self._readyTweens) do
		tween:Cancel()
	end
	table.clear(self._readyTweens)

	local ready = self._needed > 0 and self._stacks >= self._needed
	for i, segment in ipairs(self._segments) do
		segment.BackgroundColor3 = if i <= self._stacks then STACK_COLOR else EMPTY_COLOR
		-- Full gauge blinks, including while the unit waits for its turn in the ultimate queue
		if ready then
			local tween = TweenService:Create(
				segment,
				TweenInfo.new(0.3 / self._speed, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, true),
				{ BackgroundColor3 = READY_COLOR }
			)
			tween:Play()
			table.insert(self._readyTweens, tween)
		end
	end
end

function UnitStatusBar:SetHp(hp: number)
	local ratio = math.clamp(hp / self._maxHp, 0, 1)
	if ratio > 0 then
		ratio = math.max(ratio, 1 / 14) -- a unit that is still alive always shows a sliver
	end

	if self._trailTween then
		self._trailTween:Cancel()
		self._trailTween = nil
	end

	local tookDamage = ratio < self._ratio
	self._ratio = ratio
	self._fill.Size = UDim2.fromScale(ratio, 1)

	if tookDamage and ratio > 0 then
		-- The white trail lingers, then shrinks to show how much the hit took
		local tween = TweenService:Create(
			self._trail,
			TweenInfo.new(
				0.25 / self._speed,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out,
				0,
				false,
				0.15 / self._speed
			),
			{ Size = UDim2.fromScale(ratio, 1) }
		)
		tween:Play()
		self._trailTween = tween
	else
		self._trail.Size = UDim2.fromScale(ratio, 1)
	end

	self._root.Visible = ratio > 0
end

function UnitStatusBar:SetStacks(stacks: number)
	local clamped = math.clamp(stacks, 0, self._needed)
	if clamped ~= self._stacks then
		self._stacks = clamped
		self:_paintStacks()
	end
end

function UnitStatusBar:SetBurst(active: boolean)
	self._glow.Enabled = active
end

function UnitStatusBar:SetScale(stageScale: number)
	self._scale = math.max(0.25, stageScale)
	self:_layout()
end

function UnitStatusBar:SetSpeedMultiplier(mult: number)
	self._speed = math.max(0.1, mult)
	self:_paintStacks() -- restart the blink at the new speed
end

function UnitStatusBar:Destroy()
	for _, tween in ipairs(self._readyTweens) do
		tween:Cancel()
	end
	if self._trailTween then
		self._trailTween:Cancel()
	end
	self._root:Destroy()
end

return UnitStatusBar
