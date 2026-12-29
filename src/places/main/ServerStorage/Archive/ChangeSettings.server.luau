local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SettingsNetworking = require(game:GetService("ReplicatedStorage").Network.SettingsNetworking)
local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)

SettingsNetworking.ChangeSetting.OnServerEvent:Connect(function(player : Player, settingsName : string, val : any)
	if settingsName == "PlayBGM" and typeof(val)=="boolean" then
		PlayerDataService:Set(player,"PlayBGM",val)
	end
end)


local afkSample = ReplicatedStorage.SharedAssets.UI.BillboardGui

SettingsNetworking.AFKToggle.OnServerEvent:Connect(function(player : Player, val : boolean)
	if typeof(val)=="boolean" then
		player:SetAttribute("AFK",val)
		
		if player.Character and player.Character:FindFirstChild("Head") then
			if val then
				local afkGui = afkSample:Clone()
				afkGui.Adornee = player.Character:FindFirstChild("Head")
				afkGui.Parent = player.Character:FindFirstChild("Head")
			elseif player.Character.Head:FindFirstChild("BillboardGui") then
				player.Character.Head:FindFirstChild("BillboardGui"):Destroy()
			end
		end
	end
end)
