-- Run in Roblox Studio Command Bar after syncing the generated GIS modules.
-- Creates/replaces ONLY Workspace.LahoreCentralPreview.
-- Workspace.World is never read for mutation, cleared, or replaced.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local shared = ReplicatedStorage:WaitForChild("Shared")
local roadsFolder = shared:WaitForChild("GeneratedLahoreCentral")
local buildingFolder = shared:WaitForChild("GeneratedLahoreCentralBuildings")

local featureData = table.clone(require(roadsFolder:WaitForChild("Index")))
local buildingData = require(buildingFolder:WaitForChild("Buildings"))

for _, building in ipairs(buildingData) do
    local feature = table.clone(building)
    feature.layer = "buildings"
    table.insert(featureData, feature)
end

local importer = require(
    ServerScriptService:WaitForChild("Server"):WaitForChild("LahoreCentralImporter")
)

local model, stats = importer.Preview(featureData, {
    PreviewName = "LahoreCentralPreview",
    MaxInstances = 19000,
    MaxRoadSegments = 4500,
    MaxPlaces = 500,
    MaxBuildings = 12000,
})

print("Pakistan Life: optimized Central Lahore preview created.")
print("Road segments:", stats.Roads)
print("Important places:", stats.Places)
print("Building massing proxies:", stats.Buildings)
print("Generated instances:", stats.Instances)
print("Existing Workspace.World preserved:", workspace:FindFirstChild("World") ~= nil)
