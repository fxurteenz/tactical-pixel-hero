--!strict
-- Reactive flag for short screens (phones in landscape), where panels must give their height back to the content.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)

local ViewportSize = require(script.Parent.ViewportSize)

type Scope = Fusion.Scope<typeof(Fusion)>

local SHORT_SCREEN_HEIGHT = 480

local function ShortScreen(scope: Scope): Fusion.Computed<boolean>
	local viewport = ViewportSize(scope)
	return scope:Computed(function(use): boolean
		local height = use(viewport).Y
		return height > 0 and height < SHORT_SCREEN_HEIGHT
	end)
end

return ShortScreen
