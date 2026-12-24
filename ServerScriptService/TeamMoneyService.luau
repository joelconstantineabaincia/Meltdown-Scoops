--!strict
-- TeamMoneyService
-- Owns the shared server-side team money total and mirrors it to clients.
-- Container: ServerScriptService

----- Services -----
local ReplicatedStorage = game:GetService("ReplicatedStorage")

----- Variables -----
local teamMoney: number = 0

----- Module -----
local TeamMoneyService = {}

function TeamMoneyService.init()
	teamMoney = 0
	ReplicatedStorage:SetAttribute("TeamMoney", teamMoney)
end

function TeamMoneyService.getMoney(): number
	return teamMoney
end

function TeamMoneyService.addMoney(amount: number): number
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		warn("[TeamMoneyService] Rejected invalid money amount:", amount)
		return teamMoney
	end
	teamMoney += amount
	ReplicatedStorage:SetAttribute("TeamMoney", teamMoney)
	return teamMoney
end

function TeamMoneyService.spendMoney(amount: number): (boolean, number)
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		warn("[TeamMoneyService] Rejected invalid spend amount:", amount)
		return false, teamMoney
	end
	if teamMoney < amount then
		return false, teamMoney
	end
	teamMoney -= amount
	ReplicatedStorage:SetAttribute("TeamMoney", teamMoney)
	return true, teamMoney
end

function TeamMoneyService.reset()
	teamMoney = 0
	ReplicatedStorage:SetAttribute("TeamMoney", teamMoney)
end

return TeamMoneyService
