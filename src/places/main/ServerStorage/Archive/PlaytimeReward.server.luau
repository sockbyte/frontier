local Players = game:GetService("Players")
local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)
local EconomyNetworking = require(game:GetService("ReplicatedStorage").Network.EconomyNetworking)
local EconomyService = require(game:GetService("ServerScriptService").Services.EconomyService)

Players.PlayerAdded:Connect(function(player : Player)
	player:SetAttribute("JoinTime",os.time())
end)

EconomyNetworking.RequestPlaytimeCheck.OnServerEvent:Connect(function(player : Player)
	if PlayerDataService:Get(player,"HasHadPlayTimeReward") == false then
		PlayerDataService:Set(player,"HasHadPlayTimeReward", true)
		
		local reqTime = 20
		
		if (os.time()-player:GetAttribute("JoinTime"))>reqTime*60 then
			print("AWARDED")
			EconomyService:AddBunnySkin(player,"Mushroom")
		else
			print("NOT ENOUGH TIME")
		end
		
	end
end)