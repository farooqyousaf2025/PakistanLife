--!strict
-- Pakistan Life server bootstrap.
--
-- Workspace is owned by Roblox Studio and excluded from Rojo. The procedural Lahore
-- blockout is generated only when the place has no Workspace.World; an existing Lahore
-- map is always preserved. Missing top-level folders from the Explorer hierarchy are
-- created, but existing Workspace instances are never deleted or replaced.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local LahoreWorldGenerator = require(script.Parent:WaitForChild("LahoreWorldGenerator"))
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

-- Workspace/Vehicles and Workspace/PlayerSpawns are part of the Milestone 1 hierarchy.
ensureWorkspaceFolder("Vehicles")
ensureWorkspaceFolder("PlayerSpawns")

if Workspace:FindFirstChild("World") == nil then
	LahoreWorldGenerator.Generate()
else
	print("[PakistanLife] Existing Workspace.World preserved (Rojo does not manage Workspace).")
end

print(string.format("[PakistanLife] Server bootstrap complete (v%s).", GameConfig.Version))
