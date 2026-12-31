-- LahoreOSMLandmarkImporter.lua
-- Independent OpenStreetMap landmark preview for Central Lahore.
-- Places footprint-based, stylised 3D placeholder models at the real OSM
-- coordinates (0.5 Roblox studs per metre, Central Lahore AEQD frame).
-- Heights and architectural details are visual estimates, not surveys.
-- Data (c) OpenStreetMap contributors, licensed under ODbL 1.0.

local Workspace = game:GetService("Workspace")

local Importer = {}

local DEFAULTS = {
    PreviewName = "LahoreOSMLandmarksPreview",
    MaxLandmarks = 30,
    MaxInstances = 6000,
    GroundY = 0,
    LabelDistance = 1400,
}

local COLORS = {
    sandstone = Color3.fromRGB(180, 139, 88),
    redSandstone = Color3.fromRGB(154, 84, 58),
    marble = Color3.fromRGB(231, 224, 203),
    white = Color3.fromRGB(220, 213, 194),
    brick = Color3.fromRGB(137, 88, 64),
    roof = Color3.fromRGB(88, 71, 57),
    dark = Color3.fromRGB(57, 52, 45),
    hedge = Color3.fromRGB(63, 105, 57),
    treeCrown = Color3.fromRGB(58, 112, 54),
    treeTrunk = Color3.fromRGB(94, 68, 44),
    water = Color3.fromRGB(58, 132, 175),
    asphalt = Color3.fromRGB(48, 51, 56),
    runwayLine = Color3.fromRGB(227, 227, 218),
    glass = Color3.fromRGB(104, 157, 184),
    gold = Color3.fromRGB(197, 161, 82),
}

local function makePart(parent, name, size, cf, color, material, shape, transparency)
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
    part.Transparency = transparency or 0
    if shape then
        part.Shape = shape
    end
    part.Parent = parent
    return part
end

local function box(parent, name, x, y, z, sx, sy, sz, color, material, transparency)
    return makePart(
        parent,
        name,
        Vector3.new(math.max(sx, 0.1), math.max(sy, 0.1), math.max(sz, 0.1)),
        CFrame.new(x, y + math.max(sy, 0.1) / 2, z),
        color,
        material or Enum.Material.Sandstone,
        nil,
        transparency
    )
end

local function wallBox(parent, name, midX, midZ, y, length, height, thickness, angle, color, material)
    return makePart(
        parent,
        name,
        Vector3.new(math.max(length, 0.1), math.max(height, 0.1), math.max(thickness, 0.1)),
        CFrame.new(midX, y + math.max(height, 0.1) / 2, midZ) * CFrame.Angles(0, angle, 0),
        color,
        material or Enum.Material.Sandstone
    )
end

local function cylinder(parent, name, x, y, z, radius, height, color, material, transparency)
    return makePart(
        parent,
        name,
        Vector3.new(math.max(height, 0.1), radius * 2, radius * 2),
        CFrame.new(x, y + math.max(height, 0.1) / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
        color,
        material or Enum.Material.Sandstone,
        Enum.PartType.Cylinder,
        transparency
    )
end

local function sphere(parent, name, x, y, z, radius, color, material)
    return makePart(
        parent,
        name,
        Vector3.new(radius * 2, radius * 2, radius * 2),
        CFrame.new(x, y + radius, z),
        color,
        material or Enum.Material.SmoothPlastic,
        Enum.PartType.Ball
    )
end

local function footprintBounds(record)
    local outer = record.outer or {}
    if #outer < 3 then
        local x, z = record.x or 0, record.z or 0
        return x - 6, x + 6, z - 6, z + 6
    end
    local minX, maxX = math.huge, -math.huge
    local minZ, maxZ = math.huge, -math.huge
    for _, point in ipairs(outer) do
        local px, pz = point[1], point[2]
        minX = math.min(minX, px)
        maxX = math.max(maxX, px)
        minZ = math.min(minZ, pz)
        maxZ = math.max(maxZ, pz)
    end
    return minX, maxX, minZ, maxZ
end

local function addFootprintWall(parent, ring, y, height, thickness, color, material)
    if type(ring) ~= "table" or #ring < 3 then
        return
    end
    for index = 1, #ring do
        local a = ring[index]
        local b = ring[index % #ring + 1]
        local dx, dz = b[1] - a[1], b[2] - a[2]
        local length = math.sqrt(dx * dx + dz * dz)
        if length >= 0.75 then
            wallBox(
                parent,
                "FootprintWall",
                (a[1] + b[1]) / 2,
                (a[2] + b[2]) / 2,
                y,
                length + 0.35,
                height,
                thickness,
                -math.atan2(dz, dx),
                color,
                material
            )
        end
    end
end

local function pointInPolygon(px, pz, ring)
    local inside = false
    local j = #ring
    for i = 1, #ring do
        local xi, zi = ring[i][1], ring[i][2]
        local xj, zj = ring[j][1], ring[j][2]
        if ((zi > pz) ~= (zj > pz))
            and (px < (xj - xi) * (pz - zi) / (zj - zi) + xi) then
            inside = not inside
        end
        j = i
    end
    return inside
end

local function addLabel(parent, record, x, y, z, options)
    local anchor = makePart(
        parent,
        "LabelAnchor",
        Vector3.new(0.4, 0.4, 0.4),
        CFrame.new(x, y, z),
        COLORS.dark,
        Enum.Material.SmoothPlastic,
        nil,
        1
    )
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "LandmarkLabel"
    billboard.Size = UDim2.fromOffset(190, 34)
    billboard.StudsOffset = Vector3.new(0, 2.5, 0)
    billboard.AlwaysOnTop = false
    billboard.MaxDistance = options.LabelDistance
    billboard.Parent = anchor

    local label = Instance.new("TextLabel")
    label.Name = "Name"
    label.BackgroundColor3 = Color3.fromRGB(33, 27, 22)
    label.BackgroundTransparency = 0.15
    label.BorderSizePixel = 0
    label.Size = UDim2.fromScale(1, 1)
    label.FontFace = Font.new(
        "rbxasset://fonts/families/GothamSSm.json",
        Enum.FontWeight.Bold,
        Enum.FontStyle.Normal
    )
    label.Text = tostring(record.name or record.id or "Landmark")
    label.TextColor3 = Color3.fromRGB(255, 245, 224)
    label.TextScaled = true
    label.TextWrapped = true
    label.Parent = billboard
    return anchor
end

local function addWaterCross(parent, cx, cz, width, depth, groundY)
    local channelWidth = math.clamp(math.min(width, depth) * 0.08, 2.4, 5.0)
    local spanX = math.max(width * 0.64, 16)
    local spanZ = math.max(depth * 0.64, 16)
    box(parent, "WaterChannelX", cx, groundY + 0.03, cz, spanX, 0.18, channelWidth,
        COLORS.water, Enum.Material.SmoothPlastic, 0.15)
    box(parent, "WaterChannelZ", cx, groundY + 0.03, cz, channelWidth, 0.18, spanZ,
        COLORS.water, Enum.Material.SmoothPlastic, 0.15)
    box(parent, "WaterPool", cx, groundY + 0.03, cz, channelWidth * 2.6, 0.2, channelWidth * 2.6,
        COLORS.water, Enum.Material.SmoothPlastic, 0.12)
end

local function addTrees(parent, record, count, groundY, keepWaterClear)
    local outer = record.outer or {}
    if #outer < 3 or count <= 0 then
        return
    end
    local minX, maxX, minZ, maxZ = footprintBounds(record)
    local width, depth = maxX - minX, maxZ - minZ
    if width < 12 or depth < 12 then
        return
    end
    local cx, cz = (minX + maxX) / 2, (minZ + maxZ) / 2
    local margin = math.min(8, math.min(width, depth) * 0.16)
    local seed = (tonumber(record.osmId) or 12345) % 2147483647
    local function nextRandom()
        seed = (seed * 1103515245 + 12345) % 2147483648
        return seed / 2147483648
    end
    local placed = 0
    local attempts = 0
    while placed < count and attempts < count * 12 do
        attempts += 1
        local px = minX + margin + nextRandom() * math.max(width - margin * 2, 1)
        local pz = minZ + margin + nextRandom() * math.max(depth - margin * 2, 1)
        local clearOfWater = not keepWaterClear
            or (math.abs(px - cx) > 9 and math.abs(pz - cz) > 9)
        if clearOfWater and pointInPolygon(px, pz, outer) then
            placed += 1
            local scale = 0.8 + nextRandom() * 0.45
            cylinder(parent, "TreeTrunk", px, groundY, pz, 0.28 * scale, 2.2 * scale,
                COLORS.treeTrunk, Enum.Material.Wood)
            sphere(parent, "TreeCrown", px, groundY + 1.8 * scale, pz, 1.45 * scale,
                COLORS.treeCrown, Enum.Material.Grass)
        end
    end
end

local function addPavilion(parent, x, y, z, width, depth, height, groundY, color)
    box(parent, "PavilionPlatform", x, groundY, z, width, 0.7, depth, COLORS.marble)
    local columnHeight = height
    local inset = math.max(math.min(width, depth) * 0.28, 0.8)
    for _, sx in ipairs({ -1, 1 }) do
        for _, sz in ipairs({ -1, 1 }) do
            cylinder(
                parent,
                "PavilionColumn",
                x + sx * (width / 2 - inset),
                groundY + 0.7,
                z + sz * (depth / 2 - inset),
                0.42,
                columnHeight,
                color,
                Enum.Material.Sandstone
            )
        end
    end
    box(parent, "PavilionRoof", x, groundY + 0.7 + columnHeight, z,
        width * 1.05, 0.55, depth * 1.05, COLORS.white)
    local domeRadius = math.clamp(math.min(width, depth) * 0.22, 0.8, 4.5)
    sphere(parent, "PavilionDome", x, groundY + 1.25 + columnHeight, z, domeRadius,
        COLORS.marble, Enum.Material.SmoothPlastic)
    cylinder(parent, "PavilionFinial", x, groundY + 1.25 + columnHeight + domeRadius * 2,
        z, 0.16, 1.4, COLORS.gold, Enum.Material.SmoothPlastic)
end

local function buildFort(parent, record, options)
    local groundY = options.GroundY
    addFootprintWall(parent, record.outer, groundY, 4.4, 1.25, COLORS.redSandstone, Enum.Material.Sandstone)
    local outer = record.outer or {}
    if #outer >= 8 then
        local towers = {
            outer[1],
            outer[math.floor(#outer * 0.25) + 1],
            outer[math.floor(#outer * 0.5) + 1],
            outer[math.floor(#outer * 0.75) + 1],
        }
        for _, point in ipairs(towers) do
            box(parent, "FortBastion", point[1], groundY, point[2], 5.2, 8.5, 5.2,
                COLORS.sandstone, Enum.Material.Sandstone)
            box(parent, "FortBastionCap", point[1], groundY + 8.5, point[2], 6.4, 0.7, 6.4,
                COLORS.redSandstone, Enum.Material.Sandstone)
            sphere(parent, "FortBastionDome", point[1], groundY + 9.2, point[2], 1.6,
                COLORS.marble, Enum.Material.SmoothPlastic)
        end
    end
    addPavilion(parent, record.x, groundY, record.z, 20, 16, 7, groundY, COLORS.redSandstone)
    addLabel(parent, record, record.x, groundY + 20, record.z, options)
end

local function buildMinaret(parent, record, options)
    local groundY = options.GroundY
    local x, z = record.x, record.z
    box(parent, "MinaretPlinth", x, groundY, z, 26, 1.5, 26, COLORS.marble, Enum.Material.Concrete)
    local y = groundY + 1.5
    cylinder(parent, "MinaretBase", x, y, z, 7.0, 3.5, COLORS.redSandstone)
    y += 3.5
    cylinder(parent, "MinaretShaft", x, y, z, 2.8, 24, COLORS.sandstone)
    cylinder(parent, "MinaretBalcony", x, y + 24 * 0.62, z, 5.0, 1.0, COLORS.white, Enum.Material.Concrete)
    y += 24
    cylinder(parent, "MinaretUpperShaft", x, y, z, 2.0, 7, COLORS.sandstone)
    y += 7
    sphere(parent, "MinaretCap", x, y, z, 2.8, COLORS.marble, Enum.Material.SmoothPlastic)
    cylinder(parent, "MinaretFinial", x, y + 5.4, z, 0.32, 3.2, COLORS.gold, Enum.Material.SmoothPlastic)
    addLabel(parent, record, x, y + 10, z, options)
end

local function buildTomb(parent, record, options)
    local groundY = options.GroundY
    local minX, maxX, minZ, maxZ = footprintBounds(record)
    local size = math.max(maxX - minX, maxZ - minZ, 4.5)
    local height = math.clamp(size * 1.1, 6, 14)
    local x, z = record.x, record.z
    box(parent, "TombPlinth", x, groundY, z, size + 2.2, 0.8, size + 2.2, COLORS.marble, Enum.Material.Concrete)
    local y = groundY + 0.8
    box(parent, "TombChamber", x, y, z, size * 0.72, height, size * 0.72,
        COLORS.sandstone, Enum.Material.Sandstone)
    for _, sx in ipairs({ -1, 1 }) do
        for _, sz in ipairs({ -1, 1 }) do
            cylinder(
                parent,
                "TombCornerTurret",
                x + sx * size * 0.42,
                y,
                z + sz * size * 0.42,
                0.55,
                height * 0.82,
                COLORS.white,
                Enum.Material.Sandstone
            )
        end
    end
    local roofY = y + height
    local domeRadius = math.clamp(size * 0.28, 1.6, 5.5)
    cylinder(parent, "TombDrum", x, roofY, z, domeRadius * 0.78, 1.1, COLORS.white, Enum.Material.Concrete)
    sphere(parent, "TombDome", x, roofY + 1.0, z, domeRadius, COLORS.marble, Enum.Material.SmoothPlastic)
    cylinder(parent, "TombFinial", x, roofY + 1.0 + domeRadius * 2, z, 0.16, 1.6,
        COLORS.gold, Enum.Material.SmoothPlastic)
    addLabel(parent, record, x, roofY + domeRadius * 2 + 5, z, options)
end

local function buildCivic(parent, record, options)
    local groundY = options.GroundY
    local minX, maxX, minZ, maxZ = footprintBounds(record)
    local hasFootprint = #(record.outer or {}) >= 3
    local width = hasFootprint and math.max(maxX - minX, 8) or 24
    local depth = hasFootprint and math.max(maxZ - minZ, 8) or 16
    local height = math.clamp(math.min(width, depth) * 0.36, 8, 18)
    local x, z = record.x, record.z
    box(parent, "CivicPlinth", x, groundY, z, width * 0.96, 0.7, depth * 0.96,
        COLORS.marble, Enum.Material.Concrete)
    local y = groundY + 0.7
    box(parent, "CivicMainBlock", x, y, z, width * 0.72, height, depth * 0.66,
        COLORS.sandstone, Enum.Material.Concrete)
    box(parent, "CivicRoofSlab", x, y + height, z, width * 0.8, 0.65, depth * 0.74,
        COLORS.white, Enum.Material.Concrete)
    local frontZ = maxZ - (maxZ - minZ) * 0.14
    local columnCount = 5
    for index = 1, columnCount do
        local t = (index - 1) / (columnCount - 1)
        local px = minX + (maxX - minX) * 0.18 + (maxX - minX) * 0.64 * t
        cylinder(parent, "CivicColumn", px, y, frontZ, 0.45, height * 0.88,
            COLORS.white, Enum.Material.Concrete)
    end
    local domeRadius = math.clamp(math.min(width, depth) * 0.13, 1.8, 5.5)
    sphere(parent, "CivicDome", x, y + height + 0.65, z, domeRadius,
        COLORS.marble, Enum.Material.SmoothPlastic)
    addLabel(parent, record, x, y + height + domeRadius * 2 + 5, z, options)
end

local function buildMarket(parent, record, options)
    local groundY = options.GroundY
    local minX, maxX, minZ, maxZ = footprintBounds(record)
    local hasFootprint = #(record.outer or {}) >= 3
    local width = hasFootprint and math.max(maxX - minX, 12) or 24
    local depth = hasFootprint and math.max(maxZ - minZ, 10) or 16
    local height = 7
    local x, z = record.x, record.z
    box(parent, "MarketHall", x, groundY, z, width * 0.8, height, depth * 0.72,
        COLORS.brick, Enum.Material.Concrete)
    box(parent, "MarketRoof", x, groundY + height, z, width * 0.9, 0.55, depth * 0.84,
        COLORS.white, Enum.Material.Concrete)
    box(parent, "MarketAwning", x, groundY + height * 0.55, z - depth * 0.42,
        width * 0.7, 0.35, 2.4, COLORS.redSandstone, Enum.Material.SmoothPlastic)
    for index = 1, 4 do
        local t = (index - 1) / 3
        local px = minX + width * 0.18 + width * 0.64 * t
        cylinder(parent, "MarketColumn", px, groundY, z - depth * 0.36, 0.35, height * 0.62,
            COLORS.sandstone, Enum.Material.Concrete)
    end
    addLabel(parent, record, x, groundY + height + 5, z, options)
end

local function buildGardenLike(parent, record, options, kind)
    local groundY = options.GroundY
    local outer = record.outer or {}
    local minX, maxX, minZ, maxZ = footprintBounds(record)
    local width, depth = maxX - minX, maxZ - minZ
    if #outer >= 3 then
        local wallHeight = (kind == "garden") and 1.5 or 1.0
        local wallColor = (kind == "garden") and COLORS.sandstone or COLORS.hedge
        addFootprintWall(parent, outer, groundY, wallHeight, 0.9, wallColor,
            (kind == "garden") and Enum.Material.Sandstone or Enum.Material.Grass)
    end
    if kind == "garden" then
        addWaterCross(parent, record.x, record.z, width, depth, groundY)
    elseif kind == "park" and (record.areaSquareMetres or 0) > 70000 then
        box(parent, "ParkLake", record.x, groundY + 0.03, record.z,
            math.clamp(width * 0.22, 8, 32), 0.16, math.clamp(depth * 0.22, 8, 32),
            COLORS.water, Enum.Material.SmoothPlastic, 0.15)
    end
    if kind == "zoo" then
        local gateX = record.x
        local gateZ = minZ + 2
        box(parent, "ZooGatePillar", gateX - 3.2, groundY, gateZ, 1.6, 7, 1.8,
            COLORS.sandstone, Enum.Material.Sandstone)
        box(parent, "ZooGatePillar", gateX + 3.2, groundY, gateZ, 1.6, 7, 1.8,
            COLORS.sandstone, Enum.Material.Sandstone)
        box(parent, "ZooGateLintel", gateX, groundY + 7, gateZ, 8.4, 0.8, 2.1,
            COLORS.white, Enum.Material.Sandstone)
    end
    local treeCount = math.clamp(math.floor((record.areaSquareMetres or 0) / 14000), 4, 12)
    addTrees(parent, record, treeCount, groundY, kind == "garden")
    addLabel(parent, record, record.x, groundY + 9, record.z, options)
end

local function buildAirport(parent, record, options)
    local groundY = options.GroundY
    local outer = record.outer or {}
    local minX, maxX, minZ, maxZ = footprintBounds(record)
    local width, depth = maxX - minX, maxZ - minZ
    addFootprintWall(parent, outer, groundY, 1.0, 0.9, COLORS.dark, Enum.Material.Concrete)

    local alongZ = depth >= width
    local length = (alongZ and depth or width) * 0.72
    local runwayWidth = 26
    local cx, cz = record.x, record.z
    local offsets = { -0.16, 0.14 }
    for runwayIndex, offset in ipairs(offsets) do
        if alongZ then
            local px = cx + width * offset
            box(parent, "Runway" .. runwayIndex, px, groundY + 0.04, cz,
                runwayWidth, 0.26, length, COLORS.asphalt, Enum.Material.Asphalt)
            for dash = 1, 8 do
                local dashZ = cz - length / 2 + (dash - 0.5) * length / 8
                box(parent, "RunwayCenterline", px, groundY + 0.3, dashZ,
                    2.2, 0.06, length / 18, COLORS.runwayLine, Enum.Material.SmoothPlastic)
            end
        else
            local pz = cz + depth * offset
            box(parent, "Runway" .. runwayIndex, cx, groundY + 0.04, pz,
                length, 0.26, runwayWidth, COLORS.asphalt, Enum.Material.Asphalt)
            for dash = 1, 8 do
                local dashX = cx - length / 2 + (dash - 0.5) * length / 8
                box(parent, "RunwayCenterline", dashX, groundY + 0.3, pz,
                    length / 18, 0.06, 2.2, COLORS.runwayLine, Enum.Material.SmoothPlastic)
            end
        end
    end

    local terminalX = minX + width * 0.82
    local terminalZ = cz
    box(parent, "AirportTerminal", terminalX, groundY, terminalZ, 64, 12, 30,
        COLORS.white, Enum.Material.Concrete)
    box(parent, "AirportTerminalGlass", terminalX, groundY + 4, terminalZ, 62, 4.5, 31,
        COLORS.glass, Enum.Material.SmoothPlastic, 0.1)
    box(parent, "AirportTerminalRoof", terminalX, groundY + 12, terminalZ, 70, 0.8, 36,
        COLORS.sandstone, Enum.Material.Concrete)
    cylinder(parent, "AirportControlTower", terminalX + 26, groundY, terminalZ + 22,
        2.6, 26, COLORS.white, Enum.Material.Concrete)
    cylinder(parent, "AirportControlTowerCab", terminalX + 26, groundY + 26, terminalZ + 22,
        4.2, 3.2, COLORS.glass, Enum.Material.SmoothPlastic)
    addLabel(parent, record, terminalX, groundY + 34, terminalZ, options)
end

local function buildGate(parent, record, options)
    local groundY = options.GroundY
    local x, z = record.x, record.z
    box(parent, "GatePlatform", x, groundY, z, 18, 0.8, 14, COLORS.marble, Enum.Material.Concrete)
    local y = groundY + 0.8
    for _, sx in ipairs({ -1, 1 }) do
        for _, sz in ipairs({ -1, 1 }) do
            local tx, tz = x + sx * 5.6, z + sz * 4.0
            box(parent, "GateTower", tx, y, tz, 3.4, 10.5, 3.4,
                COLORS.redSandstone, Enum.Material.Sandstone)
            box(parent, "GateTowerCap", tx, y + 10.5, tz, 4.1, 0.6, 4.1,
                COLORS.white, Enum.Material.Sandstone)
            sphere(parent, "GateTowerFinial", tx, y + 11.1, tz, 1.15,
                COLORS.marble, Enum.Material.SmoothPlastic)
        end
    end
    box(parent, "GateCentralArch", x, y, z, 6.6, 8.0, 3.6,
        COLORS.redSandstone, Enum.Material.Sandstone)
    box(parent, "GateArchRecess", x, y, z - 1.85, 3.2, 5.2, 0.25,
        COLORS.dark, Enum.Material.SmoothPlastic)
    box(parent, "GateCrenellation", x, y + 8.0, z, 7.6, 0.6, 4.2,
        COLORS.white, Enum.Material.Sandstone)
    sphere(parent, "GateDome", x, y + 8.6, z, 2.0, COLORS.marble, Enum.Material.SmoothPlastic)
    addLabel(parent, record, x, y + 14, z, options)
end

local function buildPavilion(parent, record, options)
    local groundY = options.GroundY
    local minX, maxX, minZ, maxZ = footprintBounds(record)
    local hasFootprint = #(record.outer or {}) >= 3
    local width = hasFootprint and math.max(maxX - minX, 5) or 12
    local depth = hasFootprint and math.max(maxZ - minZ, 5) or 10
    local height = math.clamp(math.min(width, depth) * 0.75, 4.5, 8)
    addPavilion(parent, record.x, groundY, record.z, width, depth, height, groundY,
        COLORS.redSandstone)
    addLabel(parent, record, record.x, groundY + height + 9, record.z, options)
end

local function buildMonument(parent, record, options)
    local groundY = options.GroundY
    local x, z = record.x, record.z
    box(parent, "MonumentPlinth", x, groundY, z, 10, 1.0, 10, COLORS.marble, Enum.Material.Concrete)
    local y = groundY + 1.0
    cylinder(parent, "MonumentPedestal", x, y, z, 3.4, 2.2, COLORS.redSandstone)
    y += 2.2
    cylinder(parent, "MonumentShaft", x, y, z, 1.4, 20, COLORS.sandstone)
    y += 20
    sphere(parent, "MonumentTop", x, y, z, 2.7, COLORS.gold, Enum.Material.SmoothPlastic)
    cylinder(parent, "MonumentFinial", x, y + 5.2, z, 0.25, 2.4, COLORS.gold, Enum.Material.SmoothPlastic)
    addLabel(parent, record, x, y + 10, z, options)
end

local function buildGeneric(parent, record, options)
    local groundY = options.GroundY
    local outer = record.outer or {}
    if #outer >= 3 then
        addFootprintWall(parent, outer, groundY, 2.0, 0.9, COLORS.brick, Enum.Material.Sandstone)
    end
    local minX, maxX, minZ, maxZ = footprintBounds(record)
    local width = math.max(maxX - minX, 6)
    local depth = math.max(maxZ - minZ, 6)
    box(parent, "GenericLandmarkMass", record.x, groundY, record.z,
        width * 0.55, 6, depth * 0.55, COLORS.sandstone, Enum.Material.Sandstone)
    addLabel(parent, record, record.x, groundY + 12, record.z, options)
end

local BUILDERS = {
    fort = buildFort,
    minaret = buildMinaret,
    garden = function(parent, record, options)
        buildGardenLike(parent, record, options, "garden")
    end,
    park = function(parent, record, options)
        buildGardenLike(parent, record, options, "park")
    end,
    zoo = function(parent, record, options)
        buildGardenLike(parent, record, options, "zoo")
    end,
    tomb = buildTomb,
    civic = buildCivic,
    assembly = buildCivic,
    market = buildMarket,
    airport = buildAirport,
    gate = buildGate,
    pavilion = buildPavilion,
    monument = buildMonument,
}

local function buildLandmark(parent, record, options)
    local folder = Instance.new("Model")
    folder.Name = tostring(record.id or "Landmark"):gsub("[^%w_]", "_")
    folder.Parent = parent

    local builder = BUILDERS[record.archetype] or buildGeneric
    builder(folder, record, options)

    folder:SetAttribute("LandmarkId", tostring(record.id or ""))
    folder:SetAttribute("LandmarkName", tostring(record.name or "Unknown"))
    folder:SetAttribute("Archetype", tostring(record.archetype or "generic"))
    folder:SetAttribute("OSMType", tostring(record.osmType or ""))
    folder:SetAttribute("OSMId", tonumber(record.osmId) or 0)
    folder:SetAttribute("Latitude", tonumber(record.lat) or 0)
    folder:SetAttribute("Longitude", tonumber(record.lon) or 0)
    folder:SetAttribute("Source", "OpenStreetMap")
    folder:SetAttribute("License", "ODbL-1.0")
    folder:SetAttribute("HeightSource", "visual_estimate")
    return folder
end

function Importer.Preview(landmarks, userOptions)
    local options = table.clone(DEFAULTS)
    for key, value in pairs(userOptions or {}) do
        if options[key] ~= nil then
            options[key] = value
        end
    end

    assert(type(landmarks) == "table", "OSM landmark registry must be a table")

    local model = Instance.new("Model")
    model.Name = options.PreviewName

    local folder = Instance.new("Folder")
    folder.Name = "Landmarks"
    folder.Parent = model

    local counters = {
        Landmarks = 0,
        Instances = 0,
    }

    for _, record in ipairs(landmarks) do
        if counters.Landmarks >= options.MaxLandmarks then
            break
        end
        if counters.Instances >= options.MaxInstances then
            warn("OSM landmark instance limit reached")
            break
        end
        if record.inPreview == false then
            warn("Skipping OSM landmark outside preview bounds: " .. tostring(record.id))
        elseif type(record.x) ~= "number" or type(record.z) ~= "number" then
            warn("Skipping OSM landmark without coordinates: " .. tostring(record.id))
        else
            local landmarkModel = buildLandmark(folder, record, options)
            counters.Landmarks += 1
            counters.Instances += #landmarkModel:GetDescendants()
        end
    end

    model:SetAttribute("PreviewOnly", true)
    model:SetAttribute("Source", "OpenStreetMap")
    model:SetAttribute("License", "ODbL-1.0")
    model:SetAttribute("Attribution", "OpenStreetMap contributors")
    model:SetAttribute("Landmarks", counters.Landmarks)
    model:SetAttribute("GeneratedInstances", counters.Instances)

    local previous = Workspace:FindFirstChild(options.PreviewName)
    if previous then
        previous:Destroy()
    end
    model.Parent = Workspace

    return model, counters
end

return Importer
