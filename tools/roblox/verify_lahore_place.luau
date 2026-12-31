-- Verify the offline-built Central Lahore preview place.
--
-- Usage:
--   lune run tools/roblox/verify_lahore_place.luau <preview.rbxl>
--
-- This is a static file check, not a substitute for opening the place in Roblox
-- Studio or for the project owner's visual approval.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local path = process.args[1]
assert(path, "Usage: lune run tools/roblox/verify_lahore_place.luau <preview.rbxl>")

local place = roblox.deserializePlace(fs.readFile(path))
local workspace = place:GetService("Workspace")

local function expect(condition, message)
	if not condition then
		error("Verification failed: " .. message, 2)
	end
end

local function near(actual, expected, tolerance)
	return math.abs(actual - expected) <= (tolerance or 0.01)
end

expect(workspace:FindFirstChild("World") == nil, "Workspace.World must not exist")
expect(workspace.StreamingEnabled == true, "Workspace.StreamingEnabled should be true")
expect(near(workspace.Gravity, 196.2), "Workspace.Gravity should be 196.2")
expect(near(workspace.FallenPartsDestroyHeight, -500), "FallenPartsDestroyHeight should be -500")

local city = workspace:FindFirstChild("LahoreCentralPreview")
expect(city ~= nil and city:IsA("Model"), "LahoreCentralPreview model is missing")
expect(city:GetAttribute("PreviewOnly") == true, "city preview PreviewOnly attribute missing")
expect(city:GetAttribute("RoadSegments") == 4500, "expected 4,500 road segments")
expect(city:GetAttribute("ImportantPlaces") == 500, "expected 500 important places")
expect(city:GetAttribute("Buildings") == 5912, "expected 5,912 building proxies")
expect(city:GetAttribute("GeneratedInstances") == 11932, "expected 11,932 generated city instances")

local ground = city:FindFirstChild("Ground")
local roads = city:FindFirstChild("MajorRoads")
local places = city:FindFirstChild("ImportantPlaces")
local buildings = city:FindFirstChild("Buildings")
expect(ground ~= nil and #ground:GetChildren() == 20, "expected 20 ground tiles")
expect(roads ~= nil and #roads:GetChildren() == 4500, "expected 4,500 road parts")
expect(places ~= nil and #places:GetChildren() == 500, "expected 500 place markers")
expect(buildings ~= nil and #buildings:GetChildren() == 5912, "expected 5,912 building parts")

local minX, maxX = math.huge, -math.huge
local minZ, maxZ = math.huge, -math.huge
local collidingGround = 0
for _, tile in ipairs(ground:GetChildren()) do
	expect(tile:IsA("BasePart"), "ground child must be a BasePart")
	expect(tile.CanCollide == true, "ground tiles must collide")
	expect(tile.Anchored == true, "ground tiles must be anchored")
	expect(tile.Size.X <= 2048 and tile.Size.Z <= 2048, "ground tile exceeds 2048 studs")
	local p = tile.CFrame.Position
	minX = math.min(minX, p.X - tile.Size.X / 2)
	maxX = math.max(maxX, p.X + tile.Size.X / 2)
	minZ = math.min(minZ, p.Z - tile.Size.Z / 2)
	maxZ = math.max(maxZ, p.Z + tile.Size.Z / 2)
	if tile.CanCollide then
		collidingGround += 1
	end
end
-- Tiles overlap their neighbours by 1 stud, so the outer edge extends 0.5 studs past
-- the configured ground bounds while fully covering them.
expect(minX <= -4480 and minX >= -4481, "ground must cover X -4480 with at most 1 stud margin")
expect(maxX >= 3480 and maxX <= 3481, "ground must cover X 3480 with at most 1 stud margin")
expect(minZ <= -3920 and minZ >= -3921, "ground must cover Z -3920 with at most 1 stud margin")
expect(maxZ >= 4580 and maxZ <= 4581, "ground must cover Z 4580 with at most 1 stud margin")
expect(collidingGround == 20, "all 20 ground tiles must collide")

local collidingBuildings = 0
for _, part in ipairs(buildings:GetChildren()) do
	if part:IsA("BasePart") and part.CanCollide then
		collidingBuildings += 1
	end
end
expect(collidingBuildings == 0, "building proxies must not collide")

local landmarks = workspace:FindFirstChild("LahoreCentralLandmarksPreview")
expect(landmarks ~= nil and landmarks:IsA("Model"), "LahoreCentralLandmarksPreview model is missing")
local landmarkFolder = landmarks:FindFirstChild("Landmarks")
expect(landmarkFolder ~= nil and #landmarkFolder:GetChildren() == 50, "expected 50 landmark models")

local osmLandmarks = workspace:FindFirstChild("LahoreOSMLandmarksPreview")
expect(osmLandmarks ~= nil and osmLandmarks:IsA("Model"), "LahoreOSMLandmarksPreview model is missing")
expect(osmLandmarks:GetAttribute("Source") == "OpenStreetMap", "OSM landmark preview Source attribute should be OpenStreetMap")
expect(osmLandmarks:GetAttribute("License") == "ODbL-1.0", "OSM landmark preview License attribute should be ODbL-1.0")
expect(osmLandmarks:GetAttribute("Landmarks") == 20, "expected 20 curated OSM landmark models")
local osmLandmarkFolder = osmLandmarks:FindFirstChild("Landmarks")
expect(osmLandmarkFolder ~= nil and #osmLandmarkFolder:GetChildren() == 20, "expected 20 OSM landmark model children")
local requiredOsmLandmarks = {
	["way/105841051"] = "Lahore Fort",
	["way/232401426"] = "Minar-e-Pakistan",
	["way/232344024"] = "Shalimar Gardens",
	["node/5757363339"] = "Chauburji",
	["way/822652039"] = "Allama Iqbal International Airport",
	["way/290937634"] = "Lahore Zoo",
}
local seenOsmLandmarks = {}
local collidingOsmParts = 0
for _, landmarkModel in ipairs(osmLandmarkFolder:GetChildren()) do
	expect(landmarkModel:IsA("Model"), "OSM landmark entry must be a Model")
	local landmarkId = landmarkModel:GetAttribute("LandmarkId")
	expect(type(landmarkId) == "string" and #landmarkId > 0, "OSM landmark is missing LandmarkId attribute")
	expect(landmarkModel:GetAttribute("Source") == "OpenStreetMap", "OSM landmark must record Source=OpenStreetMap")
	expect(landmarkModel:GetAttribute("License") == "ODbL-1.0", "OSM landmark must record License=ODbL-1.0")
	if requiredOsmLandmarks[landmarkId] then
		expect(landmarkModel:GetAttribute("LandmarkName") == requiredOsmLandmarks[landmarkId],
			"OSM landmark name mismatch for " .. landmarkId)
		seenOsmLandmarks[landmarkId] = true
	end
	for _, descendant in ipairs(landmarkModel:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant.CanCollide then
			collidingOsmParts += 1
		end
	end
end
for landmarkId, expectedName in pairs(requiredOsmLandmarks) do
	expect(seenOsmLandmarks[landmarkId] == true, "missing required OSM landmark " .. landmarkId .. " (" .. expectedName .. ")")
end
expect(collidingOsmParts == 0, "OSM landmark preview parts must not collide")

local playerSpawns = workspace:FindFirstChild("PlayerSpawns")
expect(playerSpawns ~= nil and playerSpawns:IsA("Folder"), "PlayerSpawns folder is missing")
local spawnPads = {}
for _, child in ipairs(playerSpawns:GetChildren()) do
	if child.Name == "LahoreSpawn" then
		table.insert(spawnPads, child)
	end
end
expect(#spawnPads == 1, "expected exactly one LahoreSpawn pad")
local pad = spawnPads[1]
expect(pad:IsA("SpawnLocation"), "LahoreSpawn must be a SpawnLocation")
local padPosition = pad.CFrame.Position
expect(near(padPosition.X, -2685.05), "spawn pad X should match GameConfig.Map.SpawnPosition")
expect(near(padPosition.Y, 0.25), "spawn pad centre Y should be half its height")
expect(near(padPosition.Z, 1747.29), "spawn pad Z should match GameConfig.Map.SpawnPosition")
expect(near(pad.Size.X, 8) and near(pad.Size.Y, 0.5) and near(pad.Size.Z, 8), "spawn pad size should be 8x0.5x8")
expect(pad.Anchored == true and pad.CanCollide == true, "spawn pad must be solid")
expect(pad.Neutral == true and pad.Enabled == true, "spawn pad must be neutral and enabled")
expect(pad.Duration == 0 and pad.AllowTeamChangeOnTouch == false, "spawn pad should not force team changes")

local server = place:GetService("ServerScriptService"):FindFirstChild("Server")
expect(server ~= nil, "ServerScriptService.Server is missing")
local main = server:FindFirstChild("Main")
expect(main ~= nil and main:IsA("Script"), "Main server script is missing")
expect(string.find(main.Source, "ensureLahoreSpawnPad", 1, true) ~= nil, "Main script is missing spawn logic")
expect(string.find(main.Source, "Lahore spawn pad ready", 1, true) ~= nil, "Main script is missing spawn log")
expect(server:FindFirstChild("LahoreCentralImporter") ~= nil, "LahoreCentralImporter module is missing")
expect(server:FindFirstChild("LahoreLandmarkImporter") ~= nil, "LahoreLandmarkImporter module is missing")
expect(server:FindFirstChild("LahoreOSMLandmarkImporter") ~= nil, "LahoreOSMLandmarkImporter module is missing")
expect(server:FindFirstChild("MissionService") ~= nil, "MissionService script is missing")
expect(server:FindFirstChild("PlayerDataService") ~= nil, "PlayerDataService module is missing")

local replicated = place:GetService("ReplicatedStorage")
local shared = replicated:FindFirstChild("Shared")
expect(shared ~= nil, "ReplicatedStorage.Shared is missing")
expect(shared:FindFirstChild("GameConfig") ~= nil, "GameConfig module is missing")
expect(shared:FindFirstChild("GeneratedLahoreCentral") ~= nil, "GeneratedLahoreCentral folder is missing")
expect(shared:FindFirstChild("GeneratedLahoreCentralBuildings") ~= nil, "GeneratedLahoreCentralBuildings folder is missing")
expect(shared:FindFirstChild("GeneratedLahoreLandmarks") ~= nil, "GeneratedLahoreLandmarks folder is missing")
local osmData = shared:FindFirstChild("GeneratedLahoreOSM")
expect(osmData ~= nil, "GeneratedLahoreOSM folder is missing")
expect(osmData:FindFirstChild("MajorLandmarks") ~= nil, "GeneratedLahoreOSM.MajorLandmarks module is missing")
expect(osmData:FindFirstChild("Boundary") ~= nil, "GeneratedLahoreOSM.Boundary module is missing")
expect(osmData:FindFirstChild("Places") ~= nil, "GeneratedLahoreOSM.Places module is missing")
expect(osmData:FindFirstChild("Roads") ~= nil, "GeneratedLahoreOSM.Roads module is missing")
expect(osmData:FindFirstChild("Water") ~= nil, "GeneratedLahoreOSM.Water module is missing")

local hud = place:GetService("StarterGui"):FindFirstChild("MainHUD")
expect(hud ~= nil and hud:FindFirstChild("HUD") ~= nil, "StarterGui.MainHUD.HUD is missing")

print(string.format(
	"Verified %s: 4500 roads, 500 places, 5912 buildings, 50 landmarks, 20 OSM landmarks, 20 colliding ground tiles, 1 LahoreSpawn at (%.2f, %.2f, %.2f), no Workspace.World.",
	path,
	padPosition.X,
	padPosition.Y,
	padPosition.Z
))
