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

----- Variables -----
local heldByPlayer: { [Player]: ShopConfig.FlavorId } = {}

----- Private Functions -----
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
	scoop.Size = Vector3.new(1.1, 1.1, 1.1)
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

function HeldScoopService.setScoop(player: Player, flavorId: string): boolean
	local flavor = ShopConfig.getFlavorById(flavorId)
	if not flavor then
		warn("[HeldScoopService] Unknown flavorId:", flavorId)
		return false
	end

	heldByPlayer[player] = flavor.id
	player:SetAttribute("HeldFlavor", flavor.id)
	attachScoopVisual(player, flavor)
	return true
end

function HeldScoopService.getScoop(player: Player): ShopConfig.FlavorId?
	return heldByPlayer[player]
end

function HeldScoopService.clearScoop(player: Player)
	heldByPlayer[player] = nil
	player:SetAttribute("HeldFlavor", "")
	removeScoopVisual(player)
end

function HeldScoopService.cleanupPlayer(player: Player)
	heldByPlayer[player] = nil
	removeScoopVisual(player)
end

return HeldScoopService
