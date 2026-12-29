local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)
local Replion = require(game:GetService("ReplicatedStorage").Packages.Replion)

PlayerDataService.PlayerDataReady:Connect(function(player: Player, profile) 
	local rep = Replion.Server:GetReplionFor(player,"PlayerData") :: Replion.ServerReplion<PlayerDataService.Profile_Template>
	
	if rep then
		local leaderstats = Instance.new("Folder") 
		leaderstats.Name = "leaderstats" 
		leaderstats.Parent = player
		
		local Carrots = Instance.new("NumberValue")
		Carrots.Name = "Carrots" 
		Carrots.Parent = leaderstats 
		Carrots.Value = rep:Get("Carrots")
		
		local Wins = Instance.new("NumberValue")
		Wins.Name = "Wins" 
		Wins.Parent = leaderstats 
		Wins.Value = rep:Get("Wins")
		
		local Knockouts = Instance.new("NumberValue")
		Knockouts.Name = "Knockouts" 
		Knockouts.Parent = leaderstats 
		Knockouts.Value = rep:Get("Knockouts")
		
		rep:OnChange("Carrots",function(newVal)
			Carrots.Value = newVal
		end)
		
		rep:OnChange("Wins",function(newVal)
			Wins.Value = newVal
		end)
		
		rep:OnChange("Knockouts",function(newVal)
			Knockouts.Value = newVal
		end)
	end
end)