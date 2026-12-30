--!strict
-- Economy, Progression, and Robux Product constants.
-- Values match docs/สรุประบบเกม/สรุประบบเกม.md.

local Types = require(script.Parent.Parent.Types)

export type TopUpPackDef = {
	id: Types.TopUpPackId,
	permanentGold: number,
	robuxPrice: number,
	developerProductId: number, -- Replace with live Roblox Developer Product ID before release
	isBestValue: boolean,
}

local EconomyConfig = {
	-- Meta / Permanent Currency
	StartingPermanentGold = 30,
	PermanentHeroCost = 200,
	RetryPermanentGoldCost = 30,
	RetryRobuxCost = 19,
	RetryDeveloperProductId = 0, -- Replace with live Roblox Developer Product ID

	-- Permanent Gold Payout on Run End
	PermanentGoldPerStage = 2,
	PermanentGoldPerBoss = 10,
	PermanentGoldFinalBossBonus = 20,

	-- Run Economy & Limits
	RunStartingGold = 10,
	RunStartingSupply = 5,
	DefaultHeroSupplyCost = 2,
	MaxTeamSize = 8,
	MaxHeroLevel = 10,
	MaxStages = 50,
	CombatTimeLimitSeconds = 60,
	FallenHeroReturnHpRatio = 0.25, -- share of max HP a fallen hero returns with after a won fight

	-- Run shop: opens after every won fight and at shop nodes. Paid with run gold only.
	ShopSkillCount = 3,
	ShopTeamHealCost = 7,
	ShopTeamHealRatio = 0.4,
	ShopFullHealCost = 4,
	ShopSupplyCost = 6,
	ShopHeroRollCost = 10,
	ShopHeroRollChoices = 3,
	ShopRarityWeights = { common = 50, rare = 30, epic = 15, legendary = 5 },

	-- Skill Slot Limits
	BaseSkillSlots = 2,
	MaxExpanderSkillSlots = 2,
	MaxNormalSkillSlots = 4,

	-- Robux Permanent Currency Packs (NEVER convertible to run gold or random rolls)
	TopUpPacks = {
		{
			id = "pack_100",
			permanentGold = 100,
			robuxPrice = 49,
			developerProductId = 0,
			isBestValue = false,
		},
		{
			id = "pack_250",
			permanentGold = 250,
			robuxPrice = 99,
			developerProductId = 0,
			isBestValue = true,
		},
	} :: { TopUpPackDef },
}

return table.freeze(EconomyConfig)
