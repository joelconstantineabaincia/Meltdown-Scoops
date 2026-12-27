--!strict
-- CustomerService
-- Manages the single active NPC customer, their one-scoop order, and 2s respawn.
-- Container: ServerScriptService

----- Services -----
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

----- Dependencies -----
local ShopConfig = require(ReplicatedStorage:WaitForChild("ShopConfig"))

----- Constants -----
local SHIRT_COLORS: { Color3 } = {
	Color3.fromRGB(92, 158, 255),
	Color3.fromRGB(110, 210, 145),
	Color3.fromRGB(255, 165, 92),
	Color3.fromRGB(190, 130, 255),
	Color3.fromRGB(255, 120, 130),
}

local SKIN_COLORS: { Color3 } = {
	Color3.fromRGB(255, 224, 189),
	Color3.fromRGB(234, 192, 134),
	Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36),
}

----- Types -----
export type ServeCallback = (player: Player) -> ()

----- Variables -----
local shopModel: Model? = nil
local activeCustomer: Model? = nil
local currentOrder: ShopConfig.FlavorId? = nil
local serveConnection: RBXScriptConnection? = nil
local respawnThread: thread? = nil
local onServeHandler: ServeCallback? = nil
local unlockedFlavorId: string? = nil
local rng = Random.new()

----- Private Functions -----
local function getShop(): Model?
	if shopModel and shopModel.Parent then
		return shopModel
	end
	local found = Workspace:FindFirstChild("IceCreamShop")
	if found and found:IsA("Model") then
		shopModel = found
		return found
	end
	return nil
end

local function makeNpcPart(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	parent: Instance,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

local function createOrderBubble(head: Part, flavor: ShopConfig.FlavorDefinition)
	local gui = Instance.new("BillboardGui")
	gui.Name = "OrderBubble"
	gui.Size = UDim2.fromOffset(170, 56)
	gui.StudsOffset = Vector3.new(0, 2.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 40
	gui.Parent = head

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(60, 60, 75)
	stroke.Thickness = 2
	stroke.Parent = frame

	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.fromOffset(30, 30)
	swatch.Position = UDim2.new(0, 10, 0.5, -15)
	swatch.BackgroundColor3 = flavor.color
	swatch.BorderSizePixel = 0
	swatch.Parent = frame

	local swatchCorner = Instance.new("UICorner")
	swatchCorner.CornerRadius = UDim.new(1, 0)
	swatchCorner.Parent = swatch

	local swatchStroke = Instance.new("UIStroke")
	swatchStroke.Color = Color3.fromRGB(100, 100, 110)
	swatchStroke.Thickness = 1.5
	swatchStroke.Parent = swatch

	local text = Instance.new("TextLabel")
	text.Size = UDim2.new(1, -52, 1, -8)
	text.Position = UDim2.new(0, 48, 0, 4)
	text.BackgroundTransparency = 1
	text.Text = flavor.displayName
	text.TextColor3 = Color3.fromRGB(35, 35, 45)
	text.Font = Enum.Font.FredokaOne
	text.TextSize = 20
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Parent = frame
end

local function clearCurrentCustomer()
	if serveConnection then
		serveConnection:Disconnect()
		serveConnection = nil
	end
	if activeCustomer then
		activeCustomer:Destroy()
		activeCustomer = nil
	end
	currentOrder = nil
end

----- Module -----
local CustomerService = {}

function CustomerService.setServeHandler(handler: ServeCallback)
	onServeHandler = handler
end

function CustomerService.setUnlockedFlavor(flavorId: string?)
	if typeof(flavorId) == "string" and ShopConfig.getFlavorById(flavorId) then
		unlockedFlavorId = flavorId
	else
		unlockedFlavorId = nil
	end
end

function CustomerService.getCurrentOrder(): ShopConfig.FlavorId?
	return currentOrder
end

function CustomerService.spawnCustomer()
	if respawnThread then
		task.cancel(respawnThread)
		respawnThread = nil
	end
	clearCurrentCustomer()

	local shop = getShop()
	if not shop then
		warn("[CustomerService] IceCreamShop model not found in Workspace")
		return
	end

	local spot = shop:FindFirstChild("CustomerSpot")
	local basePosition = if spot and spot:IsA("BasePart")
		then spot.Position + Vector3.new(0, 0.075, 0)
		else Vector3.new(0, 1.15, -5.2)

	-- Face +Z toward the shop counter
	local rootCf = CFrame.new(basePosition)

	local availableFlavors: { ShopConfig.FlavorDefinition } = table.clone(ShopConfig.FLAVORS)
	if unlockedFlavorId then
		local extra = ShopConfig.getFlavorById(unlockedFlavorId)
		if extra then
			table.insert(availableFlavors, extra)
		end
	end
	local chosenFlavor = availableFlavors[rng:NextInteger(1, #availableFlavors)]
	local shirtColor = SHIRT_COLORS[rng:NextInteger(1, #SHIRT_COLORS)]
	local skinColor = SKIN_COLORS[rng:NextInteger(1, #SKIN_COLORS)]
	local pantsColor = Color3.fromRGB(58, 68, 92)

	local model = Instance.new("Model")
	model.Name = "ActiveCustomer"
	model:SetAttribute("OrderFlavor", chosenFlavor.id)

	-- Simple blocky NPC built from anchored parts
	makeNpcPart("LeftLeg", Vector3.new(1, 2, 1), rootCf * CFrame.new(-0.55, 1, 0), pantsColor, model)
	makeNpcPart("RightLeg", Vector3.new(1, 2, 1), rootCf * CFrame.new(0.55, 1, 0), pantsColor, model)

	local torso = makeNpcPart("Torso", Vector3.new(2, 2, 1), rootCf * CFrame.new(0, 3, 0), shirtColor, model)
	makeNpcPart("LeftArm", Vector3.new(0.9, 2, 0.9), rootCf * CFrame.new(-1.5, 3, 0), skinColor, model)
	makeNpcPart("RightArm", Vector3.new(0.9, 2, 0.9), rootCf * CFrame.new(1.5, 3, 0), skinColor, model)

	local head = makeNpcPart("Head", Vector3.new(1.6, 1.6, 1.6), rootCf * CFrame.new(0, 4.9, 0), skinColor, model)

	-- Eyes facing +Z (toward counter)
	local eyeColor = Color3.fromRGB(30, 30, 35)
	makeNpcPart("LeftEye", Vector3.new(0.2, 0.25, 0.1), rootCf * CFrame.new(-0.32, 5.05, 0.8), eyeColor, model)
	makeNpcPart("RightEye", Vector3.new(0.2, 0.25, 0.1), rootCf * CFrame.new(0.32, 5.05, 0.8), eyeColor, model)

	createOrderBubble(head, chosenFlavor)

	local servePrompt = Instance.new("ProximityPrompt")
	servePrompt.Name = "ServePrompt"
	servePrompt.ActionText = "Serve"
	servePrompt.ObjectText = "Customer (" .. chosenFlavor.displayName .. ")"
	servePrompt.HoldDuration = 0
	servePrompt.MaxActivationDistance = 14
	servePrompt.RequiresLineOfSight = false
	servePrompt.KeyboardKeyCode = Enum.KeyCode.F
	servePrompt.Parent = torso

	model.PrimaryPart = torso
	model.Parent = shop

	activeCustomer = model
	currentOrder = chosenFlavor.id

	serveConnection = servePrompt.Triggered:Connect(function(player: Player)
		if onServeHandler then
			onServeHandler(player)
		end
	end)
end

function CustomerService.completeOrder(respawnDelayOverride: number?)
	clearCurrentCustomer()
	if respawnThread then
		task.cancel(respawnThread)
	end

	local delaySeconds = ShopConfig.CUSTOMER_RESPAWN_DELAY
	if typeof(respawnDelayOverride) == "number"
		and respawnDelayOverride == respawnDelayOverride
		and respawnDelayOverride >= 0
		and respawnDelayOverride < math.huge
	then
		delaySeconds = respawnDelayOverride
	end

	respawnThread = task.delay(delaySeconds, function()
		respawnThread = nil
		CustomerService.spawnCustomer()
	end)
end

return CustomerService
