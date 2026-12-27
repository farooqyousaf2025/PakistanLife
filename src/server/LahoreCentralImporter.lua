-- Pakistan Life: Central Lahore optimized roads, places and buildings preview.
-- Creates/replaces only Workspace.LahoreCentralPreview.
-- Does not modify Workspace.World or the existing LahoreGISPreview.

local Workspace = game:GetService("Workspace")
local Importer = {}

local DEFAULTS = {
    PreviewName = "LahoreCentralPreview",
    MaxInstances = 13000,
    MaxRoadSegments = 4500,
    MaxPlaces = 500,
    MaxBuildings = 6000,
}

local function makePart(parent, name, size, cf, color, material)
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide = false
    part.Size = size
    part.CFrame = cf
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Parent = parent
    return part
end

local function buildGround(parent, counters, options)
    -- AEQD-projected Central Lahore bbox, scaled at exactly 0.5 studs/metre.
    -- 4x4 tiles keep each BasePart below Roblox's 2048-stud size limit.
    local minX, maxX = -3739.94, 2913.06
    local minZ, maxZ = -3347.70, 4414.31
    local tileX = (maxX - minX) / 4
    local tileZ = (maxZ - minZ) / 4
    for ix = 0, 3 do
        for iz = 0, 3 do
            if counters.Instances + 1 > options.MaxInstances then return end
            local x = minX + (ix + 0.5) * tileX
            local z = minZ + (iz + 0.5) * tileZ
            local tile = makePart(
                parent, "Ground_" .. ix .. "_" .. iz,
                Vector3.new(tileX + 1, 2, tileZ + 1),
                CFrame.new(x, -1, z),
                Color3.fromRGB(91, 119, 78),
                Enum.Material.Grass
            )
            tile.CanCollide = true
            counters.Instances += 1
        end
    end
end

local function roadWidth(feature)
    local highway = tostring(feature.highway or "")
    if highway == "motorway" or highway == "motorway_link" then return 12 end
    if highway == "trunk" or highway == "trunk_link" then return 10 end
    if highway == "primary" or highway == "primary_link" then return 8 end
    if highway == "secondary" or highway == "secondary_link" then return 6 end
    return 4.5
end

local function addRoad(parent, feature, a, b, counters, options)
    if counters.Roads >= options.MaxRoadSegments
        or counters.Instances + 1 > options.MaxInstances then
        return false
    end
    if type(a) ~= "table" or type(b) ~= "table" then return true end
    local dx, dz = b[1] - a[1], b[2] - a[2]
    local length = math.sqrt(dx * dx + dz * dz)
    if length < 1 then return true end
    local midX, midZ = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
    local cf = CFrame.new(midX, 0.25, midZ) * CFrame.Angles(0, -math.atan2(dz, dx), 0)
    makePart(
        parent,
        "Road_" .. tostring(feature.id or (counters.Roads + 1)),
        Vector3.new(length, 0.45, roadWidth(feature)),
        cf,
        Color3.fromRGB(55, 58, 62),
        Enum.Material.Asphalt
    )
    counters.Roads += 1
    counters.Instances += 1
    return true
end

local function buildRoad(parent, feature, counters, options)
    local points = feature.points
    if type(points) ~= "table" then return end
    local previous = nil
    for _, point in ipairs(points) do
        if counters.Roads >= options.MaxRoadSegments
            or counters.Instances >= options.MaxInstances then
            return
        end
        if point == false then
            previous = nil
        elseif type(point) == "table" then
            if previous and not addRoad(parent, feature, previous, point, counters, options) then
                return
            end
            previous = point
        end
    end
end

local function buildPlace(parent, feature, counters, options)
    if counters.Places >= options.MaxPlaces
        or counters.Instances + 3 > options.MaxInstances then
        return
    end
    local point = feature.points and feature.points[1]
    if type(point) ~= "table" then return end
    local name = tostring(feature.name or feature.category or "Important Place")
    local marker = makePart(
        parent, "Place_" .. tostring(feature.id or (counters.Places + 1)),
        Vector3.new(0.25, 3.5, 3.5),
        CFrame.new(point[1], 0.14, point[2]) * CFrame.Angles(0, 0, math.rad(90)),
        Color3.fromRGB(92, 151, 190), Enum.Material.SmoothPlastic
    )
    marker.Shape = Enum.PartType.Cylinder
    marker:SetAttribute("PlaceName", name)
    marker:SetAttribute("Category", tostring(feature.category or "place"))

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "PlaceLabel"
    billboard.Size = UDim2.fromOffset(220, 42)
    billboard.StudsOffset = Vector3.new(0, 3, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 900
    billboard.Parent = marker

    local label = Instance.new("TextLabel")
    label.Name = "Name"
    label.BackgroundColor3 = Color3.fromRGB(25, 35, 30)
    label.BackgroundTransparency = 0.15
    label.BorderSizePixel = 0
    label.Size = UDim2.fromScale(1, 1)
    label.Font = Enum.Font.GothamSemibold
    label.Text = name
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.TextScaled = true
    label.TextWrapped = true
    label.Parent = billboard

    counters.Places += 1
    counters.Instances += 3
end

local function buildingColor(className)
    local value = string.lower(tostring(className or ""))
    if string.find(value, "commercial", 1, true) or string.find(value, "office", 1, true) then
        return Color3.fromRGB(166, 166, 157)
    elseif string.find(value, "industrial", 1, true) then
        return Color3.fromRGB(133, 137, 129)
    elseif string.find(value, "medical", 1, true) or string.find(value, "hospital", 1, true) then
        return Color3.fromRGB(196, 190, 173)
    elseif string.find(value, "education", 1, true) or string.find(value, "school", 1, true) then
        return Color3.fromRGB(190, 169, 139)
    elseif string.find(value, "religious", 1, true) or string.find(value, "mosque", 1, true) then
        return Color3.fromRGB(174, 160, 133)
    end
    return Color3.fromRGB(181, 174, 158)
end

local function buildBuilding(parent, feature, counters, options)
    if counters.Buildings >= options.MaxBuildings
        or counters.Instances + 1 > options.MaxInstances then
        return
    end
    local length = math.clamp(tonumber(feature.length) or 4, 2, 512)
    local width = math.clamp(tonumber(feature.width) or 4, 2, 512)
    local height = math.clamp(tonumber(feature.height) or 3, 2, 160)
    local x, z = tonumber(feature.x), tonumber(feature.z)
    if not x or not z then return end
    local part = makePart(
        parent,
        "Building_" .. tostring(counters.Buildings + 1),
        Vector3.new(length, height, width),
        CFrame.new(x, height / 2, z) * CFrame.Angles(0, tonumber(feature.yaw) or 0, 0),
        buildingColor(feature.class),
        Enum.Material.Concrete
    )
    -- Preview massing should not create invisible collision walls.
    part.CanCollide = false
    part:SetAttribute("SourceID", tostring(feature.id or "unknown"))
    part:SetAttribute("BuildingClass", tostring(feature.class or "unclassified"))
    part:SetAttribute("HeightSource", tostring(feature.heightSource or "estimated"))
    part:SetAttribute("FootprintAreaM2", tonumber(feature.area) or 0)
    part:SetAttribute("PreviewProxy", true)
    counters.Buildings += 1
    counters.Instances += 1
end

function Importer.Preview(featureData, userOptions)
    local options = table.clone(DEFAULTS)
    for key, value in pairs(userOptions or {}) do
        if options[key] ~= nil then options[key] = value end
    end

    local model = Instance.new("Model")
    model.Name = options.PreviewName

    local ground = Instance.new("Folder")
    ground.Name = "Ground"
    ground.Parent = model
    local roads = Instance.new("Folder")
    roads.Name = "MajorRoads"
    roads.Parent = model
    local places = Instance.new("Folder")
    places.Name = "ImportantPlaces"
    places.Parent = model
    local buildings = Instance.new("Folder")
    buildings.Name = "Buildings"
    buildings.Parent = model

    local counters = {Roads = 0, Places = 0, Buildings = 0, Instances = 0}
    buildGround(ground, counters, options)
    local seen = {}

    for _, feature in ipairs(featureData) do
        local key = tostring(feature.layer) .. ":" .. tostring(feature.id or feature.name or "")
        if not seen[key] then
            seen[key] = true
            if feature.layer == "roads" then
                buildRoad(roads, feature, counters, options)
            elseif feature.layer == "places" then
                buildPlace(places, feature, counters, options)
            elseif feature.layer == "buildings" then
                buildBuilding(buildings, feature, counters, options)
            end
        end
        if counters.Instances >= options.MaxInstances then break end
    end

    model:SetAttribute("PreviewOnly", true)
    model:SetAttribute("RoadSegments", counters.Roads)
    model:SetAttribute("ImportantPlaces", counters.Places)
    model:SetAttribute("Buildings", counters.Buildings)
    model:SetAttribute("GeneratedInstances", counters.Instances)

    -- Replace only the named preview after the new model is fully built.
    local old = Workspace:FindFirstChild(options.PreviewName)
    if old then old:Destroy() end
    model.Parent = Workspace
    return model, counters
end

return Importer
