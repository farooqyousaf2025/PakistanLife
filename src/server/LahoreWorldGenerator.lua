--!strict
-- Procedural Lahore blockout for Milestone 1 (server-side helper).
--
-- Safety: this generator NEVER removes a Workspace.World that it did not create.
-- Main.server.lua only calls Generate() when Workspace.World is missing. Rooms generated
-- here are marked with the PakistanLifeGenerated attribute so an explicit regeneration
-- can replace only its own output.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local LahoreWorldGenerator = {}

local GENERATED_ATTRIBUTE = "PakistanLifeGenerated"
local SIDE_ROAD_SPACING = 200
local SIDE_ROAD_WIDTH = 14
local BUILDING_SIZE = 55
local BUILDING_SPACING = 100
local GROUND_THICKNESS = 8
local DELIVERY_PLOT_MARGIN = 10

type LandmarkData = {
	Name: string,
	Position: Vector3,
	Size: Vector3,
	Color: Color3,
	ReserveMargin: number,
}

-- Positions sit inside city blocks so landmarks do not cover roads. Buildings that overlap
-- a landmark's reserved plot are skipped.
local LANDMARKS: { LandmarkData } = {
	{
		Name = "BadshahiMosque",
		Position = Vector3.new(-300, 20, -300),
		Size = Vector3.new(100, 40, 100),
		Color = Color3.fromRGB(190, 125, 85),
		ReserveMargin = 12,
	},
	{
		Name = "MinarEPakistan",
		Position = Vector3.new(300, 35, -300),
		Size = Vector3.new(24, 70, 24),
		Color = Color3.fromRGB(210, 190, 150),
		ReserveMargin = 24,
	},
	{
		Name = "LibertyMarket",
		Position = Vector3.new(-300, 15, 300),
		Size = Vector3.new(100, 30, 80),
		Color = Color3.fromRGB(220, 160, 110),
		ReserveMargin = 12,
	},
}

local function createFolder(name: string, parent: Instance?): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function createPart(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Anchored = true
	part.Material = material or Enum.Material.SmoothPlastic
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function overlapsLandmark(x: number, z: number, halfSize: number): boolean
	for _, landmark in ipairs(LANDMARKS) do
		local halfX = landmark.Size.X / 2 + landmark.ReserveMargin
		local halfZ = landmark.Size.Z / 2 + landmark.ReserveMargin
		local overlapsX = math.abs(x - landmark.Position.X) < halfX + halfSize
		local overlapsZ = math.abs(z - landmark.Position.Z) < halfZ + halfSize

		if overlapsX and overlapsZ then
			return true
		end
	end

	return false
end

-- Leaves an open plot around the green delivery terminal that MissionService creates, so
-- the terminal never ends up embedded in a generated building.
local function overlapsDeliveryPlot(x: number, z: number, halfSize: number): boolean
	local delivery = GameConfig.Missions.Delivery
	local clearance = math.max(delivery.TerminalSize.X, delivery.TerminalSize.Z) / 2 + DELIVERY_PLOT_MARGIN
	local overlapsX = math.abs(x - delivery.TerminalPosition.X) < clearance + halfSize
	local overlapsZ = math.abs(z - delivery.TerminalPosition.Z) < clearance + halfSize

	return overlapsX and overlapsZ
end

local function buildRoads(roads: Folder, citySize: number, roadWidth: number)
	local halfCity = citySize / 2

	createPart(
		roads,
		"MainRoadNorthSouth",
		Vector3.new(roadWidth, 1, citySize),
		Vector3.new(0, 0, 0),
		Color3.fromRGB(45, 45, 45)
	)

	createPart(
		roads,
		"MainRoadEastWest",
		Vector3.new(citySize, 1, roadWidth),
		Vector3.new(0, 0.1, 0),
		Color3.fromRGB(45, 45, 45)
	)

	-- Keeps the secondary grid inside the city edge for the configured CitySize (1200 -> 400).
	local maxOffset = math.max(0, math.floor((halfCity - 100) / SIDE_ROAD_SPACING) * SIDE_ROAD_SPACING)

	for offset = -maxOffset, maxOffset, SIDE_ROAD_SPACING do
		if offset ~= 0 then
			createPart(
				roads,
				"Street_" .. tostring(offset),
				Vector3.new(SIDE_ROAD_WIDTH, 1, citySize),
				Vector3.new(offset, 0.1, 0),
				Color3.fromRGB(65, 65, 65)
			)
		end
	end

	for offset = -maxOffset, maxOffset, SIDE_ROAD_SPACING do
		if offset ~= 0 then
			createPart(
				roads,
				"Avenue_" .. tostring(offset),
				Vector3.new(citySize, 1, SIDE_ROAD_WIDTH),
				Vector3.new(0, 0.1, offset),
				Color3.fromRGB(65, 65, 65)
			)
		end
	end
end

local function buildBuildings(buildings: Folder, citySize: number)
	local colors = {
		Color3.fromRGB(220, 180, 140),
		Color3.fromRGB(190, 205, 220),
		Color3.fromRGB(230, 210, 160),
		Color3.fromRGB(180, 190, 170),
	}

	-- Buildings sit at the centre of 100 x 100 plots, halfway between every road,
	-- so no block covers a main or secondary road.
	local halfCity = citySize / 2
	local halfBuilding = BUILDING_SIZE / 2
	local random = Random.new(2026)
	local count = 0

	for x = -halfCity + BUILDING_SPACING / 2, halfCity - BUILDING_SPACING / 2, BUILDING_SPACING do
		for z = -halfCity + BUILDING_SPACING / 2, halfCity - BUILDING_SPACING / 2, BUILDING_SPACING do
			if not overlapsLandmark(x, z, halfBuilding) and not overlapsDeliveryPlot(x, z, halfBuilding) then
				count += 1
				local height = random:NextInteger(25, 65)

				createPart(
					buildings,
					"CityBuilding_" .. tostring(count),
					Vector3.new(BUILDING_SIZE, height, BUILDING_SIZE),
					Vector3.new(x, height / 2, z),
					colors[random:NextInteger(1, #colors)],
					Enum.Material.Concrete
				)
			end
		end
	end
end

local function buildLandmarks(landmarks: Folder)
	for _, landmark in ipairs(LANDMARKS) do
		createPart(landmarks, landmark.Name, landmark.Size, landmark.Position, landmark.Color)
	end
end

local function ensureSpawn()
	local existingFolder = Workspace:FindFirstChild("PlayerSpawns")
	local spawnFolder: Instance

	if existingFolder ~= nil then
		spawnFolder = existingFolder
	else
		local folder = Instance.new("Folder")
		folder.Name = "PlayerSpawns"
		folder.Parent = Workspace
		spawnFolder = folder
	end

	-- Never add a duplicate spawn if the place already has one.
	if spawnFolder:FindFirstChild("LahoreSpawn") ~= nil or spawnFolder:FindFirstChildWhichIsA("SpawnLocation") ~= nil then
		return
	end

	-- SpawnPosition marks the spawn area and safe height; the pad rests on the main road
	-- surface (top at y = 0.5) instead of floating below the configured Y value.
	local configured = GameConfig.Map.SpawnPosition
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LahoreSpawn"
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Position = Vector3.new(configured.X, 1, configured.Z)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Parent = spawnFolder
end

local function buildWorld(): Folder
	local world = createFolder("World", nil)
	world:SetAttribute(GENERATED_ATTRIBUTE, true)

	local roads = createFolder("Roads", world)
	local buildings = createFolder("Buildings", world)
	local landmarks = createFolder("Landmarks", world)
	createFolder("MissionPoints", world)

	local citySize = GameConfig.Map.CitySize

	-- Ground top sits at y = 0 so buildings, roads and landmarks rest on it cleanly.
	createPart(
		world,
		"LahoreGround",
		Vector3.new(citySize, GROUND_THICKNESS, citySize),
		Vector3.new(0, -GROUND_THICKNESS / 2, 0),
		Color3.fromRGB(105, 160, 90)
	)

	buildRoads(roads, citySize, GameConfig.Map.RoadWidth)
	buildBuildings(buildings, citySize)
	buildLandmarks(landmarks)

	return world
end

--[[
	Generates the Lahore blockout.
	- If Workspace.World does not exist, it is created.
	- A generator-owned World (marked with PakistanLifeGenerated) can be regenerated.
	- Any other Workspace.World is preserved and false is returned.
]]
function LahoreWorldGenerator.Generate(): boolean
	local existingWorld = Workspace:FindFirstChild("World")
	if existingWorld ~= nil then
		if existingWorld:GetAttribute(GENERATED_ATTRIBUTE) ~= true then
			warn("[PakistanLife] Workspace.World was not created by LahoreWorldGenerator; preserving it.")
			return false
		end
		existingWorld:Destroy()
	end

	local world = buildWorld()
	world.Parent = Workspace
	ensureSpawn()

	print(string.format("[PakistanLife] %s prototype generated.", GameConfig.StartingCity))
	return true
end

return LahoreWorldGenerator
