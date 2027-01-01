--!nonstrict
-- PC and mobile controls for Pakistan Life prototype vehicles.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local remotesFolder = ReplicatedStorage:WaitForChild(GameConfig.Remotes.FolderName)
local vehicleRequest = remotesFolder:WaitForChild(GameConfig.Remotes.VehicleRequest) :: RemoteEvent

local gui = script.Parent

assert(gui:IsA("ScreenGui"), "VehicleControls must be placed inside a ScreenGui.")
gui.ResetOnSpawn = false
gui.DisplayOrder = 11

local panel = Instance.new("Frame")
panel.Name = "VehiclePanel"
panel.AnchorPoint = Vector2.new(0, 1)
panel.Position = UDim2.new(0, 16, 1, -16)
panel.Size = UDim2.fromOffset(230, 110)
panel.BackgroundColor3 = Color3.fromRGB(13, 24, 19)
panel.BackgroundTransparency = 0.05
panel.BorderSizePixel = 0
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = panel

local function createButton(name: string, text: string, position: UDim2, size: UDim2)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = position
	button.Size = size
	button.Text = text
	button.TextSize = 12
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Color3.fromRGB(244, 248, 245)
	button.BackgroundColor3 = Color3.fromRGB(43, 82, 61)
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.Parent = panel

	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 8)
	buttonCorner.Parent = button

	return button
end

local carButton = createButton("SpawnCar", "Spawn Car", UDim2.fromOffset(10, 10), UDim2.fromOffset(102, 34))
local motorcycleButton = createButton(
	"SpawnMotorcycle",
	"Spawn Motorcycle",
	UDim2.fromOffset(118, 10),
	UDim2.fromOffset(102, 34)
)
local despawnButton = createButton("Despawn", "Despawn", UDim2.fromOffset(10, 52), UDim2.fromOffset(210, 30))

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "VehicleStatus"
statusLabel.Position = UDim2.fromOffset(10, 86)
statusLabel.Size = UDim2.fromOffset(210, 18)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = ""
statusLabel.TextColor3 = Color3.fromRGB(166, 184, 174)
statusLabel.TextSize = 11
statusLabel.Font = Enum.Font.GothamMedium
statusLabel.TextWrapped = true
statusLabel.Parent = panel

carButton.Activated:Connect(function()
	vehicleRequest:FireServer({ action = "Spawn", vehicleType = "Car" })
end)

motorcycleButton.Activated:Connect(function()
	vehicleRequest:FireServer({ action = "Spawn", vehicleType = "Motorcycle" })
end)

despawnButton.Activated:Connect(function()
	vehicleRequest:FireServer({ action = "Despawn" })
end)

local forwardHeld = false
local backwardHeld = false
local leftHeld = false
local rightHeld = false
local lastInputSent = 0

local function sendInput()
	local throttle = if forwardHeld then 1 elseif backwardHeld then -1 else 0
	local steer = if rightHeld then 1 elseif leftHeld then -1 else 0
	vehicleRequest:FireServer({
		action = "Input",
		throttle = throttle,
		steer = steer,
	})
end

local function bindInput(name: string, keyCode: Enum.KeyCode, stateUpdater: (boolean) -> ())
	ContextActionService:BindAction(name, function(_actionName: string, inputState: Enum.UserInputState)
		local held = inputState == Enum.UserInputState.Begin
			or inputState == Enum.UserInputState.Change

		stateUpdater(held)
		sendInput()

		return Enum.ContextActionResult.Sink
	end, true, keyCode)
end

bindInput("VehicleForward", Enum.KeyCode.W, function(held: boolean)
	forwardHeld = held
end)
bindInput("VehicleBackward", Enum.KeyCode.S, function(held: boolean)
	backwardHeld = held
end)
bindInput("VehicleLeft", Enum.KeyCode.A, function(held: boolean)
	leftHeld = held
end)
bindInput("VehicleRight", Enum.KeyCode.D, function(held: boolean)
	rightHeld = held
end)

ContextActionService:SetTitle("VehicleForward", "Forward")
ContextActionService:SetTitle("VehicleBackward", "Reverse")
ContextActionService:SetTitle("VehicleLeft", "Left")
ContextActionService:SetTitle("VehicleRight", "Right")

task.spawn(function()
	while gui.Parent ~= nil do
		task.wait(0.1)
		if os.clock() - lastInputSent >= 0.1 then
			lastInputSent = os.clock()
			sendInput()
		end
	end
end)

vehicleRequest.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" or payload.action ~= "Status" then
		return
	end

	statusLabel.Text = if typeof(payload.message) == "string" then payload.message else ""
end)
