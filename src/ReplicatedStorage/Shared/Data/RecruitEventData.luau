--!strict
-- "Meet a scattered hero" road events. The hero is always one the team does not have yet.
-- Texts are in Localization: event_{id}_title / _desc / _quote / _accept / _pass.

local Types = require(script.Parent.Parent.Types)

export type RecruitEventDef = {
	id: string,
	classId: Types.ClassId?, -- nil = fits any hero
	goldCost: number,
	hpCostRatio: number, -- share of max HP every hero in the team pays instead of gold
}

local EVENTS: { RecruitEventDef } = {
	{ id = "dine_and_dash", classId = "sword", goldCost = 6, hpCostRatio = 0 },
	{ id = "fair_gunner", classId = "gunner", goldCost = 8, hpCostRatio = 0 },
	{ id = "phone_charger", classId = "mage", goldCost = 8, hpCostRatio = 0 },
	{ id = "breathing_mannequin", classId = "assassin", goldCost = 0, hpCostRatio = 0.15 },
	{ id = "bikeless_rider", classId = "tank", goldCost = 8, hpCostRatio = 0 },
	{ id = "monkey_ransom", classId = nil, goldCost = 10, hpCostRatio = 0 },
}

local ById: { [string]: RecruitEventDef } = {}
for _, def in ipairs(EVENTS) do
	ById[def.id] = table.freeze(def)
end

local RecruitEventData = {
	All = EVENTS,
	ById = ById,
}

-- The class's own story, or sometimes the ransom, which fits anyone. `used` holds ids already met this run.
function RecruitEventData.pick(classId: Types.ClassId, rng: Random, used: { string }): RecruitEventDef
	local own: RecruitEventDef? = nil
	local generic: RecruitEventDef? = nil
	for _, def in ipairs(EVENTS) do
		if def.classId == classId then
			own = def
		elseif def.classId == nil and not table.find(used, def.id) then
			generic = def
		end
	end
	if generic and (own == nil or rng:NextNumber() < 0.2) then
		return generic
	end
	return own or EVENTS[#EVENTS]
end

return table.freeze(RecruitEventData)
