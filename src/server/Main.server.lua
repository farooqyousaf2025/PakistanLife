--!strict
-- Pakistan Life server bootstrap.
-- The legacy procedural Lahore blockout is disabled. Central Lahore is now
-- generated as a separate preview through studio-tools/ImportLahoreCentralCityPreview.lua.
-- Workspace is not managed by Rojo; existing Workspace.World is always preserved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local function ensureWorkspaceFolder(name: string): Folder?
	local existing = Workspace:FindFirstChild(name)
	if existing ~= nil then
		if not existing:IsA("Folder") then
			warn(string.format("[PakistanLife] Workspace.%s exists but is not a Folder; leaving it unchanged.", name))
			return nil
		end
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = Workspace
	return folder
end

-- Places the configured Central Lahore spawn pad inside the runtime PlayerSpawns folder.
-- It is only created when the preview map ground exists, so Play never drops characters
-- into an empty place. Studio-owned World content and existing non-matching children of
-- PlayerSpawns are never modified.
local function ensureLahoreSpawnPad(spawnsFolder: Folder?)
	if spawnsFolder == nil then
		return
	end

	local preview = Workspace:FindFirstChild("LahoreCentralPreview")
	if preview == nil or not preview:IsA("Model") or preview:FindFirstChild("Ground") == nil then
		print("[PakistanLife] Workspace.LahoreCentralPreview ground not found; configured Lahore spawn pad skipped. Run the Studio preview importer first.")
		return
	end

	local mapConfig = GameConfig.Map
	local existing = spawnsFolder:FindFirstChild(mapConfig.SpawnName)
	if existing ~= nil and not existing:IsA("SpawnLocation") then
		warn(string.format("[PakistanLife] Workspace.PlayerSpawns.%s exists but is not a SpawnLocation; leaving it unchanged.", mapConfig.SpawnName))
		return
	end

	local spawnPad: SpawnLocation
	if existing ~= nil then
		spawnPad = existing :: SpawnLocation
	else
		local pad = Instance.new("SpawnLocation")
		pad.Name = mapConfig.SpawnName
		pad.Parent = spawnsFolder
		spawnPad = pad
	end

	local position = mapConfig.SpawnPosition
	local padSize = mapConfig.SpawnPadSize
	spawnPad.Anchored = true
	spawnPad.CanCollide = true
	spawnPad.Neutral = true
	spawnPad.Enabled = true
	spawnPad.Duration = 0
	spawnPad.AllowTeamChangeOnTouch = false
	spawnPad.Size = padSize
	spawnPad.CFrame = CFrame.new(position.X, padSize.Y / 2, position.Z) * CFrame.Angles(0, mapConfig.SpawnYaw, 0)
	spawnPad.Color = Color3.fromRGB(32, 130, 88)
	spawnPad.Material = Enum.Material.SmoothPlastic
	spawnPad.TopSurface = Enum.SurfaceType.Smooth
	spawnPad.BottomSurface = Enum.SurfaceType.Smooth

	print(string.format(
		"[PakistanLife] Lahore spawn pad ready on Multan Road near %s at (%.2f, %.2f, %.2f).",
		mapConfig.ReferenceLandmark,
		position.X,
		padSize.Y,
		position.Z
	))
end

PlayerDataService:Start()
ensureWorkspaceFolder("Vehicles")
local spawnsFolder = ensureWorkspaceFolder("PlayerSpawns")
ensureLahoreSpawnPad(spawnsFolder)

if Workspace:FindFirstChild("World") ~= nil then
	print("[PakistanLife] Existing Workspace.World preserved.")
else
	print("[PakistanLife] Workspace.World is empty; use the Central Lahore preview importer after generating its data.")
end

print(string.format("[PakistanLife] Server bootstrap complete (v%s).", GameConfig.Version))
