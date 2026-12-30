--!strict
-- The client's only way to the server (ARCHITECTURE_CONTRACT 5). Every call sends one request and waits for the answer;
-- the rules themselves are in ServerScriptService/Server/Services/GameRules.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local RunMath = require(ReplicatedStorage.Shared.Data.RunMath)

type PlayerProfile = Types.PlayerProfile
type ActiveRunSnapshot = Types.ActiveRunSnapshot
type PlayerSettings = Types.PlayerSettings
type PlayerSettingsPatch = Types.PlayerSettingsPatch
type TopUpPackId = Types.TopUpPackId
type CombatPlacement = Types.CombatPlacement
type MapNodeDef = Types.MapNodeDef
type CombatReplayLog = Types.CombatReplayLog
type ApiResult<T> = Types.ApiResult<T>
type ProfileResult = ApiResult<{ profile: PlayerProfile }>

local SETTINGS_SEND_DELAY = 0.5 -- dragging a volume bar sends once, not on every step

local GameClientService = {}

local inFlight: { [string]: boolean } = {}
local settings: PlayerSettings? = nil -- what the player sees; the server's copy follows
local unsentSettings: PlayerSettingsPatch? = nil
local gameRequest: RemoteFunction? = nil

local function invoke(method: string, ...: any): ApiResult<any>
	local remote = gameRequest or ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GameRequest") :: RemoteFunction
	gameRequest = remote
	local ok, result = pcall(remote.InvokeServer, remote, method, ...)
	if not ok then
		warn("[GameClientService] " .. method .. " failed: " .. tostring(result))
		return { ok = false, errorCode = "NO_CONNECTION" }
	end
	return result
end

local function sendSettings()
	local patch = unsentSettings
	if patch then
		unsentSettings = nil
		invoke("UpdateSettings", patch)
	end
end

-- A second tap while the first is still on its way answers "BUSY" and changes nothing
local function request(method: string, ...: any): ApiResult<any>
	if inFlight[method] then
		return { ok = false, errorCode = "BUSY" }
	end
	inFlight[method] = true
	local result = invoke(method, ...)
	inFlight[method] = nil

	local profile: PlayerProfile? = if not result.ok
		then nil
		elseif method == "LoadProfile" then result.data
		else result.data.profile
	if profile then
		if settings then
			profile.settings = table.clone(settings) -- may be newer than the server's answer
		else
			settings = table.clone(profile.settings)
		end
	end
	return result
end

-- Read-only helpers, computed on the client from the run it already has
GameClientService.GetHeroMaxHp = RunMath.getHeroMaxHp
GameClientService.GetHeroSupplyCost = RunMath.getHeroSupplyCost
GameClientService.GetHeroMaxNormalSlots = RunMath.getHeroMaxNormalSlots
GameClientService.ComputeAbandonReward = RunMath.computeAbandonReward

function GameClientService.GetMissingHeroIds(run: ActiveRunSnapshot): { string }
	local ids: { string } = {}
	for _, def in ipairs(RunMath.getMissingHeroes(run)) do
		table.insert(ids, def.id)
	end
	return ids
end

function GameClientService.LoadProfile(): ApiResult<PlayerProfile>
	return request("LoadProfile")
end

function GameClientService.PurchasePermanentHero(heroId: string): ProfileResult
	return request("PurchasePermanentHero", heroId)
end

function GameClientService.StartNewRun(starterHeroId: string): ApiResult<{ activeRun: ActiveRunSnapshot, profile: PlayerProfile }>
	return request("StartNewRun", starterHeroId)
end

function GameClientService.ResumeRun(): ApiResult<{ activeRun: ActiveRunSnapshot }>
	return request("ResumeRun")
end

function GameClientService.AbandonRun(): ApiResult<{ permanentGoldEarned: number, profile: PlayerProfile }>
	return request("AbandonRun")
end

-- Takes effect at once and reaches the server shortly after
function GameClientService.UpdateSettings(patch: PlayerSettingsPatch): ApiResult<{ settings: PlayerSettings }>
	local current = settings
	if not current then
		return { ok = false, errorCode = "PROFILE_NOT_LOADED" }
	end
	local nextSettings: any = table.clone(current)
	local isScheduled = unsentSettings ~= nil
	local unsent: any = unsentSettings or {}
	for key, value in pairs(patch :: any) do
		nextSettings[key] = value
		unsent[key] = value
	end
	settings = nextSettings
	unsentSettings = unsent
	if not isScheduled then
		task.delay(SETTINGS_SEND_DELAY, sendSettings)
	end
	return { ok = true, data = { settings = table.clone(nextSettings) } }
end

function GameClientService.PromptTopUp(packId: TopUpPackId): ProfileResult
	return request("PromptTopUp", packId)
end

-- Run loop ------------------------------------------------------------------

function GameClientService.SelectMapNode(nodeId: string): ApiResult<{ node: MapNodeDef, profile: PlayerProfile }>
	return request("SelectMapNode", nodeId)
end

function GameClientService.WalkToClearedNode(nodeId: string): ProfileResult
	return request("WalkToClearedNode", nodeId)
end

function GameClientService.ReturnToMap(): ProfileResult
	return request("ReturnToMap")
end

function GameClientService.EquipSkill(heroInstanceId: string, skillId: string): ProfileResult
	return request("EquipSkill", heroInstanceId, skillId)
end

function GameClientService.UnequipSkill(
	heroInstanceId: string,
	skillId: string,
	isExpander: boolean
): ApiResult<{ returnedOverflow: { string }, profile: PlayerProfile }>
	return request("UnequipSkill", heroInstanceId, skillId, isExpander)
end

function GameClientService.RestAtCamp(): ProfileResult
	return request("RestAtCamp")
end

function GameClientService.ResolveMockNonCombatNode(grantType: "gold"): ProfileResult
	return request("ResolveMockNonCombatNode", grantType)
end

function GameClientService.BuyShopOffer(offerId: string, targetInstanceId: string?): ProfileResult
	return request("BuyShopOffer", offerId, targetInstanceId)
end

function GameClientService.PickRolledHero(heroId: string): ProfileResult
	return request("PickRolledHero", heroId)
end

function GameClientService.ToggleShopLock(offerId: string): ProfileResult
	return request("ToggleShopLock", offerId)
end

function GameClientService.LeaveShop(): ProfileResult
	return request("LeaveShop")
end

function GameClientService.ResolveRecruitEvent(accept: boolean): ProfileResult
	return request("ResolveRecruitEvent", accept)
end

function GameClientService.SubmitBattlePlacement(
	placements: { CombatPlacement }
): ApiResult<{ replayLog: CombatReplayLog, profile: PlayerProfile }>
	return request("SubmitBattlePlacement", placements)
end

function GameClientService.CompleteBattle(): ProfileResult
	return request("CompleteBattle")
end

function GameClientService.RetryAfterDefeat(currency: "permanent_gold" | "robux"): ProfileResult
	return request("RetryAfterDefeat", currency)
end

function GameClientService.MockCompleteBattle(won: boolean, placements: { CombatPlacement }): ProfileResult
	return request("MockCompleteBattle", won, placements)
end

-- Studio only (DevDebugBar); the server refuses them anywhere else --------------

function GameClientService.DevAddPermanentGold(amount: number): ProfileResult
	return request("DevAddPermanentGold", amount)
end

function GameClientService.DevToggleMockActiveRun(): ProfileResult
	return request("DevToggleMockActiveRun")
end

function GameClientService.DevResetProfile(): ProfileResult
	settings = nil -- take the default settings from the answer
	return request("DevResetProfile")
end

function GameClientService.DevAddRandomSkillToBag(): ProfileResult
	return request("DevAddRandomSkillToBag")
end

function GameClientService.DevAddHeroToTeam(): ProfileResult
	return request("DevAddHeroToTeam")
end

return GameClientService
