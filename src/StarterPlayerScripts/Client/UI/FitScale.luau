--!strict
-- UIScale that shrinks a fixed-size window until it fits the viewport, and never enlarges it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)

local ViewportSize = require(script.Parent.ViewportSize)

type Scope = Fusion.Scope<typeof(Fusion)>

-- `outerSize` includes anything that sticks out of the window, such as a ribbon or side tabs
local function FitScale(scope: Scope, outerSize: Vector2): UIScale
	local viewport = ViewportSize(scope)
	return scope:New "UIScale" {
		Scale = scope:Computed(function(use): number
			local size = use(viewport)
			if size.Y <= 0 then
				return 1
			end
			return math.min(1, size.X / outerSize.X, size.Y / outerSize.Y)
		end),
	} :: UIScale
end

return FitScale
