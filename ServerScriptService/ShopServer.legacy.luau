--!strict
-- ShopServer
-- Wires Stage 1 Meltdown Scoops services, prompts, and rate limiting.
-- Container: ServerScriptService

----- Services -----
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

----- Dependencies -----
local ShopConfig = require(ReplicatedStorage:WaitForChild("ShopConfig"))
local TeamMoneyService = require(ServerScriptService:WaitForChild("TeamMoneyService"))
local HeldScoopService = require(ServerScriptService:WaitForChild("HeldScoopService"))
local CustomerService = require(ServerScriptService:WaitForChild("CustomerService"))
local DayService = require(ServerScriptService:WaitForChild("DayService"))
local PuddleService = require(ServerScriptService:WaitForChild("PuddleService"))
local ProgressionService = require(ServerScriptService:WaitForChild("ProgressionService"))
local ChallengeService = require(ServerScriptService:WaitForChild("ChallengeService"))

----- Variables -----
local lastPromptTime: { [Player]: number } = {}
local lastTryAgainTime: { [Player]: number } = {}
local lastUpgradeTime: { [Player]: number } = {}
local messageSequence: { [Player]: number } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}

----- Private Functions -----
local function isRateLimited(player: Player): boolean
	local now = os.clock()
	local previous = lastPromptTime[player]
	if previous and (now - previous) < ShopConfig.PROMPT_COOLDOWN then
		return true
	end
	lastPromptTime[player] = now
	return false
end

local function setPlayerMessage(player: Player, message: string)
	local seq = (messageSequence[player] or 0) + 1
	messageSequence[player] = seq
	player:SetAttribute("ShopMessage", message)
	player:SetAttribute("ShopMessageSeq", seq)
end

local function onServeTriggered(player: Player)
	if DayService.isGameOver() or isRateLimited(player) then
		return
	end

	local expectedFlavorId = CustomerService.getCurrentOrder()
	if not expectedFlavorId then
		return
	end

	local heldFlavorId = HeldScoopService.getScoop(player)
	if not heldFlavorId then
		setPlayerMessage(player, "Scoop a flavor first!")
		return
	end

	if heldFlavorId ~= expectedFlavorId then
		local wanted = ShopConfig.getFlavorById(expectedFlavorId)
		local wantedName = if wanted then wanted.displayName else expectedFlavorId
		setPlayerMessage(player, "Wrong flavor! Wants " .. wantedName)
		return
	end

	-- Server decides the reward amount, respawn delay, and XP from ShopConfig/ChallengeService
	local reward = ChallengeService.getOrderReward()
	local respawnDelay = ChallengeService.getCustomerRespawnDelay()
	HeldScoopService.clearScoop(player)
	TeamMoneyService.addMoney(reward)
	CustomerService.completeOrder(respawnDelay)
	local awarded, leveledUp, newLevel = ProgressionService.awardOrderXp(player)
	if awarded and leveledUp then
		setPlayerMessage(player, "+$" .. tostring(reward) .. "! Level " .. tostring(newLevel) .. " (+1 pt)!")
	elseif awarded then
		setPlayerMessage(player, "+$" .. tostring(reward) .. "  +" .. tostring(ShopConfig.XP_PER_ORDER) .. " XP")
	else
		setPlayerMessage(player, "+$" .. tostring(reward) .. "!")
	end
end

local function connectTubPrompts()
	local shop = Workspace:WaitForChild("IceCreamShop", 10)
	if not shop then
		warn("[ShopServer] IceCreamShop not found in Workspace")
		return
	end

	local tubs = shop:WaitForChild("Tubs", 10)
	if not tubs then
		warn("[ShopServer] Tubs folder not found inside IceCreamShop")
		return
	end

	for _, descendant in tubs:GetDescendants() do
		if descendant:IsA("ProximityPrompt") then
			local parent = descendant.Parent
			local flavorIdAttr = if parent then parent:GetAttribute("FlavorId") else nil
			if typeof(flavorIdAttr) == "string" and ShopConfig.getFlavorById(flavorIdAttr) then
				descendant.Triggered:Connect(function(player: Player)
					if DayService.isGameOver() or isRateLimited(player) then
						return
					end
					local meltBonus = ProgressionService.getMeltBonusSeconds(player)
					local meltMultiplier = ChallengeService.getMeltTimeMultiplier()
					local success = HeldScoopService.setScoop(player, flavorIdAttr, meltBonus, meltMultiplier)
					if success then
						local flavor = ShopConfig.getFlavorById(flavorIdAttr)
						local name = if flavor then flavor.displayName else flavorIdAttr
						setPlayerMessage(player, "Scooped " .. name)
					end
				end)
			else
				warn("[ShopServer] Tub prompt missing valid FlavorId attribute:", descendant:GetFullName())
			end
		end
	end
end

local function clearAllHeldScoops()
	for _, player in Players:GetPlayers() do
		HeldScoopService.clearScoop(player)
	end
end

local function onScoopMelted(player: Player)
	setPlayerMessage(player, "Your scoop melted!")
end

local function onPlayerSlipped(player: Player)
	HeldScoopService.clearScoop(player)
	setPlayerMessage(player, "Slipped! Dropped scoop!")
end

local function onPuddleMopped(player: Player)
	setPlayerMessage(player, "Mopped puddle!")
end

local function onGameOver()
	clearAllHeldScoops()
	PuddleService.clearAllPuddles()
	ChallengeService.clearChallenge()
end

local function onDayReset()
	PuddleService.clearAllPuddles()
	ChallengeService.clearChallenge()
	for _, player in Players:GetPlayers() do
		HeldScoopService.clearScoop(player)
		setPlayerMessage(player, "Restarted at Day 1")
	end
	CustomerService.spawnCustomer()
end

local function onDayStarted(dayNumber: number)
	ChallengeService.selectChallengeForDay(dayNumber)
end

local function connectPlayerRespawn(player: Player)
	local existing = characterConnections[player]
	if existing then
		existing:Disconnect()
	end
	characterConnections[player] = player.CharacterAdded:Connect(function()
		HeldScoopService.clearScoop(player)
	end)
end

local function setupTryAgainRemote()
	local existing = ReplicatedStorage:FindFirstChild(ShopConfig.TRY_AGAIN_REMOTE_NAME)
	local remote: RemoteEvent
	if existing and existing:IsA("RemoteEvent") then
		remote = existing
	else
		remote = Instance.new("RemoteEvent")
		remote.Name = ShopConfig.TRY_AGAIN_REMOTE_NAME
		remote.Parent = ReplicatedStorage
	end

	remote.OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		local previous = lastTryAgainTime[player]
		if previous and (now - previous) < ShopConfig.TRY_AGAIN_COOLDOWN then
			return
		end
		lastTryAgainTime[player] = now

		if not DayService.isGameOver() then
			return
		end

		DayService.requestTryAgain()
	end)
end

local function setupUpgradeRemote()
	local existing = ReplicatedStorage:FindFirstChild(ShopConfig.UPGRADE_REMOTE_NAME)
	local remote: RemoteEvent
	if existing and existing:IsA("RemoteEvent") then
		remote = existing
	else
		remote = Instance.new("RemoteEvent")
		remote.Name = ShopConfig.UPGRADE_REMOTE_NAME
		remote.Parent = ReplicatedStorage
	end

	remote.OnServerEvent:Connect(function(player: Player, upgradeId: unknown)
		local now = os.clock()
		local previous = lastUpgradeTime[player]
		if previous and (now - previous) < ShopConfig.UPGRADE_COOLDOWN then
			return
		end
		lastUpgradeTime[player] = now

		if typeof(upgradeId) ~= "string" then
			return
		end

		local success, feedback = ProgressionService.purchaseUpgrade(player, upgradeId)
		if success or feedback ~= "" then
			setPlayerMessage(player, feedback)
		end
	end)
end

local function onPlayerJoined(player: Player)
	connectPlayerRespawn(player)
	task.spawn(ProgressionService.loadPlayer, player)
end

----- Initialization -----
TeamMoneyService.init()
ProgressionService.init()
ChallengeService.init()
HeldScoopService.setMeltedHandler(onScoopMelted)
CustomerService.setServeHandler(onServeTriggered)
DayService.setGameOverHandler(onGameOver)
DayService.setResetHandler(onDayReset)
DayService.setDayStartedHandler(onDayStarted)
PuddleService.setSlipHandler(onPlayerSlipped)
PuddleService.setMoppedHandler(onPuddleMopped)
setupTryAgainRemote()
setupUpgradeRemote()
connectTubPrompts()
CustomerService.spawnCustomer()
DayService.start()
PuddleService.start(function()
	return DayService.isGameOver()
end)

Players.PlayerAdded:Connect(onPlayerJoined)
for _, player in Players:GetPlayers() do
	onPlayerJoined(player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	local charConn = characterConnections[player]
	if charConn then
		charConn:Disconnect()
		characterConnections[player] = nil
	end
	lastPromptTime[player] = nil
	lastTryAgainTime[player] = nil
	lastUpgradeTime[player] = nil
	messageSequence[player] = nil
	HeldScoopService.cleanupPlayer(player)
	PuddleService.cleanupPlayer(player)
	ProgressionService.unloadPlayer(player)
end)
