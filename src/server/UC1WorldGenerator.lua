--!strict
-- Run UC1WorldGenerator.Build() manually from the Studio Command Bar to import the
-- source-grounded UC 1 map. Main.server.lua does not call this at runtime.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

type MapFeature = {
	kind: string,
	subtype: string,
	name: string,
	osm: string,
	geometry: string,
	tags: { [string]: string },
	points: { { number } },
}

type UC1MapDataType = {
	OsmDataTimestamp: string,
	Boundary: { { { number } } },
	Features: { MapFeature },
}

local MapData = require(script.Parent:WaitForChild("UC1MapData")) :: UC1MapDataType

local mapConfig = GameConfig.Map
local locationConfig = mapConfig.Location

local COLORS = {
	Road = Color3.fromRGB(55, 58, 60),
	Boundary = Color3.fromRGB(245, 180, 60),
	BuildingFootprint = Color3.fromRGB(255, 144, 64),
	GreenArea = Color3.fromRGB(87, 145, 89),
	Water = Color3.fromRGB(54, 133, 186),
	Place = Color3.fromRGB(239, 185, 65),
}

local ROAD_WIDTHS: { [string]: number } = {
	trunk = 18,
	trunk_link = 14,
	primary = 16,
	primary_link = 12,
	secondary = 13,
	secondary_link = 10,
	tertiary = 10,
	tertiary_link = 8,
	residential = 7,
	unclassified = 6,
	service = 5,
	footway = 2.5,
	path = 2.5,
	steps = 2.5,
}

local function getOrCreateFolder(parent: Instance, name: string): Folder?
	local existing = parent:FindFirstChild(name)
	if existing ~= nil then
		if existing:IsA("Folder") then
			return existing
		end
		warn(string.format("[PakistanLife] %s exists but is not a Folder.", existing:GetFullName()))
		return nil
	end

	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function createSegment(
	parent: Instance,
	name: string,
	startPoint: Vector2,
	endPoint: Vector2,
	width: number,
	y: number,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean
): Part?
	local delta = endPoint - startPoint
	local length = delta.Magnitude
	if length < 0.25 then
		return nil
	end

	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(width, 0.35, length + 0.15)
	local startPosition = Vector3.new(startPoint.X, y, startPoint.Y)
	local endPosition = Vector3.new(endPoint.X, y, endPoint.Y)
	part.CFrame = CFrame.lookAt((startPosition + endPosition) * 0.5, endPosition)
	part.Anchored = true
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = canCollide
	part.CanTouch = false
	part.CanQuery = false
	part.Parent = parent
	return part
end

local function addPolyline(
	parent: Instance,
	name: string,
	points: { { number } },
	width: number,
	y: number,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean
): number
	local segmentCount = 0
	for index = 1, #points - 1 do
		local startPoint = Vector2.new(points[index][1], points[index][2])
		local endPoint = Vector2.new(points[index + 1][1], points[index + 1][2])
		local segment = createSegment(
			parent,
			string.format("%s_%03d", name, index),
			startPoint,
			endPoint,
			width,
			y,
			color,
			material,
			canCollide
		)
		if segment ~= nil then
			segmentCount += 1
		end
	end
	return segmentCount
end

local function addLabel(parent: Instance, position: Vector3, text: string, markerColor: Color3?)
	local marker = Instance.new("Part")
	marker.Name = "LocationMarker"
	marker.Shape = Enum.PartType.Ball
	marker.Size = Vector3.new(8, 8, 8)
	marker.Position = position
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanTouch = false
	marker.CanQuery = false
	marker.Color = markerColor or COLORS.Place
	marker.Material = Enum.Material.Neon
	marker.Parent = parent

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "MapLabel"
	billboard.Size = UDim2.fromOffset(280, 48)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.MaxDistance = 1600
	billboard.AlwaysOnTop = true
	billboard.Adornee = marker
	billboard.Parent = marker

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(18, 28, 24)
	label.BackgroundTransparency = 0.15
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamMedium
	label.Text = text
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = label
end

local function getFeatureLabel(feature: MapFeature): string
	if feature.name:match("[%w]") ~= nil then
		return feature.name
	end
	return feature.subtype
end

local function getBuildingLabel(feature: MapFeature): string
	local heightStatus = if feature.tags.height ~= nil or feature.tags["building:levels"] ~= nil
		then "Building footprint; height data available"
		else "Building footprint; height unknown"
	if feature.name ~= "" then
		return feature.name .. "\n" .. heightStatus
	end
	return heightStatus
end

local function getFeatureCenter(points: { { number } }): Vector3
	local totalX = 0
	local totalZ = 0
	for _, point in ipairs(points) do
		totalX += point[1]
		totalZ += point[2]
	end
	return Vector3.new(totalX / #points, 5, totalZ / #points)
end

local function addAttributionSign(parent: Instance)
	local sign = Instance.new("Part")
	sign.Name = "MapDataAttribution"
	sign.Size = Vector3.new(16, 6, 0.5)
	sign.Position = mapConfig.SpawnPosition + Vector3.new(16, 4, 0)
	sign.Anchored = true
	sign.CanCollide = false
	sign.Color = Color3.fromRGB(24, 44, 34)
	sign.Material = Enum.Material.Wood
	sign.Parent = parent

	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 32
	surface.Parent = sign

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.Text = "Map data: © OpenStreetMap contributors · ODbL 1.0\nShahdara boundary: ALHASAN Systems, 2017 · provisional"
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = surface
end

local function setSourceAttributes(instance: Instance, feature: MapFeature)
	instance:SetAttribute("LocationKey", locationConfig.Key)
	instance:SetAttribute("OSMFeatureId", feature.osm)
	instance:SetAttribute("MapFeatureType", feature.kind)
	instance:SetAttribute("MapFeatureSubtype", feature.subtype)
	if feature.name ~= "" then
		instance:SetAttribute("OSMName", feature.name)
	end
	for key, value in pairs(feature.tags) do
		if key == "height" then
			instance:SetAttribute("OSMHeightTag", value)
		elseif key == "building:levels" then
			instance:SetAttribute("OSMBuildingLevels", value)
		end
	end
end

local function addVisibleFeatureLayer(location: Model): boolean
	local existingLayer = location:FindFirstChild("FeatureVisuals")
	if existingLayer ~= nil then
		if existingLayer:IsA("Folder") and existingLayer:GetAttribute("VisualVersion") == 1 then
			return true
		end
		warn("[PakistanLife] Workspace.World.Locations.UC1.FeatureVisuals exists with an unsupported shape or version.")
		return false
	end

	local layer = Instance.new("Folder")
	layer.Name = "FeatureVisuals"
	local visibleFeatureCount = 0

	for featureIndex, feature in ipairs(MapData.Features) do
		local pointCount = #feature.points
		local featureFolder: Folder? = nil
		local needsFolder = (feature.kind == "BuildingFootprint" and pointCount >= 2)
			or (feature.kind == "Place" and pointCount >= 1)
			or (feature.kind == "GreenArea" and pointCount >= 1)
			or (feature.kind == "Water" and pointCount >= 2)
			or (feature.kind == "Tree" and pointCount == 1)
		if needsFolder then
			featureFolder = Instance.new("Folder")
			featureFolder.Name = string.format("Feature_%04d", featureIndex)
			featureFolder.Parent = layer
			setSourceAttributes(featureFolder, feature)
		end

		if feature.kind == "BuildingFootprint" and pointCount >= 2 and featureFolder ~= nil then
			addPolyline(
				featureFolder,
				"VisibleOutline",
				feature.points,
				3,
				0.65,
				COLORS.BuildingFootprint,
				Enum.Material.Neon,
				false
			)
			addLabel(
				featureFolder,
				getFeatureCenter(feature.points),
				getBuildingLabel(feature),
				COLORS.BuildingFootprint
			)
			visibleFeatureCount += 1
		elseif feature.kind == "Place" and pointCount == 1 and featureFolder ~= nil then
			local point = feature.points[1]
			addLabel(
				featureFolder,
				Vector3.new(point[1], 5, point[2]),
				getFeatureLabel(feature),
				COLORS.Place
			)
			visibleFeatureCount += 1
		elseif feature.kind == "Place" and pointCount >= 2 and featureFolder ~= nil then
			addPolyline(
				featureFolder,
				"VisibleOutline",
				feature.points,
				3,
				0.65,
				COLORS.Place,
				Enum.Material.Neon,
				false
			)
			addLabel(featureFolder, getFeatureCenter(feature.points), getFeatureLabel(feature), COLORS.Place)
			visibleFeatureCount += 1
		elseif feature.kind == "GreenArea" and pointCount >= 2 and featureFolder ~= nil then
			addPolyline(
				featureFolder,
				"VisibleOutline",
				feature.points,
				3,
				0.65,
				COLORS.GreenArea,
				Enum.Material.Neon,
				false
			)
			addLabel(featureFolder, getFeatureCenter(feature.points), getFeatureLabel(feature), COLORS.GreenArea)
			visibleFeatureCount += 1
		elseif feature.kind == "GreenArea" and pointCount == 1 and featureFolder ~= nil then
			local point = feature.points[1]
			addLabel(
				featureFolder,
				Vector3.new(point[1], 5, point[2]),
				getFeatureLabel(feature),
				COLORS.GreenArea
			)
			visibleFeatureCount += 1
		elseif feature.kind == "Water" and pointCount >= 2 and featureFolder ~= nil then
			addPolyline(
				featureFolder,
				"VisibleOutline",
				feature.points,
				3,
				0.65,
				COLORS.Water,
				Enum.Material.Neon,
				false
			)
			addLabel(featureFolder, getFeatureCenter(feature.points), getFeatureLabel(feature), COLORS.Water)
			visibleFeatureCount += 1
		elseif feature.kind == "Tree" and pointCount == 1 and featureFolder ~= nil then
			local point = feature.points[1]
			addLabel(featureFolder, Vector3.new(point[1], 5, point[2]), "Tree", COLORS.GreenArea)
			visibleFeatureCount += 1
		end
	end

	layer:SetAttribute("VisualVersion", 1)
	layer:SetAttribute("FeatureCount", visibleFeatureCount)
	layer.Parent = location
	location:SetAttribute("FeatureVisualsVersion", 1)
	return true
end

local function addSpawn(parent: Instance)
	local spawnFolder = getOrCreateFolder(parent, "SpawnPoints")
	if spawnFolder == nil then
		return false
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "UC1PlayerSpawn"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Position = mapConfig.SpawnPosition
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(62, 158, 105)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Parent = spawnFolder
	spawn:SetAttribute("LocationKey", locationConfig.Key)
	return true
end

local function Build(): boolean
	local existingWorld = Workspace:FindFirstChild("World")
	local world: Folder
	if existingWorld == nil then
		local folder = Instance.new("Folder")
		folder.Name = "World"
		folder.Parent = Workspace
		world = folder
	elseif existingWorld:IsA("Folder") then
		world = existingWorld
	else
		warn("[PakistanLife] Workspace.World is not a Folder; UC 1 map was not created.")
		return false
	end

	local locations = getOrCreateFolder(world, "Locations")
	if locations == nil then
		return false
	end

	local existingLocation = locations:FindFirstChild("UC1")
	if existingLocation ~= nil then
		if existingLocation:IsA("Model") then
			if existingLocation:GetAttribute("MapDataVersion") == 1 then
				if not addVisibleFeatureLayer(existingLocation) then
					return false
				end
				print("[PakistanLife] UC 1 map is present; visible feature markers and outlines are up to date.")
				return true
			end
			warn("[PakistanLife] Workspace.World.Locations.UC1 already contains a map; it was left unchanged.")
			return false
		end
		warn("[PakistanLife] Workspace.World.Locations.UC1 exists but is not a Model.")
		return false
	end

	local location = Instance.new("Model")
	location.Name = "UC1"
	location:SetAttribute("LocationKey", locationConfig.Key)
	location:SetAttribute("DisplayName", locationConfig.DisplayName)
	location:SetAttribute("BoundaryStatus", "Provisional - 2017 community boundary; official UC number unverified")
	location:SetAttribute("BoundarySource", "ALHASAN Systems Pakistan Union Council Boundaries (2017, CC0)")
	location:SetAttribute("MapSource", "OpenStreetMap contributors (ODbL 1.0)")
	location:SetAttribute("OSMDataTimestamp", MapData.OsmDataTimestamp)
	location:SetAttribute("MapDataVersion", 1)
	location:SetAttribute("CoordinateScale", "Approx. 1 Roblox stud per meter")
	location.Parent = locations

	local terrainFolder = getOrCreateFolder(location, "Terrain")
	if terrainFolder == nil then
		location:Destroy()
		return false
	end
	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Size = Vector3.new(mapConfig.CitySize, 2, mapConfig.CitySize)
	ground.Position = Vector3.new(0, -1, 0)
	ground.Anchored = true
	ground.Color = Color3.fromRGB(92, 125, 83)
	ground.Material = Enum.Material.Grass
	ground.TopSurface = Enum.SurfaceType.Smooth
	ground.BottomSurface = Enum.SurfaceType.Smooth
	ground.Parent = terrainFolder

	local roads = getOrCreateFolder(location, "Roads")
	local footprints = getOrCreateFolder(location, "BuildingFootprints")
	local greenAreas = getOrCreateFolder(location, "GreenAreas")
	local waters = getOrCreateFolder(location, "Water")
	local places = getOrCreateFolder(location, "Places")
	local boundaries = getOrCreateFolder(location, "Boundary")
	if roads == nil or footprints == nil or greenAreas == nil or waters == nil or places == nil or boundaries == nil then
		location:Destroy()
		return false
	end

	local segmentCounts = {
		Road = 0,
		BuildingFootprint = 0,
		GreenArea = 0,
		Water = 0,
	}
	local featureCounts = {
		Place = 0,
		BuildingFootprint = 0,
	}

	for ringIndex, ring in ipairs(MapData.Boundary) do
		addPolyline(
			boundaries,
			string.format("ProvisionalBoundary_%d", ringIndex),
			ring,
			3,
			0.25,
			COLORS.Boundary,
			Enum.Material.Neon,
			false
		)
	end

	for featureIndex, feature in ipairs(MapData.Features) do
		local pointCount = #feature.points
		if feature.kind == "Road" and pointCount >= 2 then
			local width = ROAD_WIDTHS[feature.subtype] or mapConfig.RoadWidth
			segmentCounts.Road += addPolyline(
				roads,
				string.format("Road_%04d", featureIndex),
				feature.points,
				width,
				0.18,
				COLORS.Road,
				Enum.Material.Asphalt,
				true
			)
		elseif feature.kind == "BuildingFootprint" and pointCount >= 2 then
			local footprint = Instance.new("Folder")
			footprint.Name = string.format("Footprint_%04d", featureIndex)
			footprint.Parent = footprints
			setSourceAttributes(footprint, feature)
			local hasHeightData = feature.tags.height ~= nil or feature.tags["building:levels"] ~= nil
			footprint:SetAttribute(
				"BuildingHeightStatus",
				if hasHeightData
					then "OSM height or level tag is available; see source attributes"
					else "Unknown - no OSM height or level tag"
			)
			segmentCounts.BuildingFootprint += addPolyline(
				footprint,
				"Outline",
				feature.points,
				2,
				0.2,
				COLORS.BuildingFootprint,
				Enum.Material.Neon,
				false
			)
			addLabel(footprint, getFeatureCenter(feature.points), getBuildingLabel(feature), COLORS.BuildingFootprint)
			featureCounts.BuildingFootprint += 1
		elseif feature.kind == "GreenArea" and pointCount >= 2 then
			local areaFolder = Instance.new("Folder")
			areaFolder.Name = string.format("GreenArea_%04d", featureIndex)
			areaFolder.Parent = greenAreas
			setSourceAttributes(areaFolder, feature)
			segmentCounts.GreenArea += addPolyline(
				areaFolder,
				"Outline",
				feature.points,
				2.5,
				0.22,
				COLORS.GreenArea,
				Enum.Material.Neon,
				false
			)
			addLabel(areaFolder, getFeatureCenter(feature.points), getFeatureLabel(feature), COLORS.GreenArea)
		elseif feature.kind == "Water" and pointCount >= 2 then
			local waterFolder = Instance.new("Folder")
			waterFolder.Name = string.format("WaterEdge_%04d", featureIndex)
			waterFolder.Parent = waters
			setSourceAttributes(waterFolder, feature)
			segmentCounts.Water += addPolyline(
				waterFolder,
				"Outline",
				feature.points,
				2.5,
				0.3,
				COLORS.Water,
				Enum.Material.Neon,
				false
			)
			addLabel(waterFolder, getFeatureCenter(feature.points), getFeatureLabel(feature), COLORS.Water)
		elseif feature.kind == "Place" and pointCount == 1 then
			local sourcePoint = feature.points[1]
			local markerFolder = Instance.new("Folder")
			markerFolder.Name = string.format("Place_%04d", featureIndex)
			markerFolder.Parent = places
			setSourceAttributes(markerFolder, feature)
			addLabel(markerFolder, Vector3.new(sourcePoint[1], 5, sourcePoint[2]), getFeatureLabel(feature), COLORS.Place)
			featureCounts.Place += 1
		elseif feature.kind == "Place" and pointCount >= 2 then
			local featureFolder = Instance.new("Folder")
			featureFolder.Name = string.format("PlaceOutline_%04d", featureIndex)
			featureFolder.Parent = places
			setSourceAttributes(featureFolder, feature)
			addPolyline(
				featureFolder,
				"Outline",
				feature.points,
				2.5,
				0.24,
				COLORS.Place,
				Enum.Material.Neon,
				false
			)
			addLabel(featureFolder, getFeatureCenter(feature.points), getFeatureLabel(feature), COLORS.Place)
			featureCounts.Place += 1
		elseif feature.kind == "Tree" and pointCount == 1 then
			local sourcePoint = feature.points[1]
			local markerFolder = Instance.new("Folder")
			markerFolder.Name = string.format("Tree_%04d", featureIndex)
			markerFolder.Parent = greenAreas
			setSourceAttributes(markerFolder, feature)
			addLabel(markerFolder, Vector3.new(sourcePoint[1], 5, sourcePoint[2]), "Tree", COLORS.GreenArea)
		elseif feature.kind == "GreenArea" and pointCount == 1 then
			local sourcePoint = feature.points[1]
			local markerFolder = Instance.new("Folder")
			markerFolder.Name = string.format("NaturalFeature_%04d", featureIndex)
			markerFolder.Parent = greenAreas
			setSourceAttributes(markerFolder, feature)
			addLabel(markerFolder, Vector3.new(sourcePoint[1], 5, sourcePoint[2]), getFeatureLabel(feature), COLORS.GreenArea)
		end
	end

	if not addSpawn(location) then
		location:Destroy()
		return false
	end
	addAttributionSign(location)

	print(string.format(
		"[PakistanLife] Imported %s: %d OSM road segments, %d mapped building footprints (height unknown), %d place markers; boundary remains provisional.",
		locationConfig.DisplayName,
		segmentCounts.Road,
		featureCounts.BuildingFootprint,
		featureCounts.Place
	))
	return true
end

return table.freeze({
	Build = Build,
})
