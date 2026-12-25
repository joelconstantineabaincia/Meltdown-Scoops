--!strict
-- ProgressionService
-- Server-owned persistent player XP, level, upgrade points, and Cold Hands upgrade via ProfileStore.
-- Container: ServerScriptService

----- Services -----
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

----- Dependencies -----
local ShopConfig = require(ReplicatedStorage:WaitForChild("ShopConfig"))
local ProfileStore = require(ServerScriptService:WaitForChild("ProfileStore"))

----- Types -----
type UpgradesTable = {
	coldHands: number,
}

export type PlayerProfileData = {
	xp: number,
	level: number,
	upgradePoints: number,
	upgrades: UpgradesTable,
}

type ProfileHandle = {
	Data: PlayerProfileData,
	OnSessionEnd: { Connect: (self: any, fn: () -> ()) -> any },
	AddUserId: (self: any, userId: number) -> (),
	Reconcile: (self: any) -> (),
	EndSession: (self: any) -> (),
	IsActive: (self: any) -> boolean,
}

----- Constants -----
local PROFILE_TEMPLATE: PlayerProfileData = {
	xp = 0,
	level = 1,
	upgradePoints = 0,
	upgrades = {
		coldHands = 0,
	},
}

----- Variables -----
local store: any = nil
local profiles: { [Player]: ProfileHandle } = {}

----- Private Functions -----
local function getStoreName(): string
	if RunService:IsStudio() then
		return ShopConfig.DEV_DATASTORE_NAME
	end
	return ShopConfig.PROD_DATASTORE_NAME
end

local function ensureValidData(data: PlayerProfileData)
	if typeof(data.xp) ~= "number" or data.xp ~= data.xp or data.xp < 0 or data.xp == math.huge then
		data.xp = 0
	end
	if typeof(data.level) ~= "number" or data.level ~= data.level or data.level < 1 or data.level == math.huge then
		data.level = 1
	else
		data.level = math.floor(data.level)
	end
	if typeof(data.upgradePoints) ~= "number" or data.upgradePoints ~= data.upgradePoints or data.upgradePoints < 0 or data.upgradePoints == math.huge then
		data.upgradePoints = 0
	else
		data.upgradePoints = math.floor(data.upgradePoints)
	end
	if typeof(data.upgrades) ~= "table" then
		data.upgrades = { coldHands = 0 }
	end
	local rank = data.upgrades.coldHands
	if typeof(rank) ~= "number" or rank ~= rank or rank < 0 or rank == math.huge then
		data.upgrades.coldHands = 0
	else
		data.upgrades.coldHands = math.clamp(math.floor(rank), 0, ShopConfig.COLD_HANDS_MAX_RANK)
	end
end

local function syncAttributes(player: Player, data: PlayerProfileData?)
	if not data then
		player:SetAttribute("ProgressionLoaded", false)
		player:SetAttribute("PlayerLevel", 1)
		player:SetAttribute("PlayerXP", 0)
		player:SetAttribute("UpgradePoints", 0)
		player:SetAttribute("ColdHandsRank", 0)
		return
	end

	player:SetAttribute("ProgressionLoaded", true)
	player:SetAttribute("PlayerLevel", data.level)
	player:SetAttribute("PlayerXP", data.xp)
	player:SetAttribute("UpgradePoints", data.upgradePoints)
	player:SetAttribute("ColdHandsRank", data.upgrades.coldHands)
end

local function getActiveProfile(player: Player): ProfileHandle?
	local profile = profiles[player]
	if not profile then
		return nil
	end
	if not profile:IsActive() then
		return nil
	end
	return profile
end

----- Module -----
local ProgressionService = {}

function ProgressionService.init()
	if store then
		return
	end
	store = ProfileStore.New(getStoreName(), PROFILE_TEMPLATE)
end

function ProgressionService.loadPlayer(player: Player)
	if not store then
		ProgressionService.init()
	end
	if profiles[player] then
		return
	end

	syncAttributes(player, nil)

	local profileKey = "Player_" .. tostring(player.UserId)
	local ok, profile = pcall(function()
		return store:StartSessionAsync(profileKey, {
			Cancel = function()
				return player.Parent ~= Players
			end,
		})
	end)

	if not ok then
		-- Do NOT overwrite with blank data when load fails
		warn("[ProgressionService] Failed to load profile for", player.Name, profile)
		player:SetAttribute("ProgressionLoaded", false)
		return
	end

	if profile == nil then
		-- Either load failed / locked or player left before finishing; never overwrite
		if player.Parent == Players then
			warn("[ProgressionService] Profile returned nil for", player.Name)
			player:SetAttribute("ProgressionLoaded", false)
		end
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()
	ensureValidData(profile.Data)

	profile.OnSessionEnd:Connect(function()
		if profiles[player] == profile then
			profiles[player] = nil
		end
		if player.Parent == Players then
			syncAttributes(player, nil)
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	profiles[player] = profile
	syncAttributes(player, profile.Data)
end

function ProgressionService.unloadPlayer(player: Player)
	local profile = profiles[player]
	profiles[player] = nil
	if profile then
		profile:EndSession()
	end
end

function ProgressionService.isLoaded(player: Player): boolean
	return getActiveProfile(player) ~= nil
end

function ProgressionService.awardOrderXp(player: Player): (boolean, boolean, number)
	local profile = getActiveProfile(player)
	if not profile then
		return false, false, 1
	end

	local data = profile.Data
	data.xp += ShopConfig.XP_PER_ORDER

	local leveledUp = false
	while data.xp >= ShopConfig.XP_PER_LEVEL do
		data.xp -= ShopConfig.XP_PER_LEVEL
		data.level += 1
		data.upgradePoints += 1
		leveledUp = true
	end

	syncAttributes(player, data)
	return true, leveledUp, data.level
end

function ProgressionService.purchaseUpgrade(player: Player, upgradeId: string): (boolean, string)
	if typeof(upgradeId) ~= "string" then
		return false, "Invalid upgrade"
	end

	local def = ShopConfig.getUpgradeById(upgradeId)
	if not def then
		return false, "Unknown upgrade"
	end

	local profile = getActiveProfile(player)
	if not profile then
		return false, "Data still loading"
	end

	local data = profile.Data
	if def.id ~= ShopConfig.COLD_HANDS_ID then
		return false, "Unknown upgrade"
	end

	local currentRank = data.upgrades.coldHands
	if currentRank >= def.maxRank then
		return false, def.displayName .. " is maxed!"
	end

	if data.upgradePoints < def.cost then
		return false, "Need " .. tostring(def.cost) .. " upgrade point"
	end

	data.upgradePoints -= def.cost
	data.upgrades.coldHands = currentRank + 1
	syncAttributes(player, data)
	return true, def.displayName .. " Lv." .. tostring(data.upgrades.coldHands) .. "!"
end

function ProgressionService.getMeltBonusSeconds(player: Player): number
	local profile = getActiveProfile(player)
	if not profile then
		return 0
	end
	local rank = math.clamp(profile.Data.upgrades.coldHands, 0, ShopConfig.COLD_HANDS_MAX_RANK)
	return rank * ShopConfig.COLD_HANDS_MELT_BONUS_PER_RANK
end

return ProgressionService
