--!strict
-- Shared gameplay configuration for Pakistan Life.
-- This module is replicated to clients, so never place secrets or server-only credentials here.

local GameConfig = {
	Version = "0.1.0",

	GameName = "Pakistan Life",
	StartingCity = "Lahore",

	Currency = "PKR",
	StartingCash = 5000,
	MaxPlayers = 12,

	Missions = {
		Delivery = {
			DisplayName = "Lahore Delivery",
			Reward = 500,
			Cooldown = 30,

			-- Green delivery office terminal created by MissionService at runtime.
			TerminalName = "LahoreDeliveryMission",
			TerminalPosition = Vector3.new(25, 3, -70),
			TerminalSize = Vector3.new(8, 6, 8),

			PromptActionText = "Complete Delivery",
			PromptObjectText = "Lahore Delivery Office",
			PromptHoldDuration = 1,
			PromptMaxDistance = 12,
		},
	},

	Map = {
		CitySize = 1200,
		RoadWidth = 36,
		SpawnPosition = Vector3.new(0, 5, 0),
	},

	PlayerData = {
		-- Keep the existing store name so any data saved by schema v1 is migrated, not orphaned.
		StoreName = "PakistanLife_Profiles_v1",
		SchemaVersion = 2,
		MaxCash = 1_000_000_000,
		MaxBank = 1_000_000_000,
		MaxLevel = 1_000,
		MaxExperience = 1_000_000_000,
		MaxMissionsCompleted = 1_000_000_000,
	},

	Remotes = {
		FolderName = "Remotes",
		EconomyUpdate = "EconomyUpdate",
	},
}

-- Freeze every table so accidental runtime edits cannot change economy rules.
local function deepFreeze(value: any): any
	if type(value) == "table" then
		for _, child in pairs(value) do
			deepFreeze(child)
		end
		return table.freeze(value)
	end
	return value
end

return deepFreeze(GameConfig)
