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
	local InventoryService = require(game:GetService("ServerScriptService").Services.InventoryService)
	local ShipService = require(game:GetService("ServerScriptService").Services.ShipService)

	-- A cabin in the hold with a door at each end
	local function buildCabin(player: Player)
		local function place(part: Grid.Part)
			if not ShipService:PlacePart(player, part) then
				warn(`Couldn't place {Grid.GetKey(part)}`)
			end
		end
		for y = 6, 16, 10 do
			local partition = Grid.Draw("Partition", Vector2.new(-4, y), Vector2.new(4, y))
			partition.Openings = { { N = "Door", X = 2 } }
			place(partition)
		end
	end

	VoyageNetworking.DebugBuild:Connect(function(player, name)
		if name == "Cabin" then
			buildCabin(player)
		elseif name == "IronOre" then
			for _ = 1, 25 do
				InventoryService:Add(player, name)
			end
		elseif name == "Clear" then
			for _, part in table.clone(PlayerDataService:Get(player, "Ship").Parts) do
				ShipService:RemovePart(player, Grid.GetKey(part))
			end
		elseif name == "Knock" then
			local service = game:GetService("ServerScriptService").PlaceServices:FindFirstChild("KnockService") :: any
			if service then
				(require(service) :: any):Knock(player)
			end
		elseif name == "Board" then
			local ship = ShipService:Get(player.UserId)
			if ship then
				player.Character:PivotTo(ship:GetPivot() * CFrame.new(5, 5, 8))
			end
		else
			local space = Grid.FindSpace(PlayerDataService:Get(player, "Ship"), name)
			if space then
				ShipService:PlacePart(player, space)
			else
				warn(`No space for {name}`)
			end
		end
	end)
end
