-- Offline Central Lahore place builder for Pakistan Life.
--
-- Usage (from the repository root):
--   rojo build default.project.json -o <base.rbxl>
--   lune run tools/roblox/build_lahore_place.luau <base.rbxl> <output.rbxl> [repoRoot]
--
-- <base.rbxl> is the script-only place built from default.project.json. Rojo does not
-- map Workspace there. This script adds ONLY Workspace.LahoreCentralPreview,
-- Workspace.LahoreCentralLandmarksPreview and Workspace.LahoreOSMLandmarksPreview by
-- running the same importer modules used by the Studio Command Bar tools, then writes
-- a binary Roblox place file. It never creates or modifies Workspace.World.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local basePath = process.args[1]
local outputPath = process.args[2]
local root = process.args[3] or "."
assert(basePath and outputPath, "Usage: lune run tools/roblox/build_lahore_place.luau <base.rbxl> <output.rbxl> [repoRoot]")

local function readModule(relativePath)
	local path = root .. "/" .. relativePath
	local source = fs.readFile(path)
	local chunk, errorMessage = loadstring(source, "@" .. path)
	assert(chunk, errorMessage)
	return chunk()
end

-- Server importers expect game:GetService("Workspace") and Roblox engine datatypes.
-- Strip the service lookup and inject the Lune equivalents instead of duplicating the
-- importer logic here.
local function loadImporter(relativePath, workspace, warnFunction)
	local path = root .. "/" .. relativePath
	local source = fs.readFile(path)
	local stripped, replacements = string.gsub(source, 'local Workspace = game:GetService%("Workspace"%)', "")
	assert(replacements == 1, "Expected one Workspace service lookup in " .. relativePath)

	local wrapped = table.concat({
		"return function(Workspace, Instance, CFrame, Vector3, Color3, Font, Enum, UDim2, UDim, warn)",
		stripped,
		"end",
	}, "\n")
	local chunk, errorMessage = loadstring(wrapped, "@" .. path)
	assert(chunk, errorMessage)
	local loader = chunk()
	return loader(
		workspace,
		roblox.Instance,
		roblox.CFrame,
		roblox.Vector3,
		roblox.Color3,
		roblox.Font,
		roblox.Enum,
		roblox.UDim2,
		roblox.UDim,
		warnFunction
	)
end

local place = roblox.deserializePlace(fs.readFile(basePath))
local workspace = place:GetService("Workspace")

-- Studio-owned place settings documented in docs/SETUP.md.
workspace.Gravity = 196.2
workspace.FallenPartsDestroyHeight = -500
workspace.StreamingEnabled = true

local roads = readModule("src/shared/GeneratedLahoreCentral/Roads.lua")
local places = readModule("src/shared/GeneratedLahoreCentral/Places.lua")
local buildings = readModule("src/shared/GeneratedLahoreCentralBuildings/Buildings.lua")
local landmarks = readModule("src/shared/GeneratedLahoreLandmarks/Landmarks.lua")
local osmLandmarks = readModule("src/shared/GeneratedLahoreOSM/MajorLandmarks.lua")

local features = {}
for _, road in ipairs(roads) do
	table.insert(features, road)
end
for _, feature in ipairs(places) do
	table.insert(features, feature)
end
for _, building in ipairs(buildings) do
	local feature = table.clone(building)
	feature.layer = "buildings"
	table.insert(features, feature)
end

local warnFunction = function(message)
	print("[warn] " .. tostring(message))
end

local cityImporter = loadImporter("src/server/LahoreCentralImporter.lua", workspace, warnFunction)
local cityModel, cityStats = cityImporter.Preview(features, {
	PreviewName = "LahoreCentralPreview",
	MaxInstances = 13000,
	MaxRoadSegments = 4500,
	MaxPlaces = 500,
	MaxBuildings = 6000,
})

local landmarkImporter = loadImporter("src/server/LahoreLandmarkImporter.lua", workspace, warnFunction)
local landmarkModel, landmarkStats = landmarkImporter.Preview(landmarks, {
	PreviewName = "LahoreCentralLandmarksPreview",
	MaxLandmarks = 50,
	MaxInstances = 2500,
	GroundY = 0,
})

local osmLandmarkImporter = loadImporter("src/server/LahoreOSMLandmarkImporter.lua", workspace, warnFunction)
local osmLandmarkModel, osmLandmarkStats = osmLandmarkImporter.Preview(osmLandmarks, {
	PreviewName = "LahoreOSMLandmarksPreview",
	MaxLandmarks = 30,
	MaxInstances = 6000,
	GroundY = 0,
	LabelDistance = 1400,
})

assert(cityModel ~= nil and landmarkModel ~= nil and osmLandmarkModel ~= nil, "Preview models were not created")
assert(cityStats.Roads == 4500, "Expected 4,500 road segments, got " .. tostring(cityStats.Roads))
assert(cityStats.Places == 500, "Expected 500 important places, got " .. tostring(cityStats.Places))
assert(cityStats.Buildings == #buildings, "Expected every building proxy to be used")
assert(landmarkStats.Landmarks == 50, "Expected 50 landmarks, got " .. tostring(landmarkStats.Landmarks))
assert(osmLandmarkStats.Landmarks == #osmLandmarks, "Expected every curated OSM landmark, got " .. tostring(osmLandmarkStats.Landmarks))
assert(workspace:FindFirstChild("World") == nil, "Workspace.World must not exist in the preview place")

-- Pre-place the real Chauburji/Multan Road spawn pad so the standalone preview place
-- opens in the right location even before Play. Main.server.lua reuses this existing
-- SpawnLocation and re-applies the same configuration at runtime.
local playerSpawns = roblox.Instance.new("Folder")
playerSpawns.Name = "PlayerSpawns"
playerSpawns.Parent = workspace

local spawnPad = roblox.Instance.new("SpawnLocation")
spawnPad.Name = "LahoreSpawn"
spawnPad.Anchored = true
spawnPad.CanCollide = true
spawnPad.Neutral = true
spawnPad.Enabled = true
spawnPad.Duration = 0
spawnPad.AllowTeamChangeOnTouch = false
spawnPad.Size = roblox.Vector3.new(8, 0.5, 8)
spawnPad.CFrame = roblox.CFrame.new(-2685.05, 0.25, 1747.29)
	* roblox.CFrame.Angles(0, -2.1854, 0)
spawnPad.Color = roblox.Color3.fromRGB(32, 130, 88)
spawnPad.Material = roblox.Enum.Material.SmoothPlastic
spawnPad.TopSurface = roblox.Enum.SurfaceType.Smooth
spawnPad.BottomSurface = roblox.Enum.SurfaceType.Smooth
spawnPad.Parent = playerSpawns

local placeBytes = roblox.serializePlace(place)
fs.writeFile(outputPath, placeBytes)

print(string.format("City preview: %d road segments, %d places, %d buildings, %d instances",
	cityStats.Roads, cityStats.Places, cityStats.Buildings, cityStats.Instances))
print(string.format("Landmark preview: %d landmarks, %d instances", landmarkStats.Landmarks, landmarkStats.Instances))
print(string.format("OSM landmark preview: %d landmarks, %d instances", osmLandmarkStats.Landmarks, osmLandmarkStats.Instances))
print(string.format("Workspace.World present: %s", tostring(workspace:FindFirstChild("World") ~= nil)))
print(string.format("Saved %s (%d bytes)", outputPath, #placeBytes))
