--!nonstrict
-- Pakistan Life HUD (client).
--
-- The HUD only displays server-provided state and sends two request actions:
-- "RequestState" and "StartDelivery". It never calculates or grants rewards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local localPlayer = Players.LocalPlayer

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local remotesFolder = ReplicatedStorage:WaitForChild(GameConfig.Remotes.FolderName)
local economyUpdate = remotesFolder:WaitForChild(GameConfig.Remotes.EconomyUpdate) :: RemoteEvent

local screenGui = script.Parent
assert(screenGui:IsA("ScreenGui"), "HUD must be placed inside the MainHUD ScreenGui.")

-- Keep the same HUD for the whole session instead of rebuilding it after every respawn.
screenGui.ResetOnSpawn = false
screenGui.DisplayOrder = 10
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local COLORS = {
	Panel = Color3.fromRGB(13, 24, 19),
	PanelStroke = Color3.fromRGB(49, 82, 63),
	Green = Color3.fromRGB(34, 197, 94),
	GreenDark = Color3.fromRGB(22, 163, 74),
	ButtonDisabled = Color3.fromRGB(43, 61, 51),
	Gold = Color3.fromRGB(255, 209, 102),
	White = Color3.fromRGB(244, 248, 245),
	Muted = Color3.fromRGB(166, 184, 174),
	Divider = Color3.fromRGB(43, 66, 52),
	Warning = Color3.fromRGB(251, 146, 60),
}

-- Remove an older panel if this script is ever restarted while the ScreenGui persists.
local oldPanel = screenGui:FindFirstChild("Panel")
if oldPanel then
	oldPanel:Destroy()
end

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -16, 0, 16)
panel.Size = UDim2.fromOffset(300, 220)
panel.BackgroundColor3 = COLORS.Panel
panel.BackgroundTransparency = 0.05
panel.BorderSizePixel = 0
panel.ClipsDescendants = true
panel.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = COLORS.PanelStroke
stroke.Thickness = 1
stroke.Transparency = 0.25
stroke.Parent = panel

local panelScale = Instance.new("UIScale")
panelScale.Parent = panel

local accent = Instance.new("Frame")
accent.Name = "Accent"
accent.Size = UDim2.new(1, 0, 0, 5)
accent.BackgroundColor3 = COLORS.Green
accent.BorderSizePixel = 0
accent.Parent = panel

local function createLabel(
	name: string,
	text: string,
	position: UDim2,
	size: UDim2,
	textSize: number,
	color: Color3,
	font: Enum.Font
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Text = text
	label.TextColor3 = color
	label.Font = font
	label.TextSize = textSize
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = panel
	return label
end

createLabel(
	"Brand",
	"PAKISTAN LIFE",
	UDim2.fromOffset(16, 16),
	UDim2.new(1, -32, 0, 16),
	13,
	COLORS.Muted,
	Enum.Font.GothamBold
)

local balanceLabel = createLabel(
	"Balance",
	string.format("%s --", GameConfig.Economy.Currency),
	UDim2.fromOffset(16, 34),
	UDim2.new(1, -32, 0, 36),
	28,
	COLORS.Gold,
	Enum.Font.GothamBlack
)

local divider = Instance.new("Frame")
divider.Name = "Divider"
divider.Position = UDim2.fromOffset(16, 78)
divider.Size = UDim2.new(1, -32, 0, 1)
divider.BackgroundColor3 = COLORS.Divider
divider.BorderSizePixel = 0
divider.Parent = panel

createLabel(
	"DeliveryTitle",
	GameConfig.Missions.Delivery.DisplayName,
	UDim2.fromOffset(16, 90),
	UDim2.new(1, -32, 0, 18),
	14,
	COLORS.White,
	Enum.Font.GothamBold
)

local statusLabel = createLabel(
	"Status",
	"Connecting to server...",
	UDim2.fromOffset(16, 112),
	UDim2.new(1, -32, 0, 18),
	13,
	COLORS.Muted,
	Enum.Font.GothamMedium
)

local timerLabel = createLabel(
	"Timer",
	"",
	UDim2.fromOffset(16, 132),
	UDim2.new(1, -32, 0, 18),
	13,
	COLORS.Muted,
	Enum.Font.GothamMedium
)

local actionButton = Instance.new("TextButton")
actionButton.Name = "ActionButton"
actionButton.Position = UDim2.fromOffset(16, 160)
actionButton.Size = UDim2.new(1, -32, 0, 44)
actionButton.BackgroundColor3 = COLORS.ButtonDisabled
actionButton.BorderSizePixel = 0
actionButton.AutoButtonColor = false
actionButton.Text = "Please wait"
actionButton.TextColor3 = COLORS.Muted
actionButton.Font = Enum.Font.GothamBold
actionButton.TextSize = 16
actionButton.Parent = panel

local buttonCorner = Instance.new("UICorner")
buttonCorner.CornerRadius = UDim.new(0, 9)
buttonCorner.Parent = actionButton

-- Scale the card down slightly on narrow phones so it always fits on screen.
local function updateScale()
	local viewportWidth = screenGui.AbsoluteSize.X
	if viewportWidth > 0 then
		panelScale.Scale = math.clamp(viewportWidth / 360, 0.82, 1)
	end
end
updateScale()
screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale)

local function formatNumber(value: number): string
	local rounded = math.max(0, math.floor(value))
	local formatted = tostring(rounded)
	while true do
		local updated, replacements = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = updated
		if replacements == 0 then
			break
		end
	end
	return formatted
end

local function formatTime(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", math.floor(total / 60), total % 60)
end

-- Latest server snapshot plus the local clock reading when it arrived.
local state = {
	ready = false,
	cash = 0,
	currency = GameConfig.Economy.Currency,
	status = "loading",
	remaining = 0,
	reward = GameConfig.Missions.Delivery.Reward,
	syncedAt = os.clock(),
}

local requestPending = false
local lastRenderKey = ""

local function getDisplayState(): (string, number)
	local elapsed = os.clock() - state.syncedAt
	local remaining = math.max(0, math.ceil(state.remaining - elapsed))
	local status = state.status

	-- Cooldown expiry is safe to show locally; the server still validates StartDelivery.
	if status == "cooldown" and remaining <= 0 then
		status = "idle"
	end

	return status, remaining
end

local function render(force: boolean)
	local displayStatus, remaining = getDisplayState()

	local renderKey = table.concat({
		tostring(state.ready),
		tostring(state.cash),
		state.currency,
		displayStatus,
		tostring(remaining),
		tostring(state.reward),
		tostring(requestPending),
	}, "|")

	if not force and renderKey == lastRenderKey then
		return
	end
	lastRenderKey = renderKey

	local statusText: string
	local statusColor: Color3 = COLORS.Muted
	local timerText = ""
	local buttonText = "Please wait"
	local buttonEnabled = false

	if not state.ready then
		if displayStatus == "loading" then
			statusText = "Loading player data..."
			buttonText = "Please wait"
		else
			statusText = "Account data unavailable"
			statusColor = COLORS.Warning
			timerText = "Check DataStore access or rejoin."
			buttonText = "Unavailable"
		end

		balanceLabel.Text = string.format("%s --", state.currency)
	elseif displayStatus == "active" then
		statusText = if requestPending then "Starting delivery..." else "Delivery in progress"
		statusColor = COLORS.Gold
		timerText = if remaining > 0 then string.format("Arriving in %s", formatTime(remaining)) else "Finalizing delivery..."
		buttonText = if requestPending then "Starting..." else "Delivering..."
	elseif displayStatus == "cooldown" then
		statusText = "Delivery complete! Cooldown active"
		statusColor = COLORS.Green
		timerText = string.format("Next delivery in %s", formatTime(remaining))
		buttonText = "Cooldown"
	else
		-- idle
		statusText = if requestPending then "Starting delivery..." else "Ready for a delivery"
		statusColor = if requestPending then COLORS.Gold else COLORS.Green
		timerText = string.format("Earn %s %s", state.currency, formatNumber(state.reward))
		buttonText = if requestPending then "Starting..." else "Start Delivery"
		buttonEnabled = not requestPending
		balanceLabel.Text = string.format("%s %s", state.currency, formatNumber(state.cash))
	end

	if state.ready and displayStatus ~= "idle" then
		balanceLabel.Text = string.format("%s %s", state.currency, formatNumber(state.cash))
	end

	statusLabel.Text = statusText
	statusLabel.TextColor3 = statusColor
	timerLabel.Text = timerText

	actionButton.Text = buttonText
	actionButton.Active = buttonEnabled
	actionButton.Selectable = buttonEnabled
	actionButton.AutoButtonColor = buttonEnabled
	actionButton.BackgroundColor3 = if buttonEnabled then COLORS.GreenDark else COLORS.ButtonDisabled
	actionButton.TextColor3 = if buttonEnabled then COLORS.White else COLORS.Muted
end

local function requestState()
	economyUpdate:FireServer("RequestState")
end

economyUpdate.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" or payload.type ~= "State" then
		return
	end

	local delivery = payload.delivery
	if type(delivery) ~= "table" then
		return
	end

	local status = delivery.status
	local validStatus = status == "idle" or status == "active" or status == "cooldown" or status == "loading" or status == "unavailable"
	if not validStatus then
		return
	end

	requestPending = false
	state.ready = payload.ready == true
	state.cash = if type(payload.cash) == "number" then math.max(0, payload.cash) else 0
	state.currency = if type(payload.currency) == "string" then payload.currency else GameConfig.Economy.Currency
	state.status = status
	state.remaining = if type(delivery.remaining) == "number" then math.max(0, delivery.remaining) else 0
	state.reward = if type(delivery.reward) == "number" then math.max(0, delivery.reward) else GameConfig.Missions.Delivery.Reward
	state.syncedAt = os.clock()

	render(true)
end)

actionButton.Activated:Connect(function()
	if requestPending or not state.ready then
		return
	end

	local displayStatus = getDisplayState()
	if displayStatus ~= "idle" then
		return
	end

	-- Disable immediately to prevent double clicks; the server remains the source of truth.
	requestPending = true
	economyUpdate:FireServer("StartDelivery")
	render(true)

	-- If a reply is lost, unlock and resync instead of leaving the button stuck.
	task.delay(3, function()
		if requestPending then
			requestPending = false
			requestState()
			render(true)
		end
	end)
end)

-- Initial handshake, plus retries while the server profile is still loading.
requestState()

task.spawn(function()
	while true do
		task.wait(3)
		if not state.ready then
			requestState()
		end
	end
end)

local function onCharacterSpawned()
	task.wait(0.5)
	requestState()
end

if localPlayer.Character ~= nil then
	task.spawn(onCharacterSpawned)
end
localPlayer.CharacterAdded:Connect(function()
	task.spawn(onCharacterSpawned)
end)

RunService.Heartbeat:Connect(function()
	render(false)
end)

render(true)
