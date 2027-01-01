--!strict
-- Server-owned Milestone 1 vehicle prototypes.
--
-- The client may request a known vehicle type or send capped throttle/steering input.
-- The server verifies ownership, occupant state, model state and input bounds. Cash,
-- vehicle ownership and future garage purchases remain on server-authoritative services.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local remotesFolder = ReplicatedStorage:WaitForChild(GameConfig.Remotes.FolderName)
local vehicleRequest = remotesFolder:WaitForChild(GameConfig.Remotes.VehicleRequest) :: RemoteEvent

local vehicleFolder = Workspace:WaitForChild("Vehicles", 15)
if vehicleFolder == nil then
	local createdFolder = Instance.new("Folder")
	createdFolder.Name = "Vehicles"
	createdFolder.Parent = Workspace
	vehicleFolder = createdFolder
elseif not vehicleFolder:IsA("Folder") then
	warn("[PakistanLife] Workspace.Vehicles exists but is not a Folder; vehicle service disabled.")
	return
end

type VehicleState = {
	model: Model,
	chassis: Part,
	seat: VehicleSeat,
	vehicleType: string,
	throttle: number,
	steer: number,
}

local activeVehicles: { [Player]: VehicleState } = {}
local spawnCooldown: { [Player]: number } = {}
local inputCooldown: { [Player]: number } = {}

local ALLOWED_TYPES = {
	Car = true,
	Motorcycle = true,
}

local function isValidNumber(value: any): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function clampInput(value: any): number
	if not isValidNumber(value) then
		return 0
	end
	return math.clamp(value, -1, 1)
end

local function sendStatus(player: Player, status: string, message: string)
	vehicleRequest:FireClient(player, {
		action = "Status",
		status = status,
		message = message,
	})
end

local function getSpawnPosition(player: Player, vehicleType: string): CFrame
	local character = player.Character
	if character ~= nil then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root ~= nil and root:IsA("BasePart") then
			local config = GameConfig.Vehicles[vehicleType]
			local right = root.CFrame.RightVector
			local forward = root.CFrame.LookVector
			local position = root.Position + right * config.SpawnOffset.X + forward * 12
			return CFrame.lookAt(Vector3.new(position.X, math.max(position.Y + 3, 6), position.Z), position + forward)
		end
	end

	local spawnFolder = Workspace:FindFirstChild("PlayerSpawns")
	if spawnFolder ~= nil then
		local spawn = spawnFolder:FindFirstChildWhichIsA("SpawnLocation")
		if spawn ~= nil then
			local config = GameConfig.Vehicles[vehicleType]
			local position = spawn.Position + config.SpawnOffset
			return CFrame.new(position.X, math.max(position.Y, 6), position.Z)
		end
	end

	local world = Workspace:FindFirstChild("World")
	local locations = if world ~= nil then world:FindFirstChild("Locations") else nil
	local uc1 = if locations ~= nil then locations:FindFirstChild("UC1") else nil
	local spawnPoints = if uc1 ~= nil then uc1:FindFirstChild("SpawnPoints") else nil
	local locationSpawn = if spawnPoints ~= nil
		then spawnPoints:FindFirstChildWhichIsA("SpawnLocation")
		else nil
	if locationSpawn ~= nil then
		local config = GameConfig.Vehicles[vehicleType]
		local position = locationSpawn.Position + config.SpawnOffset
		return CFrame.new(position.X, math.max(position.Y, 6), position.Z)
	end

	local config = GameConfig.Vehicles[vehicleType]
	local position = GameConfig.Map.SpawnPosition + config.SpawnOffset
	return CFrame.new(position.X, math.max(position.Y, 6), position.Z)
end

local function weldPart(model: Model, part: BasePart, chassis: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = part
	weld.Parent = part
	part.Parent = model
end

local function createWheel(model: Model, chassis: BasePart, name: string, position: Vector3, size: number)
	local wheel = Instance.new("Part")
	wheel.Name = name
	wheel.Shape = Enum.PartType.Cylinder
	wheel.Size = Vector3.new(size * 0.45, size, size)
	wheel.Position = chassis.Position + position
	wheel.Color = Color3.fromRGB(24, 24, 24)
	wheel.Material = Enum.Material.Rubber
	wheel.Parent = model
	wheel.CFrame = CFrame.new(wheel.Position) * CFrame.Angles(0, 0, math.rad(90))
	weldPart(model, wheel, chassis)
	return wheel
end

local function createVehicle(player: Player, vehicleType: string): VehicleState?
	local config = GameConfig.Vehicles[vehicleType]
	if config == nil then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = player.Name .. "_" .. vehicleType

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = config.BodySize
	chassis.Position = getSpawnPosition(player, vehicleType).Position
	chassis.Color = if vehicleType == "Car" then Color3.fromRGB(30, 130, 95) else Color3.fromRGB(190, 160, 50)
	chassis.Material = Enum.Material.SmoothPlastic
	chassis.Anchored = false
	chassis.CanCollide = true
	chassis:SetAttribute("PakistanLifeVehicleOwner", player.UserId)
	chassis.Parent = model

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = config.SeatSize
	seat.Position = chassis.Position + Vector3.new(0, config.BodySize.Y * 0.5 + 0.3, 2)
	seat.Color = Color3.fromRGB(35, 35, 35)
	seat.Material = Enum.Material.SmoothPlastic
	seat.Transparency = 0.15
	seat.Anchored = false
	seat.CanCollide = false
	seat.HeadsUpDisplay = false
	seat.Parent = model
	weldPart(model, seat, chassis)

	if vehicleType == "Car" then
		local width = config.BodySize.X * 0.5
		local length = config.BodySize.Z * 0.34
		createWheel(model, chassis, "FrontLeftWheel", Vector3.new(-width, -1, length), 3)
		createWheel(model, chassis, "FrontRightWheel", Vector3.new(width, -1, length), 3)
		createWheel(model, chassis, "RearLeftWheel", Vector3.new(-width, -1, -length), 3)
		createWheel(model, chassis, "RearRightWheel", Vector3.new(width, -1, -length), 3)
	else
		createWheel(model, chassis, "FrontWheel", Vector3.new(0, -1.1, 3), 2.6)
		createWheel(model, chassis, "RearWheel", Vector3.new(0, -1.1, -3), 2.6)
	end

	model.PrimaryPart = chassis
	model:PivotTo(getSpawnPosition(player, vehicleType))
	model.Parent = vehicleFolder

	return {
		model = model,
		chassis = chassis,
		seat = seat,
		vehicleType = vehicleType,
		throttle = 0,
		steer = 0,
	}
end

local function destroyVehicle(player: Player)
	local state = activeVehicles[player]
	if state ~= nil then
		state.model:Destroy()
		activeVehicles[player] = nil
	end
end

vehicleRequest.OnServerEvent:Connect(function(player: Player, payload: any)
	if typeof(payload) ~= "table" then
		return
	end

	local action = payload.action
	if action == "Spawn" then
		local vehicleType = payload.vehicleType
		if typeof(vehicleType) ~= "string" or ALLOWED_TYPES[vehicleType] ~= true then
			sendStatus(player, "Rejected", "Unknown vehicle type.")
			return
		end

		local now = os.clock()
		if spawnCooldown[player] ~= nil and now - spawnCooldown[player] < 2 then
			sendStatus(player, "Rejected", "Wait before spawning another vehicle.")
			return
		end

		destroyVehicle(player)
		local state = createVehicle(player, vehicleType)
		if state == nil then
			sendStatus(player, "Rejected", "Vehicle could not be created.")
			return
		end

		activeVehicles[player] = state
		spawnCooldown[player] = now
		sendStatus(player, "Spawned", GameConfig.Vehicles[vehicleType].DisplayName .. " ready.")
	elseif action == "Despawn" then
		destroyVehicle(player)
		sendStatus(player, "Despawned", "Vehicle removed.")
	elseif action == "Input" then
		local state = activeVehicles[player]
		if state == nil then
			return
		end

		local now = os.clock()
		if inputCooldown[player] ~= nil and now - inputCooldown[player] < 0.05 then
			return
		end
		inputCooldown[player] = now

		local occupant = state.seat.Occupant
		if occupant == nil then
			state.throttle = 0
			state.steer = 0
			return
		end

		local character = player.Character
		if character == nil or occupant.Parent ~= character then
			state.throttle = 0
			state.steer = 0
			return
		end

		state.throttle = clampInput(payload.throttle)
		state.steer = clampInput(payload.steer)
	end
end)

RunService.Heartbeat:Connect(function(deltaTime: number)
	for player, state in pairs(activeVehicles) do
		if player.Parent ~= Players then
			destroyVehicle(player)
			continue
		end

		local config = GameConfig.Vehicles[state.vehicleType]
		if state.seat.Occupant == nil then
			state.chassis.AssemblyLinearVelocity = Vector3.new(
				state.chassis.AssemblyLinearVelocity.X * 0.98,
				state.chassis.AssemblyLinearVelocity.Y,
				state.chassis.AssemblyLinearVelocity.Z * 0.98
			)
			state.chassis.AssemblyAngularVelocity = state.chassis.AssemblyAngularVelocity * 0.9
			continue
		end

		local occupant = state.seat.Occupant
		if occupant == nil or occupant.Parent ~= player.Character then
			state.throttle = 0
			state.steer = 0
			continue
		end

		local horizontalForward = state.chassis.CFrame.LookVector
		horizontalForward = Vector3.new(horizontalForward.X, 0, horizontalForward.Z)
		if horizontalForward.Magnitude < 0.01 then
			horizontalForward = Vector3.new(0, 0, -1)
		else
			horizontalForward = horizontalForward.Unit
		end

		local horizontalVelocity = state.chassis.AssemblyLinearVelocity
		horizontalVelocity = Vector3.new(horizontalVelocity.X, 0, horizontalVelocity.Z)
		local targetSpeed = state.throttle * config.MaxSpeed
		local targetVelocity = horizontalForward * targetSpeed
		local speedBlend = math.min(1, deltaTime * 8)

		local currentVelocity = horizontalVelocity:Lerp(targetVelocity, speedBlend)
		state.chassis.AssemblyLinearVelocity = Vector3.new(
			currentVelocity.X,
			state.chassis.AssemblyLinearVelocity.Y,
			currentVelocity.Z
		)

		local steeringStrength = config.TurnSpeed * math.clamp(math.abs(state.throttle), 0.25, 1)
		state.chassis.AssemblyAngularVelocity = Vector3.new(
			0,
			-state.steer * steeringStrength,
			0
		)

		if state.vehicleType == "Motorcycle" then
			local lean = -state.steer * 0.18
			state.chassis.AssemblyAngularVelocity = Vector3.new(0, -state.steer * steeringStrength, lean)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	destroyVehicle(player)
	spawnCooldown[player] = nil
	inputCooldown[player] = nil
end)

print("[PakistanLife] VehicleService ready: prototype car and motorcycle enabled.")
