-- Pakistan Life: non-destructive Lahore GIS preview importer.
-- Place in src/server/LahoreGISImporter.lua (ModuleScript).
-- Generated feature data is loaded from ReplicatedStorage.Shared.GeneratedLahore.Index.

local Workspace = game:GetService("Workspace")
local Importer = {}

local DEFAULTS = {
    MaxInstances = 12000,
    MaxRoadSegments = 7000,
    MaxBuildings = 2500,
    MaxAreas = 1200,
    PreviewName = "LahoreGISPreview",
}

local function makePart(parent, name, size, cframe, color, material)
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.Size = size
    part.CFrame = cframe
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Parent = parent
    return part
end

local function pointBounds(points)
    local minX, maxX = math.huge, -math.huge
    local minZ, maxZ = math.huge, -math.huge
    local count = 0
    for _, point in ipairs(points) do
        if point then
            minX, maxX = math.min(minX, point[1]), math.max(maxX, point[1])
            minZ, maxZ = math.min(minZ, point[2]), math.max(maxZ, point[2])
            count += 1
        end
    end
    if count == 0 then return nil end
    return minX, maxX, minZ, maxZ
end

local function roadWidth(feature)
    local width = tonumber(feature.width)
    if width then return math.clamp(width * 0.5, 3, 24) end
    local lanes = tonumber(feature.lanes)
    if lanes then return math.clamp(lanes * 2.75, 3, 18) end
    local highway = tostring(feature.highway or feature.kind or "")
    if highway == "motorway" or highway == "trunk" then return 14 end
    if highway == "primary" or highway == "secondary" then return 9 end
    if highway == "tertiary" then return 7 end
    return 5
end

local function buildRoads(parent, feature, counters, options)
    local points = feature.points
    local width = roadWidth(feature)
    for i = 1, #points - 1 do
        local a, b = points[i], points[i + 1]
        if a and b then
            local dx, dz = b[1] - a[1], b[2] - a[2]
            local length = math.sqrt(dx * dx + dz * dz)
            if length >= 2 then
                local midX, midZ = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
                local cf = CFrame.new(midX, 0.15, midZ) * CFrame.Angles(0, -math.atan2(dz, dx), 0)
                makePart(parent, "Road_" .. tostring(feature.id or counters.Roads),
                    Vector3.new(length, 0.35, width), cf,
                    Color3.fromRGB(55, 57, 60), Enum.Material.Asphalt)
                counters.Roads += 1
                counters.Instances += 1
                if counters.Roads >= options.MaxRoadSegments or counters.Instances >= options.MaxInstances then
                    return
                end
            end
        end
    end
end

local function buildFootprint(parent, feature, counters)
    local minX, maxX, minZ, maxZ = pointBounds(feature.points)
    if not minX then return end
    local sx, sz = math.max(4, maxX - minX), math.max(4, maxZ - minZ)
    if sx > 220 or sz > 220 then return end
    local height = 8
    local kind = tostring(feature.building or feature.kind or "")
    if kind == "apartments" or kind == "commercial" then height = 18
    elseif kind == "industrial" or kind == "warehouse" then height = 10
    elseif kind == "house" or kind == "residential" then height = 7 end
    local center = Vector3.new((minX + maxX) / 2, height / 2, (minZ + maxZ) / 2)
    makePart(parent, "BuildingFootprint_" .. tostring(feature.id or counters.Buildings),
        Vector3.new(sx, height, sz), CFrame.new(center),
        Color3.fromRGB(166, 151, 130), Enum.Material.Concrete)
    counters.Buildings += 1
    counters.Instances += 1
end

local function buildArea(parent, feature, counters)
    local minX, maxX, minZ, maxZ = pointBounds(feature.points)
    if not minX then return end
    local sx, sz = maxX - minX, maxZ - minZ
    if sx < 3 or sz < 3 or sx > 700 or sz > 700 then return end
    local isWater = feature.layer == "water" or feature.natural == "water"
    local greenKind = tostring(feature.leisure or feature.landuse or feature.natural or "")
    local isGreen = greenKind == "park" or greenKind == "garden" or greenKind == "grass"
        or greenKind == "forest" or greenKind == "wood" or greenKind == "meadow"
        or greenKind == "recreation_ground" or greenKind == "village_green"
    if not isWater and not isGreen then return end
    local color = isWater and Color3.fromRGB(54, 139, 190) or Color3.fromRGB(87, 145, 78)
    local material = isWater and Enum.Material.Water or Enum.Material.Grass
    makePart(parent, (isWater and "WaterPreview_" or "GreenAreaPreview_") .. tostring(feature.id or counters.Areas),
        Vector3.new(sx, 0.25, sz),
        CFrame.new((minX + maxX) / 2, 0.02, (minZ + maxZ) / 2),
        color, material)
    counters.Areas += 1
    counters.Instances += 1
end

function Importer.Preview(featureData, userOptions)
    local options = table.clone(DEFAULTS)
    for key, value in pairs(userOptions or {}) do
        if options[key] ~= nil then options[key] = value end
    end

    local old = Workspace:FindFirstChild(options.PreviewName)
    if old then old:Destroy() end

    local model = Instance.new("Model")
    model.Name = options.PreviewName
    model.Parent = Workspace
    local roads = Instance.new("Folder"); roads.Name = "Roads"; roads.Parent = model
    local buildings = Instance.new("Folder"); buildings.Name = "BuildingFootprints"; buildings.Parent = model
    local areas = Instance.new("Folder"); areas.Name = "WaterAndGreenAreas"; areas.Parent = model

    local counters = {Roads = 0, Buildings = 0, Areas = 0, Instances = 0}
    local seen = {}
    for _, feature in ipairs(featureData) do
        local key = tostring(feature.id or "") .. ":" .. tostring(feature.layer or "") .. ":" .. tostring(feature.kind or "")
        if not seen[key] then
            seen[key] = true
            if feature.layer == "roads" and counters.Roads < options.MaxRoadSegments then
                buildRoads(roads, feature, counters, options)
            elseif feature.layer == "buildings" and counters.Buildings < options.MaxBuildings then
                buildFootprint(buildings, feature, counters)
            elseif feature.layer == "water" or feature.layer == "landuse" then
                if counters.Areas < options.MaxAreas then buildArea(areas, feature, counters) end
            end
        end
        if counters.Instances >= options.MaxInstances then break end
    end
    model:SetAttribute("PreviewOnly", true)
    model:SetAttribute("RoadSegments", counters.Roads)
    model:SetAttribute("BuildingFootprints", counters.Buildings)
    model:SetAttribute("AreaParts", counters.Areas)
    model:SetAttribute("GeneratedInstances", counters.Instances)
    return model, counters
end

return Importer
