--!strict
-- Pakistan Life: Lahore Terrain Preview
-- Run manually in Roblox Studio's Command Bar (View > Command Bar).
-- Non-destructive: creates/replaces ONLY Workspace.LahoreTerrainPreview.
-- It does not edit Workspace.World, roads, buildings, landmarks, or spawn points.

local Workspace = game:GetService("Workspace")

local PREVIEW_NAME = "LahoreTerrainPreview"
local oldPreview = Workspace:FindFirstChild(PREVIEW_NAME)
if oldPreview then
    oldPreview:Destroy()
end

local preview = Instance.new("Folder")
preview.Name = PREVIEW_NAME
preview:SetAttribute("PakistanLifePreview", true)
preview.Parent = Workspace

local function makePart(
    name: string,
    size: Vector3,
    position: Vector3,
    color: Color3,
    material: Enum.Material,
    parent: Instance,
    shape: Enum.PartType?
): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Position = position
    part.Anchored = true
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Color = color
    part.Material = material
    part.CanCollide = true
    if shape then
        part.Shape = shape
    end
    part.Parent = parent
    return part
end

local grass = Color3.fromRGB(93, 142, 78)
local darkGrass = Color3.fromRGB(68, 116, 66)
local hillGrass = Color3.fromRGB(104, 145, 82)
local water = Color3.fromRGB(54, 139, 174)
local sand = Color3.fromRGB(177, 157, 112)
local trunk = Color3.fromRGB(104, 73, 48)
local leaves = Color3.fromRGB(55, 119, 63)

-- Green fringe outside the existing 1,200 x 1,200 city blockout.
-- Existing city content remains untouched.
makePart("WestGreenBelt", Vector3.new(220, 5, 1700), Vector3.new(-710, -2.5, 0), grass, Enum.Material.Grass, preview)
makePart("EastGreenBelt", Vector3.new(220, 5, 1700), Vector3.new(710, -2.5, 0), grass, Enum.Material.Grass, preview)
makePart("SouthGreenBelt", Vector3.new(1200, 5, 220), Vector3.new(0, -2.5, 710), grass, Enum.Material.Grass, preview)

-- A canal-inspired scenic feature on the northern fringe.
-- The centre gap intentionally leaves room for a future road connection.
makePart("CanalWaterWest", Vector3.new(760, 2, 46), Vector3.new(-430, -1.4, -710), water, Enum.Material.Water, preview)
makePart("CanalWaterEast", Vector3.new(760, 2, 46), Vector3.new(430, -1.4, -710), water, Enum.Material.Water, preview)
makePart("CanalBankNorthWest", Vector3.new(760, 3, 12), Vector3.new(-430, -0.5, -681), sand, Enum.Material.Sand, preview)
makePart("CanalBankNorthEast", Vector3.new(760, 3, 12), Vector3.new(430, -0.5, -681), sand, Enum.Material.Sand, preview)
makePart("CanalBankSouthWest", Vector3.new(760, 3, 12), Vector3.new(-430, -0.5, -739), sand, Enum.Material.Sand, preview)
makePart("CanalBankSouthEast", Vector3.new(760, 3, 12), Vector3.new(430, -0.5, -739), sand, Enum.Material.Sand, preview)

-- Low rolling hills on the outer fringe; these do not cover the city blockout.
local hillData = {
    { "NorthWestHill", Vector3.new(170, 32, 170), Vector3.new(-700, 12, -850) },
    { "NorthEastHill", Vector3.new(190, 38, 190), Vector3.new(700, 15, -850) },
    { "SouthWestHill", Vector3.new(180, 30, 180), Vector3.new(-700, 11, 850) },
    { "SouthEastHill", Vector3.new(200, 36, 200), Vector3.new(700, 14, 850) },
}
for _, item in ipairs(hillData) do
    makePart(item[1], item[2], item[3], hillGrass, Enum.Material.Grass, preview, Enum.PartType.Ball)
end

-- Small tree clusters in the fringe. Each tree is grouped for easy editing.
local treePositions = {
    Vector3.new(-790, 0, -570), Vector3.new(-650, 0, -610),
    Vector3.new(650, 0, -610), Vector3.new(790, 0, -570),
    Vector3.new(-790, 0, 570), Vector3.new(-650, 0, 650),
    Vector3.new(650, 0, 650), Vector3.new(790, 0, 570),
    Vector3.new(-760, 0, 760), Vector3.new(760, 0, 760),
}
for index, position in ipairs(treePositions) do
    local tree = Instance.new("Model")
    tree.Name = "FringeTree_" .. index
    tree.Parent = preview
    makePart("Trunk", Vector3.new(5, 18, 5), position + Vector3.new(0, 9, 0), trunk, Enum.Material.Wood, tree)
    makePart("Canopy", Vector3.new(19, 19, 19), position + Vector3.new(0, 21, 0), leaves, Enum.Material.Grass, tree, Enum.PartType.Ball)
end

print("Pakistan Life: Lahore terrain preview created.")
print("Review Workspace.LahoreTerrainPreview. Delete that folder to undo this preview.")
print("This is a blockout preview, not final Roblox Terrain or a geographically surveyed Lahore map.")
