local ProfileNetworking =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("ProfileNetworking"))
local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)
local PlayerProfileService = {}

ProfileNetworking.CreateSlot:Connect(function(player)
	PlayerDataService:CreateSlot(player)
end)

ProfileNetworking.SetSlot:Connect(function(player, slotNumber)
	PlayerDataService:SetPlayerSlot(player, slotNumber)
end)
