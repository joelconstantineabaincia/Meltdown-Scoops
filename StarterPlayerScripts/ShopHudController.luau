--!strict
-- ShopHudController
-- Renders shared team money, held scoop status, and short feedback text.
-- Container: StarterPlayer.StarterPlayerScripts

----- Services -----
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

----- Dependencies -----
local ShopConfig = require(ReplicatedStorage:WaitForChild("ShopConfig"))

----- Variables -----
local connections: { RBXScriptConnection } = {}
local hideMessageThread: thread? = nil

----- Module -----
local ShopHudController = {}

function ShopHudController.init()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local existing = playerGui:FindFirstChild("MeltdownScoopsHud")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "MeltdownScoopsHud"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	-- Shared team money badge (top center)
	local moneyFrame = Instance.new("Frame")
	moneyFrame.Name = "MoneyFrame"
	moneyFrame.Size = UDim2.fromOffset(220, 48)
	moneyFrame.Position = UDim2.new(0.5, -110, 0, 16)
	moneyFrame.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
	moneyFrame.BackgroundTransparency = 0.15
	moneyFrame.BorderSizePixel = 0
	moneyFrame.Parent = screenGui

	local moneyCorner = Instance.new("UICorner")
	moneyCorner.CornerRadius = UDim.new(0, 14)
	moneyCorner.Parent = moneyFrame

	local moneyLabel = Instance.new("TextLabel")
	moneyLabel.Name = "MoneyLabel"
	moneyLabel.Size = UDim2.fromScale(1, 1)
	moneyLabel.BackgroundTransparency = 1
	moneyLabel.TextColor3 = Color3.fromRGB(130, 240, 155)
	moneyLabel.Font = Enum.Font.FredokaOne
	moneyLabel.TextSize = 24
	moneyLabel.Text = "Team Money: $0"
	moneyLabel.Parent = moneyFrame

	-- Held scoop badge (bottom center)
	local holdFrame = Instance.new("Frame")
	holdFrame.Name = "HoldFrame"
	holdFrame.Size = UDim2.fromOffset(220, 44)
	holdFrame.Position = UDim2.new(0.5, -110, 1, -64)
	holdFrame.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
	holdFrame.BackgroundTransparency = 0.15
	holdFrame.BorderSizePixel = 0
	holdFrame.Parent = screenGui

	local holdCorner = Instance.new("UICorner")
	holdCorner.CornerRadius = UDim.new(0, 12)
	holdCorner.Parent = holdFrame

	local swatch = Instance.new("Frame")
	swatch.Name = "Swatch"
	swatch.Size = UDim2.fromOffset(24, 24)
	swatch.Position = UDim2.new(0, 12, 0.5, -12)
	swatch.BackgroundColor3 = Color3.fromRGB(90, 95, 110)
	swatch.BorderSizePixel = 0
	swatch.Parent = holdFrame

	local swatchCorner = Instance.new("UICorner")
	swatchCorner.CornerRadius = UDim.new(1, 0)
	swatchCorner.Parent = swatch

	local holdLabel = Instance.new("TextLabel")
	holdLabel.Name = "HoldLabel"
	holdLabel.Size = UDim2.new(1, -48, 1, 0)
	holdLabel.Position = UDim2.new(0, 44, 0, 0)
	holdLabel.BackgroundTransparency = 1
	holdLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	holdLabel.Font = Enum.Font.GothamBold
	holdLabel.TextSize = 18
	holdLabel.TextXAlignment = Enum.TextXAlignment.Left
	holdLabel.Text = "Holding: None"
	holdLabel.Parent = holdFrame

	-- Short feedback label (below money badge)
	local messageLabel = Instance.new("TextLabel")
	messageLabel.Name = "FeedbackLabel"
	messageLabel.Size = UDim2.fromOffset(300, 32)
	messageLabel.Position = UDim2.new(0.5, -150, 0, 72)
	messageLabel.BackgroundTransparency = 1
	messageLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	messageLabel.TextStrokeColor3 = Color3.fromRGB(20, 20, 28)
	messageLabel.TextStrokeTransparency = 0.2
	messageLabel.Font = Enum.Font.FredokaOne
	messageLabel.TextSize = 22
	messageLabel.Text = ""
	messageLabel.Parent = screenGui

	local function refreshMoney()
		local value = ReplicatedStorage:GetAttribute("TeamMoney")
		local numeric = if typeof(value) == "number" then value else 0
		moneyLabel.Text = "Team Money: $" .. tostring(numeric)
	end

	local function refreshHeld()
		local value = localPlayer:GetAttribute("HeldFlavor")
		if typeof(value) == "string" and value ~= "" then
			local flavor = ShopConfig.getFlavorById(value)
			if flavor then
				holdLabel.Text = "Holding: " .. flavor.displayName
				swatch.BackgroundColor3 = flavor.color
				return
			end
		end
		holdLabel.Text = "Holding: None"
		swatch.BackgroundColor3 = Color3.fromRGB(90, 95, 110)
	end

	local function showFeedback()
		local msg = localPlayer:GetAttribute("ShopMessage")
		if typeof(msg) ~= "string" or msg == "" then
			return
		end
		messageLabel.Text = msg
		if hideMessageThread then
			task.cancel(hideMessageThread)
		end
		hideMessageThread = task.delay(1.8, function()
			messageLabel.Text = ""
			hideMessageThread = nil
		end)
	end

	refreshMoney()
	refreshHeld()

	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("TeamMoney"):Connect(refreshMoney))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("HeldFlavor"):Connect(refreshHeld))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("ShopMessageSeq"):Connect(showFeedback))
end

function ShopHudController.destroy()
	if hideMessageThread then
		task.cancel(hideMessageThread)
		hideMessageThread = nil
	end
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
end

return ShopHudController
