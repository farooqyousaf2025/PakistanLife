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

			-- Terminal placed by the Shahdara Lari Ada bus station in the UC 1 map.
			TerminalName = "LahoreDeliveryOffice",
			TerminalPosition = Vector3.new(-98, 3, 646),
			TerminalSize = Vector3.new(8, 6, 8),

			PromptActionText = "Complete Delivery",
			PromptObjectText = "Lahore Delivery Office",
			PromptHoldDuration = 1,
			PromptMaxDistance = 12,
		},
	},

	Vehicles = {
		Car = {
			DisplayName = "Prototype Car",
			BodySize = Vector3.new(8, 2.4, 14),
			SeatSize = Vector3.new(4, 1, 4),
			SpawnOffset = Vector3.new(18, 5, 18),
			MaxSpeed = 58,
			TurnSpeed = 1.25,
		},
		Motorcycle = {
			DisplayName = "Prototype Motorcycle",
			BodySize = Vector3.new(3.2, 2, 8),
			SeatSize = Vector3.new(2.4, 1, 3),
			SpawnOffset = Vector3.new(-18, 5, 18),
			MaxSpeed = 72,
			TurnSpeed = 1.7,
		},
	},

	Map = {
		CitySize = 2900,
		RoadWidth = 7,
		SpawnPosition = Vector3.new(-65, 2, 646),
		Location = {
			Key = "Lahore_UC1",
			DisplayName = "UC 1 - Shahdara (provisional boundary)",
			HudLabel = "LAHORE | UC 1: SHAHDARA",
		},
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
		VehicleRequest = "VehicleRequest",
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
