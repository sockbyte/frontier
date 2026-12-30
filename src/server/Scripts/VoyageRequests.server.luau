local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VoyageNetworking =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("VoyageNetworking"))
local VoyageService = require(game:GetService("ServerScriptService").Services.VoyageService)

VoyageNetworking.Launch:Connect(function(player, ring)
	-- Until crews can be formed, Studio tests take everyone along
	local crew = if RunService:IsStudio() then Players:GetPlayers() else { player }
	return VoyageService:Launch(player, crew, ring)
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
