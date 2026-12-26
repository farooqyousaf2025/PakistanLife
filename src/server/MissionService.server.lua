--!strict
-- Server-authoritative delivery mission service for Milestone 1.
--
-- Flow:
-- 1. Client sends "RequestState" or "StartDelivery" through the EconomyUpdate RemoteEvent.
-- 2. Server checks the player's profile, active mission and cooldown.
-- 3. Server runs the delivery timer and credits PKR 500 only when it finishes.
-- 4. Client receives a read-only state snapshot for the HUD.
--
-- Clients never send cash amounts, rewards or completion claims.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

-- Safe to call from every server service; PlayerDataService only starts once.
PlayerDataService:Start()

local remotesFolder = ReplicatedStorage:WaitForChild(GameConfig.Remotes.FolderName)
local economyUpdate = remotesFolder:WaitForChild(GameConfig.Remotes.EconomyUpdate) :: RemoteEvent

local deliveryConfig = GameConfig.Missions.Delivery
local STATE_REQUEST_COOLDOWN_SECONDS = 0.25
local START_REQUEST_COOLDOWN_SECONDS = 0.25
local PROFILE_WAIT_SECONDS = 15

type ActiveMission = {
	startedAt: number,
	duration: number,
}

type DeliveryStatus = "idle" | "active" | "cooldown" | "loading" | "unavailable"

type MissionState = {
	type: "State",
	ready: boolean,
	cash: number,
	currency: string,
	missionsCompleted: number,
	delivery: {
		status: DeliveryStatus,
		remaining: number,
		duration: number,
		cooldown: number,
		reward: number,
	},
}

local activeMissions: { [Player]: ActiveMission } = {}
local lastStateRequestAt: { [Player]: number } = {}
local lastStartRequestAt: { [Player]: number } = {}

local function buildState(player: Player): MissionState
	local snapshot = PlayerDataService:GetSnapshot(player)

	if snapshot == nil then
		local loadingStatus: DeliveryStatus = if PlayerDataService:IsProfileLoading(player) then "loading" else "unavailable"
		return {
			type = "State",
			ready = false,
			cash = 0,
			currency = GameConfig.Economy.Currency,
			missionsCompleted = 0,
			delivery = {
				status = loadingStatus,
				remaining = 0,
				duration = deliveryConfig.DurationSeconds,
				cooldown = deliveryConfig.CooldownSeconds,
				reward = deliveryConfig.Reward,
			},
		}
	end

	local mission = activeMissions[player]
	local status: DeliveryStatus
	local remaining: number

	if mission ~= nil then
		status = "active"
		remaining = math.max(0, math.ceil(mission.duration - (os.clock() - mission.startedAt)))
	else
		local cooldownRemaining = snapshot.lastDeliveryCompletedAt + deliveryConfig.CooldownSeconds - os.time()
		if cooldownRemaining > 0 then
			status = "cooldown"
			remaining = cooldownRemaining
		else
			status = "idle"
			remaining = 0
		end
	end

	return {
		type = "State",
		ready = true,
		cash = snapshot.cash,
		currency = GameConfig.Economy.Currency,
		missionsCompleted = snapshot.missionsCompleted,
		delivery = {
			status = status,
			remaining = remaining,
			duration = deliveryConfig.DurationSeconds,
			cooldown = deliveryConfig.CooldownSeconds,
			reward = deliveryConfig.Reward,
		},
	}
end

local function sendStateNow(player: Player)
	if player.Parent ~= Players then
		return
	end

	economyUpdate:FireClient(player, buildState(player))
end

-- Waits briefly for DataStore loading before replying, so a HUD request made right
-- after joining still receives the player's real balance and cooldown.
local function sendStateWhenReady(player: Player)
	task.spawn(function()
		local deadline = os.clock() + PROFILE_WAIT_SECONDS
		while
			player.Parent == Players
			and PlayerDataService:GetSnapshot(player) == nil
			and PlayerDataService:IsProfileLoading(player)
			and os.clock() < deadline
		do
			task.wait(0.1)
		end

		sendStateNow(player)
	end)
end

local function completeDelivery(player: Player, mission: ActiveMission)
	if activeMissions[player] ~= mission then
		return
	end

	-- If the scheduler wakes early, finish waiting so the full server duration passes.
	local unfinishedSeconds = mission.duration - (os.clock() - mission.startedAt)
	if unfinishedSeconds > 0 then
		task.wait(unfinishedSeconds)
	end

	if activeMissions[player] ~= mission then
		return
	end

	activeMissions[player] = nil

	if player.Parent ~= Players then
		return
	end

	local awarded = PlayerDataService:ApplyDeliveryReward(player, deliveryConfig.Reward)
	if not awarded then
		warn(string.format("[PakistanLife] Delivery reward could not be applied for %s.", player.Name))
	end

	sendStateNow(player)
end

local function startDelivery(player: Player)
	if activeMissions[player] ~= nil then
		sendStateNow(player)
		return
	end

	local snapshot = PlayerDataService:GetSnapshot(player)
	if snapshot == nil then
		sendStateWhenReady(player)
		return
	end

	local cooldownRemaining = snapshot.lastDeliveryCompletedAt + deliveryConfig.CooldownSeconds - os.time()
	if cooldownRemaining > 0 then
		sendStateNow(player)
		return
	end

	local mission: ActiveMission = {
		startedAt = os.clock(),
		duration = deliveryConfig.DurationSeconds,
	}
	activeMissions[player] = mission

	sendStateNow(player)
	task.delay(mission.duration, completeDelivery, player, mission)
end

economyUpdate.OnServerEvent:Connect(function(player: Player, action: any)
	-- Validate the request shape. Rate limits are tracked per action so a state refresh
	-- can never cause the player's first "Start Delivery" click to be dropped.
	if typeof(action) ~= "string" then
		return
	end

	local now = os.clock()

	if action == "RequestState" then
		local previousRequest = lastStateRequestAt[player]
		if previousRequest ~= nil and now - previousRequest < STATE_REQUEST_COOLDOWN_SECONDS then
			return
		end
		lastStateRequestAt[player] = now
		sendStateWhenReady(player)
	elseif action == "StartDelivery" then
		local previousRequest = lastStartRequestAt[player]
		if previousRequest ~= nil and now - previousRequest < START_REQUEST_COOLDOWN_SECONDS then
			-- Always answer a throttled start attempt so the HUD's pending state clears.
			sendStateNow(player)
			return
		end
		lastStartRequestAt[player] = now
		startDelivery(player)
	end
	-- Unknown actions are ignored on purpose.
end)

Players.PlayerRemoving:Connect(function(player: Player)
	-- Leaving cancels any in-progress delivery without a reward.
	activeMissions[player] = nil
	lastStateRequestAt[player] = nil
	lastStartRequestAt[player] = nil
end)

print(string.format("[PakistanLife] MissionService ready: %s (PKR %d, %ds cooldown).", deliveryConfig.DisplayName, deliveryConfig.Reward, deliveryConfig.CooldownSeconds))
