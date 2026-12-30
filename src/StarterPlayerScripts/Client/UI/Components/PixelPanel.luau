--!strict
-- Reusable framed panel. `Frame` picks the kit piece: dark (default) for bars and tooltips,
-- panel / panel_plain / card / inset / slot for parchment windows and what sits on them.
-- Falls back to a flat bordered box while the UI sheets have no image id.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local UiSkin = require(script.Parent.UiSkin)

type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

export type PixelPanelProps = {
	Name: string?,
	Frame: UsedAs<string>?, -- key of UiSheet.Frames
	Size: UsedAs<UDim2>?,
	Position: UsedAs<UDim2>?,
	AnchorPoint: UsedAs<Vector2>?,
	LayoutOrder: UsedAs<number>?,
	ZIndex: UsedAs<number>?,
	BackgroundColor3: UsedAs<Color3>?, -- flat fallback only
	BackgroundTransparency: UsedAs<number>?, -- flat fallback only
	BorderColor3: UsedAs<Color3>?, -- flat fallback only
	Padding: number?,
	ClipsDescendants: boolean?,
	Visible: UsedAs<boolean>?,
	Children: Fusion.Child?, -- laid out inside the padding
	Overlay: Fusion.Child?, -- laid out against the outer edge: ribbons, close buttons, size constraints
}

local PAPER_FRAMES = { panel = true, panel_plain = true, book = true }
local PAPER_TILE = 96
local PAPER_INSET = 22

local function PixelPanel(scope: Scope, props: PixelPanelProps): GuiObject
	local pad = if props.Padding ~= nil then props.Padding else Theme.Layout.PixelPadding
	local frameName: UsedAs<string> = props.Frame or "dark"
	local hasImage = UiSkin.HasImage("ui_kit")
	local paperId = AssetRegistry.getImageId("ui_paper")

	local contentChildren: { any } = {}
	if pad > 0 then
		table.insert(
			contentChildren,
			scope:New "UIPadding" {
				PaddingTop = UDim.new(0, pad),
				PaddingBottom = UDim.new(0, pad),
				PaddingLeft = UDim.new(0, pad),
				PaddingRight = UDim.new(0, pad),
			}
		)
	end
	if props.Children ~= nil then
		table.insert(contentChildren, props.Children)
	end

	local children: { any } = {
		scope:New "Frame" {
			Name = "Content",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 1,
			[Fusion.Children] = contentChildren,
		},
	}
	if props.Overlay ~= nil then
		table.insert(children, props.Overlay)
	end
	if hasImage and paperId ~= "" and type(frameName) == "string" and PAPER_FRAMES[frameName] then
		table.insert(
			children,
			scope:New "ImageLabel" {
				Name = "PaperGrain",
				Position = UDim2.fromOffset(PAPER_INSET, PAPER_INSET),
				Size = UDim2.new(1, -2 * PAPER_INSET, 1, -2 * PAPER_INSET),
				BackgroundTransparency = 1,
				Image = paperId,
				ScaleType = Enum.ScaleType.Tile,
				TileSize = UDim2.fromOffset(PAPER_TILE * Theme.UiPixelScale, PAPER_TILE * Theme.UiPixelScale),
				ResampleMode = Enum.ResamplerMode.Pixelated,
				ZIndex = 0,
			}
		)
	end

	local panel = UiSkin.FrameProps(scope, frameName)
	panel.Name = props.Name or "PixelPanel"
	panel.Size = props.Size or UDim2.fromScale(1, 1)
	panel.Position = props.Position or UDim2.fromScale(0, 0)
	panel.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	panel.LayoutOrder = props.LayoutOrder or 0
	panel.ZIndex = props.ZIndex or 1
	panel.ClipsDescendants = props.ClipsDescendants or false
	panel.Visible = if props.Visible ~= nil then props.Visible else true
	panel[Fusion.Children] = children

	if hasImage then
		return scope:New "ImageLabel"(panel) :: GuiObject
	end

	if props.BackgroundColor3 ~= nil then
		panel.BackgroundColor3 = props.BackgroundColor3
	end
	panel.BackgroundTransparency = props.BackgroundTransparency or 0
	table.insert(
		children,
		scope:New "UIStroke" {
			Thickness = Theme.Layout.BorderThickness,
			Color = props.BorderColor3 or scope:Computed(function(use)
				return UiSkin.GetFlatStyle(use(frameName)).border
			end),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}
	)
	return scope:New "Frame"(panel) :: GuiObject
end

return PixelPanel
