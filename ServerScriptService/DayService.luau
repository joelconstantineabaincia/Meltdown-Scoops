--!strict
-- DayService
-- Server-owned day timer, end-of-day bill settlement, and Game Over restart.
-- Container: ServerScriptService

----- Services -----
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

----- Dependencies -----
local ShopConfig = require(ReplicatedStorage:WaitForChild("ShopConfig"))
local TeamMoneyService = require(ServerScriptService:WaitForChild("TeamMoneyService"))

----- Types -----
export type ResetCallback = () -> ()
export type GameOverCallback = () -> ()
export type DayStartedCallback = (dayNumber: number) -> ()
export type BeforeDayStartCallback = (finishedDay: number, nextDay: number) -> boolean

----- Variables -----
local currentDay: number = 1
local timeLeft: number = ShopConfig.DAY_DURATION_SECONDS
local gameOver: boolean = false
local paused: boolean = false
local statusSequence: number = 0
local loopThread: thread? = nil
local onResetHandler: ResetCallback? = nil
local onGameOverHandler: GameOverCallback? = nil
local onDayStartedHandler: DayStartedCallback? = nil
local onBeforeDayStartHandler: BeforeDayStartCallback? = nil

----- Private Functions -----
local function publishState()
	ReplicatedStorage:SetAttribute("CurrentDay", currentDay)
	ReplicatedStorage:SetAttribute("DayTimeLeft", math.max(0, math.ceil(timeLeft)))
	ReplicatedStorage:SetAttribute("DayBill", ShopConfig.getBillForDay(currentDay))
	ReplicatedStorage:SetAttribute("GameOver", gameOver)
end

local function publishStatus(message: string)
	statusSequence += 1
	ReplicatedStorage:SetAttribute("DayStatus", message)
	ReplicatedStorage:SetAttribute("DayStatusSeq", statusSequence)
end

local function resetToDayOne()
	TeamMoneyService.reset()
	currentDay = 1
	timeLeft = ShopConfig.DAY_DURATION_SECONDS
	gameOver = false
	paused = false
	paused = false
	ReplicatedStorage:SetAttribute("GameOverDay", 0)
	ReplicatedStorage:SetAttribute("GameOverMoney", 0)
	ReplicatedStorage:SetAttribute("GameOverBill", 0)
	publishState()
	publishStatus("")
	if onResetHandler then
		onResetHandler()
	end
	if onDayStartedHandler then
		onDayStartedHandler(currentDay)
	end
end

local function settleDayEnd()
	local bill = ShopConfig.getBillForDay(currentDay)
	local paid = TeamMoneyService.spendMoney(bill)

	if paid then
		local finishedDay = currentDay
		currentDay += 1
		timeLeft = ShopConfig.DAY_DURATION_SECONDS
		publishState()
		publishStatus("Day " .. tostring(finishedDay) .. " bill paid (-$" .. tostring(bill) .. ")!")
		if onBeforeDayStartHandler and onBeforeDayStartHandler(finishedDay, currentDay) then
			paused = true
			return
		end
		if onDayStartedHandler then
			onDayStartedHandler(currentDay)
		end
		return
	end

	-- Balance would drop below $0: enter Game Over and wait for a player to click Try Again
	local currentMoney = TeamMoneyService.getMoney()
	gameOver = true
	timeLeft = 0
	ReplicatedStorage:SetAttribute("GameOverDay", currentDay)
	ReplicatedStorage:SetAttribute("GameOverMoney", currentMoney)
	ReplicatedStorage:SetAttribute("GameOverBill", bill)
	publishState()
	publishStatus("Could not pay $" .. tostring(bill) .. " bill!")
	if onGameOverHandler then
		onGameOverHandler()
	end
end

local function runDayLoop()
	local lastTick = os.clock()
	while true do
		task.wait(0.25)
		local now = os.clock()
		local delta = now - lastTick
		lastTick = now

		if gameOver or paused then
			continue
		end

		local previousWhole = math.ceil(timeLeft)
		timeLeft = math.max(0, timeLeft - delta)
		local currentWhole = math.ceil(timeLeft)

		if currentWhole ~= previousWhole then
			ReplicatedStorage:SetAttribute("DayTimeLeft", currentWhole)
		end

		if timeLeft <= 0 then
			settleDayEnd()
			lastTick = os.clock()
		end
	end
end

----- Module -----
local DayService = {}

function DayService.setResetHandler(handler: ResetCallback)
	onResetHandler = handler
end

function DayService.setGameOverHandler(handler: GameOverCallback)
	onGameOverHandler = handler
end

function DayService.setDayStartedHandler(handler: DayStartedCallback)
	onDayStartedHandler = handler
end

function DayService.setBeforeDayStartHandler(handler: BeforeDayStartCallback)
	onBeforeDayStartHandler = handler
end

function DayService.setPaused(isPaused: boolean)
	paused = isPaused
end

function DayService.resumePendingDay()
	paused = false
	publishState()
	if onDayStartedHandler then
		onDayStartedHandler(currentDay)
	end
end

function DayService.getCurrentDay(): number
	return currentDay
end

function DayService.getTimeLeft(): number
	return math.max(0, math.ceil(timeLeft))
end

function DayService.isGameOver(): boolean
	return gameOver
end

function DayService.requestTryAgain(): boolean
	if not gameOver then
		return false
	end
	resetToDayOne()
	return true
end

function DayService.start()
	if loopThread then
		return
	end
	currentDay = 1
	timeLeft = ShopConfig.DAY_DURATION_SECONDS
	gameOver = false
	ReplicatedStorage:SetAttribute("GameOverDay", 0)
	ReplicatedStorage:SetAttribute("GameOverMoney", 0)
	ReplicatedStorage:SetAttribute("GameOverBill", 0)
	publishState()
	publishStatus("")
	if onDayStartedHandler then
		onDayStartedHandler(currentDay)
	end
	loopThread = task.spawn(runDayLoop)
end

function DayService.stop()
	if loopThread then
		task.cancel(loopThread)
		loopThread = nil
	end
end

return DayService
