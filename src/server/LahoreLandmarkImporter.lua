
-- LahoreLandmarkImporter.lua
-- Independent medium-detail Central Lahore landmark preview.
-- Coordinates: 0.5 Roblox studs per metre.
-- Heights and architectural details are visual estimates, not surveys.

local Workspace = game:GetService("Workspace")

local Importer = {}

local DEFAULTS = {
    PreviewName = "LahoreCentralLandmarksPreview",
    MaxLandmarks = 50,
    MaxInstances = 2500,
    GroundY = 0,
}

local COLORS = {
    sandstone = Color3.fromRGB(174, 137, 91),
    redSandstone = Color3.fromRGB(151, 91, 64),
    white = Color3.fromRGB(218, 211, 190),
    marble = Color3.fromRGB(231, 225, 207),
    brick = Color3.fromRGB(132, 89, 68),
    roof = Color3.fromRGB(92, 75, 62),
    green = Color3.fromRGB(92, 117, 83),
    dark = Color3.fromRGB(75, 69, 61),
}

local function makePart(parent, name, size, cf, color, material, shape)
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
    part.Size = size
    part.CFrame = cf
    part.Color = color
    part.Material = material or Enum.Material.Sandstone
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth

    if shape then
        part.Shape = shape
    end

    part.Parent = parent
    return part
end

local function box(parent, name, x, y, z, sx, sy, sz, color)
    return makePart(
        parent,
        name,
        Vector3.new(math.max(sx, 0.5), math.max(sy, 0.5), math.max(sz, 0.5)),
        CFrame.new(x, y + sy / 2, z),
        color
    )
end


local function cylinder(parent, name, x, y, z, radius, height, color)
    return makePart(
        parent,
        name,
        Vector3.new(height, radius * 2, radius * 2),
        CFrame.new(x, y + height / 2, z)
            * CFrame.Angles(0, 0, math.rad(90)),
        color,
        Enum.Material.Sandstone,
        Enum.PartType.Cylinder
    )
end

local function sphere(parent, name, x, y, z, radius, color)
    return makePart(
        parent,
        name,
        Vector3.new(radius * 2, radius * 2, radius * 2),
        CFrame.new(x, y + radius, z),
        color,
        Enum.Material.SmoothPlastic,
        Enum.PartType.Ball
    )
end

local function bounds(ring)
    local minX, maxX = math.huge, -math.huge
    local minZ, maxZ = math.huge, -math.huge

    for _, p in ipairs(ring) do
        minX = math.min(minX, p[1])
        maxX = math.max(maxX, p[1])
        minZ = math.min(minZ, p[2])
        maxZ = math.max(maxZ, p[2])
    end

    return minX, maxX, minZ, maxZ
end

local function addRing(parent, record, ring, name, y, wallHeight, color)
    for i, point in ipairs(ring) do
        local nextPoint = ring[i % #ring + 1]

        local x1 = record.x + point[1]
        local z1 = record.z + point[2]
        local x2 = record.x + nextPoint[1]
        local z2 = record.z + nextPoint[2]

        local dx = x2 - x1
        local dz = z2 - z1
        local length = math.sqrt(dx * dx + dz * dz)

        if length >= 0.5 then
            local angle = math.atan2(-dz, dx)
            local midX = (x1 + x2) / 2
            local midZ = (z1 + z2) / 2

            makePart(
                parent,
                name,
                Vector3.new(length, wallHeight, 0.7),
                CFrame.new(midX, y + wallHeight / 2, midZ)
                    * CFrame.Angles(0, angle, 0),
                color
            )
        end
    end
end

local function addFootprint(parent, record, y, wallHeight, color)
    if not record.outer or #record.outer < 3 then
        return
    end

    addRing(parent, record, record.outer, "OuterFootprint", y, wallHeight, color)

    for index, hole in ipairs(record.holes or {}) do
        if #hole >= 3 then
            addRing(
                parent,
                record,
                hole,
                "CourtyardBoundary_" .. index,
                y,
                wallHeight,
                color
            )
        end
    end
end

local function addDome(parent, x, y, z, radius, color)
    cylinder(parent, "DomeDrum", x, y, z, radius * 0.72, 1.5, color)
    sphere(parent, "Dome", x, y + 1.3, z, radius, color)
    cylinder(parent, "DomeFinial", x, y + 1.3 + radius * 1.7, z, 0.16, 1.0, COLORS.dark)
end

local function addMinaret(parent, x, y, z, height, color)
    cylinder(parent, "MinaretBase", x, y, z, 1.1, 2, color)
    cylinder(parent, "MinaretShaft", x, y + 2, z, 0.65, height - 4, color)
    cylinder(parent, "MinaretGallery", x, y + height * 0.68, z, 1.0, 0.7, COLORS.white)
    cylinder(parent, "MinaretCrown", x, y + height - 2, z, 0.8, 1.0, color)
    sphere(parent, "MinaretCap", x, y + height - 1, z, 0.8, COLORS.white)
end

local function addColumns(parent, x, y, z, width, depth, count, height, color)
    for i = 1, count do
        local t = (i - 1) / math.max(count - 1, 1)
        local px = x - width / 2 + width * t

        cylinder(parent, "FacadeColumn", px, y, z - depth / 2, 0.35, height, color)
    end
end

local function addMosque(parent, x, z, width, depth, y, height, color)
    box(parent, "PrayerHall", x, y, z, width * 0.72, height * 0.55, depth * 0.55, color)

    addDome(parent, x, y + height * 0.55, z, math.max(2, width * 0.12), COLORS.white)

    local offsetX = width * 0.34
    addMinaret(parent, x - offsetX, y, z - depth * 0.32, height * 1.2, color)
    addMinaret(parent, x + offsetX, y, z - depth * 0.32, height * 1.2, color)

    box(parent, "EntranceCanopy", x, y + height * 0.25, z - depth * 0.34,
        width * 0.38, height * 0.12, 2, COLORS.white)
end

local function addTomb(parent, x, z, width, depth, y, height, color)
    box(parent, "TombMainChamber", x, y, z, width * 0.72, height * 0.68, depth * 0.72, color)
    addDome(parent, x, y + height * 0.68, z, math.max(2, math.min(width, depth) * 0.19), COLORS.white)

    local offsetX = width * 0.32
    local offsetZ = depth * 0.32

    for _, sx in ipairs({-1, 1}) do
        for _, sz in ipairs({-1, 1}) do
            cylinder(parent, "CornerTurret",
                x + sx * offsetX, y, z + sz * offsetZ, 0.65, height * 0.85, color)
        end
    end
end

local function addGate(parent, x, z, width, depth, y, height, color)
    local towerWidth = math.max(2, width * 0.22)

    box(parent, "GateLeftTower", x - width * 0.35, y, z,
        towerWidth, height, depth * 0.8, color)

    box(parent, "GateRightTower", x + width * 0.35, y, z,
        towerWidth, height, depth * 0.8, color)

    box(parent, "GateUpperBridge", x, y + height * 0.72, z,
        width * 0.55, height * 0.25, depth * 0.85, COLORS.white)

    box(parent, "GateEntranceMarker", x, y, z - depth * 0.48,
        width * 0.16, height * 0.7, 1, COLORS.dark)
end

local function addChurch(parent, x, z, width, depth, y, height, color)
    box(parent, "ChurchNave", x, y, z, width * 0.62, height * 0.7, depth * 0.82, color)

    local towerX = x - width * 0.25
    local towerZ = z - depth * 0.3

    box(parent, "ChurchTower", towerX, y, towerZ,
        width * 0.2, height * 0.9, depth * 0.2, COLORS.white)

    cylinder(parent, "ChurchSpire", towerX, y + height * 0.9, towerZ,
        math.max(1, width * 0.07), height * 0.2, COLORS.roof)
end

local function addCivic(parent, x, z, width, depth, y, height, color)
    box(parent, "MainBuilding", x, y, z, width * 0.8, height * 0.72, depth * 0.72, color)

    box(parent, "RoofBlock", x, y + height * 0.72, z,
        width * 0.85, height * 0.1, depth * 0.8, COLORS.white)

    addColumns(parent, x, y, z, width * 0.7, depth * 0.72, 5, height * 0.65, COLORS.white)
end

local function classify(record)
    local id = record.id or ""
    local name = string.lower(record.name or "")

    if id == "r12271286@7" or id == "r12281064@4"
        or id == "r8420214@11" or id == "r8430689@6"
        or id == "r8443365@5" or id == "r8443399@4"
        or id == "w606845244@1" then
        return "mosque"
    end

    if string.find(name, "church", 1, true)
        or string.find(name, "cathedral", 1, true) then
        return "church"
    end

    if string.find(name, "gate", 1, true)
        or string.find(name, "darwaza", 1, true) then
        return "gate"
    end

    if string.find(name, "tomb", 1, true)
        or string.find(name, "shrine", 1, true)
        or string.find(name, "samadhi", 1, true) then
        return "tomb"
    end

    if string.find(name, "mosque", 1, true)
        or string.find(name, "masjid", 1, true) then
        return "mosque"
    end

    if string.find(name, "library", 1, true)
        or string.find(name, "museum", 1, true)
        or string.find(name, "station", 1, true)
        or string.find(name, "assembly", 1, true)
        or string.find(name, "market", 1, true)
        or string.find(name, "post office", 1, true)
        or string.find(name, "hall", 1, true) then
        return "civic"
    end

    return "historic"
end

local function buildLandmark(parent, record, counters, options)
    local folder = Instance.new("Model")
    folder.Name = (record.id or "Landmark"):gsub("[^%w_]", "_")
    folder.Parent = parent

    local minX, maxX, minZ, maxZ = bounds(record.outer)
    local width = math.max(maxX - minX, 3)
    local depth = math.max(maxZ - minZ, 3)

    local x = record.x
    local z = record.z
    local y = options.GroundY

    local kind = classify(record)
    local color = COLORS.sandstone

    if kind == "mosque" or kind == "gate" then
        color = COLORS.redSandstone
    elseif kind == "church" then
        color = COLORS.white
    elseif kind == "civic" then
        color = COLORS.brick
    end

    local footprintHeight = 1.0
    addFootprint(folder, record, y, footprintHeight, color)

    -- Courtyard footprints remain open: no filled rectangular base is added.
    -- The architectural mass is deliberately inset within the polygon bounds.
    local massWidth = math.max(2, width * 0.45)
    local massDepth = math.max(2, depth * 0.45)
    local visualHeight = math.clamp(math.sqrt(record.area or 100) * 0.32, 7, 24)

    if kind == "mosque" then
        addMosque(folder, x, z, massWidth, massDepth, y, visualHeight, color)
    elseif kind == "tomb" then
        addTomb(folder, x, z, massWidth, massDepth, y, visualHeight, color)
    elseif kind == "gate" then
        addGate(folder, x, z, massWidth, massDepth, y, visualHeight, color)
    elseif kind == "church" then
        addChurch(folder, x, z, massWidth, massDepth, y, visualHeight, color)
    elseif kind == "civic" then
        addCivic(folder, x, z, massWidth, massDepth, y, visualHeight, color)
    else
        box(folder, "HistoricBuildingMass", x, y, z,
            massWidth, visualHeight, massDepth, color)
        box(folder, "RoofFeature", x, y + visualHeight, z,
            massWidth * 0.65, 1.5, massDepth * 0.65, COLORS.roof)
    end

    folder:SetAttribute("LandmarkId", record.id or "")
    folder:SetAttribute("LandmarkName", record.name or "Unknown")
    folder:SetAttribute("Archetype", kind)
    folder:SetAttribute("HeightSource", "visual_estimate")
    folder:SetAttribute("FootprintAreaSquareMetres", record.area or 0)
    folder:SetAttribute("SourceHeightUnverified", record.sourceHeight or 0)

    counters.Landmarks += 1
    counters.Instances += #folder:GetDescendants()
end

function Importer.Preview(landmarks, userOptions)
    local options = table.clone(DEFAULTS)

    for key, value in pairs(userOptions or {}) do
        if options[key] ~= nil then
            options[key] = value
        end
    end

    assert(type(landmarks) == "table", "Landmark registry must be a table")

    local model = Instance.new("Model")
    model.Name = options.PreviewName

    local counters = {
        Landmarks = 0,
        Instances = 0,
    }

    local folder = Instance.new("Folder")
    folder.Name = "Landmarks"
    folder.Parent = model

    for index, record in ipairs(landmarks) do
        if index > options.MaxLandmarks then
            break
        end

        if counters.Instances >= options.MaxInstances then
            warn("Landmark instance limit reached")
            break
        end

        if record.outer and #record.outer >= 3 then
            buildLandmark(folder, record, counters, options)
        else
            warn("Skipping landmark without valid polygon: " .. tostring(record.id))
        end
    end

    local previous = Workspace:FindFirstChild(options.PreviewName)
    if previous then
        previous:Destroy()
    end

    model.Parent = Workspace

    return model, counters
end

return Importer
