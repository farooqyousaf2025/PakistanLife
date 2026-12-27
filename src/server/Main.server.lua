--!strict
-- Pakistan Life server bootstrap.
-- The legacy procedural Lahore blockout is disabled. Central Lahore is now
-- generated as a separate preview through studio-tools/ImportLahoreCentralPreview.lua.
-- Workspace is not managed by Rojo; existing Workspace.World is always preserved.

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
ensureWorkspaceFolder("Vehicles")
ensureWorkspaceFolder("PlayerSpawns")

if Workspace:FindFirstChild("World") ~= nil then
	print("[PakistanLife] Existing Workspace.World preserved.")
else
	print("[PakistanLife] Workspace.World is empty; use the Central Lahore preview importer after generating its data.")
end

print(string.format("[PakistanLife] Server bootstrap complete (v%s).", GameConfig.Version))
