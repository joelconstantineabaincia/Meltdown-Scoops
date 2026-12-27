--!strict
-- ShopHudController
-- Renders shared team money, held scoop status, and short feedback text.
-- Container: StarterPlayer.StarterPlayerScripts

----- Services -----
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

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
	moneyFrame.Position = UDim2.new(0.5, -230, 0, 16)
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

	-- Day & timer badge (top center, right of money)
	local dayFrame = Instance.new("Frame")
	dayFrame.Name = "DayFrame"
	dayFrame.Size = UDim2.fromOffset(220, 48)
	dayFrame.Position = UDim2.new(0.5, 10, 0, 16)
	dayFrame.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
	dayFrame.BackgroundTransparency = 0.15
	dayFrame.BorderSizePixel = 0
	dayFrame.Parent = screenGui

	local dayCorner = Instance.new("UICorner")
	dayCorner.CornerRadius = UDim.new(0, 14)
	dayCorner.Parent = dayFrame

	local dayLabel = Instance.new("TextLabel")
	dayLabel.Name = "DayLabel"
	dayLabel.Size = UDim2.new(1, -12, 0, 28)
	dayLabel.Position = UDim2.new(0, 6, 0, 2)
	dayLabel.BackgroundTransparency = 1
	dayLabel.TextColor3 = Color3.fromRGB(255, 224, 130)
	dayLabel.Font = Enum.Font.FredokaOne
	dayLabel.TextSize = 20
	dayLabel.Text = "Day 1  •  2:00"
	dayLabel.Parent = dayFrame

	local billLabel = Instance.new("TextLabel")
	billLabel.Name = "BillLabel"
	billLabel.Size = UDim2.new(1, -12, 0, 16)
	billLabel.Position = UDim2.new(0, 6, 0, 28)
	billLabel.BackgroundTransparency = 1
	billLabel.TextColor3 = Color3.fromRGB(220, 225, 235)
	billLabel.Font = Enum.Font.GothamBold
	billLabel.TextSize = 12
	billLabel.Text = "Bill: $30"
	billLabel.Parent = dayFrame

	-- Daily challenge banner (below top-center badges, shown on Day 2+ when active)
	local challengeFrame = Instance.new("Frame")
	challengeFrame.Name = "ChallengeFrame"
	challengeFrame.Size = UDim2.fromOffset(360, 44)
	challengeFrame.Position = UDim2.new(0.5, -180, 0, 108)
	challengeFrame.BackgroundColor3 = Color3.fromRGB(48, 34, 24)
	challengeFrame.BackgroundTransparency = 0.15
	challengeFrame.BorderSizePixel = 0
	challengeFrame.Visible = false
	challengeFrame.Parent = screenGui

	local challengeCorner = Instance.new("UICorner")
	challengeCorner.CornerRadius = UDim.new(0, 12)
	challengeCorner.Parent = challengeFrame

	local challengeStroke = Instance.new("UIStroke")
	challengeStroke.Color = Color3.fromRGB(255, 185, 80)
	challengeStroke.Thickness = 1.5
	challengeStroke.Parent = challengeFrame

	local challengeTitle = Instance.new("TextLabel")
	challengeTitle.Name = "ChallengeTitle"
	challengeTitle.Size = UDim2.new(1, -16, 0, 20)
	challengeTitle.Position = UDim2.new(0, 8, 0, 3)
	challengeTitle.BackgroundTransparency = 1
	challengeTitle.TextColor3 = Color3.fromRGB(255, 208, 105)
	challengeTitle.Font = Enum.Font.FredokaOne
	challengeTitle.TextSize = 16
	challengeTitle.Text = ""
	challengeTitle.Parent = challengeFrame

	local challengeDesc = Instance.new("TextLabel")
	challengeDesc.Name = "ChallengeDesc"
	challengeDesc.Size = UDim2.new(1, -16, 0, 16)
	challengeDesc.Position = UDim2.new(0, 8, 0, 23)
	challengeDesc.BackgroundTransparency = 1
	challengeDesc.TextColor3 = Color3.fromRGB(245, 242, 235)
	challengeDesc.Font = Enum.Font.GothamBold
	challengeDesc.TextSize = 12
	challengeDesc.Text = ""
	challengeDesc.Parent = challengeFrame

	-- Player progression panel (top-left, safe on phone and PC)
	local progFrame = Instance.new("Frame")
	progFrame.Name = "ProgressionFrame"
	progFrame.Size = UDim2.fromOffset(206, 98)
	progFrame.Position = UDim2.new(0, 14, 0, 68)
	progFrame.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
	progFrame.BackgroundTransparency = 0.15
	progFrame.BorderSizePixel = 0
	progFrame.Parent = screenGui

	local progCorner = Instance.new("UICorner")
	progCorner.CornerRadius = UDim.new(0, 12)
	progCorner.Parent = progFrame

	local levelLabel = Instance.new("TextLabel")
	levelLabel.Name = "LevelLabel"
	levelLabel.Size = UDim2.new(1, -16, 0, 22)
	levelLabel.Position = UDim2.new(0, 8, 0, 6)
	levelLabel.BackgroundTransparency = 1
	levelLabel.TextColor3 = Color3.fromRGB(160, 225, 255)
	levelLabel.Font = Enum.Font.FredokaOne
	levelLabel.TextSize = 16
	levelLabel.TextXAlignment = Enum.TextXAlignment.Left
	levelLabel.Text = "Lv. 1  •  0/100 XP"
	levelLabel.Parent = progFrame

	local xpBarBg = Instance.new("Frame")
	xpBarBg.Name = "XpBarBg"
	xpBarBg.Size = UDim2.new(1, -16, 0, 8)
	xpBarBg.Position = UDim2.new(0, 8, 0, 31)
	xpBarBg.BackgroundColor3 = Color3.fromRGB(48, 54, 70)
	xpBarBg.BorderSizePixel = 0
	xpBarBg.Parent = progFrame

	local xpBgCorner = Instance.new("UICorner")
	xpBgCorner.CornerRadius = UDim.new(1, 0)
	xpBgCorner.Parent = xpBarBg

	local xpBarFill = Instance.new("Frame")
	xpBarFill.Name = "XpBarFill"
	xpBarFill.Size = UDim2.fromScale(0, 1)
	xpBarFill.BackgroundColor3 = Color3.fromRGB(110, 215, 255)
	xpBarFill.BorderSizePixel = 0
	xpBarFill.Parent = xpBarBg

	local xpFillCorner = Instance.new("UICorner")
	xpFillCorner.CornerRadius = UDim.new(1, 0)
	xpFillCorner.Parent = xpBarFill

	-- Touch-friendly upgrade button (44px tall for mobile and PC)
	local upgradeButton = Instance.new("TextButton")
	upgradeButton.Name = "ColdHandsButton"
	upgradeButton.Size = UDim2.new(1, -16, 0, 44)
	upgradeButton.Position = UDim2.new(0, 8, 0, 46)
	upgradeButton.BackgroundColor3 = Color3.fromRGB(64, 76, 98)
	upgradeButton.BorderSizePixel = 0
	upgradeButton.Text = "Cold Hands (0/5)\n+1s Melt  •  0 pts"
	upgradeButton.TextColor3 = Color3.fromRGB(235, 240, 248)
	upgradeButton.Font = Enum.Font.GothamBold
	upgradeButton.TextSize = 12
	upgradeButton.AutoButtonColor = true
	upgradeButton.Parent = progFrame

	local upgradeCorner = Instance.new("UICorner")
	upgradeCorner.CornerRadius = UDim.new(0, 10)
	upgradeCorner.Parent = upgradeButton

	-- Full-screen Game Over overlay (hidden during normal play)
	local gameOverFrame = Instance.new("Frame")
	gameOverFrame.Name = "GameOverFrame"
	gameOverFrame.Size = UDim2.fromScale(1, 1)
	gameOverFrame.BackgroundColor3 = Color3.fromRGB(16, 12, 20)
	gameOverFrame.BackgroundTransparency = 0.12
	gameOverFrame.BorderSizePixel = 0
	gameOverFrame.Active = true
	gameOverFrame.Visible = false
	gameOverFrame.ZIndex = 10
	gameOverFrame.Parent = screenGui

	local gameOverCard = Instance.new("Frame")
	gameOverCard.Name = "GameOverCard"
	gameOverCard.Size = UDim2.fromOffset(380, 290)
	gameOverCard.Position = UDim2.new(0.5, -190, 0.5, -145)
	gameOverCard.BackgroundColor3 = Color3.fromRGB(30, 32, 44)
	gameOverCard.BorderSizePixel = 0
	gameOverCard.ZIndex = 11
	gameOverCard.Parent = gameOverFrame

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 18)
	cardCorner.Parent = gameOverCard

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = Color3.fromRGB(255, 100, 110)
	cardStroke.Thickness = 2
	cardStroke.Parent = gameOverCard

	local gameOverTitle = Instance.new("TextLabel")
	gameOverTitle.Name = "GameOverTitle"
	gameOverTitle.Size = UDim2.new(1, -24, 0, 56)
	gameOverTitle.Position = UDim2.new(0, 12, 0, 20)
	gameOverTitle.BackgroundTransparency = 1
	gameOverTitle.Text = "GAME OVER"
	gameOverTitle.TextColor3 = Color3.fromRGB(255, 100, 110)
	gameOverTitle.TextStrokeColor3 = Color3.fromRGB(20, 10, 15)
	gameOverTitle.TextStrokeTransparency = 0.1
	gameOverTitle.Font = Enum.Font.FredokaOne
	gameOverTitle.TextSize = 44
	gameOverTitle.ZIndex = 12
	gameOverTitle.Parent = gameOverCard

	local gameOverDayLabel = Instance.new("TextLabel")
	gameOverDayLabel.Name = "GameOverDayLabel"
	gameOverDayLabel.Size = UDim2.new(1, -32, 0, 30)
	gameOverDayLabel.Position = UDim2.new(0, 16, 0, 90)
	gameOverDayLabel.BackgroundTransparency = 1
	gameOverDayLabel.Text = "Day Reached: Day 1"
	gameOverDayLabel.TextColor3 = Color3.fromRGB(255, 224, 130)
	gameOverDayLabel.Font = Enum.Font.GothamBold
	gameOverDayLabel.TextSize = 20
	gameOverDayLabel.ZIndex = 12
	gameOverDayLabel.Parent = gameOverCard

	local gameOverMoneyLabel = Instance.new("TextLabel")
	gameOverMoneyLabel.Name = "GameOverMoneyLabel"
	gameOverMoneyLabel.Size = UDim2.new(1, -32, 0, 30)
	gameOverMoneyLabel.Position = UDim2.new(0, 16, 0, 124)
	gameOverMoneyLabel.BackgroundTransparency = 1
	gameOverMoneyLabel.Text = "Team Money: $0"
	gameOverMoneyLabel.TextColor3 = Color3.fromRGB(130, 240, 155)
	gameOverMoneyLabel.Font = Enum.Font.GothamBold
	gameOverMoneyLabel.TextSize = 20
	gameOverMoneyLabel.ZIndex = 12
	gameOverMoneyLabel.Parent = gameOverCard

	local gameOverBillLabel = Instance.new("TextLabel")
	gameOverBillLabel.Name = "GameOverBillLabel"
	gameOverBillLabel.Size = UDim2.new(1, -32, 0, 30)
	gameOverBillLabel.Position = UDim2.new(0, 16, 0, 158)
	gameOverBillLabel.BackgroundTransparency = 1
	gameOverBillLabel.Text = "Bill Due: $30"
	gameOverBillLabel.TextColor3 = Color3.fromRGB(255, 165, 165)
	gameOverBillLabel.Font = Enum.Font.GothamBold
	gameOverBillLabel.TextSize = 20
	gameOverBillLabel.ZIndex = 12
	gameOverBillLabel.Parent = gameOverCard

	local tryAgainNormalColor = Color3.fromRGB(85, 200, 125)
	local tryAgainHoverColor = Color3.fromRGB(115, 228, 152)
	local tryAgainNormalSize = UDim2.fromOffset(200, 48)
	local tryAgainHoverSize = UDim2.fromOffset(212, 52)

	local tryAgainButton = Instance.new("TextButton")
	tryAgainButton.Name = "TryAgainButton"
	tryAgainButton.AnchorPoint = Vector2.new(0.5, 0.5)
	tryAgainButton.Size = tryAgainNormalSize
	tryAgainButton.Position = UDim2.new(0.5, 0, 1, -44)
	tryAgainButton.BackgroundColor3 = tryAgainNormalColor
	tryAgainButton.BorderSizePixel = 0
	tryAgainButton.Text = "Try Again"
	tryAgainButton.TextColor3 = Color3.fromRGB(18, 28, 20)
	tryAgainButton.Font = Enum.Font.FredokaOne
	tryAgainButton.TextSize = 24
	tryAgainButton.AutoButtonColor = false
	tryAgainButton.Modal = true
	tryAgainButton.ZIndex = 12
	tryAgainButton.Parent = gameOverCard

	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 12)
	buttonCorner.Parent = tryAgainButton

	-- Menu vote overlay (hidden except during the 15s vote after Day 3)
	local voteFrame = Instance.new("Frame")
	voteFrame.Name = "VoteFrame"
	voteFrame.Size = UDim2.fromScale(1, 1)
	voteFrame.BackgroundColor3 = Color3.fromRGB(16, 14, 24)
	voteFrame.BackgroundTransparency = 0.25
	voteFrame.BorderSizePixel = 0
	voteFrame.Active = true
	voteFrame.Visible = false
	voteFrame.ZIndex = 8
	voteFrame.Parent = screenGui

	local voteCard = Instance.new("Frame")
	voteCard.Name = "VoteCard"
	voteCard.Size = UDim2.fromOffset(360, 220)
	voteCard.Position = UDim2.new(0.5, -180, 0.5, -110)
	voteCard.BackgroundColor3 = Color3.fromRGB(30, 32, 46)
	voteCard.BorderSizePixel = 0
	voteCard.ZIndex = 9
	voteCard.Parent = voteFrame

	local voteCardCorner = Instance.new("UICorner")
	voteCardCorner.CornerRadius = UDim.new(0, 18)
	voteCardCorner.Parent = voteCard

	local voteCardStroke = Instance.new("UIStroke")
	voteCardStroke.Color = Color3.fromRGB(255, 208, 105)
	voteCardStroke.Thickness = 2
	voteCardStroke.Parent = voteCard

	local voteTitle = Instance.new("TextLabel")
	voteTitle.Name = "VoteTitle"
	voteTitle.Size = UDim2.new(1, -24, 0, 34)
	voteTitle.Position = UDim2.new(0, 12, 0, 14)
	voteTitle.BackgroundTransparency = 1
	voteTitle.Text = "VOTE: NEW FLAVOR!"
	voteTitle.TextColor3 = Color3.fromRGB(255, 224, 130)
	voteTitle.Font = Enum.Font.FredokaOne
	voteTitle.TextSize = 26
	voteTitle.ZIndex = 10
	voteTitle.Parent = voteCard

	local voteTimerLabel = Instance.new("TextLabel")
	voteTimerLabel.Name = "VoteTimerLabel"
	voteTimerLabel.Size = UDim2.new(1, -24, 0, 22)
	voteTimerLabel.Position = UDim2.new(0, 12, 0, 48)
	voteTimerLabel.BackgroundTransparency = 1
	voteTimerLabel.Text = "15s remaining"
	voteTimerLabel.TextColor3 = Color3.fromRGB(235, 240, 248)
	voteTimerLabel.Font = Enum.Font.GothamBold
	voteTimerLabel.TextSize = 15
	voteTimerLabel.ZIndex = 10
	voteTimerLabel.Parent = voteCard

	local function createVoteButton(name: string, flavorId: string, labelText: string, swatchColor: Color3, xOffset: number): (TextButton, UIStroke, TextLabel)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.fromOffset(152, 104)
		btn.Position = UDim2.new(0.5, xOffset, 0, 88)
		btn.BackgroundColor3 = Color3.fromRGB(46, 50, 68)
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.Modal = true
		btn.ZIndex = 10
		btn.Parent = voteCard

		local btnCorner = Instance.new("UICorner")
		btnCorner.CornerRadius = UDim.new(0, 14)
		btnCorner.Parent = btn

		local btnStroke = Instance.new("UIStroke")
		btnStroke.Color = Color3.fromRGB(90, 96, 120)
		btnStroke.Thickness = 2
		btnStroke.Parent = btn

		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(30, 30)
		dot.Position = UDim2.new(0.5, -15, 0, 12)
		dot.BackgroundColor3 = swatchColor
		dot.BorderSizePixel = 0
		dot.ZIndex = 11
		dot.Parent = btn

		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UDim.new(1, 0)
		dotCorner.Parent = dot

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -12, 0, 26)
		nameLbl.Position = UDim2.new(0, 6, 0, 46)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = labelText
		nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextSize = 22
		nameLbl.ZIndex = 11
		nameLbl.Parent = btn

		local countLbl = Instance.new("TextLabel")
		countLbl.Name = "CountLabel"
		countLbl.Size = UDim2.new(1, -12, 0, 20)
		countLbl.Position = UDim2.new(0, 6, 0, 74)
		countLbl.BackgroundTransparency = 1
		countLbl.Text = "0 votes"
		countLbl.TextColor3 = Color3.fromRGB(215, 222, 238)
		countLbl.Font = Enum.Font.GothamBold
		countLbl.TextSize = 14
		countLbl.ZIndex = 11
		countLbl.Parent = btn

		table.insert(connections, btn.Activated:Connect(function()
			local remote = ReplicatedStorage:FindFirstChild(ShopConfig.VOTE_REMOTE_NAME)
			if remote and remote:IsA("RemoteEvent") then
				remote:FireServer(flavorId)
			end
		end))

		return btn, btnStroke, countLbl
	end

	local mangoButton, mangoStroke, mangoCountLabel = createVoteButton(
		"MangoVoteButton",
		"mango",
		"Mango",
		Color3.fromRGB(255, 192, 58),
		-160
	)
	local ubeButton, ubeStroke, ubeCountLabel = createVoteButton(
		"UbeVoteButton",
		"ube",
		"Ube",
		Color3.fromRGB(162, 108, 224),
		8
	)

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

	-- Melt countdown bar above the held scoop badge
	local meltBarBg = Instance.new("Frame")
	meltBarBg.Name = "MeltBarBg"
	meltBarBg.Size = UDim2.fromOffset(220, 10)
	meltBarBg.Position = UDim2.new(0.5, -110, 1, -80)
	meltBarBg.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
	meltBarBg.BackgroundTransparency = 0.2
	meltBarBg.BorderSizePixel = 0
	meltBarBg.Visible = false
	meltBarBg.Parent = screenGui

	local meltBgCorner = Instance.new("UICorner")
	meltBgCorner.CornerRadius = UDim.new(1, 0)
	meltBgCorner.Parent = meltBarBg

	local meltBarFill = Instance.new("Frame")
	meltBarFill.Name = "MeltBarFill"
	meltBarFill.Size = UDim2.fromScale(1, 1)
	meltBarFill.BackgroundColor3 = Color3.fromRGB(110, 215, 255)
	meltBarFill.BorderSizePixel = 0
	meltBarFill.Parent = meltBarBg

	local meltFillCorner = Instance.new("UICorner")
	meltFillCorner.CornerRadius = UDim.new(1, 0)
	meltFillCorner.Parent = meltBarFill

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

	local function refreshMeltBar()
		local held = localPlayer:GetAttribute("HeldFlavor")
		if typeof(held) ~= "string" or held == "" then
			meltBarBg.Visible = false
			return
		end

		local timeAttr = localPlayer:GetAttribute("MeltTimeLeft")
		local durationAttr = localPlayer:GetAttribute("MeltDuration")
		local remaining = if typeof(timeAttr) == "number" then timeAttr else 0
		local duration = if typeof(durationAttr) == "number" and durationAttr > 0
			then durationAttr
			else ShopConfig.SCOOP_MELT_DURATION_SECONDS

		local ratio = math.clamp(remaining / duration, 0, 1)
		meltBarBg.Visible = ratio > 0
		meltBarFill.Size = UDim2.fromScale(ratio, 1)
		if ratio > 0.5 then
			meltBarFill.BackgroundColor3 = Color3.fromRGB(110, 215, 255)
		elseif ratio > 0.25 then
			meltBarFill.BackgroundColor3 = Color3.fromRGB(255, 195, 75)
		else
			meltBarFill.BackgroundColor3 = Color3.fromRGB(255, 95, 95)
		end
	end

	local function refreshHeld()
		local value = localPlayer:GetAttribute("HeldFlavor")
		if typeof(value) == "string" and value ~= "" then
			local flavor = ShopConfig.getFlavorById(value)
			if flavor then
				holdLabel.Text = "Holding: " .. flavor.displayName
				swatch.BackgroundColor3 = flavor.color
				refreshMeltBar()
				return
			end
		end
		holdLabel.Text = "Holding: None"
		swatch.BackgroundColor3 = Color3.fromRGB(90, 95, 110)
		refreshMeltBar()
	end

	local function showTemporaryMessage(msg: string)
		messageLabel.Text = msg
		if hideMessageThread then
			task.cancel(hideMessageThread)
		end
		hideMessageThread = task.delay(2.2, function()
			messageLabel.Text = ""
			hideMessageThread = nil
		end)
	end

	local function refreshDay()
		local dayValue = ReplicatedStorage:GetAttribute("CurrentDay")
		local day = if typeof(dayValue) == "number" then math.max(1, math.floor(dayValue)) else 1

		local timeValue = ReplicatedStorage:GetAttribute("DayTimeLeft")
		local seconds = if typeof(timeValue) == "number" then math.max(0, math.floor(timeValue)) else ShopConfig.DAY_DURATION_SECONDS
		local minutes = math.floor(seconds / 60)
		local remSeconds = seconds % 60
		dayLabel.Text = string.format("Day %d  •  %d:%02d", day, minutes, remSeconds)

		local billValue = ReplicatedStorage:GetAttribute("DayBill")
		local bill = if typeof(billValue) == "number" then billValue else ShopConfig.getBillForDay(day)
		billLabel.Text = "Bill: $" .. tostring(bill)
	end

	local function resetTryAgainVisual()
		tryAgainButton.BackgroundColor3 = tryAgainNormalColor
		tryAgainButton.Size = tryAgainNormalSize
	end

	local function refreshChallenge()
		local isOver = ReplicatedStorage:GetAttribute("GameOver") == true
		local nameAttr = ReplicatedStorage:GetAttribute("ActiveChallengeName")
		local descAttr = ReplicatedStorage:GetAttribute("ActiveChallengeDescription")
		local hasChallenge = typeof(nameAttr) == "string" and nameAttr ~= ""

		if isOver or not hasChallenge then
			challengeFrame.Visible = false
			return
		end

		challengeFrame.Visible = true
		challengeTitle.Text = "Challenge: " .. nameAttr
		challengeDesc.Text = if typeof(descAttr) == "string" then descAttr else ""
	end

	local function refreshVote()
		local isOver = ReplicatedStorage:GetAttribute("GameOver") == true
		local isActive = ReplicatedStorage:GetAttribute("VoteActive") == true
		local showVote = isActive and not isOver
		voteFrame.Visible = showVote

		if not showVote then
			return
		end

		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true

		local timeAttr = ReplicatedStorage:GetAttribute("VoteTimeLeft")
		local secs = if typeof(timeAttr) == "number" then math.max(0, math.floor(timeAttr)) else 0
		voteTimerLabel.Text = string.format("%ds remaining  •  Tap to vote", secs)

		local mangoAttr = ReplicatedStorage:GetAttribute("VoteMangoCount")
		local ubeAttr = ReplicatedStorage:GetAttribute("VoteUbeCount")
		local mangoCount = if typeof(mangoAttr) == "number" then math.max(0, math.floor(mangoAttr)) else 0
		local ubeCount = if typeof(ubeAttr) == "number" then math.max(0, math.floor(ubeAttr)) else 0

		mangoCountLabel.Text = string.format("%d vote%s", mangoCount, if mangoCount == 1 then "" else "s")
		ubeCountLabel.Text = string.format("%d vote%s", ubeCount, if ubeCount == 1 then "" else "s")

		local myVote = localPlayer:GetAttribute("MyVoteFlavor")
		if myVote == "mango" then
			mangoStroke.Color = Color3.fromRGB(255, 224, 100)
			mangoStroke.Thickness = 3.5
			mangoButton.BackgroundColor3 = Color3.fromRGB(72, 62, 42)
			ubeStroke.Color = Color3.fromRGB(90, 96, 120)
			ubeStroke.Thickness = 2
			ubeButton.BackgroundColor3 = Color3.fromRGB(46, 50, 68)
		elseif myVote == "ube" then
			ubeStroke.Color = Color3.fromRGB(205, 160, 255)
			ubeStroke.Thickness = 3.5
			ubeButton.BackgroundColor3 = Color3.fromRGB(62, 46, 84)
			mangoStroke.Color = Color3.fromRGB(90, 96, 120)
			mangoStroke.Thickness = 2
			mangoButton.BackgroundColor3 = Color3.fromRGB(46, 50, 68)
		else
			mangoStroke.Color = Color3.fromRGB(90, 96, 120)
			mangoStroke.Thickness = 2
			mangoButton.BackgroundColor3 = Color3.fromRGB(46, 50, 68)
			ubeStroke.Color = Color3.fromRGB(90, 96, 120)
			ubeStroke.Thickness = 2
			ubeButton.BackgroundColor3 = Color3.fromRGB(46, 50, 68)
		end
	end

	local function refreshGameOver()
		local isOver = ReplicatedStorage:GetAttribute("GameOver") == true
		gameOverFrame.Visible = isOver
		refreshChallenge()
		refreshVote()
		if isOver then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
			resetTryAgainVisual()

			local dayReached = ReplicatedStorage:GetAttribute("GameOverDay")
			local moneyAtEnd = ReplicatedStorage:GetAttribute("GameOverMoney")
			local billDue = ReplicatedStorage:GetAttribute("GameOverBill")

			local dayNum = if typeof(dayReached) == "number" then dayReached else 1
			local moneyNum = if typeof(moneyAtEnd) == "number" then moneyAtEnd else 0
			local billNum = if typeof(billDue) == "number" then billDue else ShopConfig.getBillForDay(dayNum)

			gameOverDayLabel.Text = "Day Reached: Day " .. tostring(dayNum)
			gameOverMoneyLabel.Text = "Team Money: $" .. tostring(moneyNum)
			gameOverBillLabel.Text = "Bill Due: $" .. tostring(billNum)
		end
	end

	local function onDayStatusChanged()
		local status = ReplicatedStorage:GetAttribute("DayStatus")
		if typeof(status) ~= "string" or status == "" then
			return
		end
		if ReplicatedStorage:GetAttribute("GameOver") ~= true then
			showTemporaryMessage(status)
		end
	end

	local function onTryAgainClicked()
		resetTryAgainVisual()
		local remote = ReplicatedStorage:FindFirstChild(ShopConfig.TRY_AGAIN_REMOTE_NAME)
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer()
		end
	end

	local function refreshProgression()
		local loaded = localPlayer:GetAttribute("ProgressionLoaded") == true
		local levelAttr = localPlayer:GetAttribute("PlayerLevel")
		local xpAttr = localPlayer:GetAttribute("PlayerXP")
		local ptsAttr = localPlayer:GetAttribute("UpgradePoints")
		local rankAttr = localPlayer:GetAttribute("ColdHandsRank")

		local level = if typeof(levelAttr) == "number" then math.max(1, math.floor(levelAttr)) else 1
		local xp = if typeof(xpAttr) == "number" then math.max(0, math.floor(xpAttr)) else 0
		local pts = if typeof(ptsAttr) == "number" then math.max(0, math.floor(ptsAttr)) else 0
		local rank = if typeof(rankAttr) == "number" then math.clamp(math.floor(rankAttr), 0, ShopConfig.COLD_HANDS_MAX_RANK) else 0

		if not loaded then
			levelLabel.Text = "Loading data..."
			xpBarFill.Size = UDim2.fromScale(0, 1)
			upgradeButton.Text = "Cold Hands (--/5)"
			upgradeButton.BackgroundColor3 = Color3.fromRGB(58, 62, 74)
			upgradeButton.Active = false
			return
		end

		levelLabel.Text = string.format("Lv. %d  •  %d/%d XP", level, xp, ShopConfig.XP_PER_LEVEL)
		xpBarFill.Size = UDim2.fromScale(math.clamp(xp / ShopConfig.XP_PER_LEVEL, 0, 1), 1)

		if rank >= ShopConfig.COLD_HANDS_MAX_RANK then
			upgradeButton.Text = string.format("Cold Hands (%d/%d)\nMAX (+%ds Melt)", rank, ShopConfig.COLD_HANDS_MAX_RANK, rank * ShopConfig.COLD_HANDS_MELT_BONUS_PER_RANK)
			upgradeButton.BackgroundColor3 = Color3.fromRGB(70, 130, 95)
			upgradeButton.Active = false
		elseif pts >= ShopConfig.COLD_HANDS_COST then
			upgradeButton.Text = string.format("Cold Hands (%d/%d)\nUpgrade +1s  •  %d pt%s", rank, ShopConfig.COLD_HANDS_MAX_RANK, pts, if pts == 1 then "" else "s")
			upgradeButton.BackgroundColor3 = Color3.fromRGB(72, 165, 225)
			upgradeButton.Active = true
		else
			upgradeButton.Text = string.format("Cold Hands (%d/%d)\nNeed 1 pt  •  %d pts", rank, ShopConfig.COLD_HANDS_MAX_RANK, pts)
			upgradeButton.BackgroundColor3 = Color3.fromRGB(64, 76, 98)
			upgradeButton.Active = false
		end
	end

	local function onUpgradeClicked()
		local remote = ReplicatedStorage:FindFirstChild(ShopConfig.UPGRADE_REMOTE_NAME)
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer(ShopConfig.COLD_HANDS_ID)
		end
	end

	local function showFeedback()
		local msg = localPlayer:GetAttribute("ShopMessage")
		if typeof(msg) ~= "string" or msg == "" then
			return
		end
		showTemporaryMessage(msg)
	end

	refreshMoney()
	refreshHeld()
	refreshDay()
	refreshGameOver()
	refreshChallenge()
	refreshVote()
	refreshProgression()

	table.insert(connections, upgradeButton.Activated:Connect(onUpgradeClicked))
	table.insert(connections, tryAgainButton.MouseEnter:Connect(function()
		tryAgainButton.BackgroundColor3 = tryAgainHoverColor
		tryAgainButton.Size = tryAgainHoverSize
	end))
	table.insert(connections, tryAgainButton.MouseLeave:Connect(resetTryAgainVisual))
	table.insert(connections, tryAgainButton.Activated:Connect(onTryAgainClicked))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("TeamMoney"):Connect(refreshMoney))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("CurrentDay"):Connect(refreshDay))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("DayTimeLeft"):Connect(refreshDay))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("DayBill"):Connect(refreshDay))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("ActiveChallengeName"):Connect(refreshChallenge))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("ActiveChallengeDescription"):Connect(refreshChallenge))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("ChallengeBannerSeq"):Connect(refreshChallenge))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("VoteActive"):Connect(refreshVote))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("VoteTimeLeft"):Connect(refreshVote))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("VoteMangoCount"):Connect(refreshVote))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("VoteUbeCount"):Connect(refreshVote))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("MyVoteFlavor"):Connect(refreshVote))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("GameOver"):Connect(refreshGameOver))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("GameOverDay"):Connect(refreshGameOver))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("GameOverMoney"):Connect(refreshGameOver))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("GameOverBill"):Connect(refreshGameOver))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal("DayStatusSeq"):Connect(onDayStatusChanged))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("HeldFlavor"):Connect(refreshHeld))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("MeltTimeLeft"):Connect(refreshMeltBar))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("MeltDuration"):Connect(refreshMeltBar))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("ProgressionLoaded"):Connect(refreshProgression))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("PlayerLevel"):Connect(refreshProgression))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("PlayerXP"):Connect(refreshProgression))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("UpgradePoints"):Connect(refreshProgression))
	table.insert(connections, localPlayer:GetAttributeChangedSignal("ColdHandsRank"):Connect(refreshProgression))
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
