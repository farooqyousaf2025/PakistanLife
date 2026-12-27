
-- Pakistan Life: Central Lahore Landmark Preview
-- Run in Roblox Studio Command Bar after syncing with Rojo.
-- Creates/replaces ONLY Workspace.LahoreCentralLandmarksPreview.
-- Does not modify Workspace.World or LahoreCentralPreview.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local shared = ReplicatedStorage:WaitForChild("Shared")

local landmarkFolder = shared:WaitForChild("GeneratedLahoreLandmarks")
local landmarks = require(landmarkFolder:WaitForChild("Landmarks"))

local importer = require(
    ServerScriptService:WaitForChild("Server"):WaitForChild("LahoreLandmarkImporter")
)

local model, stats = importer.Preview(landmarks, {
    PreviewName = "LahoreCentralLandmarksPreview",
    MaxLandmarks = 50,
    MaxInstances = 2500,
    GroundY = 0,
})

print("Pakistan Life: Central Lahore landmark preview created.")
print("Landmarks generated:", stats.Landmarks)
print("Generated instances:", stats.Instances)
print("Existing city preview preserved:",
    workspace:FindFirstChild("LahoreCentralPreview") ~= nil)
print("Existing Workspace.World preserved:",
    workspace:FindFirstChild("World") ~= nil)
