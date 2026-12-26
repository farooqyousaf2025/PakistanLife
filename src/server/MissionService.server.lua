--!strict
-- Lahore delivery mission service (Milestone 1).
--
-- Flow:
-- 1. MissionService creates (or updates) a green delivery office terminal with a
--    ProximityPrompt inside Workspace.World.MissionPoints. The prompt works with keyboard
--    and touch controls.
-- 2. When a player activates the prompt, the server validates character distance, profile
--    presence and the persisted 30-second cooldown.
-- 3. The server credits PKR 500 through PlayerDataService and sends a read-only HUD message.
--
-- Clients cannot request money: EconomyUpdate is only fired from server to client here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

-- Safe to call from every server service; PlayerDataService only starts once.
PlayerDataService:Start()

local remotesFolder = ReplicatedStorage:WaitForChild(GameConfig.Remotes.FolderName)
local economyUpdate = remotesFolder:WaitForChild(GameConfig.Remotes.EconomyUpdate) :: RemoteEvent

local deliveryConfig = GameConfig.Missions.Delivery
local DISTANCE_TOLERANCE = 4

-- Main.server creates World when missing; if an existing Studio World is present this
-- returns immediately. The timeout prevents an infinite yield if World is unavailable.
local world = Workspace:WaitForChild("World", 15)
if world == nil then
	warn("[PakistanLife] MissionService could not find Workspace.World; delivery terminal was not created.")
	return
end

local existingMissionFolder = world:FindFirstChild("MissionPoints")
local missionFolder: Instance

if existingMissionFolder == nil then
	local folder = Instance.new("Folder")
	folder.Name = "MissionPoints"
	folder.Parent = world
	missionFolder = folder
elseif existingMissionFolder:IsA("Folder") then
	missionFolder = existingMissionFolder
else
	warn("[PakistanLife] Workspace.World.MissionPoints exists but is not a Folder; delivery terminal was not created.")
	return
end

-- Reuse the terminal if it already exists, and always apply the current GameConfig values.
local existingTerminal = missionFolder:FindFirstChild(deliveryConfig.TerminalName)
if existingTerminal ~= nil and not existingTerminal:IsA("BasePart") then
	existingTerminal:Destroy()
	existingTerminal = nil
end

local terminal: BasePart
if existingTerminal ~= nil then
	terminal = existingTerminal :: BasePart
else
	local part = Instance.new("Part")
	part.Name = deliveryConfig.TerminalName
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = missionFolder
	terminal = part
end

terminal.Anchored = true
terminal.Size = deliveryConfig.TerminalSize
terminal.Position = deliveryConfig.TerminalPosition
terminal.Color = Color3.fromRGB(30, 150, 100)
terminal.Material = Enum.Material.SmoothPlastic

local existingPrompt = terminal:FindFirstChildOfClass("ProximityPrompt")
local prompt: ProximityPrompt
if existingPrompt ~= nil then
	prompt = existingPrompt
else
	local newPrompt = Instance.new("ProximityPrompt")
	newPrompt.Parent = terminal
	prompt = newPrompt
end

prompt.ActionText = deliveryConfig.PromptActionText
prompt.ObjectText = deliveryConfig.PromptObjectText
prompt.HoldDuration = deliveryConfig.PromptHoldDuration
prompt.MaxActivationDistance = deliveryConfig.PromptMaxDistance
prompt.Enabled = true

local function isNearTerminal(player: Player): boolean
	local character = player.Character
	if character == nil then
		return false
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end

	-- Defense in depth: ProximityPrompt already checks range on the server, but a
	-- compromised client must not be able to trigger the reward from far away.
	local distance = (root.Position - terminal.Position).Magnitude
	return distance <= deliveryConfig.PromptMaxDistance + DISTANCE_TOLERANCE
end

prompt.Triggered:Connect(function(player: Player)
	if not isNearTerminal(player) then
		warn(string.format("[PakistanLife] Rejected far-away delivery prompt from %s.", player.Name))
		return
	end

	local snapshot = PlayerDataService:GetSnapshot(player)
	if snapshot == nil then
		return
	end

	local remaining = snapshot.LastDeliveryCompletedAt + deliveryConfig.Cooldown - os.time()
	if remaining > 0 then
		economyUpdate:FireClient(player, {
			type = "DeliveryCooldown",
			remaining = remaining,
		})
		return
	end

	local reward = deliveryConfig.Reward
	if PlayerDataService:ApplyDeliveryReward(player, reward) then
		print(string.format("[PakistanLife] %s completed Lahore delivery for PKR %d.", player.Name, reward))
		economyUpdate:FireClient(player, {
			type = "DeliveryCompleted",
			reward = reward,
		})
	else
		warn(string.format("[PakistanLife] Delivery reward could not be applied for %s.", player.Name))
	end
end)

print(
	string.format(
		"[PakistanLife] MissionService ready: %s (PKR %d, %ds cooldown) at the green terminal.",
		deliveryConfig.DisplayName,
		deliveryConfig.Reward,
		deliveryConfig.Cooldown
	)
)
