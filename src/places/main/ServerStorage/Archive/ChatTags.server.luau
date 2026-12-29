local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)

PlayerDataService.PlayerDataReady:Connect(function(player: Player, profile) 

	if profile.CurrentTitle then
		player:SetAttribute("CurrentTitle", profile.CurrentTitle)
	end
end)