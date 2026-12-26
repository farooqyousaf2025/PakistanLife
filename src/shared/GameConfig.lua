--!strict
-- Shared gameplay configuration for Pakistan Life.
-- This module is replicated to clients, so never place secrets or server-only credentials here.

local GameConfig = {
	Version = "0.1.0",

	Economy = {
		Currency = "PKR",
		StartingBalance = 5000,
	},

	PlayerData = {
		StoreName = "PakistanLife_Profiles_v1",
		SchemaVersion = 1,
		MaxCash = 1_000_000_000,
	},

	Missions = {
		Delivery = {
			DisplayName = "Lahore Express Delivery",
			Reward = 500,
			-- The server owns the timer. The client only displays the countdown.
			DurationSeconds = 20,
			CooldownSeconds = 60,
		},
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
