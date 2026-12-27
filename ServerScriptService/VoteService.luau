--!strict
-- VoteService
-- Server-owned team menu vote (Mango vs Ube) after Day 3 bill payment, plus unlocked tub lifecycle.
-- Container: ServerScriptService

----- Services -----
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

----- Dependencies -----
local ShopConfig = require(ReplicatedStorage:WaitForChild("ShopConfig"))

----- Types -----
export type VoteCompleteCallback = (winnerFlavorId: string) -> ()
export type ScoopTriggerCallback = (player: Player, flavorId: string) -> ()

----- Constants -----
local UNLOCKED_TUB_MODEL_NAME = "UnlockedFlavorTub"

----- Variables -----
local voteActive: boolean = false
local voteTimeLeft: number = 0
local voteThread: thread? = nil
local votesByPlayer: { [Player]: string } = {}
local unlockedFlavorId: string? = nil
local unlockedTubModel: Model? = nil
local unlockedPromptConnection: RBXScriptConnection? = nil
local onVoteCompleteHandler: VoteCompleteCallback? = nil
local resultSeq: number = 0
local rng = Random.new()

----- Private Functions -----
local function isUnlockableFlavor(flavorId: string): boolean
	for _, def in ShopConfig.UNLOCKABLE_FLAVORS do
		if def.id == flavorId then
			return true
		end
	end
	return false
end

local function publishVoteCounts()
	local mangoCount = 0
	local ubeCount = 0
	for _, choice in votesByPlayer do
		if choice == "mango" then
			mangoCount += 1
		elseif choice == "ube" then
			ubeCount += 1
		end
	end
	ReplicatedStorage:SetAttribute("VoteMangoCount", mangoCount)
	ReplicatedStorage:SetAttribute("VoteUbeCount", ubeCount)
end

local function clearPlayerVoteAttributes()
	for _, player in Players:GetPlayers() do
		player:SetAttribute("MyVoteFlavor", "")
	end
end

local function publishVoteState()
	ReplicatedStorage:SetAttribute("VoteActive", voteActive)
	ReplicatedStorage:SetAttribute("VoteTimeLeft", math.max(0, math.ceil(voteTimeLeft)))
	publishVoteCounts()
end

local function pickWinner(): string
	local mangoCount = 0
	local ubeCount = 0
	for _, choice in votesByPlayer do
		if choice == "mango" then
			mangoCount += 1
		elseif choice == "ube" then
			ubeCount += 1
		end
	end

	if mangoCount > ubeCount then
		return "mango"
	elseif ubeCount > mangoCount then
		return "ube"
	end

	-- Tie or zero votes: break randomly
	local options = ShopConfig.UNLOCKABLE_FLAVORS
	local chosen = options[rng:NextInteger(1, #options)]
	return chosen.id
end

local function makePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?,
	shape: Enum.PartType?,
	parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.name
	part.Size = props.size
	part.CFrame = props.cframe
	part.Anchored = true
	part.Color = props.color
	part.Material = props.material or Enum.Material.SmoothPlastic
	part.CanCollide = if props.canCollide ~= nil then props.canCollide else false
	if props.shape then
		part.Shape = props.shape
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.parent
	return part
end

----- Module -----
local VoteService = {}

function VoteService.init()
	voteActive = false
	voteTimeLeft = 0
	unlockedFlavorId = nil
	table.clear(votesByPlayer)
	ReplicatedStorage:SetAttribute("VoteActive", false)
	ReplicatedStorage:SetAttribute("VoteTimeLeft", 0)
	ReplicatedStorage:SetAttribute("VoteMangoCount", 0)
	ReplicatedStorage:SetAttribute("VoteUbeCount", 0)
	ReplicatedStorage:SetAttribute("UnlockedFlavorId", "")
	ReplicatedStorage:SetAttribute("VoteResultMessage", "")
	ReplicatedStorage:SetAttribute("VoteResultSeq", 0)
	clearPlayerVoteAttributes()
end

function VoteService.setVoteCompleteHandler(handler: VoteCompleteCallback)
	onVoteCompleteHandler = handler
end

function VoteService.isVoteActive(): boolean
	return voteActive
end

function VoteService.getUnlockedFlavorId(): string?
	return unlockedFlavorId
end

function VoteService.castVote(player: Player, flavorId: string): boolean
	if not voteActive then
		return false
	end
	if typeof(flavorId) ~= "string" or not isUnlockableFlavor(flavorId) then
		return false
	end

	votesByPlayer[player] = flavorId
	player:SetAttribute("MyVoteFlavor", flavorId)
	publishVoteCounts()
	return true
end

function VoteService.startVote()
	if voteActive then
		return
	end

	table.clear(votesByPlayer)
	clearPlayerVoteAttributes()
	voteActive = true
	voteTimeLeft = ShopConfig.VOTE_DURATION_SECONDS
	publishVoteState()

	local endTime = os.clock() + ShopConfig.VOTE_DURATION_SECONDS
	voteThread = task.spawn(function()
		while voteActive do
			task.wait(0.25)
			if not voteActive then
				return
			end

			local remaining = math.max(0, endTime - os.clock())
			local prevWhole = math.ceil(voteTimeLeft)
			voteTimeLeft = remaining
			local currWhole = math.ceil(voteTimeLeft)
			if currWhole ~= prevWhole then
				ReplicatedStorage:SetAttribute("VoteTimeLeft", currWhole)
			end

			if remaining <= 0 then
				local winnerId = pickWinner()
				voteThread = nil
				voteActive = false
				voteTimeLeft = 0
				table.clear(votesByPlayer)
				clearPlayerVoteAttributes()
				unlockedFlavorId = winnerId
				ReplicatedStorage:SetAttribute("UnlockedFlavorId", winnerId)
				publishVoteState()

				local def = ShopConfig.getFlavorById(winnerId)
				local displayName = if def then def.displayName else winnerId
				resultSeq += 1
				ReplicatedStorage:SetAttribute("VoteResultMessage", displayName .. " won the vote!")
				ReplicatedStorage:SetAttribute("VoteResultSeq", resultSeq)

				if onVoteCompleteHandler then
					onVoteCompleteHandler(winnerId)
				end
				return
			end
		end
	end)
end

function VoteService.cancelVote()
	if voteThread then
		local thread = voteThread
		voteThread = nil
		if coroutine.running() ~= thread then
			task.cancel(thread)
		end
	end
	voteActive = false
	voteTimeLeft = 0
	table.clear(votesByPlayer)
	clearPlayerVoteAttributes()
	publishVoteState()
end

function VoteService.removeUnlockedFlavor()
	unlockedFlavorId = nil
	ReplicatedStorage:SetAttribute("UnlockedFlavorId", "")

	if unlockedPromptConnection then
		unlockedPromptConnection:Disconnect()
		unlockedPromptConnection = nil
	end
	if unlockedTubModel then
		unlockedTubModel:Destroy()
		unlockedTubModel = nil
	end

	local shop = Workspace:FindFirstChild("IceCreamShop")
	local tubs = shop and shop:FindFirstChild("Tubs")
	if tubs then
		local existing = tubs:FindFirstChild(UNLOCKED_TUB_MODEL_NAME)
		if existing then
			existing:Destroy()
		end
	end
end

function VoteService.spawnUnlockedTub(flavorId: string, onScoopTriggered: ScoopTriggerCallback)
	VoteService.removeUnlockedFlavor()

	local flavor = ShopConfig.getFlavorById(flavorId)
	if not flavor then
		warn("[VoteService] Unknown unlocked flavor:", flavorId)
		return
	end

	local shop = Workspace:FindFirstChild("IceCreamShop")
	local tubs = shop and shop:FindFirstChild("Tubs")
	local counterTop = shop and shop:FindFirstChild("CounterTop")
	local floor = shop and shop:FindFirstChild("Floor")
	if not shop or not tubs or not counterTop or not counterTop:IsA("BasePart") or not floor or not floor:IsA("BasePart") then
		warn("[VoteService] Missing shop parts for unlocked tub")
		return
	end

	-- Position beside the left end of the counter inside the shop
	local tubX = counterTop.Position.X - counterTop.Size.X * 0.5 - 1.75
	local tubZ = counterTop.Position.Z
	local floorTopY = floor.Position.Y + floor.Size.Y * 0.5
	local standHeight = counterTop.Position.Y - floorTopY + counterTop.Size.Y * 0.5

	local model = Instance.new("Model")
	model.Name = UNLOCKED_TUB_MODEL_NAME
	model:SetAttribute("FlavorId", flavor.id)

	-- Side pedestal matching the counter
	makePart({
		name = "StandBase",
		size = Vector3.new(2.8, standHeight - 0.35, 3.0),
		cframe = CFrame.new(tubX, floorTopY + (standHeight - 0.35) * 0.5, tubZ),
		color = Color3.fromRGB(245, 210, 175),
		canCollide = true,
		parent = model,
	})
	makePart({
		name = "StandTop",
		size = Vector3.new(3.1, 0.35, 3.3),
		cframe = CFrame.new(tubX, floorTopY + standHeight - 0.175, tubZ),
		color = Color3.fromRGB(255, 250, 245),
		canCollide = true,
		parent = model,
	})

	local tubTopY = floorTopY + standHeight
	local base = makePart({
		name = "TubBase",
		size = Vector3.new(2.6, 0.9, 2.2),
		cframe = CFrame.new(tubX, tubTopY + 0.45, tubZ),
		color = Color3.fromRGB(220, 225, 232),
		material = Enum.Material.Metal,
		canCollide = true,
		parent = model,
	})
	base:SetAttribute("FlavorId", flavor.id)

	local iceCream = makePart({
		name = "IceCream",
		size = Vector3.new(2.2, 0.55, 1.8),
		cframe = CFrame.new(tubX, tubTopY + 0.95, tubZ),
		color = flavor.color,
		canCollide = true,
		parent = model,
	})
	iceCream:SetAttribute("FlavorId", flavor.id)

	-- Soft scoop mounds for matching style
	for _, offsetX in { -0.45, 0.45 } do
		makePart({
			name = "ScoopMound",
			size = Vector3.new(1.1, 0.6, 1.1),
			cframe = CFrame.new(tubX + offsetX, tubTopY + 1.18, tubZ),
			color = flavor.color,
			shape = Enum.PartType.Ball,
			canCollide = false,
			parent = model,
		})
	end

	-- Label above tub
	local labelGui = Instance.new("BillboardGui")
	labelGui.Name = "Label"
	labelGui.Size = UDim2.fromOffset(120, 32)
	labelGui.StudsOffset = Vector3.new(0, 1.4, 0)
	labelGui.AlwaysOnTop = false
	labelGui.MaxDistance = 30
	labelGui.Parent = iceCream

	local labelText = Instance.new("TextLabel")
	labelText.Size = UDim2.fromScale(1, 1)
	labelText.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
	labelText.BackgroundTransparency = 0.25
	labelText.Text = flavor.displayName
	labelText.TextColor3 = Color3.fromRGB(255, 255, 255)
	labelText.Font = Enum.Font.GothamBold
	labelText.TextSize = 16
	labelText.Parent = labelGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = labelText

	-- ScoopPrompt matching the other tubs
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ScoopPrompt"
	prompt.ActionText = "Scoop"
	prompt.ObjectText = flavor.displayName
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = iceCream

	unlockedPromptConnection = prompt.Triggered:Connect(function(player: Player)
		onScoopTriggered(player, flavor.id)
	end)

	model.PrimaryPart = iceCream
	model.Parent = tubs
	unlockedFlavorId = flavor.id
	unlockedTubModel = model
	ReplicatedStorage:SetAttribute("UnlockedFlavorId", flavor.id)
end

function VoteService.cleanupPlayer(player: Player)
	if votesByPlayer[player] then
		votesByPlayer[player] = nil
		publishVoteCounts()
	end
end

return VoteService
