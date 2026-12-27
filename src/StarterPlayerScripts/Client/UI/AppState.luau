--!strict
-- Central Client Reactive State built with Fusion 0.3 scoped Values & Computeds.
-- Single place that synchronizes GameClientService results to all mounted UI screens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Localization = require(ReplicatedStorage.Shared.Config.Localization)
local HeroData = require(ReplicatedStorage.Shared.Data.HeroData)

local ClientRoot = script.Parent.Parent
local AudioService = require(ClientRoot.Services.AudioService)
local GameClientService = require(ClientRoot.Services.GameClientService)

type Scope = Fusion.Scope<typeof(Fusion)>
type PlayerProfile = Types.PlayerProfile
type PlayerSettings = Types.PlayerSettings
type PlayerSettingsPatch = Types.PlayerSettingsPatch
type ActiveRunSnapshot = Types.ActiveRunSnapshot
type Language = Types.Language
type TopUpPackId = Types.TopUpPackId

export type AppStateInstance = {
	Profile: Fusion.Value<PlayerProfile?>,
	PermanentGold: Fusion.Computed<number>,
	UnlockedHeroes: Fusion.Computed<{ [string]: boolean }>,
	UnlockedCount: Fusion.Computed<number>,
	ActiveRun: Fusion.Computed<ActiveRunSnapshot?>,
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

	DevAddGold: (self: AppStateInstance, amount: number) -> (),
	DevToggleActiveRun: (self: AppStateInstance) -> (),
	DevResetProfile: (self: AppStateInstance) -> (),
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

return AppState
