-- Pakistan Life: Central Lahore roads-and-places preview importer.
-- Creates/replaces only Workspace.LahoreCentralPreview.
-- Does not modify Workspace.World or the existing LahoreGISPreview.

local Workspace = game:GetService("Workspace")
local Importer = {}

local DEFAULTS = {
    PreviewName = "LahoreCentralPreview",
    -- 4,500 road Parts + up to 500 places (3 Instances each) = 6,000.
    -- Leave headroom for folders/model and Roblox Studio inspection.
    MaxInstances = 6500,
    MaxRoadSegments = 4500,
    MaxPlaces = 500,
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
            if previous then
                if not addRoad(parent, feature, previous, point, counters, options) then
                    return
                end
            end
            previous = point
        end
    end
end

local function buildPlace(parent, feature, counters, options)
    -- A place creates three Instances: marker, BillboardGui, and TextLabel.
    if counters.Places >= options.MaxPlaces
        or counters.Instances + 3 > options.MaxInstances then
        return
    end
    local point = feature.points and feature.points[1]
    if type(point) ~= "table" then return end
    local name = tostring(feature.name or feature.category or "Important Place")
    local marker = makePart(
        parent,
        "Place_" .. tostring(feature.id or (counters.Places + 1)),
        Vector3.new(5, 2, 5),
        CFrame.new(point[1], 2, point[2]),
        Color3.fromRGB(255, 190, 55),
        Enum.Material.Neon
    )
    marker.Shape = Enum.PartType.Ball
    marker:SetAttribute("PlaceName", name)
    marker:SetAttribute("Category", tostring(feature.category or "place"))

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "PlaceLabel"
    billboard.Size = UDim2.fromOffset(220, 42)
    billboard.StudsOffset = Vector3.new(0, 5, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 1800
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

function Importer.Preview(featureData, userOptions)
    local options = table.clone(DEFAULTS)
    for key, value in pairs(userOptions or {}) do
        if options[key] ~= nil then options[key] = value end
    end

    -- Build off-Workspace first. The previous preview remains intact if
    -- generation fails before the final swap.
    local model = Instance.new("Model")
    model.Name = options.PreviewName

    local roads = Instance.new("Folder")
    roads.Name = "MajorRoads"
    roads.Parent = model

    local places = Instance.new("Folder")
    places.Name = "ImportantPlaces"
    places.Parent = model

    local counters = {Roads = 0, Places = 0, Instances = 0}
    local seen = {}

    for _, feature in ipairs(featureData) do
        local key = tostring(feature.layer) .. ":" .. tostring(feature.id or feature.name or "")
        if not seen[key] then
            seen[key] = true
            if feature.layer == "roads" then
                buildRoad(roads, feature, counters, options)
            elseif feature.layer == "places" then
                buildPlace(places, feature, counters, options)
            end
        end
        if counters.Instances >= options.MaxInstances then break end
    end

    model:SetAttribute("PreviewOnly", true)
    model:SetAttribute("RoadSegments", counters.Roads)
    model:SetAttribute("ImportantPlaces", counters.Places)
    model:SetAttribute("GeneratedInstances", counters.Instances)

    -- Replace only the named preview after the new model is fully built.
    local old = Workspace:FindFirstChild(options.PreviewName)
    if old then old:Destroy() end
    model.Parent = Workspace

    return model, counters
end

return Importer
