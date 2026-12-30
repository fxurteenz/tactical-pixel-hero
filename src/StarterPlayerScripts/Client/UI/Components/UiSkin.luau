--!strict
-- Turns the pieces in UiSheet.luau into ImageLabel properties, and gives the flat colours
-- that stand in for them while the sheets have no image id.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local AssetRegistry = require(ReplicatedStorage.Shared.Config.AssetRegistry)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UiSheet = require(ReplicatedStorage.Shared.Config.UiSheet)

type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

export type FlatStyle = {
	bg: Color3,
	border: Color3,
}

local C = Theme.Colors

local FLAT_STYLES: { [string]: FlatStyle } = {
	panel = { bg = C.Paper, border = C.BorderDefault },
	panel_plain = { bg = C.Paper, border = C.BorderDefault },
	book = { bg = C.Paper, border = C.DangerDark },
	inset = { bg = C.PaperInset, border = C.BorderDefault },
	card = { bg = C.Paper, border = C.BorderDefault },
	card_on = { bg = C.Paper, border = C.AccentGold },
	card_lock = { bg = C.PanelSurface, border = C.BorderDark },
	slot = { bg = C.PanelSurface, border = C.BorderDefault },
	slot_on = { bg = C.PanelSurface, border = C.AccentGold },
	slot_lock = { bg = C.PanelSurfaceAlt, border = C.BorderDark },
	tab_on = { bg = C.Paper, border = C.BorderDefault },
	tab_off = { bg = C.PanelSurfaceAlt, border = C.BorderDark },
	btn_red = { bg = Color3.fromHex("#98342e"), border = C.BorderDark },
	btn_green = { bg = Color3.fromHex("#507634"), border = C.BorderDark },
	btn_tan = { bg = Color3.fromHex("#785030"), border = C.BorderDark },
	btn_gold = { bg = Color3.fromHex("#c48a32"), border = C.BorderDark },
	btn_blue = { bg = Color3.fromHex("#34587f"), border = C.BorderDark },
	btn_off = { bg = C.Disabled, border = C.BorderDark },
	ribbon_red = { bg = Color3.fromHex("#98342e"), border = C.BorderDark },
	ribbon_green = { bg = Color3.fromHex("#507634"), border = C.BorderDark },
	ribbon_blue = { bg = Color3.fromHex("#34587f"), border = C.BorderDark },
	ribbon_purple = { bg = Color3.fromHex("#643f78"), border = C.BorderDark },
	ribbon_brown = { bg = Color3.fromHex("#785030"), border = C.BorderDark },
	fill_green = { bg = Color3.fromHex("#6c9c40"), border = C.BorderDark },
	fill_gold = { bg = Color3.fromHex("#d9a43e"), border = C.BorderDark },
	fill_red = { bg = Color3.fromHex("#c04438"), border = C.BorderDark },
	fill_blue = { bg = Color3.fromHex("#4c86b4"), border = C.BorderDark },
}
local DARK_STYLE: FlatStyle = { bg = C.PanelBg, border = C.BorderDefault }

local UiSkin = {}

function UiSkin.HasImage(sheetKey: string): boolean
	return AssetRegistry.getImageId(sheetKey) ~= ""
end

function UiSkin.GetFlatStyle(frameName: string): FlatStyle
	return FLAT_STYLES[frameName] or DARK_STYLE
end

-- Properties that show one kit piece; the caller adds Name, Size, Position and children.
-- `frameName` may change over time, as long as every name it takes is a key of UiSheet.Frames.
function UiSkin.FrameProps(scope: Scope, frameName: UsedAs<string>, pixelScale: number?): { [any]: any }
	local function spec(use: any): UiSheet.FrameSpec
		return UiSheet.Frames[use(frameName)] or UiSheet.Frames.dark
	end
	local hasImage = UiSkin.HasImage("ui_kit")
	local props: { [any]: any } = {
		BorderSizePixel = 0,
		BackgroundTransparency = if hasImage then 1 else 0,
		BackgroundColor3 = scope:Computed(function(use)
			return UiSkin.GetFlatStyle(use(frameName)).bg
		end),
	}
	if hasImage then
		props.Image = AssetRegistry.getImageId("ui_kit")
		props.ResampleMode = Enum.ResamplerMode.Pixelated
		props.ImageRectOffset = scope:Computed(function(use)
			return spec(use).Offset
		end)
		props.ImageRectSize = scope:Computed(function(use)
			return spec(use).Size
		end)
		props.ScaleType = scope:Computed(function(use)
			return if spec(use).Slice then Enum.ScaleType.Slice else Enum.ScaleType.Stretch
		end)
		props.SliceCenter = scope:Computed(function(use)
			return spec(use).Slice or Rect.new(0, 0, 0, 0)
		end)
		props.SliceScale = pixelScale or Theme.UiPixelScale
	end
	return props
end

return UiSkin
