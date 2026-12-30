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

	-- A two-floor cabin with stairs and a roof, 4 squares wide and 5 long, between the mast and the wheel
	local function buildCabin(player: Player)
		local function place(name: string, x: number, y: number, f: number, r: number)
			if not ShipService:PlacePart(player, { N = name, X = x, Y = y + 5, F = f, R = r }) then
				warn(`Couldn't place {name} at {x}, {y} on floor {f}`)
			end
		end

		place("Stairs", 5, 4, 1, 0)
		place("Chest", 2, 4, 1, 1)
		for f = 1, 2 do
			if f == 2 then
				for y = 3, 7 do
					for x = 2, 5 do
						if x ~= 5 or y < 4 or y > 6 then -- The stairs' opening
							place("Floor", x, y, 2, 0)
						end
					end
				end
			end

			for x = 2, 5 do
				place(if x % 2 == 0 then "Wall" else "Window", x, 3, f, 0)
			end
			for y = 3, 7 do
				place(if y == 5 then "Window" else "Wall", 2, y, f, 1)
				place("Wall", 6, y, f, 1)
			end
			place("Wall", 2, 8, f, 0)
			place("Door", 3, 8, f, 0)
			place("Wall", 5, 8, f, 0)
		end
		for y = 3, 7 do
			place("RoofSlope", 2, y, 3, 1)
			place("Roof", 3, y, 3, 0)
			place("Roof", 4, y, 3, 0)
			place("RoofSlope", 5, y, 3, 3)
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
			-- Tiles last, as they can't be removed from under things
			local parts = table.clone(PlayerDataService:Get(player, "Ship").Parts)
			table.sort(parts, function(a, b)
				return a.N ~= "Floor" and b.N == "Floor"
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
				player.Character:PivotTo(ship:GetPivot() * CFrame.new(0, 6, 15))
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
