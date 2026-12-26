--!strict
-- Server-authoritative player profile and PKR wallet service.
--
-- Security rules:
-- - This ModuleScript lives in ServerScriptService and is never replicated to clients.
-- - Cash can only be changed through the server-side methods exported by this module.
-- - Every loaded field is validated; unexpected cloud data is never replaced with defaults.
-- - If DataStore is unavailable in Studio, the player receives a session-only profile that
--   is never saved. Live servers do not use this fallback.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local PlayerDataService = {}

type OwnedCollection = { [any]: any }

type Profile = {
	Cash: number,
	Bank: number,
	Level: number,
	Experience: number,
	OwnedVehicles: OwnedCollection,
	OwnedProperties: OwnedCollection,
	Businesses: OwnedCollection,
	Job: string,
	Inventory: OwnedCollection,
	MissionsCompleted: number,
	LastDeliveryCompletedAt: number,
	SchemaVersion: number,
}

type Snapshot = {
	Cash: number,
	Bank: number,
	MissionsCompleted: number,
	LastDeliveryCompletedAt: number,
}

local MAX_RETRIES = 3
local RETRY_DELAY_SECONDS = 2
local MAX_SINGLE_CREDIT = 100_000
local MAX_COLLECTION_DEPTH = 4
local MAX_COLLECTION_ENTRIES = 100

-- Acquire the DataStore lazily and behind pcall: on an unpublished local place (or a place
-- without Studio API access) GetDataStore itself throws, and a top-level throw here would
-- stop this module, Main and MissionService from loading at all.
local dataStore: DataStore? = nil
local dataStoreFailure: string? = nil

local function getDataStore(): DataStore?
	if dataStore ~= nil then
		return dataStore
	end

	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.PlayerData.StoreName)
	end)

	if ok and result ~= nil then
		dataStore = result
		return dataStore
	end

	dataStoreFailure = if ok then "GetDataStore returned nil" else tostring(result)
	return nil
end

local profiles: { [Player]: Profile } = {}
local persistentPlayers: { [Player]: boolean } = {}
local loading: { [Player]: boolean } = {}
local started = false

local function createDefaultProfile(): Profile
	return {
		Cash = GameConfig.StartingCash,
		Bank = 0,
		Level = 1,
		Experience = 0,
		OwnedVehicles = {},
		OwnedProperties = {},
		Businesses = {},
		Job = "Unemployed",
		Inventory = {},
		MissionsCompleted = 0,
		LastDeliveryCompletedAt = 0,
		SchemaVersion = GameConfig.PlayerData.SchemaVersion,
	}
end

local function sanitizeWholeNumber(value: any, fallback: number, minimum: number, maximum: number): number
	if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end

	return math.clamp(math.floor(value), minimum, maximum)
end

-- Future ownership collections are not used yet, but existing valid entries must survive
-- migration. Copy only bounded, serializable data and drop anything malformed.
local function sanitizeCollection(value: any, depth: number): OwnedCollection
	if typeof(value) ~= "table" or depth > MAX_COLLECTION_DEPTH then
		return {}
	end

	local result: OwnedCollection = {}
	local entries = 0

	for key, item in pairs(value) do
		if entries >= MAX_COLLECTION_ENTRIES then
			break
		end

		local keyType = typeof(key)
		if keyType ~= "string" and keyType ~= "number" then
			continue
		end

		local itemType = typeof(item)
		if itemType == "table" then
			result[key] = sanitizeCollection(item, depth + 1)
			entries += 1
		elseif itemType == "string" or itemType == "boolean" then
			result[key] = item
			entries += 1
		elseif itemType == "number" and item == item and item ~= math.huge and item ~= -math.huge then
			result[key] = item
			entries += 1
		end
	end

	return result
end

local function sanitizeJob(value: any): string
	if typeof(value) ~= "string" then
		return "Unemployed"
	end

	local trimmed = string.sub(value, 1, 64)
	if trimmed == "" then
		return "Unemployed"
	end
	return trimmed
end

-- Schema v1 stored lowerCamelCase keys. Prefer the v2 key and fall back to the legacy key.
local function firstNumber(primary: any, legacy: any, fallback: number, minimum: number, maximum: number): number
	if primary ~= nil then
		return sanitizeWholeNumber(primary, fallback, minimum, maximum)
	end
	return sanitizeWholeNumber(legacy, fallback, minimum, maximum)
end

-- Converts untrusted DataStore contents into a valid schema v2 profile.
local function sanitizeProfile(raw: any): Profile
	local profile = createDefaultProfile()
	if typeof(raw) ~= "table" then
		return profile
	end

	profile.Cash = firstNumber(raw.Cash, raw.cash, profile.Cash, 0, GameConfig.PlayerData.MaxCash)
	profile.Bank = sanitizeWholeNumber(raw.Bank, 0, 0, GameConfig.PlayerData.MaxBank)
	profile.Level = sanitizeWholeNumber(raw.Level, 1, 1, GameConfig.PlayerData.MaxLevel)
	profile.Experience = sanitizeWholeNumber(raw.Experience, 0, 0, GameConfig.PlayerData.MaxExperience)
	profile.OwnedVehicles = sanitizeCollection(raw.OwnedVehicles, 1)
	profile.OwnedProperties = sanitizeCollection(raw.OwnedProperties, 1)
	profile.Businesses = sanitizeCollection(raw.Businesses, 1)
	profile.Inventory = sanitizeCollection(raw.Inventory, 1)
	profile.Job = sanitizeJob(raw.Job)

	profile.MissionsCompleted = firstNumber(
		raw.MissionsCompleted,
		raw.missionsCompleted,
		0,
		0,
		GameConfig.PlayerData.MaxMissionsCompleted
	)

	-- A timestamp in the future (for example, from a clock change) must not lock a player
	-- out of deliveries forever, so cap it at the current server time.
	profile.LastDeliveryCompletedAt = firstNumber(raw.LastDeliveryCompletedAt, raw.lastDeliveryCompletedAt, 0, 0, os.time())
	profile.SchemaVersion = GameConfig.PlayerData.SchemaVersion

	return profile
end

local function serializeProfile(profile: Profile)
	return {
		Cash = profile.Cash,
		Bank = profile.Bank,
		Level = profile.Level,
		Experience = profile.Experience,
		OwnedVehicles = profile.OwnedVehicles,
		OwnedProperties = profile.OwnedProperties,
		Businesses = profile.Businesses,
		Job = profile.Job,
		Inventory = profile.Inventory,
		MissionsCompleted = profile.MissionsCompleted,
		LastDeliveryCompletedAt = profile.LastDeliveryCompletedAt,
		SchemaVersion = GameConfig.PlayerData.SchemaVersion,
	}
end

-- Returns (profile, isPersistent). A nil profile means loading failed or data was invalid.
local function loadProfile(player: Player): (Profile?, boolean)
	local key = tostring(player.UserId)

	for attempt = 1, MAX_RETRIES do
		local store = getDataStore()
		if store == nil then
			warn(
				string.format(
					"[PakistanLife] DataStore unavailable for %s: %s",
					player.Name,
					dataStoreFailure or "unknown error"
				)
			)
			break
		end

		local ok, result = pcall(function()
			return store:GetAsync(key)
		end)

		if ok then
			if result == nil then
				return createDefaultProfile(), true
			end

			if typeof(result) ~= "table" then
				-- Do not replace unexpected cloud data with a fresh profile.
				warn(string.format("[PakistanLife] Data for %s is not a table; skipping session.", player.Name))
				return nil, false
			end

			return sanitizeProfile(result), true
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

	-- Studio-only development fallback: allow local playtesting without DataStore access,
	-- but never persist this profile, so cloud data cannot be overwritten.
	if RunService:IsStudio() then
		warn(
			string.format(
				"[PakistanLife] DataStore unavailable in Studio for %s; using a session-only profile. Progress will NOT be saved.",
				player.Name
			)
		)
		return createDefaultProfile(), false
	end

	return nil, false
end

local function persistProfile(player: Player, profile: Profile): boolean
	local key = tostring(player.UserId)
	local payload = serializeProfile(profile)

	local store = getDataStore()
	if store == nil then
		warn(
			string.format(
				"[PakistanLife] DataStore unavailable; cannot save data for %s: %s",
				player.Name,
				dataStoreFailure or "unknown error"
			)
		)
		return false
	end

	for attempt = 1, MAX_RETRIES do
		local ok, err = pcall(function()
			store:SetAsync(key, payload)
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

-- Creates or updates the leaderstats folder that the HUD and Roblox player list read.
local function syncLeaderstats(player: Player, profile: Profile)
	local existingStats = player:FindFirstChild("leaderstats")
	local leaderstats: Instance

	if existingStats ~= nil then
		leaderstats = existingStats
	else
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		leaderstats = folder
	end

	local existingCash = leaderstats:FindFirstChild("PKR")
	local cashValue: IntValue

	if existingCash ~= nil and existingCash:IsA("IntValue") then
		cashValue = existingCash
	else
		if existingCash ~= nil then
			existingCash:Destroy()
		end
		local newCash = Instance.new("IntValue")
		newCash.Name = "PKR"
		newCash.Parent = leaderstats
		cashValue = newCash
	end

	cashValue.Value = profile.Cash
end

local function onPlayerAdded(player: Player)
	if profiles[player] ~= nil or loading[player] then
		return
	end

	loading[player] = true

	task.spawn(function()
		local profile, isPersistent = loadProfile(player)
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
		persistentPlayers[player] = isPersistent
		syncLeaderstats(player, profile)

		print(
			string.format(
				"[PakistanLife] Loaded profile for %s (%s).",
				player.Name,
				if isPersistent then "DataStore" else "session only"
			)
		)
	end)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile == nil then
		return
	end

	local shouldSave = persistentPlayers[player] == true

	-- Claim the profile first so BindToClose cannot save it a second time.
	profiles[player] = nil
	persistentPlayers[player] = nil

	if shouldSave then
		persistProfile(player, profile)
	end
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

	-- Save active persistent players when the server shuts down.
	game:BindToClose(function()
		local entries: { { player: Player, profile: Profile } } = {}
		for player, profile in pairs(profiles) do
			if persistentPlayers[player] == true then
				table.insert(entries, { player = player, profile = profile })
			end
			profiles[player] = nil
			persistentPlayers[player] = nil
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

-- Server-only access to the live profile. Never send this table to a client.
function PlayerDataService:GetProfile(player: Player): Profile?
	return profiles[player]
end

-- Returns a read-only copy of the fields other server services need, or nil while unavailable.
function PlayerDataService:GetSnapshot(player: Player): Snapshot?
	local profile = profiles[player]
	if profile == nil then
		return nil
	end

	return {
		Cash = profile.Cash,
		Bank = profile.Bank,
		MissionsCompleted = profile.MissionsCompleted,
		LastDeliveryCompletedAt = profile.LastDeliveryCompletedAt,
	}
end

--[[
	Credits a generic server-approved payment (future jobs, sales, etc.).
	The amount must be a positive integer and no larger than PKR 100,000 per call.
]]
function PlayerDataService:AddCash(player: Player, amount: number): boolean
	local profile = profiles[player]
	if profile == nil then
		return false
	end

	if typeof(amount) ~= "number" or amount ~= amount or amount == math.huge or amount == -math.huge then
		return false
	end

	local wholeAmount = math.floor(amount)
	if wholeAmount <= 0 or wholeAmount ~= amount or wholeAmount > MAX_SINGLE_CREDIT then
		return false
	end

	profile.Cash = math.min(GameConfig.PlayerData.MaxCash, profile.Cash + wholeAmount)
	syncLeaderstats(player, profile)
	return true
end

--[[
	Credits a completed delivery on the server. MissionService calls this only after
	its own prompt, distance and cooldown checks pass. The reward must be a positive
	integer and cannot exceed the configured delivery reward.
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

	profile.Cash = math.min(GameConfig.PlayerData.MaxCash, profile.Cash + reward)
	profile.MissionsCompleted += 1
	profile.LastDeliveryCompletedAt = os.time()
	syncLeaderstats(player, profile)
	return true
end

return PlayerDataService
