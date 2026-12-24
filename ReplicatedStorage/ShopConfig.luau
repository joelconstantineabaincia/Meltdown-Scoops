--!strict
-- ShopConfig
-- Shared constants and flavor definitions for Meltdown Scoops (Stage 1).
-- Container: ReplicatedStorage

export type FlavorId = "vanilla" | "chocolate" | "strawberry"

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

local FLAVOR_BY_ID: { [string]: FlavorDefinition } = {}
for _, flavor in FLAVORS do
	FLAVOR_BY_ID[flavor.id] = flavor
end

local ShopConfig = {
	REWARD_PER_ORDER = 10,
	CUSTOMER_RESPAWN_DELAY = 2,
	PROMPT_COOLDOWN = 0.25,
	FLAVORS = FLAVORS,
}

function ShopConfig.getFlavorById(flavorId: string): FlavorDefinition?
	if typeof(flavorId) ~= "string" then
		return nil
	end
	return FLAVOR_BY_ID[flavorId]
end

return ShopConfig
