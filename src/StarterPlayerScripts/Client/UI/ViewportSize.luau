--!strict
-- Reactive camera viewport size in pixels. Starts at (0, 0) until the first real frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Fusion = require(ReplicatedStorage.Packages.Fusion)

type Scope = Fusion.Scope<typeof(Fusion)>

local function ViewportSize(scope: Scope): Fusion.Value<Vector2>
	local size = scope:Value(Vector2.zero)
	local viewportConn: RBXScriptConnection? = nil

	local function bindCamera()
		if viewportConn then
			viewportConn:Disconnect()
			viewportConn = nil
		end
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local function update()
			-- The viewport is a few pixels at most until the first frame; wait for a real size
			if camera.ViewportSize.Y > 1 then
				size:set(camera.ViewportSize)
			end
		end
		viewportConn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		update()
	end

	local cameraConn = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
	bindCamera()

	table.insert(scope, function()
		cameraConn:Disconnect()
		if viewportConn then
			viewportConn:Disconnect()
		end
	end)
	return size
end

return ViewportSize
