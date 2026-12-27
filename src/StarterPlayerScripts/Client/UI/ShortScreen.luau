--!strict
-- Reactive flag for short screens (phones in landscape), where panels must give their height back to the content.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Fusion = require(ReplicatedStorage.Packages.Fusion)

type Scope = Fusion.Scope<typeof(Fusion)>

local SHORT_SCREEN_HEIGHT = 480

local function ShortScreen(scope: Scope): Fusion.Value<boolean>
	local isShort = scope:Value(false)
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
			local height = camera.ViewportSize.Y
			-- The viewport is a few pixels at most until the first frame; wait for a real size
			if height > 1 then
				isShort:set(height < SHORT_SCREEN_HEIGHT)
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
	return isShort
end

return ShortScreen
