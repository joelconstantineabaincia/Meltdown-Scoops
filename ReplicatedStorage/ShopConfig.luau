--!strict
-- ShopConfig
-- Shared constants and flavor definitions for Meltdown Scoops (Stage 1).
-- Container: ReplicatedStorage

export type FlavorId = "vanilla" | "chocolate" | "strawberry" | "mango" | "ube"

export type FlavorDefinition = {
	id: FlavorId,
	displayName: string,
	color: Color3,
}

local FLAVORS: { FlavorDefinition } = {
	{
		id = "vanilla",
		displayName = "Vanilla",
		color = Color3.fromRGB(255, 246, 214),
	},
	{
		id = "chocolate",
		displayName = "Chocolate",
		color = Color3.fromRGB(115, 72, 48),
	},
	{
		id = "strawberry",
		displayName = "Strawberry",
		color = Color3.fromRGB(255, 130, 165),
	},
}

local UNLOCKABLE_FLAVORS: { FlavorDefinition } = {
	{
		id = "mango",
		displayName = "Mango",
		color = Color3.fromRGB(255, 192, 58),
	},
	{
		id = "ube",
		displayName = "Ube",
		color = Color3.fromRGB(162, 108, 224),
	},
}

local FLAVOR_BY_ID: { [string]: FlavorDefinition } = {}
for _, flavor in FLAVORS do
	FLAVOR_BY_ID[flavor.id] = flavor
end
for _, flavor in UNLOCKABLE_FLAVORS do
	FLAVOR_BY_ID[flavor.id] = flavor
end

local ShopConfig = {
	REWARD_PER_ORDER = 10,
	CUSTOMER_RESPAWN_DELAY = 2,
	PROMPT_COOLDOWN = 0.25,
	SCOOP_MELT_DURATION_SECONDS = 12,
	PUDDLE_DROP_INTERVAL_SECONDS = 4,
	PUDDLE_MAX_COUNT = 8,
	PUDDLE_SLIP_COOLDOWN_SECONDS = 2.5,
	PUDDLE_SLIP_DURATION_SECONDS = 1.2,
	PUDDLE_MOP_HOLD_DURATION = 0.4,
	DAY_DURATION_SECONDS = 120,
	DAY_ONE_BILL = 50,
	BILL_INCREMENT_PER_DAY = 10,
	TRY_AGAIN_REMOTE_NAME = "TryAgainRequest",
	TRY_AGAIN_COOLDOWN = 0.5,
	XP_PER_ORDER = 10,
	XP_PER_LEVEL = 100,
	UPGRADE_REMOTE_NAME = "UpgradeRequest",
	UPGRADE_COOLDOWN = 0.3,
	DEV_DATASTORE_NAME = "MeltdownScoops_Dev_v1",
	PROD_DATASTORE_NAME = "MeltdownScoops_Prod_v1",
	COLD_HANDS_ID = "coldHands",
	COLD_HANDS_MAX_RANK = 5,
	COLD_HANDS_COST = 1,
	COLD_HANDS_MELT_BONUS_PER_RANK = 1,
	CHALLENGE_BROKEN_FREEZER_ID = "brokenFreezer",
	CHALLENGE_RUSH_HOUR_ID = "rushHour",
	BROKEN_FREEZER_MELT_MULTIPLIER = 0.5,
	RUSH_HOUR_CUSTOMER_RESPAWN_DELAY = 0.5,
	RUSH_HOUR_REWARD_PER_ORDER = 15,
	VOTE_AFTER_DAY = 3,
	VOTE_DURATION_SECONDS = 15,
	VOTE_REMOTE_NAME = "VoteFlavorRequest",
	VOTE_COOLDOWN = 0.2,
	FLAVORS = FLAVORS,
	UNLOCKABLE_FLAVORS = UNLOCKABLE_FLAVORS,
}

export type ChallengeDefinition = {
	id: string,
	displayName: string,
	description: string,
}

local CHALLENGES: { ChallengeDefinition } = {
	{
		id = "brokenFreezer",
		displayName = "Broken Freezer",
		description = "Scoops melt twice as fast!",
	},
	{
		id = "rushHour",
		displayName = "Rush Hour",
		description = "Customers arrive in 0.5s & pay $15!",
	},
}

local CHALLENGE_BY_ID: { [string]: ChallengeDefinition } = {}
for _, challenge in CHALLENGES do
	CHALLENGE_BY_ID[challenge.id] = challenge
end

ShopConfig.CHALLENGES = CHALLENGES

function ShopConfig.getChallengeById(challengeId: string): ChallengeDefinition?
	if typeof(challengeId) ~= "string" then
		return nil
	end
	return CHALLENGE_BY_ID[challengeId]
end

export type UpgradeDefinition = {
	id: string,
	displayName: string,
	maxRank: number,
	cost: number,
	meltBonusPerRank: number,
}

local UPGRADES: { [string]: UpgradeDefinition } = {
	coldHands = {
		id = "coldHands",
		displayName = "Cold Hands",
		maxRank = ShopConfig.COLD_HANDS_MAX_RANK,
		cost = ShopConfig.COLD_HANDS_COST,
		meltBonusPerRank = ShopConfig.COLD_HANDS_MELT_BONUS_PER_RANK,
	},
}

function ShopConfig.getUpgradeById(upgradeId: string): UpgradeDefinition?
	if typeof(upgradeId) ~= "string" then
		return nil
	end
	return UPGRADES[upgradeId]
end

function ShopConfig.getBillForDay(dayNumber: number): number
	if typeof(dayNumber) ~= "number" or dayNumber ~= dayNumber or dayNumber == math.huge then
		return ShopConfig.DAY_ONE_BILL
	end
	local safeDay = math.max(1, math.floor(dayNumber))
	return ShopConfig.DAY_ONE_BILL + (safeDay - 1) * ShopConfig.BILL_INCREMENT_PER_DAY
end

function ShopConfig.getFlavorById(flavorId: string): FlavorDefinition?
	if typeof(flavorId) ~= "string" then
		return nil
	end
	return FLAVOR_BY_ID[flavorId]
end

return ShopConfig
