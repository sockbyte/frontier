local EconomyNetworking = require(game:GetService("ReplicatedStorage").Network.EconomyNetworking)
local EconomyService = require(game:GetService("ServerScriptService").Services.EconomyService)

EconomyNetworking.RequestWheelSpin:Connect(function(player : Player)
	local success, returnVal = EconomyService:RequestPrizeWheel(player)
	
	return success, returnVal
end)

EconomyNetworking.RequestEggBuy:Connect(function(player : Player, eggName : string)
	if eggName and typeof(eggName)=="string" then
		local success, returnVal = EconomyService:RequestUnbox(player,eggName)

		return success, returnVal
	else
		return false, "Invalid request"
	end
end)