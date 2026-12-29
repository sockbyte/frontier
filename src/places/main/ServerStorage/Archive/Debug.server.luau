local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)
local BunnySpawner = require(game:GetService("ServerScriptService").Modules.BunnySpawner)
local RoundService = require(game:GetService("ServerScriptService").Services.RoundService)
local DebugNetworking = require(game:GetService("ReplicatedStorage").Network.DebugNetworking)
local PlayerProfileService = {}

DebugNetworking.DebugStartRound.OnServerEvent:Connect(function(player : Player)
	if player.Name == "spacefighterboss" then
		RoundService:StartGame()
	end
end)
