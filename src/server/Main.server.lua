--!strict
-- Pakistan Life server bootstrap.
--
-- Player spawning is owned by the Lahore map inside Roblox Studio Workspace, which is
-- deliberately excluded from Rojo management. This script only starts server services.

local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

PlayerDataService:Start()

print(string.format("[PakistanLife] Server bootstrap complete (v%s).", "0.1.0"))
