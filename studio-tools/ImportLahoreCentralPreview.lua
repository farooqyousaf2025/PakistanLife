-- Run from Roblox Studio Command Bar after generating and syncing
-- src/shared/GeneratedLahoreCentral.
-- This creates/replaces ONLY Workspace.LahoreCentralPreview.
-- It never deletes or modifies Workspace.World.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local shared = ReplicatedStorage:WaitForChild("Shared")
local dataFolder = shared:WaitForChild("GeneratedLahoreCentral")
local featureData = require(dataFolder:WaitForChild("Index"))
local importer = require(
	ServerScriptService:WaitForChild("Server"):WaitForChild("LahoreCentralImporter")
)

local model, stats = importer.Preview(featureData, {
	PreviewName = "LahoreCentralPreview",
	MaxInstances = 5000,
	MaxRoadSegments = 4500,
	MaxPlaces = 500,
})

print("Pakistan Life: Central Lahore preview created.")
print("Major road segments:", stats.Roads)
print("Important places:", stats.Places)
print("Generated instances:", stats.Instances)
print("Existing Workspace.World preserved:", workspace:FindFirstChild("World") ~= nil)
