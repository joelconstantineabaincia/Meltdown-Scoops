--!strict
-- HeldScoopService
-- Tracks each player's currently held single scoop flavor on the server.
-- Container: ServerScriptService

----- Services -----
local ReplicatedStorage = game:GetService("ReplicatedStorage")

----- Dependencies -----
local ShopConfig = require(ReplicatedStorage:WaitForChild("ShopConfig"))

----- Constants -----
local SCOOP_PART_NAME = "HeldScoopVisual"
local SCOOP_BASE_SIZE = 1.1
local SCOOP_MIN_SIZE = 0.2
local MELT_UPDATE_INTERVAL = 0.1

----- Types -----
export type MeltedCallback = (player: Player) -> ()

----- Variables -----
local heldByPlayer: { [Player]: ShopConfig.FlavorId } = {}
local meltThreads: { [Player]: thread } = {}
local meltTokens: { [Player]: number } = {}
local onMeltedHandler: MeltedCallback? = nil

----- Private Functions -----
local function cancelMeltTimer(player: Player)
	local thread = meltThreads[player]
	if thread then
		meltThreads[player] = nil
		if coroutine.running() ~= thread then
			task.cancel(thread)
		end
	end
end

local function removeScoopVisual(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local existing = character:FindFirstChild(SCOOP_PART_NAME)
	if existing then
		existing:Destroy()
	end
end

local function updateScoopVisualScale(player: Player, ratio: number)
	local character = player.Character
	if not character then
		return
	end
	local scoop = character:FindFirstChild(SCOOP_PART_NAME)
	if scoop and scoop:IsA("BasePart") then
		local clamped = math.clamp(ratio, 0, 1)
		local diameter = SCOOP_MIN_SIZE + (SCOOP_BASE_SIZE - SCOOP_MIN_SIZE) * clamped
		scoop.Size = Vector3.new(diameter, diameter, diameter)
	end
end

local function attachScoopVisual(player: Player, flavor: ShopConfig.FlavorDefinition)
	removeScoopVisual(player)
	local character = player.Character
	if not character then
		return
	end

	local hand = character:FindFirstChild("RightHand")
		or character:FindFirstChild("Right Arm")
		or character:FindFirstChild("HumanoidRootPart")
	if not hand or not hand:IsA("BasePart") then
		return
	end

	local scoop = Instance.new("Part")
	scoop.Name = SCOOP_PART_NAME
	scoop.Shape = Enum.PartType.Ball
	scoop.Size = Vector3.new(SCOOP_BASE_SIZE, SCOOP_BASE_SIZE, SCOOP_BASE_SIZE)
	scoop.Color = flavor.color
	scoop.Material = Enum.Material.SmoothPlastic
	scoop.CanCollide = false
	scoop.Massless = true
	scoop.CFrame = hand.CFrame * CFrame.new(0, 0.35, -0.6)
	scoop.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = scoop
	weld.Parent = scoop
end

----- Module -----
local HeldScoopService = {}

function HeldScoopService.setMeltedHandler(handler: MeltedCallback)
	onMeltedHandler = handler
end

function HeldScoopService.setScoop(
	player: Player,
	flavorId: string,
	extraDurationSeconds: number?,
	durationMultiplier: number?
): boolean
	local flavor = ShopConfig.getFlavorById(flavorId)
	if not flavor then
		warn("[HeldScoopService] Unknown flavorId:", flavorId)
		return false
	end

	cancelMeltTimer(player)

	local token = (meltTokens[player] or 0) + 1
	meltTokens[player] = token

	local bonus = 0
	if typeof(extraDurationSeconds) == "number"
		and extraDurationSeconds == extraDurationSeconds
		and extraDurationSeconds > 0
		and extraDurationSeconds < math.huge
	then
		bonus = extraDurationSeconds
	end

	local multiplier = 1
	if typeof(durationMultiplier) == "number"
		and durationMultiplier == durationMultiplier
		and durationMultiplier > 0
		and durationMultiplier < math.huge
	then
		multiplier = math.clamp(durationMultiplier, 0.1, 10)
	end

	local duration = (ShopConfig.SCOOP_MELT_DURATION_SECONDS + bonus) * multiplier
	heldByPlayer[player] = flavor.id
	player:SetAttribute("HeldFlavor", flavor.id)
	player:SetAttribute("MeltDuration", duration)
	player:SetAttribute("MeltTimeLeft", duration)
	attachScoopVisual(player, flavor)

	local endTime = os.clock() + duration
	meltThreads[player] = task.spawn(function()
		while true do
			task.wait(MELT_UPDATE_INTERVAL)
			if meltTokens[player] ~= token then
				return
			end

			local remaining = math.max(0, endTime - os.clock())
			local ratio = if duration > 0 then remaining / duration else 0
			player:SetAttribute("MeltTimeLeft", remaining)
			updateScoopVisualScale(player, ratio)

			if remaining <= 0 then
				meltThreads[player] = nil
				heldByPlayer[player] = nil
				player:SetAttribute("HeldFlavor", "")
				player:SetAttribute("MeltTimeLeft", 0)
				removeScoopVisual(player)
				if onMeltedHandler then
					onMeltedHandler(player)
				end
				return
			end
		end
	end)

	return true
end

function HeldScoopService.getScoop(player: Player): ShopConfig.FlavorId?
	return heldByPlayer[player]
end

function HeldScoopService.clearScoop(player: Player)
	meltTokens[player] = (meltTokens[player] or 0) + 1
	cancelMeltTimer(player)
	heldByPlayer[player] = nil
	player:SetAttribute("HeldFlavor", "")
	player:SetAttribute("MeltTimeLeft", 0)
	removeScoopVisual(player)
end

function HeldScoopService.cleanupPlayer(player: Player)
	meltTokens[player] = (meltTokens[player] or 0) + 1
	cancelMeltTimer(player)
	heldByPlayer[player] = nil
	meltTokens[player] = nil
	removeScoopVisual(player)
end

return HeldScoopService
