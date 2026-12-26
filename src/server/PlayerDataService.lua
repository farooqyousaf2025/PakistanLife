--!strict
-- Server-authoritative player profile and PKR wallet service.
--
-- Security rules:
-- - This ModuleScript lives in ServerScriptService and is never replicated to clients.
-- - Cash can only be changed through server-side methods exported by this module.
-- - If the initial DataStore load fails, the player gets NO profile for that session
--   and nothing is saved, so existing cloud data cannot be overwritten with defaults.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local PlayerDataService = {}

type Profile = {
	cash: number,
	missionsCompleted: number,
	lastDeliveryCompletedAt: number,
	schemaVersion: number,
}

type Snapshot = {
	cash: number,
	missionsCompleted: number,
	lastDeliveryCompletedAt: number,
}

local MAX_RETRIES = 3
local RETRY_DELAY_SECONDS = 2
local MAX_CASH = GameConfig.PlayerData.MaxCash
local MAX_MISSIONS_COMPLETED = 1_000_000_000

local dataStore = DataStoreService:GetDataStore(GameConfig.PlayerData.StoreName)
local profiles: { [Player]: Profile } = {}
local loading: { [Player]: boolean } = {}
local started = false

local function createDefaultProfile(): Profile
	return {
		cash = GameConfig.Economy.StartingBalance,
		missionsCompleted = 0,
		lastDeliveryCompletedAt = 0,
		schemaVersion = GameConfig.PlayerData.SchemaVersion,
	}
end

local function sanitizeWholeNumber(value: any, fallback: number, maximum: number): number
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end

	return math.clamp(math.floor(value), 0, maximum)
end

-- Converts untrusted DataStore contents into a valid profile.
local function sanitizeProfile(raw: any): Profile
	local profile = createDefaultProfile()
	if typeof(raw) ~= "table" then
		return profile
	end

	profile.cash = sanitizeWholeNumber(raw.cash, profile.cash, MAX_CASH)
	profile.missionsCompleted = sanitizeWholeNumber(raw.missionsCompleted, 0, MAX_MISSIONS_COMPLETED)

	-- A timestamp in the future (for example, from a clock change) must not lock a player
	-- out of missions forever, so cap it at the current server time.
	local lastCompleted = sanitizeWholeNumber(raw.lastDeliveryCompletedAt, 0, os.time())
	profile.lastDeliveryCompletedAt = lastCompleted
	profile.schemaVersion = GameConfig.PlayerData.SchemaVersion

	return profile
end

local function serializeProfile(profile: Profile)
	return {
		cash = profile.cash,
		missionsCompleted = profile.missionsCompleted,
		lastDeliveryCompletedAt = profile.lastDeliveryCompletedAt,
		schemaVersion = GameConfig.PlayerData.SchemaVersion,
	}
end

local function loadProfile(player: Player): Profile?
	local key = tostring(player.UserId)

	for attempt = 1, MAX_RETRIES do
		local ok, result = pcall(function()
			return dataStore:GetAsync(key)
		end)

		if ok then
			if result == nil then
				return createDefaultProfile()
			end

			if typeof(result) ~= "table" then
				-- Do not replace unexpected cloud data with a fresh profile.
				warn(string.format("[PakistanLife] Data for %s is not a table; skipping session.", player.Name))
				return nil
			end

			return sanitizeProfile(result)
		end

		warn(
			string.format(
				"[PakistanLife] Failed to load data for %s (attempt %d/%d): %s",
				player.Name,
				attempt,
				MAX_RETRIES,
				tostring(result)
			)
		)

		if attempt < MAX_RETRIES then
			task.wait(RETRY_DELAY_SECONDS)
		end
	end

	return nil
end

local function persistProfile(player: Player, profile: Profile): boolean
	local key = tostring(player.UserId)
	local payload = serializeProfile(profile)

	for attempt = 1, MAX_RETRIES do
		local ok, err = pcall(function()
			dataStore:SetAsync(key, payload)
		end)

		if ok then
			return true
		end

		warn(
			string.format(
				"[PakistanLife] Failed to save data for %s (attempt %d/%d): %s",
				player.Name,
				attempt,
				MAX_RETRIES,
				tostring(err)
			)
		)

		if attempt < MAX_RETRIES then
			task.wait(RETRY_DELAY_SECONDS)
		end
	end

	return false
end

local function onPlayerAdded(player: Player)
	if profiles[player] ~= nil or loading[player] then
		return
	end

	loading[player] = true

	task.spawn(function()
		local profile = loadProfile(player)
		loading[player] = nil

		-- The player may have left while their data was loading.
		if player.Parent ~= Players then
			return
		end

		if profile == nil then
			warn(string.format("[PakistanLife] No profile created for %s because loading failed.", player.Name))
			return
		end

		profiles[player] = profile
	end)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile == nil then
		return
	end

	-- Claim the profile first so BindToClose cannot save it a second time.
	profiles[player] = nil
	persistProfile(player, profile)
end

--[[
	Starts player-data handling. Safe to call more than once: only the first call
	connects events. Every server service should call this before reading profiles.
]]
function PlayerDataService:Start()
	if started then
		return
	end
	started = true

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	-- Save active players when the server shuts down.
	game:BindToClose(function()
		local entries: { { player: Player, profile: Profile } } = {}
		for player, profile in pairs(profiles) do
			profiles[player] = nil
			table.insert(entries, { player = player, profile = profile })
		end

		if #entries == 0 then
			return
		end

		local finished = 0
		for _, entry in ipairs(entries) do
			task.spawn(function()
				persistProfile(entry.player, entry.profile)
				finished += 1
			end)
		end

		-- Roblox allows roughly 30 seconds for BindToClose.
		local deadline = os.clock() + 25
		while finished < #entries and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	-- Handle players who joined before this module connected PlayerAdded.
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end
end

function PlayerDataService:IsProfileLoading(player: Player): boolean
	return loading[player] == true
end

-- Returns a read-only copy of the player's server-side data, or nil while loading/failed.
function PlayerDataService:GetSnapshot(player: Player): Snapshot?
	local profile = profiles[player]
	if profile == nil then
		return nil
	end

	return {
		cash = profile.cash,
		missionsCompleted = profile.missionsCompleted,
		lastDeliveryCompletedAt = profile.lastDeliveryCompletedAt,
	}
end

--[[
	Credits a completed delivery on the server. MissionService calls this only after
	its own server timer and mission checks pass. The reward must be a positive integer
	and cannot exceed the configured delivery reward.
]]
function PlayerDataService:ApplyDeliveryReward(player: Player, reward: number): boolean
	local profile = profiles[player]
	if profile == nil then
		return false
	end

	local maxReward = GameConfig.Missions.Delivery.Reward
	if typeof(reward) ~= "number" or reward <= 0 or reward ~= math.floor(reward) or reward > maxReward then
		warn(string.format("[PakistanLife] Rejected invalid delivery reward: %s", tostring(reward)))
		return false
	end

	profile.cash = math.min(MAX_CASH, profile.cash + reward)
	profile.missionsCompleted += 1
	profile.lastDeliveryCompletedAt = os.time()
	return true
end

return PlayerDataService
