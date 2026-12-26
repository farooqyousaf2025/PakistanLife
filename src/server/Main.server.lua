--!strict
-- Pakistan Life server bootstrap.
--
-- Workspace is owned by Roblox Studio and excluded from Rojo. The procedural Lahore
-- blockout is generated only when the place has no Workspace.World; an existing Lahore
-- map is always preserved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local LahoreWorldGenerator = require(script.Parent:WaitForChild("LahoreWorldGenerator"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

PlayerDataService:Start()

if Workspace:FindFirstChild("World") == nil then
	LahoreWorldGenerator.Generate()
else
	print("[PakistanLife] Existing Workspace.World preserved (Rojo does not manage Workspace).")
end

print(string.format("[PakistanLife] Server bootstrap complete (v%s).", GameConfig.Version))
