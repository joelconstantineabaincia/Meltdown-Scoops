--!strict
-- PuddleService
-- Spawns melted puddles under scoop-holding players, handles slipping, and mopping.
-- Container: ServerScriptService

----- Services -----
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

----- Dependencies -----
local ShopConfig = require(ReplicatedStorage:WaitForChild("ShopConfig"))
local HeldScoopService = require(ServerScriptService:WaitForChild("HeldScoopService"))

----- Types -----
export type PlayerCallback = (player: Player) -> ()
export type BoolGetter = () -> boolean

type PuddleEntry = {
	part: Part,
	connections: { RBXScriptConnection },
}

----- Constants -----
local PUDDLE_DIAMETER = 2.8
local PUDDLE_HEIGHT = 0.12

----- Variables -----
local puddlesFolder: Folder? = nil
local activePuddles: { [Part]: PuddleEntry } = {}
local puddleCount: number = 0
local lastSlipTime: { [Player]: number } = {}
local lastMopTime: { [Player]: number } = {}
local slipRestoreThreads: { [Player]: thread } = {}
local dropLoopThread: thread? = nil
local onSlipHandler: PlayerCallback? = nil
local onMoppedHandler: PlayerCallback? = nil
local isGameOverFn: BoolGetter? = nil

----- Private Functions -----
local function getFloorPart(): BasePart?
	local shop = Workspace:FindFirstChild("IceCreamShop")
	if not shop then
		return nil
	end
	local floor = shop:FindFirstChild("Floor")
	if floor and floor:IsA("BasePart") then
		return floor
	end
	return nil
end

local function ensurePuddlesFolder(): Folder?
	if puddlesFolder and puddlesFolder.Parent then
		return puddlesFolder
	end
	local shop = Workspace:FindFirstChild("IceCreamShop")
	if not shop then
		return nil
	end
	local existing = shop:FindFirstChild("Puddles")
	if existing and existing:IsA("Folder") then
		puddlesFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Puddles"
	folder.Parent = shop
	puddlesFolder = folder
	return folder
end

local function removePuddle(part: Part)
	local entry = activePuddles[part]
	if not entry then
		return
	end
	activePuddles[part] = nil
	puddleCount = math.max(0, puddleCount - 1)
	for _, conn in entry.connections do
		conn:Disconnect()
	end
	if part.Parent then
		part:Destroy()
	end
end

local function isGameOver(): boolean
	if isGameOverFn then
		return isGameOverFn()
	end
	return ReplicatedStorage:GetAttribute("GameOver") == true
end

local function triggerSlip(player: Player)
	if isGameOver() then
		return
	end

	local now = os.clock()
	local previous = lastSlipTime[player]
	if previous and (now - previous) < ShopConfig.PUDDLE_SLIP_COOLDOWN_SECONDS then
		return
	end

	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not rootPart or not rootPart:IsA("BasePart") then
		return
	end

	lastSlipTime[player] = now

	-- Brief slip with no loop-ragdoll
	humanoid.PlatformStand = true
	local forward = rootPart.CFrame.LookVector
	rootPart.AssemblyLinearVelocity = Vector3.new(forward.X * 10, 10, forward.Z * 10)

	local existingThread = slipRestoreThreads[player]
	if existingThread then
		task.cancel(existingThread)
	end

	slipRestoreThreads[player] = task.delay(ShopConfig.PUDDLE_SLIP_DURATION_SECONDS, function()
		slipRestoreThreads[player] = nil
		if humanoid.Parent and humanoid.Health > 0 then
			humanoid.PlatformStand = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)

	if onSlipHandler then
		onSlipHandler(player)
	end
end

local function getFloorDropPosition(worldPos: Vector3): Vector3?
	local floor = getFloorPart()
	if not floor then
		return nil
	end

	local localPos = floor.CFrame:PointToObjectSpace(worldPos)
	local halfX = floor.Size.X * 0.5 - PUDDLE_DIAMETER * 0.5
	local halfZ = floor.Size.Z * 0.5 - PUDDLE_DIAMETER * 0.5

	if math.abs(localPos.X) > halfX or math.abs(localPos.Z) > halfZ then
		return nil
	end

	local topY = floor.Position.Y + floor.Size.Y * 0.5 + PUDDLE_HEIGHT * 0.5
	return Vector3.new(worldPos.X, topY, worldPos.Z)
end

----- Module -----
local PuddleService = {}

function PuddleService.setSlipHandler(handler: PlayerCallback)
	onSlipHandler = handler
end

function PuddleService.setMoppedHandler(handler: PlayerCallback)
	onMoppedHandler = handler
end

function PuddleService.getPuddleCount(): number
	return puddleCount
end

function PuddleService.spawnPuddleAt(position: Vector3, color: Color3): Part?
	if puddleCount >= ShopConfig.PUDDLE_MAX_COUNT then
		return nil
	end
	if typeof(position) ~= "Vector3" or typeof(color) ~= "Color3" then
		return nil
	end

	local folder = ensurePuddlesFolder()
	if not folder then
		return nil
	end

	local floorPos = getFloorDropPosition(position)
	if not floorPos then
		return nil
	end

	local puddle = Instance.new("Part")
	puddle.Name = "MeltedPuddle"
	puddle.Shape = Enum.PartType.Cylinder
	puddle.Size = Vector3.new(PUDDLE_HEIGHT, PUDDLE_DIAMETER, PUDDLE_DIAMETER)
	-- Rotate cylinder so flat circular face lies on the floor
	puddle.CFrame = CFrame.new(floorPos) * CFrame.Angles(0, 0, math.rad(90))
	puddle.Color = color
	puddle.Material = Enum.Material.Glass
	puddle.Transparency = 0.25
	puddle.Anchored = true
	puddle.CanCollide = false
	puddle.CanTouch = true
	puddle.Parent = folder

	local mopPrompt = Instance.new("ProximityPrompt")
	mopPrompt.Name = "MopPrompt"
	mopPrompt.ActionText = "Mop"
	mopPrompt.ObjectText = "Puddle"
	mopPrompt.HoldDuration = ShopConfig.PUDDLE_MOP_HOLD_DURATION
	mopPrompt.MaxActivationDistance = 9
	mopPrompt.RequiresLineOfSight = false
	mopPrompt.KeyboardKeyCode = Enum.KeyCode.E
	mopPrompt.Parent = puddle

	local connections: { RBXScriptConnection } = {}

	table.insert(connections, puddle.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		if not character then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if player then
			triggerSlip(player)
		end
	end))

	table.insert(connections, mopPrompt.Triggered:Connect(function(player: Player)
		if isGameOver() then
			return
		end
		local now = os.clock()
		local previous = lastMopTime[player]
		if previous and (now - previous) < ShopConfig.PROMPT_COOLDOWN then
			return
		end
		lastMopTime[player] = now

		removePuddle(puddle)
		if onMoppedHandler then
			onMoppedHandler(player)
		end
	end))

	activePuddles[puddle] = {
		part = puddle,
		connections = connections,
	}
	puddleCount += 1
	return puddle
end

function PuddleService.clearAllPuddles()
	local toRemove: { Part } = {}
	for part in activePuddles do
		table.insert(toRemove, part)
	end
	for _, part in toRemove do
		removePuddle(part)
	end
end

function PuddleService.cleanupPlayer(player: Player)
	lastSlipTime[player] = nil
	lastMopTime[player] = nil
	local thread = slipRestoreThreads[player]
	if thread then
		task.cancel(thread)
		slipRestoreThreads[player] = nil
	end
end

function PuddleService.start(gameOverGetter: BoolGetter?)
	isGameOverFn = gameOverGetter
	if dropLoopThread then
		return
	end
	ensurePuddlesFolder()

	dropLoopThread = task.spawn(function()
		while true do
			task.wait(ShopConfig.PUDDLE_DROP_INTERVAL_SECONDS)
			if isGameOver() or puddleCount >= ShopConfig.PUDDLE_MAX_COUNT then
				continue
			end

			for _, player in Players:GetPlayers() do
				if puddleCount >= ShopConfig.PUDDLE_MAX_COUNT then
					break
				end
				local flavorId = HeldScoopService.getScoop(player)
				if not flavorId then
					continue
				end
				local flavor = ShopConfig.getFlavorById(flavorId)
				local character = player.Character
				local rootPart = character and character:FindFirstChild("HumanoidRootPart")
				if flavor and rootPart and rootPart:IsA("BasePart") then
					PuddleService.spawnPuddleAt(rootPart.Position, flavor.color)
				end
			end
		end
	end)
end

function PuddleService.stop()
	if dropLoopThread then
		task.cancel(dropLoopThread)
		dropLoopThread = nil
	end
end

return PuddleService
