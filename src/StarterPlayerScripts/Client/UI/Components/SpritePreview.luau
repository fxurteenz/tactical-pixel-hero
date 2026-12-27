--!strict
-- Fusion 0.3 wrapper that mounts an imperative 60 FPS SpritePlayer inside a Fusion Frame.
-- Automatically recreates SpritePlayer on SpriteId changes and guarantees cleanup via scope.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)

local ClientRoot = script.Parent.Parent.Parent
local SpritePlayer = require(ClientRoot.Engine2D.SpritePlayer)

type Scope = Fusion.Scope<typeof(Fusion)>
type AnimName = Types.AnimName
type Facing = Types.Facing
type SpritePlayerInstance = SpritePlayer.SpritePlayerInstance

export type SpritePreviewProps = {
	SpriteId: Fusion.UsedAs<string>,
	Anim: Fusion.UsedAs<AnimName>?,
	Facing: Fusion.UsedAs<Facing>?,
	PixelScale: Fusion.UsedAs<number>?,
	-- Art pixels that must stay visible. PixelScale becomes the maximum and shrinks until this area fits the
	-- container, which then clips anything outside it (weapon swings, effects).
	FitArea: Vector2?,
	Size: Fusion.UsedAs<UDim2>?,
	Position: Fusion.UsedAs<UDim2>?,
	AnchorPoint: Fusion.UsedAs<Vector2>?,
	ZIndex: number?,
}

local FIT_STEP = 0.25
local FIT_MIN_SCALE = 0.5
local FIT_HEIGHT = 0.9 -- SpritePlayer puts the feet at 92% of the container height
local FIT_RESIZE_TOLERANCE = 0.05 -- ignore the small UIScale changes from hover and press animations

local function SpritePreview(scope: Scope, props: SpritePreviewProps): Frame
	local container = scope:New "Frame" {
		Name = "SpritePreviewContainer",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.fromScale(0, 0),
		AnchorPoint = props.AnchorPoint or Vector2.new(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = props.FitArea ~= nil,
		ZIndex = props.ZIndex or 2,
	} :: Frame

	local currentPlayer: SpritePlayerInstance? = nil
	local fittedSize = Vector2.zero

	local function resolveScale(): number
		local maxScale = if props.PixelScale ~= nil then Fusion.peek(props.PixelScale) else 3
		local area = props.FitArea
		if not area or fittedSize.X <= 0 or fittedSize.Y <= 0 then
			return maxScale
		end
		local fit = math.min(maxScale, fittedSize.X / area.X, fittedSize.Y * FIT_HEIGHT / area.Y)
		return math.max(FIT_MIN_SCALE, math.floor(fit / FIT_STEP) * FIT_STEP)
	end

	local function destroyCurrent()
		if currentPlayer then
			currentPlayer:Destroy()
			currentPlayer = nil
		end
	end

	local function rebuildPlayer()
		destroyCurrent()
		local spriteId = Fusion.peek(props.SpriteId)
		local spec = AssetRegistry.getSpriteSpec(spriteId)
		if not spec then
			return
		end

		local player = SpritePlayer.new(container, spec)
		local facing = if props.Facing ~= nil then Fusion.peek(props.Facing) else spec.defaultFacing
		local anim = if props.Anim ~= nil then Fusion.peek(props.Anim) else "Idle"

		player:SetScale(resolveScale())
		player:SetFacing(facing)
		player:Play(anim, function()
			-- Return one-shot previews (Attack / Ultimate) smoothly back to Idle
			if currentPlayer == player and anim ~= "Idle" and anim ~= "Walk" then
				player:Play("Idle")
			end
		end)

		currentPlayer = player
	end

	rebuildPlayer()

	if type(props.SpriteId) == "table" then
		scope:Observer(props.SpriteId :: any):onChange(rebuildPlayer)
	end

	if props.Anim ~= nil and type(props.Anim) == "table" then
		scope:Observer(props.Anim :: any):onChange(function()
			if currentPlayer then
				local nextAnim = Fusion.peek(props.Anim) :: AnimName
				local active = currentPlayer
				active:Play(nextAnim, function()
					if currentPlayer == active and nextAnim ~= "Idle" and nextAnim ~= "Walk" then
						active:Play("Idle")
					end
				end)
			end
		end)
	end

	if props.Facing ~= nil and type(props.Facing) == "table" then
		scope:Observer(props.Facing :: any):onChange(function()
			if currentPlayer then
				currentPlayer:SetFacing(Fusion.peek(props.Facing) :: Facing)
			end
		end)
	end

	if props.PixelScale ~= nil and type(props.PixelScale) == "table" then
		scope:Observer(props.PixelScale :: any):onChange(function()
			if currentPlayer then
				currentPlayer:SetScale(resolveScale())
			end
		end)
	end

	if props.FitArea then
		local function refit()
			local size = container.AbsoluteSize
			local tolerance = fittedSize * FIT_RESIZE_TOLERANCE
			if math.abs(size.X - fittedSize.X) <= tolerance.X and math.abs(size.Y - fittedSize.Y) <= tolerance.Y then
				return
			end
			fittedSize = size
			if currentPlayer then
				currentPlayer:SetScale(resolveScale())
			end
		end
		table.insert(scope, container:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit))
		refit()
	end

	table.insert(scope, destroyCurrent)
	return container
end

return SpritePreview
