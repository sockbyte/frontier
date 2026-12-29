local ProfileNetworking =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("ProfileNetworking"))
local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)
local PlayerProfileService = {}

PlayerDataService.PlayerDataReady:Connect(function(player, slotData)
	--task.wait(10)
	--print("here come the apples")
	--PlayerDataService:ArrayInsert(player, "Inventory", {N = "RedDebugSword", Q = 1})
	--ToolService:RemoveToolFrom(player,"Apple")
	--ToolService:AddToolTo(player, "Apple", 99)
end)
