--!strict
-- Shared combat rules for every hero. Starting values from fight simulation; expect tuning in playtests.
-- Per-hero numbers live in Data/HeroData.luau. The time limit lives in EconomyConfig.CombatTimeLimitSeconds.

local CombatConfig = {
	-- Opening power burst, starts once when the hero first reaches attack range
	BurstDurationSeconds = 3,

	-- Ultimate queue: after one hero ultimates, teammates wait this long before theirs.
	-- While waiting they keep using normal attacks and keep their full stacks.
	UltimateQueueSeconds = 1.2,

	-- Growth per level above 1, as a share of the level 1 value
	HpPerLevel = 0.10,
	AtkPerLevel = 0.08,
}

return table.freeze(CombatConfig)
