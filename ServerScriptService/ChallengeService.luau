--!strict
-- ChallengeService
-- Server-owned daily challenge selection and gameplay modifiers (Day 2+).
-- Container: ServerScriptService

----- Services -----
local ReplicatedStorage = game:GetService("ReplicatedStorage")

----- Dependencies -----
local ShopConfig = require(ReplicatedStorage:WaitForChild("ShopConfig"))

----- Variables -----
local activeChallengeId: string = ""
local bannerSequence: number = 0
local rng = Random.new()

----- Private Functions -----
local function publishChallenge(triggerBanner: boolean)
	local def = if activeChallengeId ~= "" then ShopConfig.getChallengeById(activeChallengeId) else nil
	if def then
		ReplicatedStorage:SetAttribute("ActiveChallengeId", def.id)
		ReplicatedStorage:SetAttribute("ActiveChallengeName", def.displayName)
		ReplicatedStorage:SetAttribute("ActiveChallengeDescription", def.description)
		if triggerBanner then
			bannerSequence += 1
			ReplicatedStorage:SetAttribute("ChallengeBannerSeq", bannerSequence)
		end
	else
		ReplicatedStorage:SetAttribute("ActiveChallengeId", "")
		ReplicatedStorage:SetAttribute("ActiveChallengeName", "")
		ReplicatedStorage:SetAttribute("ActiveChallengeDescription", "")
	end
end

----- Module -----
local ChallengeService = {}

function ChallengeService.init()
	activeChallengeId = ""
	bannerSequence = 0
	ReplicatedStorage:SetAttribute("ChallengeBannerSeq", 0)
	publishChallenge(false)
end

function ChallengeService.clearChallenge()
	activeChallengeId = ""
	publishChallenge(false)
end

function ChallengeService.selectChallengeForDay(dayNumber: number): string
	if typeof(dayNumber) ~= "number" or dayNumber ~= dayNumber or dayNumber < 2 then
		activeChallengeId = ""
		publishChallenge(false)
		return activeChallengeId
	end

	local challenges = ShopConfig.CHALLENGES
	if #challenges == 0 then
		activeChallengeId = ""
		publishChallenge(false)
		return activeChallengeId
	end

	local chosen = challenges[rng:NextInteger(1, #challenges)]
	activeChallengeId = chosen.id
	publishChallenge(true)
	return activeChallengeId
end

function ChallengeService.getActiveChallengeId(): string
	return activeChallengeId
end

function ChallengeService.getMeltTimeMultiplier(): number
	if activeChallengeId == ShopConfig.CHALLENGE_BROKEN_FREEZER_ID then
		return ShopConfig.BROKEN_FREEZER_MELT_MULTIPLIER
	end
	return 1
end

function ChallengeService.getCustomerRespawnDelay(): number
	if activeChallengeId == ShopConfig.CHALLENGE_RUSH_HOUR_ID then
		return ShopConfig.RUSH_HOUR_CUSTOMER_RESPAWN_DELAY
	end
	return ShopConfig.CUSTOMER_RESPAWN_DELAY
end

function ChallengeService.getOrderReward(): number
	if activeChallengeId == ShopConfig.CHALLENGE_RUSH_HOUR_ID then
		return ShopConfig.RUSH_HOUR_REWARD_PER_ORDER
	end
	return ShopConfig.REWARD_PER_ORDER
end

return ChallengeService
