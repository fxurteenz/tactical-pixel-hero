--!strict
-- Loads and saves player profiles (ARCHITECTURE_CONTRACT 4.3).
--   - One server at a time owns a profile. The owner's lock is stored next to the profile and renewed with every save.
--   - A profile that could not be loaded is never saved, so an outage cannot replace a real save with an empty one.
--   - In Studio without DataStore access the game still runs, but keeps nothing.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameRules = require(script.Parent.GameRules)
local ProfileSchema = require(script.Parent.ProfileSchema)

type PlayerProfile = Types.PlayerProfile

-- Studio has its own store, so test buttons never touch players' saves
local STORE_NAME = if RunService:IsStudio() then "PlayerProfiles_Studio" else "PlayerProfiles"
local SAVE_GAP = 15 -- seconds between saves while the player keeps changing things
local LOCK_RENEW = 60 -- seconds between saves when nothing changed
local LOCK_EXPIRE = 180 -- a server that stopped renewing for this long is gone
local LOCK_RETRY_WAIT = 5
local MAX_ATTEMPTS = 5
local CLOSE_TIMEOUT = 25 -- Roblox gives BindToClose 30 seconds

type SavedData = {
	profile: any,
	lock: { id: string, time: number }?,
	releasedBy: string?, -- who gave the lock back last
}

export type Session = {
	state: "loading" | "ready" | "failed" | "closed",
	profile: PlayerProfile?,
	key: string,
	lockId: string,
	isMemoryOnly: boolean,
	changes: number, -- counts up with every change
	savedChanges: number, -- value of `changes` in the last finished save
	lastSave: number,
	isSaving: boolean,
	hasLeft: boolean,
}

local sessions: { [Player]: Session } = {}
local store: DataStore? = nil

local ProfileService = {}

-- Called when another server has taken a profile over; whatever happens here can no longer be saved
ProfileService.onLockLost = nil :: ((player: Player) -> ())?

local function getStore(): DataStore
	local found = store or DataStoreService:GetDataStore(STORE_NAME)
	store = found
	return found
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in pairs(value) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function backoff(attempt: number)
	task.wait(math.min(2 ^ (attempt - 1), 8) + math.random())
end

type SaveResult = "saved" | "lock_lost" | "error"

local function writeOnce(session: Session, shouldRelease: boolean): SaveResult
	local isLockLost = false
	local changes = session.changes
	local data: SavedData = {
		profile = deepCopy(session.profile),
		lock = if shouldRelease then nil else { id = session.lockId, time = os.time() },
		releasedBy = if shouldRelease then session.lockId else nil,
	}
	local ok, err = pcall(function()
		getStore():UpdateAsync(session.key, function(old: SavedData?): any
			-- Our own earlier release may have got through although it reported an error
			local owner = if old == nil then session.lockId elseif old.lock then old.lock.id else old.releasedBy
			isLockLost = owner ~= session.lockId
			if isLockLost then
				return nil
			end
			return data
		end)
	end)
	if not ok then
		warn("[ProfileService] Save failed for " .. session.key .. ": " .. tostring(err))
		return "error"
	end
	if isLockLost then
		return "lock_lost"
	end
	session.savedChanges = math.max(session.savedChanges, changes)
	session.lastSave = os.clock()
	return "saved"
end

-- Saves run one at a time, so an older copy can never land on top of a newer one
local function save(session: Session, shouldRelease: boolean): SaveResult
	if session.isMemoryOnly then
		return "saved"
	end
	while session.isSaving do
		task.wait()
	end
	session.isSaving = true
	local result: SaveResult = "error"
	for attempt = 1, if shouldRelease then MAX_ATTEMPTS else 1 do
		result = writeOnce(session, shouldRelease)
		if result ~= "error" then
			break
		end
		if shouldRelease and attempt < MAX_ATTEMPTS then
			backoff(attempt)
		end
	end
	if result == "error" then
		session.lastSave = os.clock() -- the update loop tries again after the usual gap
	end
	session.isSaving = false
	return result
end

-- Takes the lock and reads the profile in one step
local function claim(session: Session): boolean
	local deadline = os.clock() + LOCK_EXPIRE + 30
	local failures = 0
	while not session.hasLeft and os.clock() < deadline do
		local isLocked = false
		local isNewer = false
		local loaded: any = nil
		local ok, err = pcall(function()
			getStore():UpdateAsync(session.key, function(old: SavedData?): any
				local lock = if old then old.lock else nil
				isLocked = lock ~= nil and lock.id ~= session.lockId and os.time() - lock.time < LOCK_EXPIRE
				local saved = if old then old.profile else nil
				isNewer = type(saved) == "table" and (saved.schemaVersion or 1) > GameRules.SCHEMA_VERSION
				if isLocked or isNewer then
					return nil
				end
				loaded = saved
				return { profile = saved, lock = { id = session.lockId, time = os.time() } }
			end)
		end)
		if not ok then
			failures += 1
			if RunService:IsStudio() then
				warn("[ProfileService] เซฟไม่ทำงานใน Studio: เปิด Game Settings > Security > Enable Studio Access to API Services (" .. tostring(err) .. ")")
				session.isMemoryOnly = true
				session.profile = GameRules.createFreshProfile()
				return true
			end
			warn("[ProfileService] Load failed for " .. session.key .. ": " .. tostring(err))
			if failures >= MAX_ATTEMPTS then
				return false
			end
			backoff(failures)
		elseif isNewer then
			warn("[ProfileService] " .. session.key .. " was saved by a newer version of the game")
			return false
		elseif isLocked then
			task.wait(LOCK_RETRY_WAIT) -- the server the player just left is still saving
		else
			session.profile = ProfileSchema.repair(deepCopy(loaded))
			return true
		end
	end
	return false
end

function ProfileService.load(player: Player)
	if sessions[player] then
		return
	end
	local session: Session = {
		state = "loading",
		profile = nil,
		key = "player_" .. player.UserId,
		lockId = HttpService:GenerateGUID(false),
		isMemoryOnly = false,
		changes = 0,
		savedChanges = 0,
		lastSave = os.clock(),
		isSaving = false,
		hasLeft = false,
	}
	sessions[player] = session
	local isLoaded = claim(session)
	session.lastSave = os.clock()
	if session.hasLeft then
		if isLoaded then
			save(session, true) -- gives the lock back
		end
		session.state = "closed"
		sessions[player] = nil
		return
	end
	session.state = if isLoaded then "ready" else "failed"
end

-- Waits until the profile is loaded; nil when it could not be loaded
function ProfileService.waitForProfile(player: Player): PlayerProfile?
	local session = sessions[player]
	while session and session.state == "loading" do
		task.wait()
	end
	return if session and session.state == "ready" then session.profile else nil
end

function ProfileService.getProfile(player: Player): PlayerProfile?
	local session = sessions[player]
	return if session and session.state == "ready" then session.profile else nil
end

function ProfileService.markChanged(player: Player)
	local session = sessions[player]
	if session then
		session.changes += 1
	end
end

-- Final save when the player leaves; also hands the lock back so the next server can load at once
function ProfileService.release(player: Player)
	local session = sessions[player]
	if not session or session.hasLeft then
		return
	end
	session.hasLeft = true
	if session.state == "loading" then
		return -- load() finishes the job
	end
	local wasReady = session.state == "ready"
	session.state = "closed" -- no more changes from here on
	if wasReady then
		save(session, true)
	end
	sessions[player] = nil
end

-- Call about once a second
function ProfileService.update()
	local now = os.clock()
	for player, session in pairs(table.clone(sessions)) do
		local gap = if session.changes > session.savedChanges then SAVE_GAP else LOCK_RENEW
		if session.state == "ready" and not session.isSaving and now - session.lastSave >= gap then
			task.spawn(function()
				if save(session, false) == "lock_lost" and session.state == "ready" then
					session.state = "failed"
					warn("[ProfileService] " .. session.key .. " is open on another server")
					if ProfileService.onLockLost then
						ProfileService.onLockLost(player)
					end
				end
			end)
		end
	end
end

function ProfileService.releaseAll()
	for player in pairs(table.clone(sessions)) do
		task.spawn(ProfileService.release, player)
	end
	local deadline = os.clock() + CLOSE_TIMEOUT
	while next(sessions) and os.clock() < deadline do
		task.wait()
	end
end

return ProfileService
