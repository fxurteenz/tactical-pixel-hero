--!strict
-- Mini 7x3 Attack Pattern Preview Grid for Hero Inspector.
-- Hero stands at (col=1, row=1); supports up to Range 5 (col=6) cleanly without crowding.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

type Scope = Fusion.Scope<typeof(Fusion)>
type GridOffset = Types.GridOffset

export type PatternGridProps = {
	Pattern: Fusion.UsedAs<{ GridOffset }>,
	LayoutOrder: number?,
}

local COLS = 7
local ROWS = 3
local HERO_COL = 1
local HERO_ROW = 1
local CELL_PX = 24
local GAP_PX = 3

local function PatternGrid(scope: Scope, props: PatternGridProps): Frame
	local cells: { any } = {
		scope:New "UIGridLayout" {
			CellSize = UDim2.fromOffset(CELL_PX, CELL_PX),
			CellPadding = UDim2.fromOffset(GAP_PX, GAP_PX),
			FillDirectionMaxCells = COLS,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		},
	}

	for r = 0, ROWS - 1 do
		for c = 0, COLS - 1 do
			local isHero = (c == HERO_COL and r == HERO_ROW)
			local dx = c - HERO_COL
			local dy = r - HERO_ROW

			local cellColor = scope:Computed(function(use)
				if isHero then
					return Theme.Colors.GridHero
				end
				local offsets = use(props.Pattern)
				for _, off in ipairs(offsets) do
					if off.dx == dx and off.dy == dy then
						return if off.isPrimary == false
							then Theme.Colors.GridHitSecondary
							else Theme.Colors.GridHitPrimary
					end
				end
				return Theme.Colors.GridEmpty
			end)

			local cellText = scope:Computed(function(use)
				if isHero then
					return "H"
				end
				local offsets = use(props.Pattern)
				for _, off in ipairs(offsets) do
					if off.dx == dx and off.dy == dy then
						return if off.isPrimary == false then "·" else "×"
					end
				end
				return ""
			end)

			table.insert(
				cells,
				scope:New "TextLabel" {
					Name = string.format("Cell_%d_%d", c, r),
					LayoutOrder = r * COLS + c,
					BackgroundColor3 = cellColor,
					BorderSizePixel = 0,
					FontFace = Theme.Fonts.Mono,
					Text = cellText,
					TextColor3 = Theme.Colors.TextPrimary,
					TextSize = 13,
					[Fusion.Children] = {
						scope:New "UIStroke" {
							Thickness = 1,
							Color = Theme.Colors.BorderDefault,
						},
					},
				}
			)
		end
	end

	local totalW = COLS * CELL_PX + (COLS - 1) * GAP_PX
	local totalH = ROWS * CELL_PX + (ROWS - 1) * GAP_PX

	return scope:New "Frame" {
		Name = "PatternGrid",
		Size = UDim2.fromOffset(totalW, totalH),
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder or 0,
		[Fusion.Children] = cells,
	} :: Frame
end

return PatternGrid
