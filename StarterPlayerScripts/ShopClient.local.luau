--!strict
-- ShopClient
-- Thin client bootstrap for Meltdown Scoops HUD.
-- Container: StarterPlayer.StarterPlayerScripts

local StarterPlayerScripts = script.Parent
local ShopHudController = require(StarterPlayerScripts:WaitForChild("ShopHudController"))

ShopHudController.init()
