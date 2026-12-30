--!strict
-- Imperative 60 FPS Spritesheet Player (RunService.RenderStepped).
-- Supports both uploaded Pixel Art Spritesheets (ImageRectOffset/ImageRectSize + Flip)
-- and an animated Wireframe Fallback when spec.imageId == "".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

type AnimName = Types.AnimName
type Facing = Types.Facing
type SpriteSheetSpec = Types.SpriteSheetSpec

export type SpritePlayerInstance = {
	Play: (self: SpritePlayerInstance, animName: AnimName, onComplete: (() -> ())?) -> (),
	ShowFrame: (self: SpritePlayerInstance, animName: AnimName, frameIndex: number) -> (),
	SetTint: (self: SpritePlayerInstance, tint: Color3?) -> (),
	SetFacing: (self: SpritePlayerInstance, facing: Facing) -> (),
	SetSpeedMultiplier: (self: SpritePlayerInstance, mult: number) -> (),
	SetScale: (self: SpritePlayerInstance, pixelScale: number) -> (),
	GetFacing: (self: SpritePlayerInstance) -> Facing,
	GetAnim: (self: SpritePlayerInstance) -> AnimName,
	GetRoot: (self: SpritePlayerInstance) -> GuiObject,
	GetBody: (self: SpritePlayerInstance) -> GuiObject,
	Destroy: (self: SpritePlayerInstance) -> (),
}

local SpritePlayer = {}
SpritePlayer.__index = SpritePlayer

function SpritePlayer.new(parent: GuiObject, spec: SpriteSheetSpec): SpritePlayerInstance
	local self = setmetatable({}, SpritePlayer) :: any

	self._spec = spec
	self._isWireframe = (spec.imageId == "")
	self._facing = spec.defaultFacing :: Facing
	self._anim = "Idle" :: AnimName
	self._frameIndex = 0
	self._elapsed = 0
	self._isHeld = false
	self._speedMult = 1
	self._scale = 3
	self._onComplete = nil :: (() -> ())?
	self._destroyed = false

	-- Root holder sized to frameSize * scale, anchored at bottom-center (0.5, 1)
	local root = Instance.new("Frame")
	root.Name = "Sprite_" .. spec.id
	root.AnchorPoint = spec.anchor
	root.Position = UDim2.fromScale(0.5, 0.92)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = parent
	self._root = root

	-- Body box: the drawn character without the empty room kept for weapon swings and effects
	local bodySize = spec.bodySize or spec.frameSize
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = UDim2.fromScale(0.5, 1)
	body.Size = UDim2.fromScale(bodySize.X / spec.frameSize.X, bodySize.Y / spec.frameSize.Y)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ZIndex = 2
	body.Parent = root
	self._body = body

	if not self._isWireframe then
		local img = Instance.new("ImageLabel")
		img.Name = "SheetImage"
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = spec.imageId
		img.ResampleMode = Enum.ResamplerMode.Pixelated
		img.ScaleType = Enum.ScaleType.Stretch
		img.Parent = root
		self._image = img
	else
		self:_buildWireframeVisual(body, spec)
	end

	self:SetScale(self._scale)
	self:_applyFrameVisual()

	self._conn = RunService.RenderStepped:Connect(function(dt: number)
		self:_step(dt)
	end)

	return self :: SpritePlayerInstance
end

function SpritePlayer:_buildWireframeVisual(root: Frame, spec: SpriteSheetSpec)
	-- Ground shadow ellipse-like pixel bar
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.AnchorPoint = Vector2.new(0.5, 1)
	shadow.Position = UDim2.fromScale(0.5, 1)
	shadow.Size = UDim2.fromScale(0.68, 0.12)
	shadow.BackgroundColor3 = Theme.Colors.BorderDark
	shadow.BackgroundTransparency = 0.45
	shadow.BorderSizePixel = 0
	shadow.ZIndex = 1
	shadow.Parent = root

	-- Movable wireframe rig container
	local rig = Instance.new("Frame")
	rig.Name = "WireframeRig"
	rig.AnchorPoint = Vector2.new(0.5, 1)
	rig.Position = UDim2.fromScale(0.5, 0.96)
	rig.Size = UDim2.fromScale(0.76, 0.84)
	rig.BackgroundColor3 = spec.wireframeColor
	rig.BorderSizePixel = 0
	rig.ZIndex = 2
	rig.Parent = root
	self._wfRig = rig

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Theme.Colors.BorderDark
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = rig
	self._wfStroke = stroke

	-- Pixel-style head band
	local head = Instance.new("Frame")
	head.Name = "HeadBand"
	head.Size = UDim2.fromScale(1, 0.36)
	head.BackgroundColor3 = Color3.new(1, 1, 1)
	head.BackgroundTransparency = 0.78
	head.BorderSizePixel = 0
	head.ZIndex = 3
	head.Parent = rig

	-- Directional eye/weapon pointer to clearly show Facing (right vs left)
	local pointer = Instance.new("Frame")
	pointer.Name = "FacingPointer"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.fromScale(0.84, 0.24)
	pointer.Size = UDim2.fromScale(0.24, 0.16)
	pointer.BackgroundColor3 = Theme.Colors.TextPrimary
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 4
	pointer.Parent = rig
	self._wfPointer = pointer

	-- Weapon bar protruding toward facing direction
	local weapon = Instance.new("Frame")
	weapon.Name = "WeaponBar"
	weapon.AnchorPoint = Vector2.new(0, 0.5)
	weapon.Position = UDim2.fromScale(0.95, 0.58)
	weapon.Size = UDim2.fromScale(0.32, 0.14)
	weapon.BackgroundColor3 = Theme.Colors.AccentGold
	weapon.BorderSizePixel = 0
	weapon.ZIndex = 4
	weapon.Parent = rig
	self._wfWeapon = weapon

	local weaponStroke = Instance.new("UIStroke")
	weaponStroke.Thickness = 1
	weaponStroke.Color = Theme.Colors.BorderDark
	weaponStroke.Parent = weapon

	-- Class/Hero label
	local label = Instance.new("TextLabel")
	label.Name = "Tag"
	label.Size = UDim2.fromScale(1, 0.34)
	label.Position = UDim2.fromScale(0, 0.42)
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Fonts.Mono
	label.Text = spec.wireframeLabel
	label.TextColor3 = Theme.Colors.TextPrimary
	label.TextScaled = true
	label.ZIndex = 5
	label.Parent = rig

	-- Frame debug readout (e.g. IDLE 1/4)
	local frameTag = Instance.new("TextLabel")
	frameTag.Name = "FrameTag"
	frameTag.Size = UDim2.fromScale(1, 0.22)
	frameTag.Position = UDim2.fromScale(0, 0.76)
	frameTag.BackgroundColor3 = Theme.Colors.BorderDark
	frameTag.BackgroundTransparency = 0.35
	frameTag.BorderSizePixel = 0
	frameTag.FontFace = Theme.Fonts.Mono
	frameTag.Text = "IDLE 1/4"
	frameTag.TextColor3 = Theme.Colors.AccentCyan
	frameTag.TextScaled = true
	frameTag.ZIndex = 5
	frameTag.Parent = rig
	self._wfFrameTag = frameTag
end

function SpritePlayer:_getCurrentClip(): Types.AnimClipSpec
	local clip = self._spec.animations[self._anim]
	if clip then
		return clip
	end
	return self._spec.animations.Idle
end

function SpritePlayer:_step(dt: number)
	if self._destroyed or self._isHeld then
		return
	end

	local clip = self:_getCurrentClip()
	if clip.frames <= 1 or clip.fps <= 0 then
		return
	end

	local frameDuration = 1 / (clip.fps * self._speedMult)
	self._elapsed += dt

	if self._elapsed >= frameDuration then
		local advance = math.floor(self._elapsed / frameDuration)
		self._elapsed -= advance * frameDuration

		local nextFrame = self._frameIndex + advance
		if nextFrame >= clip.frames then
			if clip.loop then
				self._frameIndex = nextFrame % clip.frames
			else
				self._frameIndex = clip.frames - 1
				self:_applyFrameVisual()
				local cb = self._onComplete
				self._onComplete = nil
				if cb then
					cb()
				end
				return
			end
		else
			self._frameIndex = nextFrame
		end

		self:_applyFrameVisual()
	end
end

function SpritePlayer:_applyFrameVisual()
	local clip = self:_getCurrentClip()
	local flipped = (self._facing ~= self._spec.defaultFacing)

	if not self._isWireframe and self._image then
		local fw = self._spec.frameSize.X
		local fh = self._spec.frameSize.Y
		local col = (clip.startCol or 0) + self._frameIndex
		local x = col * fw
		local y = clip.row * fh

		if flipped then
			self._image.ImageRectOffset = Vector2.new(x + fw, y)
			self._image.ImageRectSize = Vector2.new(-fw, fh)
		else
			self._image.ImageRectOffset = Vector2.new(x, y)
			self._image.ImageRectSize = Vector2.new(fw, fh)
		end
		return
	end

	-- Wireframe fallback animation kinematics
	if self._wfRig then
		local dir = if self._facing == "right" then 1 else -1
		local progress = if clip.frames > 1 then self._frameIndex / (clip.frames - 1) else 0
		local offsetX = 0
		local offsetY = 0
		local tint = self._spec.wireframeColor
		local strokeColor = Theme.Colors.BorderDark

		if self._anim == "Idle" then
			offsetY = if (self._frameIndex % 2 == 1) then -0.04 else 0
		elseif self._anim == "Walk" then
			offsetY = -math.abs(math.sin(progress * math.pi)) * 0.10
			offsetX = math.sin(progress * math.pi * 2) * 0.04 * dir
		elseif self._anim == "Attack" then
			local lunge = math.sin(progress * math.pi)
			offsetX = lunge * 0.22 * dir
			strokeColor = Theme.Colors.AccentGold
		elseif self._anim == "Burst" then
			offsetY = -0.06
			strokeColor = Theme.Colors.AccentCyan
		elseif self._anim == "Ultimate" then
			offsetY = -math.sin(progress * math.pi) * 0.18
			offsetX = math.sin(progress * math.pi) * 0.16 * dir
			strokeColor = Theme.Colors.AccentOrange
		elseif self._anim == "Hit" then
			offsetX = -0.10 * dir
			tint = Theme.Colors.Danger
		elseif self._anim == "Die" then
			offsetY = 0.08 * progress
			tint = Theme.Colors.Disabled
		end

		self._wfRig.Position = UDim2.fromScale(0.5 + offsetX, 0.96 + offsetY)
		self._wfRig.BackgroundColor3 = tint
		if self._wfStroke then
			self._wfStroke.Color = strokeColor
		end

		if self._wfPointer then
			self._wfPointer.Position = UDim2.fromScale(if dir == 1 then 0.84 else 0.16, 0.24)
		end
		if self._wfWeapon then
			if dir == 1 then
				self._wfWeapon.AnchorPoint = Vector2.new(0, 0.5)
				self._wfWeapon.Position = UDim2.fromScale(0.95, 0.58)
			else
				self._wfWeapon.AnchorPoint = Vector2.new(1, 0.5)
				self._wfWeapon.Position = UDim2.fromScale(0.05, 0.58)
			end
		end
		if self._wfFrameTag then
			local short = string.upper(string.sub(self._anim, 1, 3))
			self._wfFrameTag.Text = string.format("%s %d/%d", short, self._frameIndex + 1, clip.frames)
		end
	end
end

function SpritePlayer:Play(animName: AnimName, onComplete: (() -> ())?)
	if self._destroyed then
		return
	end
	self._anim = animName
	self._frameIndex = 0
	self._elapsed = 0
	self._isHeld = false
	self._onComplete = onComplete
	self:_applyFrameVisual()
end

-- Holds one frame (0-based) until the next Play, for callers that run their own timeline
function SpritePlayer:ShowFrame(animName: AnimName, frameIndex: number)
	if self._destroyed then
		return
	end
	self._anim = animName
	self._isHeld = true
	self._onComplete = nil
	self._frameIndex = math.clamp(frameIndex, 0, self:_getCurrentClip().frames - 1)
	self:_applyFrameVisual()
end

-- Multiplies the sprite colours; nil = normal
function SpritePlayer:SetTint(tint: Color3?)
	if self._destroyed then
		return
	end
	if self._image then
		self._image.ImageColor3 = tint or Color3.new(1, 1, 1)
	elseif self._wfRig then
		self._wfRig.BackgroundTransparency = if tint then 0.4 else 0
	end
end

function SpritePlayer:SetFacing(facing: Facing)
	if self._destroyed or self._facing == facing then
		return
	end
	self._facing = facing
	self:_applyFrameVisual()
end

function SpritePlayer:SetSpeedMultiplier(mult: number)
	self._speedMult = math.max(0.1, mult)
end

function SpritePlayer:SetScale(pixelScale: number)
	self._scale = math.max(0.25, pixelScale)
	if self._root then
		local fs = self._spec.frameSize
		self._root.Size = UDim2.fromOffset(
			math.round(fs.X * self._scale),
			math.round(fs.Y * self._scale)
		)
	end
end

function SpritePlayer:GetFacing(): Facing
	return self._facing
end

function SpritePlayer:GetAnim(): AnimName
	return self._anim
end

function SpritePlayer:GetRoot(): GuiObject
	return self._root
end

function SpritePlayer:GetBody(): GuiObject
	return self._body
end

function SpritePlayer:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	if self._conn then
		self._conn:Disconnect()
		self._conn = nil
	end
	if self._root then
		self._root:Destroy()
	end
end

return SpritePlayer
