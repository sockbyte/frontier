--!strict
-- Keeps every player's ship docked while they're at the Citadel.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")
local DockService = require(Services:WaitForChild("DockService"))
local PlayerDataService = require(Services:WaitForChild("PlayerDataService"))
local ShipService = require(Services:WaitForChild("ShipService"))

local HarborService = {}

local function onPlayerReady(player: Player): ()
	local dock = DockService:Claim(player)
	if not dock then
		return
	end

	local ship = ShipService:Spawn(player, dock)
	local spawnLocation = ship:FindFirstChild("Spawn") :: SpawnLocation
	spawnLocation.Enabled = false -- Or anyone could spawn on it
	ship:AddPersistentPlayer(player)
	ship:SetAttribute("Phase", "Docked")
end

function HarborService:Init(): ()
	PlayerDataService.PlayerDataReady:Connect(onPlayerReady)
	Players.PlayerRemoving:Connect(function(player: Player)
		ShipService:Despawn(player.UserId)
	end)
end

return HarborService
