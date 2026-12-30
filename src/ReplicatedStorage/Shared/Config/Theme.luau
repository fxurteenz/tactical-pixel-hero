--!strict
-- Centralized Pixel UI Theme, MoodBoard Palettes, Stage Metrics, and DisplayOrder Layers.
-- Single Source of Truth matching docs/DESIGN_CONTRACT.md & docs/ARCHITECTURE_CONTRACT.md.

local Theme = {
	-- 2D Stage & Battle Grid Metrics (in image pixels, synced with docs/README.md)
	Stage = {
		FullSize = Vector2.new(480, 224),
		SafeViewSize = Vector2.new(288, 200),
		GridOrigin = Vector2.new(105, 46),
		CellSize = 18,
		GridCols = 15,
		GridRows = 7,
		HeroMaxCol = 6,
		EnemyMinCol = 8,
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

	-- UI palette: dark wood and leather for bars and tooltips, parchment for windows.
	-- Light text (Text*) goes on dark frames, Ink* goes on parchment.
	Colors = {
		BackdropDark = Color3.fromHex("#120b0a"), -- Safe dark fill for ultra-wide >2.4:1 screens
		BgDeep = Color3.fromHex("#20130f"),
		PanelBg = Color3.fromHex("#2b1b15"),
		PanelSurface = Color3.fromHex("#6f5031"),
		PanelSurfaceAlt = Color3.fromHex("#4a3324"),
		BorderDefault = Color3.fromHex("#75492b"),
		BorderLight = Color3.fromHex("#9a6a3e"),
		BorderDark = Color3.fromHex("#170d0b"),

		TextPrimary = Color3.fromHex("#f6e8c8"),
		TextSecondary = Color3.fromHex("#d8c4a0"),
		TextMuted = Color3.fromHex("#b89c78"),
		TextDark = Color3.fromHex("#2a160c"),

		Paper = Color3.fromHex("#a6804e"),
		PaperInset = Color3.fromHex("#987345"),
		Ink = Color3.fromHex("#1d0e07"),
		InkSoft = Color3.fromHex("#472c17"),
		InkDanger = Color3.fromHex("#6e1512"),
		InkSuccess = Color3.fromHex("#1c3f14"),

		AccentGold = Color3.fromHex("#f0c860"),
		AccentOrange = Color3.fromHex("#e89048"),
		AccentCyan = Color3.fromHex("#8cc8d8"),
		AccentPurple = Color3.fromHex("#b06cc0"),

		Success = Color3.fromHex("#8cc05c"),
		SuccessDark = Color3.fromHex("#3a5a2a"),
		Danger = Color3.fromHex("#e0604c"),
		DangerDark = Color3.fromHex("#742626"),
		Disabled = Color3.fromHex("#574c46"),
		DisabledText = Color3.fromHex("#b8aca0"),

		ModalScrim = Color3.fromHex("#0d0706"),

		-- Pattern Grid cell colors
		GridEmpty = Color3.fromHex("#4a3324"),
		GridHero = Color3.fromHex("#4b8fd8"),
		GridHitPrimary = Color3.fromHex("#c8402f"),
		GridHitSecondary = Color3.fromHex("#e89048"),
	},

	-- Skill rarity names on parchment
	RarityInk = {
		common = Color3.fromHex("#472c17"),
		rare = Color3.fromHex("#173f6c"),
		epic = Color3.fromHex("#6c1f62"),
		legendary = Color3.fromHex("#7a3a08"),
	},

	-- Skill rarity names on dark frames
	RarityLight = {
		common = Color3.fromHex("#b8aca0"),
		rare = Color3.fromHex("#7cb4e8"),
		epic = Color3.fromHex("#e08cd0"),
		legendary = Color3.fromHex("#f0c860"),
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

	-- Kanit (Creator Store font 12187373592) has both Thai and Latin letters
	Fonts = {
		Title = Font.new("rbxassetid://12187373592", Enum.FontWeight.SemiBold),
		Heading = Font.new("rbxassetid://12187373592", Enum.FontWeight.Medium),
		Body = Font.new("rbxassetid://12187373592", Enum.FontWeight.Regular),
		Mono = Font.new("rbxassetid://12187373592", Enum.FontWeight.Regular), -- short numbers and stats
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

	-- UI art is drawn at 1 px and shown at this scale; piece positions are in UiSheet.luau
	UiPixelScale = 2,
}

return table.freeze(Theme)
