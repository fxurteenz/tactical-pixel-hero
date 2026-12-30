--!strict
-- Central Client Reactive State built with Fusion 0.3 scoped Values & Computeds.
-- Synchronizes GameClientService (Milestone 1 + Milestone 2) results to all mounted UI screens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)
local MapGenerator = require(ReplicatedStorage.Shared.Data.MapGenerator)

local ClientRoot = script.Parent.Parent
local AudioService = require(ClientRoot.Services.AudioService)
local GameClientService = require(ClientRoot.Services.GameClientService)

type Scope = Fusion.Scope<typeof(Fusion)>
type PlayerProfile = Types.PlayerProfile
type PlayerSettings = Types.PlayerSettings
type PlayerSettingsPatch = Types.PlayerSettingsPatch
type ActiveRunSnapshot = Types.ActiveRunSnapshot
type MapGraph = Types.MapGraph
type MapNodeDef = Types.MapNodeDef
type CombatPlacement = Types.CombatPlacement
type CombatReplayLog = Types.CombatReplayLog
type Language = Types.Language
type TopUpPackId = Types.TopUpPackId

export type AppStateInstance = {
	Profile: Fusion.Value<PlayerProfile?>,
	PermanentGold: Fusion.Computed<number>,
	UnlockedHeroes: Fusion.Computed<{ [string]: boolean }>,
	UnlockedCount: Fusion.Computed<number>,
	ActiveRun: Fusion.Computed<ActiveRunSnapshot?>,
	CurrentMapGraph: Fusion.Computed<MapGraph?>,
	BestStage: Fusion.Computed<number>,
	Settings: Fusion.Computed<PlayerSettings>,
	Language: Fusion.Computed<Language>,
	CanAffordLockedHero: Fusion.Computed<boolean>,
	LastRunEntryMode: Fusion.Value<"new" | "resume">,

	Text: (
		self: AppStateInstance,
		targetScope: Scope,
		key: string,
		paramsFn: ((use: Fusion.Use) -> { [string]: string | number })?
	) -> Fusion.Computed<string>,

	LoadProfile: (self: AppStateInstance) -> boolean,
	PurchaseHero: (self: AppStateInstance, heroId: string) -> (boolean, string?),
	StartNewRun: (self: AppStateInstance, starterHeroId: string) -> (boolean, string?),
	ResumeRun: (self: AppStateInstance) -> (boolean, string?),
	AbandonRun: (self: AppStateInstance) -> (boolean, number?),
	UpdateSettings: (self: AppStateInstance, patch: PlayerSettingsPatch) -> (),
	PromptTopUp: (self: AppStateInstance, packId: TopUpPackId) -> boolean,

	-- Milestone 2 Run Loop Actions
	SelectMapNode: (self: AppStateInstance, nodeId: string) -> (boolean, MapNodeDef?, string?),
	WalkToClearedNode: (self: AppStateInstance, nodeId: string) -> boolean,
	ReturnToMap: (self: AppStateInstance) -> (),
	EquipSkill: (self: AppStateInstance, heroInstanceId: string, skillId: string) -> (boolean, string?),
	UnequipSkill: (self: AppStateInstance, heroInstanceId: string, skillId: string, isExpander: boolean) -> (boolean, { string }?),
	RestAtCamp: (self: AppStateInstance) -> boolean,
	ResolveMockNonCombatNode: (self: AppStateInstance, grantType: "skill" | "gold") -> boolean,
	BuyShopOffer: (self: AppStateInstance, offerId: string, targetInstanceId: string?) -> (boolean, string?),
	PickRolledHero: (self: AppStateInstance, heroId: string) -> (boolean, string?),
	ToggleShopLock: (self: AppStateInstance, offerId: string) -> (boolean, string?),
	LeaveShop: (self: AppStateInstance) -> (boolean, string?),
	ResolveRecruitEvent: (self: AppStateInstance, accept: boolean) -> (boolean, string?),
	SubmitBattlePlacement: (self: AppStateInstance, placements: { CombatPlacement }) -> (CombatReplayLog?, string?),
	CompleteBattle: (self: AppStateInstance) -> (boolean, string?),
	RetryAfterDefeat: (self: AppStateInstance, currency: "permanent_gold" | "robux") -> (boolean, string?),
	MockCompleteBattle: (self: AppStateInstance, won: boolean, placements: { CombatPlacement }) -> (boolean, string?),

	-- Studio Dev Helpers
	DevAddGold: (self: AppStateInstance, amount: number) -> (),
	DevToggleActiveRun: (self: AppStateInstance) -> (),
	DevResetProfile: (self: AppStateInstance) -> (),
	DevAddRandomSkill: (self: AppStateInstance) -> (),
	DevAddHeroToTeam: (self: AppStateInstance) -> (),
}

local DEFAULT_SETTINGS: PlayerSettings = {
	bgmVolume = 0.7,
	sfxVolume = 0.8,
	combatSpeed = 1,
	language = "th",
}

local AppState = {}
AppState.__index = AppState

function AppState.new(rootScope: Scope): AppStateInstance
	local self = setmetatable({}, AppState) :: any

	local profileVal = rootScope:Value(nil :: PlayerProfile?)
	self.Profile = profileVal
	self.LastRunEntryMode = rootScope:Value("new" :: "new" | "resume")

	self.PermanentGold = rootScope:Computed(function(use)
		local p = use(profileVal)
		return if p then p.permanentGold else 0
	end)

	self.UnlockedHeroes = rootScope:Computed(function(use)
		local p = use(profileVal)
		return if p then p.unlockedHeroes else {}
	end)

	self.UnlockedCount = rootScope:Computed(function(use)
		return HeroData.countUnlocked(use(self.UnlockedHeroes))
	end)

	self.ActiveRun = rootScope:Computed(function(use)
		local p = use(profileVal)
		return if p then p.activeRun else nil
	end)

	self.CurrentMapGraph = rootScope:Computed(function(use): MapGraph?
		local run = use(self.ActiveRun)
		if not run then
			return nil
		end
		return MapGenerator.generateMap1(run.seed)
	end)

	self.BestStage = rootScope:Computed(function(use)
		local p = use(profileVal)
		return if p then p.bestStage else 0
	end)

	self.Settings = rootScope:Computed(function(use)
		local p = use(profileVal)
		return if p then p.settings else DEFAULT_SETTINGS
	end)

	self.Language = rootScope:Computed(function(use)
		return use(self.Settings).language
	end)

	self.CanAffordLockedHero = rootScope:Computed(function(use)
		local gold = use(self.PermanentGold)
		local unlocked = use(self.UnlockedHeroes)
		return gold >= EconomyConfig.PermanentHeroCost
			and HeroData.hasPurchasableLockedHero(unlocked)
	end)

	return self :: AppStateInstance
end

function AppState:_applyProfile(profile: PlayerProfile)
	self.Profile:set(profile)
	AudioService.setVolumes(profile.settings.bgmVolume, profile.settings.sfxVolume)
end

function AppState:Text(
	targetScope: Scope,
	key: string,
	paramsFn: ((use: Fusion.Use) -> { [string]: string | number })?
): Fusion.Computed<string>
	return targetScope:Computed(function(use)
		local lang = use(self.Language)
		if paramsFn then
			return Localization.format(lang, key, paramsFn(use))
		end
		return Localization.t(lang, key)
	end)
end

function AppState:LoadProfile(): boolean
	local res = GameClientService.LoadProfile()
	if res.ok and res.data then
		self:_applyProfile(res.data)
		return true
	end
	return false
end

function AppState:PurchaseHero(heroId: string): (boolean, string?)
	local res = GameClientService.PurchasePermanentHero(heroId)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("unlock")
		return true, nil
	end
	AudioService.playSfx("error")
	return false, res.errorCode
end

function AppState:StartNewRun(starterHeroId: string): (boolean, string?)
	local res = GameClientService.StartNewRun(starterHeroId)
	if res.ok and res.data then
		self.LastRunEntryMode:set("new")
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("start_run")
		return true, nil
	end
	AudioService.playSfx("error")
	return false, res.errorCode
end

function AppState:ResumeRun(): (boolean, string?)
	local res = GameClientService.ResumeRun()
	if res.ok and res.data then
		self.LastRunEntryMode:set("resume")
		AudioService.playSfx("start_run")
		return true, nil
	end
	AudioService.playSfx("error")
	return false, res.errorCode
end

function AppState:AbandonRun(): (boolean, number?)
	local res = GameClientService.AbandonRun()
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("confirm")
		return true, res.data.permanentGoldEarned
	end
	AudioService.playSfx("error")
	return false, nil
end

function AppState:UpdateSettings(patch: PlayerSettingsPatch)
	local res = GameClientService.UpdateSettings(patch)
	if res.ok and res.data then
		local current = Fusion.peek(self.Profile)
		if current then
			local nextProfile = table.clone(current)
			nextProfile.settings = res.data.settings
			self:_applyProfile(nextProfile)
		end
	end
end

function AppState:PromptTopUp(packId: TopUpPackId): boolean
	local res = GameClientService.PromptTopUp(packId)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("unlock")
		return true
	end
	AudioService.playSfx("error")
	return false
end

function AppState:SelectMapNode(nodeId: string): (boolean, MapNodeDef?, string?)
	local res = GameClientService.SelectMapNode(nodeId)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("confirm")
		return true, res.data.node, nil
	end
	AudioService.playSfx("error")
	return false, nil, res.errorCode
end

function AppState:WalkToClearedNode(nodeId: string): boolean
	local res = GameClientService.WalkToClearedNode(nodeId)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("click")
		return true
	end
	AudioService.playSfx("error")
	return false
end

function AppState:ReturnToMap()
	local res = GameClientService.ReturnToMap()
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
	end
end

function AppState:EquipSkill(heroInstanceId: string, skillId: string): (boolean, string?)
	local res = GameClientService.EquipSkill(heroInstanceId, skillId)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("confirm")
		return true, nil
	end
	AudioService.playSfx("error")
	return false, res.errorCode
end

function AppState:UnequipSkill(heroInstanceId: string, skillId: string, isExpander: boolean): (boolean, { string }?)
	local res = GameClientService.UnequipSkill(heroInstanceId, skillId, isExpander)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("click")
		return true, res.data.returnedOverflow
	end
	AudioService.playSfx("error")
	return false, nil
end

function AppState:RestAtCamp(): boolean
	local res = GameClientService.RestAtCamp()
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("unlock")
		return true
	end
	return false
end

function AppState:ResolveMockNonCombatNode(grantType: "skill" | "gold"): boolean
	local res = GameClientService.ResolveMockNonCombatNode(grantType)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("unlock")
		return true
	end
	return false
end

-- Shows the service's new profile, or plays the error sound
function AppState:_applyResult(res: Types.ApiResult<{ profile: PlayerProfile }>, sfx: any): (boolean, string?)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx(sfx)
		return true, nil
	end
	AudioService.playSfx("error")
	return false, res.errorCode
end

function AppState:BuyShopOffer(offerId: string, targetInstanceId: string?): (boolean, string?)
	return self:_applyResult(GameClientService.BuyShopOffer(offerId, targetInstanceId), "unlock")
end

function AppState:PickRolledHero(heroId: string): (boolean, string?)
	return self:_applyResult(GameClientService.PickRolledHero(heroId), "unlock")
end

function AppState:ToggleShopLock(offerId: string): (boolean, string?)
	return self:_applyResult(GameClientService.ToggleShopLock(offerId), "click")
end

function AppState:LeaveShop(): (boolean, string?)
	return self:_applyResult(GameClientService.LeaveShop(), "confirm")
end

function AppState:ResolveRecruitEvent(accept: boolean): (boolean, string?)
	return self:_applyResult(GameClientService.ResolveRecruitEvent(accept), if accept then "unlock" else "click")
end

function AppState:SubmitBattlePlacement(placements: { CombatPlacement }): (CombatReplayLog?, string?)
	local res = GameClientService.SubmitBattlePlacement(placements)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("confirm")
		return res.data.replayLog, nil
	end
	AudioService.playSfx("error")
	return nil, res.errorCode
end

function AppState:CompleteBattle(): (boolean, string?)
	local res = GameClientService.CompleteBattle()
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("unlock")
		return true, nil
	end
	AudioService.playSfx("error")
	return false, res.errorCode
end

function AppState:RetryAfterDefeat(currency: "permanent_gold" | "robux"): (boolean, string?)
	local res = GameClientService.RetryAfterDefeat(currency)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("confirm")
		return true, nil
	end
	AudioService.playSfx("error")
	return false, res.errorCode
end

function AppState:MockCompleteBattle(won: boolean, placements: { CombatPlacement }): (boolean, string?)
	local res = GameClientService.MockCompleteBattle(won, placements)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx(if won then "unlock" else "error")
		return true, nil
	end
	AudioService.playSfx("error")
	return false, res.errorCode
end

function AppState:DevAddGold(amount: number)
	local res = GameClientService.DevAddPermanentGold(amount)
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
	end
end

function AppState:DevToggleActiveRun()
	local res = GameClientService.DevToggleMockActiveRun()
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
	end
end

function AppState:DevResetProfile()
	local res = GameClientService.DevResetProfile()
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
	end
end

function AppState:DevAddRandomSkill()
	local res = GameClientService.DevAddRandomSkillToBag()
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("confirm")
	end
end

function AppState:DevAddHeroToTeam()
	local res = GameClientService.DevAddHeroToTeam()
	if res.ok and res.data then
		self:_applyProfile(res.data.profile)
		AudioService.playSfx("confirm")
	end
end

return AppState
