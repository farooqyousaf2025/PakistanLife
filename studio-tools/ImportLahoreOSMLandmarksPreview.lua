-- Pakistan Life: OpenStreetMap Major Landmarks Preview
-- Run in Roblox Studio Command Bar after syncing with Rojo.
-- Creates/replaces ONLY Workspace.LahoreOSMLandmarksPreview.
-- Does not modify Workspace.World or the other Lahore preview models.
-- Data (c) OpenStreetMap contributors, licensed under ODbL 1.0.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local shared = ReplicatedStorage:WaitForChild("Shared")
local osmFolder = shared:WaitForChild("GeneratedLahoreOSM")
local majorLandmarks = require(osmFolder:WaitForChild("MajorLandmarks"))

local importer = require(
    ServerScriptService:WaitForChild("Server"):WaitForChild("LahoreOSMLandmarkImporter")
)

local _model, stats = importer.Preview(majorLandmarks, {
    PreviewName = "LahoreOSMLandmarksPreview",
    MaxLandmarks = 30,
    MaxInstances = 6000,
    GroundY = 0,
    LabelDistance = 1400,
})

print("Pakistan Life: OpenStreetMap Lahore major landmark preview created.")
print(string.format(
    "OSM landmarks: %d, generated instances: %d, source: OpenStreetMap (ODbL 1.0).",
    stats.Landmarks,
    stats.Instances
))
