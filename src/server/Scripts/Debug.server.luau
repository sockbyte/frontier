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

if game:GetService("RunService"):IsStudio() then
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Grid = require(ReplicatedStorage.Modules.Grid)
	local VoyageNetworking = require(ReplicatedStorage.Network.VoyageNetworking)
	local ShipService = require(game:GetService("ServerScriptService").Services.ShipService)

	VoyageNetworking.DebugAddCargo:Connect(function(player, name)
		local space = Grid.FindSpace(PlayerDataService:Get(player, "Ship"), name)
		if space then
			ShipService:PlaceItem(player, "Cargo", space)
		else
			warn(`No space for {name}`)
		end
	end)
end
