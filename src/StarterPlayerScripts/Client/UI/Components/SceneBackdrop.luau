--!strict
-- A map 1 battle scene as a full-screen backdrop, darkened so the UI on top stays readable.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

type Scope = Fusion.Scope<typeof(Fusion)>

export type SceneBackdropProps = {
	Scene: string, -- m01a_forest, m01b_town or m01c_drought
	Dim: number, -- 0 keeps the scene bright, 1 hides it
	Children: Fusion.Child?, -- drawn above the scene, below the front edge
}

local function SceneBackdrop(scope: Scope, props: SceneBackdropProps): Frame
	local function layer(name: string, zIndex: number): ImageLabel
		return scope:New "ImageLabel" {
			Name = name,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = AssetRegistry.getImageId(props.Scene .. "_battle_" .. name),
			ScaleType = Enum.ScaleType.Crop,
			ResampleMode = Enum.ResamplerMode.Pixelated,
			ZIndex = zIndex,
		} :: ImageLabel
	end

	return scope:New "Frame" {
		Name = "SceneBackdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.BgDeep,
		BorderSizePixel = 0,
		ZIndex = 0,
		[Fusion.Children] = {
			layer("ground", 1),
			layer("edge_back", 2),
			scope:New "Frame" {
				Name = "Dim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.Colors.ModalScrim,
				BackgroundTransparency = 1 - props.Dim,
				BorderSizePixel = 0,
				ZIndex = 3,
			},
			scope:New "Frame" {
				Name = "Content",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				[Fusion.Children] = props.Children,
			},
		},
	} :: Frame
end

return SceneBackdrop
