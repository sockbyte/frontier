local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = game:GetService("ServerScriptService").Services
local Ships = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Ships"))
local VoyageNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("VoyageNetworking"))
local PlayerDataService = require(Services.PlayerDataService)
local VoyageService = require(Services.VoyageService)

-- The captain, and whoever they picked who is aboard their ship and has loaded a slot
local function getCrew(captain: Player, picked: { number }): { Player }
	local crew = { captain }
	for _, player in Players:GetPlayers() do
		local isPicked = player ~= captain and table.find(picked, player.UserId) ~= nil
		if isPicked and Ships.GetAboard(player) == captain.UserId and PlayerDataService:GetSlotNumber(player) ~= 0 then
			table.insert(crew, player)
		end
	end
	return crew
end

VoyageNetworking.Launch:Connect(function(player, ring, picked)
	return VoyageService:Launch(player, getCrew(player, picked), ring)
end)

VoyageNetworking.Jump:Connect(function(player, ring)
	return VoyageService:Jump(player, ring)
end)

VoyageNetworking.Return:Connect(function(player)
	return VoyageService:Return(player)
end)

VoyageNetworking.Resume:Connect(function(player)
	return VoyageService:Resume(player)
end)
