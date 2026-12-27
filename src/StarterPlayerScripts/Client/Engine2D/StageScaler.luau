--!strict
-- 2D Stage Scaler implementing the exact formula from docs/README.md & docs/DESIGN_CONTRACT.md:
--   Full Stage = 480x224, Guaranteed Safe View = 288x200
--   scale = math.min(viewport.X / 288, viewport.Y / 200)
-- Provides dark backdrop for ultra-wide (>2.4:1) screens and battle grid coordinate helpers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)

export type StageScalerInstance = {
	Backdrop: Frame,
	StageRoot: Frame,
	GetScale: (self: StageScalerInstance) -> number,
	OnScaleChanged: (self: StageScalerInstance, callback: (scale: number) -> ()) -> () -> (),
	GridCellToPosition: (self: StageScalerInstance, col: number, row: number) -> UDim2,
	GetTileSize: (self: StageScalerInstance, imageSize: Vector2) -> UDim2,
	GetUnitZIndex: (self: StageScalerInstance, row: number, subOrder: number?) -> number,
	Destroy: (self: StageScalerInstance) -> (),
}

local StageScaler = {}
StageScaler.__index = StageScaler

local function computeScale(viewport: Vector2): number
	local safe = Theme.Stage.SafeViewSize
	if viewport.X <= 0 or viewport.Y <= 0 then
		return 1
	end
	return math.min(viewport.X / safe.X, viewport.Y / safe.Y)
end

function StageScaler.new(stageLayer: ScreenGui): StageScalerInstance
	local self = setmetatable({}, StageScaler) :: any

	self._listeners = {} :: { (number) -> () }
	self._connections = {} :: { RBXScriptConnection }
	self._scale = 1

	-- Solid dark backdrop for screens wider than 2.4:1 (per docs/README.md)
	local backdrop = Instance.new("Frame")
	backdrop.Name = "StageBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Theme.Colors.BackdropDark
	backdrop.BorderSizePixel = 0
	backdrop.ZIndex = 1
	backdrop.Parent = stageLayer
	self.Backdrop = backdrop

	-- Centered 480x224 scaled stage canvas
	local stageRoot = Instance.new("Frame")
	stageRoot.Name = "StageRoot"
	stageRoot.AnchorPoint = Vector2.new(0.5, 0.5)
	stageRoot.Position = UDim2.fromScale(0.5, 0.5)
	stageRoot.BackgroundColor3 = Theme.Colors.BgDeep
	stageRoot.BorderSizePixel = 0
	stageRoot.ClipsDescendants = true
	stageRoot.ZIndex = 2
	stageRoot.Parent = backdrop
	self.StageRoot = stageRoot

	local function updateLayout()
		local camera = Workspace.CurrentCamera
		local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local newScale = computeScale(viewport)
		self._scale = newScale

		local full = Theme.Stage.FullSize
		stageRoot.Size = UDim2.fromOffset(
			math.round(full.X * newScale),
			math.round(full.Y * newScale)
		)

		for _, cb in ipairs(self._listeners) do
			cb(newScale)
		end
	end

	local function bindCamera(camera: Camera?)
		if self._cameraConn then
			self._cameraConn:Disconnect()
			self._cameraConn = nil
		end
		if camera then
			self._cameraConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateLayout)
		end
		updateLayout()
	end

	table.insert(
		self._connections,
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			bindCamera(Workspace.CurrentCamera)
		end)
	)

	bindCamera(Workspace.CurrentCamera)
	return self :: StageScalerInstance
end

function StageScaler:GetScale(): number
	return self._scale
end

function StageScaler:OnScaleChanged(callback: (scale: number) -> ()): () -> ()
	table.insert(self._listeners, callback)
	callback(self._scale)
	return function()
		local idx = table.find(self._listeners, callback)
		if idx then
			table.remove(self._listeners, idx)
		end
	end
end

-- Returns top-left UDim2 of battle grid cell (col 0..14, row 0..6) inside StageRoot
function StageScaler:GridCellToPosition(col: number, row: number): UDim2
	local origin = Theme.Stage.GridOrigin
	local cell = Theme.Stage.CellSize
	local s = self._scale
	return UDim2.fromOffset(
		math.round((origin.X + col * cell) * s),
		math.round((origin.Y + row * cell) * s)
	)
end

-- TileSize formula from docs/README.md: UDim2.fromOffset(w * scale, h * scale)
function StageScaler:GetTileSize(imageSize: Vector2): UDim2
	local s = self._scale
	return UDim2.fromOffset(math.round(imageSize.X * s), math.round(imageSize.Y * s))
end

-- Y-Sorted unit ZIndex inside StageRoot (lower row overlaps upper row)
function StageScaler:GetUnitZIndex(row: number, subOrder: number?): number
	return Theme.StageZIndex.UnitsBase + row * 10 + (subOrder or 0)
end

function StageScaler:Destroy()
	if self._cameraConn then
		self._cameraConn:Disconnect()
		self._cameraConn = nil
	end
	for _, conn in ipairs(self._connections) do
		conn:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._listeners)
	if self.Backdrop then
		self.Backdrop:Destroy()
	end
end

return StageScaler
