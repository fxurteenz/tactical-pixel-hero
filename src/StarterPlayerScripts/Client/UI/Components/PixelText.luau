--!strict
-- TextLabel with the shared UI defaults (transparent, body font, parchment ink). Any property can be overridden.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

type Scope = Fusion.Scope<typeof(Fusion)>

local function PixelText(scope: Scope, props: { [any]: any }): TextLabel
	local merged: { [any]: any } = {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Theme.Fonts.Body,
		TextColor3 = Theme.Colors.Ink,
		TextSize = 14,
	}
	for key, value in pairs(props) do
		merged[key] = value
	end
	return scope:New "TextLabel"(merged) :: TextLabel
end

return PixelText
