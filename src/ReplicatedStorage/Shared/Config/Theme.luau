--!strict
-- Centralized Pixel UI Theme, MoodBoard Palettes, Stage Metrics, and DisplayOrder Layers.
-- Single Source of Truth matching docs/DESIGN_CONTRACT.md & docs/ARCHITECTURE_CONTRACT.md.

local Theme = {
	-- 2D Stage & Battle Grid Metrics (in image pixels, synced with docs/README.md)
	Stage = {
		FullSize = Vector2.new(480, 224),
		SafeViewSize = Vector2.new(288, 200),
		GridOrigin = Vector2.new(108, 50),
		CellSize = 24,
		GridCols = 11,
		GridRows = 5,
		HeroMaxCol = 4,
		EnemyMinCol = 6,
		TeamBarStartY = 172,
		WalkFootMinY = 115,
		WalkFootMaxY = 145,
		BossCraterCenter = Vector2.new(312, 110),
	},

	-- DisplayOrder Contract for 5 ScreenGui Layers
	DisplayOrder = {
		StageLayer = 10,
		ScreenUILayer = 20,
		ModalLayer = 30,
		OverlayLayer = 40,
		TransitionLayer = 50,
	},

	-- Internal ZIndex Bands inside StageRoot
	StageZIndex = {
		Ground = 10,
		EdgeBack = 20,
		GridCells = 30,
		UnitsBase = 100, -- 100 + row * 10 + subOrder
		VFX = 200,
		EdgeFront = 300,
	},

	-- Pixel UI Palette (Ruin / Dimensional Rift Lobby Theme from MoodBoard.md)
	Colors = {
		BackdropDark = Color3.fromHex("#120d1d"), -- Safe dark fill for ultra-wide >2.4:1 screens
		BgDeep = Color3.fromHex("#1c142c"),
		PanelBg = Color3.fromHex("#2c2242"),
		PanelSurface = Color3.fromHex("#4c4066"),
		PanelSurfaceAlt = Color3.fromHex("#3a2f52"),
		BorderDefault = Color3.fromHex("#70648a"),
		BorderLight = Color3.fromHex("#9b91b3"),
		BorderDark = Color3.fromHex("#120d1d"),

		TextPrimary = Color3.fromHex("#f5f2fa"),
		TextSecondary = Color3.fromHex("#b8b0c7"),
		TextMuted = Color3.fromHex("#8a8494"),
		TextDark = Color3.fromHex("#1c142c"),

		AccentGold = Color3.fromHex("#ecc048"),
		AccentOrange = Color3.fromHex("#e89048"),
		AccentCyan = Color3.fromHex("#74c8d8"),
		AccentPurple = Color3.fromHex("#8c5c98"),

		Success = Color3.fromHex("#56b86a"),
		SuccessDark = Color3.fromHex("#2f6e3d"),
		Danger = Color3.fromHex("#d64545"),
		DangerDark = Color3.fromHex("#7a2222"),
		Disabled = Color3.fromHex("#5a5566"),
		DisabledText = Color3.fromHex("#9a94a6"),

		ModalScrim = Color3.fromHex("#0c0814"),

		-- Pattern Grid cell colors
		GridEmpty = Color3.fromHex("#241c36"),
		GridHero = Color3.fromHex("#4b8fd8"),
		GridHitPrimary = Color3.fromHex("#e85d48"),
		GridHitSecondary = Color3.fromHex("#e89048"),
	},

	-- Map Palettes (from MoodBoard.md)
	MapPalettes = {
		Map1Drought = {
			Color3.fromHex("#c49464"),
			Color3.fromHex("#dea070"),
			Color3.fromHex("#c07048"),
			Color3.fromHex("#8c94a0"),
			Color3.fromHex("#5c94a4"),
			Color3.fromHex("#665080"),
		},
		Map2Pond = {
			Color3.fromHex("#6e8a50"),
			Color3.fromHex("#aca840"),
			Color3.fromHex("#ecec98"),
			Color3.fromHex("#c89450"),
			Color3.fromHex("#5c4c34"),
			Color3.fromHex("#4a8c88"),
		},
		Map3Dust = {
			Color3.fromHex("#9c7c68"),
			Color3.fromHex("#68585c"),
			Color3.fromHex("#dc9460"),
			Color3.fromHex("#b84c40"),
			Color3.fromHex("#3c8478"),
			Color3.fromHex("#84609a"),
		},
		Map3Ruin = {
			Color3.fromHex("#70648a"),
			Color3.fromHex("#4c4066"),
			Color3.fromHex("#1c142c"),
			Color3.fromHex("#8a8494"),
			Color3.fromHex("#e89048"),
			Color3.fromHex("#74c8d8"),
		},
		Map4Throne = {
			Color3.fromHex("#dcc8ac"),
			Color3.fromHex("#9c3440"),
			Color3.fromHex("#a87028"),
			Color3.fromHex("#ecc048"),
			Color3.fromHex("#36446e"),
			Color3.fromHex("#8c5c98"),
		},
	},

	-- Thai-friendly crisp fonts on Roblox (swap to custom pixel Thai font later in one place)
	Fonts = {
		Title = Font.fromEnum(Enum.Font.BuilderSansExtraBold),
		Heading = Font.fromEnum(Enum.Font.BuilderSansBold),
		Body = Font.fromEnum(Enum.Font.BuilderSansMedium),
		Mono = Font.fromEnum(Enum.Font.Code),
	},

	-- UI Sizing & Mobile Ergonomics
	Layout = {
		MinTouchHeight = 44,
		BorderThickness = 2,
		PixelPadding = 10,
		ButtonGap = 8,
		TopBarHeight = 52,
		SafeMarginX = 16,
		SafeMarginY = 10,
	},

	-- 9-Slice metadata placeholder for future Pixel Art UI swap
	NineSlice = {
		PanelImageId = "", -- Fill rbxassetid:// when Pixel UI kit is uploaded
		PanelSliceCenter = Rect.new(4, 4, 20, 20),
		ButtonImageId = "",
		ButtonSliceCenter = Rect.new(4, 4, 20, 20),
	},
}

return table.freeze(Theme)
