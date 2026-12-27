--!strict
-- Reusable Pixel Art Button with Fusion 0.3 Spring feedback, minimum 44px touch height,
-- semantic variants, optional subtitle, and notification badge dot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local ClientRoot = script.Parent.Parent.Parent
local AudioService = require(ClientRoot.Services.AudioService)

type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

export type ButtonVariant = "primary" | "secondary" | "success" | "danger" | "gold" | "ghost"

export type PixelButtonProps = {
	Name: string?,
	Text: UsedAs<string>,
	SubText: UsedAs<string>?,
	Variant: UsedAs<ButtonVariant>?,
	Disabled: UsedAs<boolean>?,
	ShowBadge: UsedAs<boolean>?,
	Size: UsedAs<UDim2>?,
	Position: UsedAs<UDim2>?,
	AnchorPoint: UsedAs<Vector2>?,
	LayoutOrder: UsedAs<number>?,
	ZIndex: UsedAs<number>?,
	MinHeight: number?,
	TextSize: number?,
	OnClick: () -> (),
}

type VariantColors = {
	bg: Color3,
	hover: Color3,
	border: Color3,
	text: Color3,
}

local VARIANT_STYLES: { [ButtonVariant]: VariantColors } = {
	primary = {
		bg = Theme.Colors.AccentOrange,
		hover = Color3.fromHex("#f2a460"),
		border = Theme.Colors.AccentGold,
		text = Theme.Colors.TextDark,
	},
	secondary = {
		bg = Theme.Colors.PanelSurface,
		hover = Color3.fromHex("#5e507d"),
		border = Theme.Colors.BorderLight,
		text = Theme.Colors.TextPrimary,
	},
	success = {
		bg = Theme.Colors.Success,
		hover = Color3.fromHex("#6ad17e"),
		border = Color3.fromHex("#9ce8aa"),
		text = Theme.Colors.TextDark,
	},
	danger = {
		bg = Theme.Colors.Danger,
		hover = Color3.fromHex("#e85d5d"),
		border = Color3.fromHex("#f29999"),
		text = Theme.Colors.TextPrimary,
	},
	gold = {
		bg = Theme.Colors.AccentGold,
		hover = Color3.fromHex("#f5d26c"),
		border = Theme.Colors.TextPrimary,
		text = Theme.Colors.TextDark,
	},
	ghost = {
		bg = Theme.Colors.PanelSurfaceAlt,
		hover = Theme.Colors.PanelSurface,
		border = Theme.Colors.BorderDefault,
		text = Theme.Colors.TextSecondary,
	},
}

local function PixelButton(scope: Scope, props: PixelButtonProps): TextButton
	local isHovered = scope:Value(false)
	local isPressed = scope:Value(false)

	local disabledState = scope:Computed(function(use)
		if props.Disabled == nil then
			return false
		end
		return use(props.Disabled)
	end)

	local variantState = scope:Computed(function(use): ButtonVariant
		if props.Variant == nil then
			return "secondary"
		end
		return use(props.Variant)
	end)

	local targetBg = scope:Computed(function(use)
		if use(disabledState) then
			return Theme.Colors.Disabled
		end
		local style = VARIANT_STYLES[use(variantState)] or VARIANT_STYLES.secondary
		if use(isHovered) then
			return style.hover
		end
		return style.bg
	end)

	local targetBorder = scope:Computed(function(use)
		if use(disabledState) then
			return Theme.Colors.BorderDefault
		end
		local style = VARIANT_STYLES[use(variantState)] or VARIANT_STYLES.secondary
		return style.border
	end)

	local targetText = scope:Computed(function(use)
		if use(disabledState) then
			return Theme.Colors.DisabledText
		end
		local style = VARIANT_STYLES[use(variantState)] or VARIANT_STYLES.secondary
		return style.text
	end)

	local springScale = scope:Spring(
		scope:Computed(function(use)
			if use(disabledState) then
				return 1
			end
			if use(isPressed) then
				return 0.96
			end
			if use(isHovered) then
				return 1.02
			end
			return 1
		end),
		35,
		0.85
	)

	local minH = if props.MinHeight ~= nil then props.MinHeight else Theme.Layout.MinTouchHeight
	local textSize = props.TextSize or 16

	local labelChildren: { any } = {
		scope:New "TextLabel" {
			Name = "Title",
			Size = if props.SubText then UDim2.new(1, 0, 0, textSize + 4) else UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = Theme.Fonts.Heading,
			Text = props.Text,
			TextColor3 = targetText,
			TextSize = textSize,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = 1,
		},
	}

	if props.SubText then
		table.insert(
			labelChildren,
			scope:New "TextLabel" {
				Name = "SubTitle",
				Size = UDim2.new(1, 0, 0, 14),
				BackgroundTransparency = 1,
				FontFace = Theme.Fonts.Body,
				Text = props.SubText,
				TextColor3 = targetText,
				TextTransparency = 0.2,
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
				LayoutOrder = 2,
			}
		)
	end

	return scope:New "TextButton" {
		Name = props.Name or "PixelButton",
		Size = props.Size or UDim2.new(1, 0, 0, minH),
		Position = props.Position or UDim2.fromScale(0, 0),
		AnchorPoint = props.AnchorPoint or Vector2.new(0, 0),
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 2,
		BackgroundColor3 = scope:Spring(targetBg, 28, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Active = scope:Computed(function(use)
			return not use(disabledState)
		end),

		[Fusion.OnEvent "MouseEnter"] = function()
			isHovered:set(true)
		end,
		[Fusion.OnEvent "MouseLeave"] = function()
			isHovered:set(false)
			isPressed:set(false)
		end,
		[Fusion.OnEvent "MouseButton1Down"] = function()
			if not Fusion.peek(disabledState) then
				isPressed:set(true)
			end
		end,
		[Fusion.OnEvent "MouseButton1Up"] = function()
			isPressed:set(false)
		end,
		[Fusion.OnEvent "Activated"] = function()
			if Fusion.peek(disabledState) then
				AudioService.playSfx("error")
				return
			end
			AudioService.playSfx("click")
			props.OnClick()
		end,

		[Fusion.Children] = {
			scope:New "UIScale" {
				Scale = springScale,
			},
			scope:New "UISizeConstraint" {
				MinSize = Vector2.new(minH, minH),
			},
			scope:New "UIStroke" {
				Thickness = Theme.Layout.BorderThickness,
				Color = targetBorder,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			},
			-- Inner pixel bevel highlight along top edge
			scope:New "Frame" {
				Name = "TopRim",
				Size = UDim2.new(1, 0, 0, 2),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.78,
				BorderSizePixel = 0,
			},
			scope:New "Frame" {
				Name = "Content",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				[Fusion.Children] = {
					scope:New "UIPadding" {
						PaddingLeft = UDim.new(0, 12),
						PaddingRight = UDim.new(0, 12),
						PaddingTop = UDim.new(0, 4),
						PaddingBottom = UDim.new(0, 4),
					},
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Vertical,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 2),
					},
					labelChildren,
				},
			},
			-- Optional notification dot (e.g. when player can afford a locked hero)
			scope:New "Frame" {
				Name = "BadgeDot",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -6, 0, 6),
				Size = UDim2.fromOffset(10, 10),
				BackgroundColor3 = Theme.Colors.AccentGold,
				BorderSizePixel = 0,
				Visible = if props.ShowBadge ~= nil then props.ShowBadge else false,
				ZIndex = 5,
				[Fusion.Children] = {
					scope:New "UIStroke" {
						Thickness = 2,
						Color = Theme.Colors.BorderDark,
					},
				},
			},
		},
	} :: TextButton
end

return PixelButton
