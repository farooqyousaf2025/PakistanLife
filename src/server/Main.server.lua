--!strict
-- Pakistan Life server bootstrap.
--
-- Workspace is excluded from Rojo and remains authored/saved by Roblox Studio.
-- Startup creates gameplay folders only when missing; it does not generate or replace maps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local function ensureWorkspaceFolder(name: string)
	local existing = Workspace:FindFirstChild(name)
	if existing ~= nil then
		if not existing:IsA("Folder") then
			warn(string.format("[PakistanLife] Workspace.%s exists but is not a Folder; leaving it unchanged.", name))
		end
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = Workspace
end

PlayerDataService:Start()

-- Keep the shared gameplay folders without replacing existing instances.
ensureWorkspaceFolder("Vehicles")
ensureWorkspaceFolder("PlayerSpawns")

print(string.format("[PakistanLife] Server bootstrap complete (v%s).", GameConfig.Version))
