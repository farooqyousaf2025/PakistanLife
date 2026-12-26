-- Run from Roblox Studio Command Bar AFTER syncing with Rojo.
-- This creates/replaces only Workspace.LahoreGISPreview.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local dataFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GeneratedLahore")
local featureData = require(dataFolder:WaitForChild("Index"))
local importer = require(ServerScriptService:WaitForChild("Server"):WaitForChild("LahoreGISImporter"))

local model, stats = importer.Preview(featureData, {
    PreviewName = "LahoreGISPreview",
    MaxInstances = 12000,
    MaxRoadSegments = 7000,
    MaxBuildings = 2500,
    MaxAreas = 1200,
})

print("Pakistan Life Lahore GIS preview created.")
print("Road segments:", stats.Roads)
print("Building footprints:", stats.Buildings)
print("Water/green areas:", stats.Areas)
print("Total generated instances:", stats.Instances)
print("Existing Workspace.World was not modified.")
