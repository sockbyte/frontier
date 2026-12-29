local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)
local GameNetworking = require(game:GetService("ReplicatedStorage").Network.GameNetworking)
local RoundService = require(game:GetService("ServerScriptService").Services.RoundService)


GameNetworking.IsRoundOn:Connect(function(player: Player): (boolean, unknown?) 	
	return true, RoundService:IsRoundOn()
end)