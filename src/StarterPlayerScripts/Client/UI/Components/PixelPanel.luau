--!strict
-- Reusable Pixel Art Wireframe Panel (sharp pixel borders, optional 9-Slice upgrade via Theme.NineSlice).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

export type PixelPanelProps = {
	Name: string?,
	Size: UsedAs<UDim2>?,
	Position: UsedAs<UDim2>?,
	AnchorPoint: UsedAs<Vector2>?,
	LayoutOrder: UsedAs<number>?,
	ZIndex: UsedAs<number>?,
	BackgroundColor3: UsedAs<Color3>?,
	BackgroundTransparency: UsedAs<number>?,
	BorderColor3: UsedAs<Color3>?,
	Padding: number?,
	ClipsDescendants: boolean?,
	Visible: UsedAs<boolean>?,
	Children: Fusion.Child?,
}

local function PixelPanel(scope: Scope, props: PixelPanelProps): GuiObject
	local pad = if props.Padding ~= nil then props.Padding else Theme.Layout.PixelPadding
	local useNineSlice = (Theme.NineSlice.PanelImageId ~= "")

	local innerChildren: { any } = {
		scope:New "UIStroke" {
			Thickness = Theme.Layout.BorderThickness,
			Color = props.BorderColor3 or Theme.Colors.BorderDefault,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		},
	}

	if pad > 0 then
		table.insert(
			innerChildren,
			scope:New "UIPadding" {
				PaddingTop = UDim.new(0, pad),
				PaddingBottom = UDim.new(0, pad),
				PaddingLeft = UDim.new(0, pad),
				PaddingRight = UDim.new(0, pad),
			}
		)
	end

	if props.Children ~= nil then
		table.insert(innerChildren, props.Children)
	end

	if useNineSlice then
		return scope:New "ImageLabel" {
			Name = props.Name or "PixelPanel",
			Size = props.Size or UDim2.fromScale(1, 1),
			Position = props.Position or UDim2.fromScale(0, 0),
			AnchorPoint = props.AnchorPoint or Vector2.new(0, 0),
			LayoutOrder = props.LayoutOrder or 0,
			ZIndex = props.ZIndex or 1,
			BackgroundTransparency = 1,
			Image = Theme.NineSlice.PanelImageId,
			ImageColor3 = props.BackgroundColor3 or Color3.new(1, 1, 1),
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Theme.NineSlice.PanelSliceCenter,
			ResampleMode = Enum.ResamplerMode.Pixelated,
			ClipsDescendants = props.ClipsDescendants or false,
			Visible = if props.Visible ~= nil then props.Visible else true,
			[Fusion.Children] = innerChildren,
		}
	end

	return scope:New "Frame" {
		Name = props.Name or "PixelPanel",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.fromScale(0, 0),
		AnchorPoint = props.AnchorPoint or Vector2.new(0, 0),
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		BackgroundColor3 = props.BackgroundColor3 or Theme.Colors.PanelBg,
		BackgroundTransparency = props.BackgroundTransparency or 0,
		BorderSizePixel = 0,
		ClipsDescendants = props.ClipsDescendants or false,
		Visible = if props.Visible ~= nil then props.Visible else true,
		[Fusion.Children] = innerChildren,
	}
end

return PixelPanel
