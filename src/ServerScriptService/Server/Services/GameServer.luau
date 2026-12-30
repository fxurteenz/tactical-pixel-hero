--!strict
-- The one door between client and server: ReplicatedStorage.Remotes.GameRequest(method, ...) -> ApiResult.
-- Checks who may call what with which arguments, then hands the player's profile to GameRules.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local GameRules = require(script.Parent.GameRules)
local ProfileService = require(script.Parent.ProfileService)

type ApiResult<T> = Types.ApiResult<T>
type Reader = (value: any) -> (boolean, any) -- is it allowed, cleaned value

local REQUESTS_PER_SECOND = 15
local REQUEST_BURST = 40

local function isText(value: any): boolean
	return type(value) == "string" and #value <= 100
end

local function text(value: any): (boolean, any)
	return isText(value), value
end

local function optionalText(value: any): (boolean, any)
	return value == nil or isText(value), value
end

local function flag(value: any): (boolean, any)
	return type(value) == "boolean", value
end

local function number(value: any): (boolean, any)
	return type(value) == "number" and value == value and math.abs(value) < 1e9, value
end

local function settingsPatch(value: any): (boolean, any)
	if type(value) ~= "table" then
		return false, nil
	end
	for _, key in ipairs({ "bgmVolume", "sfxVolume" }) do
		if value[key] ~= nil and not number(value[key]) then
			return false, nil
		end
	end
	return true, value
end

local function placements(value: any): (boolean, any)
	if type(value) ~= "table" or #value > EconomyConfig.MaxTeamSize then
		return false, nil
	end
	local list: { Types.CombatPlacement } = {}
	for _, p: any in ipairs(value) do
		if type(p) ~= "table" or not isText(p.instanceId) or not number(p.col) or not number(p.row) then
			return false, nil
		end
		table.insert(list, { instanceId = p.instanceId, col = p.col, row = p.row })
	end
	return true, list
end

type Method = { args: { Reader }, isReadOnly: boolean? }

-- A method that is not listed here cannot be called. The Dev ones answer only in Studio (GameRules checks).
local METHODS: { [string]: Method } = {
	ResumeRun = { args = {}, isReadOnly = true },
	PurchasePermanentHero = { args = { text } },
	StartNewRun = { args = { text } },
	AbandonRun = { args = {} },
	UpdateSettings = { args = { settingsPatch } },
	PromptTopUp = { args = { text } },
	SelectMapNode = { args = { text } },
	WalkToClearedNode = { args = { text } },
	ReturnToMap = { args = {} },
	EquipSkill = { args = { text, text } },
	UnequipSkill = { args = { text, text, flag } },
	RestAtCamp = { args = {} },
	ResolveMockNonCombatNode = { args = { text } },
	BuyShopOffer = { args = { text, optionalText } },
	PickRolledHero = { args = { text } },
	ToggleShopLock = { args = { text } },
	LeaveShop = { args = {} },
	ResolveRecruitEvent = { args = { flag } },
	SubmitBattlePlacement = { args = { placements } },
	CompleteBattle = { args = {} },
	RetryAfterDefeat = { args = { text } },
	MockCompleteBattle = { args = { flag, placements } },
	DevAddPermanentGold = { args = { number } },
	DevToggleMockActiveRun = { args = {} },
	DevResetProfile = { args = {} },
	DevAddRandomSkillToBag = { args = {} },
	DevAddHeroToTeam = { args = {} },
}

local allowances: { [Player]: { left: number, time: number } } = {}

local function takeAllowance(player: Player): boolean
	local now = os.clock()
	local allowance = allowances[player] or { left = REQUEST_BURST, time = now }
	allowance.left = math.min(REQUEST_BURST, allowance.left + (now - allowance.time) * REQUESTS_PER_SECOND)
	allowance.time = now
	allowances[player] = allowance
	if allowance.left < 1 then
		return false
	end
	allowance.left -= 1
	return true
end

local GameServer = {}

function GameServer.handle(player: Player, methodName: any, ...: any): ApiResult<any>
	if not takeAllowance(player) then
		return { ok = false, errorCode = "TOO_MANY_REQUESTS" }
	end
	if methodName == "LoadProfile" then
		local loaded = ProfileService.waitForProfile(player)
		if not loaded then
			return { ok = false, errorCode = "PROFILE_NOT_LOADED" }
		end
		return GameRules.LoadProfile(loaded)
	end

	local method = if type(methodName) == "string" then METHODS[methodName] else nil
	if not method then
		return { ok = false, errorCode = "UNKNOWN_METHOD" }
	end
	local profile = ProfileService.getProfile(player)
	if not profile then
		return { ok = false, errorCode = "PROFILE_NOT_LOADED" }
	end
	local raw = table.pack(...)
	local args: { any } = {}
	for i, read in ipairs(method.args) do
		local isAllowed, value = read(raw[i])
		if not isAllowed then
			return { ok = false, errorCode = "BAD_ARGUMENTS" }
		end
		args[i] = value
	end

	local result: ApiResult<any> = (GameRules :: any)[methodName](profile, table.unpack(args, 1, #method.args))
	if result.ok and not method.isReadOnly then
		ProfileService.markChanged(player)
	end
	return result
end

function GameServer.forget(player: Player)
	allowances[player] = nil
end

return GameServer
