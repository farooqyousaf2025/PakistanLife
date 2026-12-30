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
			-- Central Lahore preview: east side of Multan Road, about 46 studs from Chauburji.
			TerminalName = "LahoreDeliveryOffice",
			TerminalPosition = Vector3.new(-2615.38, 3, 1796.45),
			TerminalSize = Vector3.new(8, 6, 8),

			PromptActionText = "Complete Delivery",
			PromptObjectText = "Lahore Delivery Office",
			PromptHoldDuration = 1,
			PromptMaxDistance = 12,
		},
	},

	Map = {
		-- Central Lahore preview (Overture/OSM data): Lahore-centred azimuthal equidistant
		-- projection at 0.5 Roblox studs per metre. Preview ground top is Y = 0.
		StudsPerMetre = 0.5,
		GroundBounds = {
			MinX = -4480,
			MaxX = 3480,
			MinZ = -3920,
			MaxZ = 4580,
		},

		-- Spawn pad on Multan Road about 39 studs west of the Chauburji landmark.
		-- SpawnYaw faces east along Multan Road toward the delivery terminal.
		SpawnName = "LahoreSpawn",
		SpawnPosition = Vector3.new(-2685.05, 3, 1747.29),
		SpawnYaw = -2.1854,
		SpawnPadSize = Vector3.new(8, 0.5, 8),
		ReferenceLandmark = "Chauburji",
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
