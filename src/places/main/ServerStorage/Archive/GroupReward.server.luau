local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)


workspace.Lobby.Map.All.Main["Free Carrots"].we.de.ProximityPrompt.Triggered:Connect(function(player)
	if player:IsInGroupAsync(845788368)
		and PlayerDataService:Get(player,"HasHadGroupReward") == false
	then
		PlayerDataService:Set(player,"HasHadGroupReward", true)
		PlayerDataService:Update(player,"Carrots",function(oldcarrots : number)
			return oldcarrots + 500
		end)
	end
end)

local EconomyNetworking = require(game:GetService("ReplicatedStorage").Network.EconomyNetworking)
local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)


EconomyNetworking.RequestGroupCheck.OnServerEvent:Connect(function(player : Player)
	if player:IsInGroupAsync(845788368)
		and PlayerDataService:Get(player,"HasHadGroupReward") == false
	then
		PlayerDataService:Set(player,"HasHadGroupReward", true)
		PlayerDataService:Update(player,"Carrots",function(oldcarrots : number)
			return oldcarrots + 500
		end)
	end
end)