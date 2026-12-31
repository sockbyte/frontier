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

	-- A two-floor cabin with a door, windows, stairs and a roof, between the hatch and the wheel
	local function buildCabin(player: Player)
		local function place(part: Grid.Part)
			if not ShipService:PlacePart(player, part) then
				warn(`Couldn't place {Grid.GetKey(part)}`)
			end
		end
		local function wall(x: number, y: number, x2: number, y2: number, f: number, opening: Grid.Opening)
			local part = Grid.Draw("Wall", Vector2.new(x, y), Vector2.new(x2, y2), f, 9, 0)
			part.Openings = { opening }
			place(part)
		end
		local function floor(x: number, y: number, x2: number, y2: number, f: number, height: number, rotation: number)
			place(Grid.Draw("Floor", Vector2.new(x, y), Vector2.new(x2, y2), f, height, rotation))
		end

		for f = 1, 2 do
			if f == 2 then
				floor(-5, 16, 2, 27, 2, 0, 0)
				floor(2, 25, 5, 27, 2, 0, 0)
			end
			wall(-5, 16, 5, 16, f, if f == 1 then { N = "Door", X = 3, Y = 0 } else { N = "LargeWindow", X = 3, Y = 3 })
			wall(-5, 27, 5, 27, f, { N = "WideWindow", X = 3, Y = 4 })
			wall(-5, 16, -5, 27, f, { N = "TallWindow", X = 3, Y = 3 })
			wall(5, 16, 5, 27, f, { N = "SmallWindow", X = 3, Y = 4 })
		end
		place({ N = "Stairs", X = 2, Y = 16, F = 1, R = 0 })
		floor(-5, 16, 0, 27, 3, 3, 1)
		floor(0, 16, 5, 27, 3, 3, 3)
	end

	VoyageNetworking.DebugBuild:Connect(function(player, name)
		if name == "Cabin" then
			buildCabin(player)
		elseif name == "IronOre" then
			for _ = 1, 25 do
				InventoryService:Add(player, name)
			end
		elseif name == "Clear" then
			-- Floors last, as they can't be removed from under things
			local parts = table.clone(PlayerDataService:Get(player, "Ship").Parts)
			table.sort(parts, function(a, b)
				return not a.N:find("Floor") and b.N:find("Floor") ~= nil
			end)
			for _, part in parts do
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
