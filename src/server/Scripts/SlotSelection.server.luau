local ProfileNetworking =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("ProfileNetworking"))
local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)

local function sendSlots(player)
	ProfileNetworking.Slots:FireClient(player, PlayerDataService:GetSlots(player))
end

PlayerDataService.ProfileLoaded:Connect(sendSlots)

ProfileNetworking.CreateSlot:Connect(function(player)
	PlayerDataService:CreateSlot(player)
	sendSlots(player)
end)

ProfileNetworking.SetSlot:Connect(function(player, slotNumber)
	PlayerDataService:SetPlayerSlot(player, slotNumber)
end)
