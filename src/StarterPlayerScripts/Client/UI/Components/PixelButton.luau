--!strict
-- Reusable Pixel Art Button with Fusion 0.3 Spring feedback, minimum 44px touch height,
-- semantic variants, optional icon and subtitle, and notification badge dot.
-- Skinned from the UI kit; flat coloured while the UI sheets have no image id.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local ClientRoot = script.Parent.Parent.Parent
local AudioService = require(ClientRoot.Services.AudioService)

local PixelIcon = require(script.Parent.PixelIcon)
local UiSkin = require(script.Parent.UiSkin)

type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

export type ButtonVariant = "primary" | "secondary" | "success" | "danger" | "gold" | "ghost"

export type PixelButtonProps = {
	Name: string?,
	Text: UsedAs<string>?, -- leave out for an icon-only button
	Icon: string?, -- key of UiSheet.Icons, shown before the text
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
	TextSize: UsedAs<number>?,
	OnClick: () -> (),
}

type VariantStyle = {
	frame: string,
	text: Color3,
}

local VARIANT_STYLES: { [ButtonVariant]: VariantStyle } = {
	primary = { frame = "btn_green", text = Theme.Colors.TextPrimary },
	secondary = { frame = "btn_tan", text = Theme.Colors.TextPrimary },
	success = { frame = "btn_green", text = Theme.Colors.TextPrimary },
	danger = { frame = "btn_red", text = Theme.Colors.TextPrimary },
	gold = { frame = "btn_gold", text = Theme.Colors.TextDark },
	ghost = { frame = "btn_tan", text = Theme.Colors.TextSecondary },
}

-- The kit buttons have a lip at the bottom: the label sits above it, and drops with it when pressed
local LIP_PX = 5
local PRESS_PX = 3
local ICON_GAP = 6
local SIDE_PADDING = 12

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

	local frameName = scope:Computed(function(use): string
		if use(disabledState) then
			return "btn_off"
		end
		local style = VARIANT_STYLES[use(variantState)] or VARIANT_STYLES.secondary
		return if use(isPressed) then style.frame .. "_down" else style.frame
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

	local content: { any } = {
		scope:New "UIPadding" {
			PaddingLeft = UDim.new(0, if props.Text then SIDE_PADDING else 0),
			PaddingRight = UDim.new(0, if props.Text then SIDE_PADDING else 0),
			PaddingTop = scope:Computed(function(use)
				return UDim.new(0, if use(isPressed) then PRESS_PX else 0)
			end),
			PaddingBottom = scope:Computed(function(use)
				return UDim.new(0, if use(isPressed) then LIP_PX - PRESS_PX else LIP_PX)
			end),
		},
		scope:New "UIListLayout" {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, ICON_GAP),
		},
	}

	if props.Icon then
		table.insert(content, PixelIcon(scope, { Icon = props.Icon, LayoutOrder = 1 }))
	end

	if props.Text ~= nil then
		-- Next to an icon the label hugs its text, so icon and text are centred as one group
		local labelSize = if props.Icon then UDim2.fromScale(0, 1) else UDim2.fromScale(1, 1)
		local function label(name: string, text: UsedAs<string>, size: UsedAs<number>, lineHeight: number, font: Font, order: number): TextLabel
			return scope:New "TextLabel" {
				Name = name,
				AutomaticSize = if props.Icon then Enum.AutomaticSize.X else Enum.AutomaticSize.None,
				Size = UDim2.new(labelSize.X.Scale, 0, if props.SubText then 0 else 1, if props.SubText then lineHeight else 0),
				BackgroundTransparency = 1,
				FontFace = font,
				Text = text,
				TextColor3 = targetText,
				TextSize = size,
				TextTruncate = if props.Icon then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd,
				LayoutOrder = order,
			} :: TextLabel
		end
		table.insert(
			content,
			scope:New "Frame" {
				Name = "Labels",
				AutomaticSize = if props.Icon then Enum.AutomaticSize.X else Enum.AutomaticSize.None,
				Size = labelSize,
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				[Fusion.Children] = {
					scope:New "UIListLayout" {
						FillDirection = Enum.FillDirection.Vertical,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
					},
					label("Title", props.Text, textSize, (Fusion.peek(textSize) :: number) + 6, Theme.Fonts.Heading, 1),
					if props.SubText then label("SubTitle", props.SubText, 13, 16, Theme.Fonts.Body, 2) else nil,
				} :: { any },
			}
		)
	end

	-- Hover brightens the skin a little; touch screens never see it
	local hoverTint = scope:Spring(
		scope:Computed(function(use)
			return if use(isHovered) and not use(disabledState) then Color3.new(1, 1, 1) else Color3.fromHex("#e6e0dc")
		end),
		28,
		1
	)
	local skin = UiSkin.FrameProps(scope, frameName)
	skin.Name = "Skin"
	skin.Size = UDim2.fromScale(1, 1)
	skin.ZIndex = 0
	local skinClass = "Frame"
	if UiSkin.HasImage("ui_kit") then
		skinClass = "ImageLabel"
		skin.ImageColor3 = hoverTint
	else
		skin.BackgroundColor3 = scope:Computed(function(use)
			local name = string.gsub(use(frameName), "_down$", "")
			return UiSkin.GetFlatStyle(name).bg
		end)
		skin[Fusion.Children] = scope:New "UIStroke" {
			Thickness = Theme.Layout.BorderThickness,
			Color = Theme.Colors.BorderDark,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}
	end

	return scope:New "TextButton" {
		Name = props.Name or "PixelButton",
		Size = props.Size or UDim2.new(1, 0, 0, minH),
		Position = props.Position or UDim2.fromScale(0, 0),
		AnchorPoint = props.AnchorPoint or Vector2.new(0, 0),
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 2,
		BackgroundTransparency = 1,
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
			scope:New(skinClass)(skin),
			scope:New "Frame" {
				Name = "Content",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				[Fusion.Children] = content,
			},
			-- Optional notification dot (e.g. when player can afford a locked hero)
			scope:New "Frame" {
				Name = "BadgeDot",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 2, 0, -2),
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
