--!nonstrict
-- Pakistan Life HUD (client).
--
-- Displays server-authoritative state only:
-- - Cash comes from leaderstats.PKR, which PlayerDataService creates and updates on the server.
-- - City comes from shared GameConfig.
-- - Delivery messages are read-only notifications sent by MissionService; the delivery
--   itself is started at the physical terminal with a ProximityPrompt.
-- The HUD never requests money and never calculates or grants rewards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local localPlayer = Players.LocalPlayer

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local remotesFolder = ReplicatedStorage:WaitForChild(GameConfig.Remotes.FolderName)
local economyUpdate = remotesFolder:WaitForChild(GameConfig.Remotes.EconomyUpdate) :: RemoteEvent

local screenGui = script.Parent
assert(screenGui:IsA("ScreenGui"), "HUD must be placed inside the MainHUD ScreenGui.")

-- Keep the same HUD for the whole session instead of rebuilding it after every respawn.
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.DisplayOrder = 10
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- Roblox's default player list sits in the top-right corner and covers this card. The HUD
-- is the PKR display for Milestone 1; a custom multiplayer scoreboard can replace it later.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

local COLORS = {
	Panel = Color3.fromRGB(13, 24, 19),
	PanelStroke = Color3.fromRGB(49, 82, 63),
	Green = Color3.fromRGB(34, 197, 94),
	Gold = Color3.fromRGB(255, 209, 102),
	White = Color3.fromRGB(244, 248, 245),
	Muted = Color3.fromRGB(166, 184, 174),
	Divider = Color3.fromRGB(43, 66, 52),
	Warning = Color3.fromRGB(251, 146, 60),
}

local currency = GameConfig.Currency
local cityName = string.upper(GameConfig.StartingCity) .. " | PAKISTAN"
local deliveryReward = GameConfig.Missions.Delivery.Reward

-- Remove an older panel if this script is ever restarted while the ScreenGui persists.
local oldPanel = screenGui:FindFirstChild("Panel")
if oldPanel then
	oldPanel:Destroy()
end

-- Top-right placement keeps the card clear of Roblox's built-in leaderboard/player list.
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -16, 0, 16)
panel.Size = UDim2.fromOffset(300, 156)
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
	UDim2.fromOffset(16, 14),
	UDim2.new(1, -32, 0, 14),
	12,
	COLORS.Muted,
	Enum.Font.GothamBold
)

local balanceLabel = createLabel(
	"CashDisplay",
	string.format("%s --", currency),
	UDim2.fromOffset(16, 28),
	UDim2.new(1, -32, 0, 38),
	30,
	COLORS.Gold,
	Enum.Font.GothamBlack
)

createLabel(
	"CityDisplay",
	cityName,
	UDim2.fromOffset(16, 68),
	UDim2.new(1, -32, 0, 20),
	14,
	COLORS.White,
	Enum.Font.GothamBold
)

local divider = Instance.new("Frame")
divider.Name = "Divider"
divider.Position = UDim2.fromOffset(16, 96)
divider.Size = UDim2.new(1, -32, 0, 1)
divider.BackgroundColor3 = COLORS.Divider
divider.BorderSizePixel = 0
divider.Parent = panel

local statusLabel = createLabel(
	"Status",
	"Loading player data...",
	UDim2.fromOffset(16, 104),
	UDim2.new(1, -32, 0, 40),
	13,
	COLORS.Muted,
	Enum.Font.GothamMedium
)
statusLabel.TextWrapped = true
statusLabel.TextYAlignment = Enum.TextYAlignment.Top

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

local cashBound = false
local loadFailed = false
local messageToken = 0

local function showDefaultStatus()
	if cashBound then
		statusLabel.Text = string.format(
			"Delivery office ready: earn %s %s.",
			currency,
			formatNumber(deliveryReward)
		)
		statusLabel.TextColor3 = COLORS.Muted
	elseif loadFailed then
		statusLabel.Text = "Account data unavailable. Rejoin or check DataStore access."
		statusLabel.TextColor3 = COLORS.Warning
	else
		statusLabel.Text = "Loading player data..."
		statusLabel.TextColor3 = COLORS.Muted
	end
end

-- Shows a temporary message unless a newer message has replaced it in the meantime.
local function showMessage(text: string, color: Color3, duration: number?)
	messageToken += 1
	local token = messageToken

	statusLabel.Text = text
	statusLabel.TextColor3 = color

	if duration then
		task.delay(duration, function()
			if token == messageToken then
				showDefaultStatus()
			end
		end)
	end
end

-- Cash is read only from the server-created leaderstats value; the client never edits it.
local function bindCash()
	local leaderstats = localPlayer:WaitForChild("leaderstats", 20)
	if not leaderstats then
		loadFailed = true
		showDefaultStatus()
		return
	end

	local cashValue = leaderstats:WaitForChild("PKR", 15)
	if not cashValue or not cashValue:IsA("IntValue") then
		loadFailed = true
		showDefaultStatus()
		return
	end

	local function update()
		balanceLabel.Text = string.format("%s %s", currency, formatNumber(cashValue.Value))
	end

	update()
	cashBound = true
	loadFailed = false
	showDefaultStatus()

	cashValue:GetPropertyChangedSignal("Value"):Connect(update)
end

task.spawn(bindCash)

-- MissionService sends read-only notifications; payload values are display data only.
economyUpdate.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end

	if payload.type == "DeliveryCompleted" then
		local reward = if type(payload.reward) == "number" and payload.reward >= 0
			then math.floor(payload.reward)
			else deliveryReward
		showMessage(
			string.format("Delivery complete! +%s %s", currency, formatNumber(reward)),
			COLORS.Green,
			4
		)
	elseif payload.type == "DeliveryCooldown" then
		local remaining = if type(payload.remaining) == "number" and payload.remaining > 0
			then math.ceil(payload.remaining)
			else 0
		showMessage(
			string.format("Delivery cooldown: %ds remaining.", remaining),
			COLORS.Warning,
			3
		)
	end
end)

screenGui.Destroying:Connect(function()
	messageToken += 1
end)
