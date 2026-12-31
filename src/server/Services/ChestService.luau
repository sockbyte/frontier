--!strict
-- Moves Minor items between players' backpacks and the chests on their crew's ship,
-- and takes building materials out of its hold.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local Ships = require(Modules:WaitForChild("Ships"))
local Stacks = require(Modules:WaitForChild("Stacks"))
local Util = require(Modules:WaitForChild("Util"))
local ChestNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("ChestNetworking"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local MailService = require(script.Parent:WaitForChild("MailService"))
local ShipService = require(script.Parent:WaitForChild("ShipService"))

local REACH = 12 -- A bit further than BackpackController lets go

local ChestService = {}

-- Returns the captain of the player's crew and their ship's data, if the player can reach
-- the part of it with this name.
local function getShip(player: Player, name: string): (Player?, Grid.Ship?)
	local captainId = Ships.GetCaptainId(player)
	local captain = Players:GetPlayerByUserId(captainId)
	local ship, character = ShipService:Get(captainId), player.Character
	local part = ship and ship:FindFirstChild(name)
	if not captain or not part or not character then
		return nil, nil
	end

	-- Not a model's pivot, as that stays behind when physics moves the ship
	local block = (if part:IsA("BasePart") then part else part:FindFirstChildWhichIsA("BasePart")) :: BasePart
	if (block.Position - character:GetPivot().Position).Magnitude > REACH then
		return nil, nil
	end
	return captain, PlayerDataService:Get(captain, "Ship")
end

-- Returns the chest and its captain, if the player can use it right now.
local function getChest(player: Player, key: string): (Grid.Part?, Player?)
	if not Grid.GetFloor(key) then
		return nil, nil -- Something else on the ship
	end
	local captain, data = getShip(player, key)
	local part = data and Grid.FindPart(data, key)
	if not part or not PartDefs[part.N] or not PartDefs[part.N].Slots then
		return nil, nil
	end
	return part, captain
end

-- Moves one stack into or out of a chest, or all of them if there's no index. It takes
-- a moment to arrive if they're moving between the captain's data and someone else's.
function ChestService:Move(player: Player, key: string, isStoring: boolean, index: number?): ()
	local chest, captain = getChest(player, key)
	local inventory = PlayerDataService:Get(player, "Inventory") :: { Grid.Stack }?
	if not chest or not captain or not inventory then
		return
	end

	local from, to = Util.deepcopy(inventory), Util.deepcopy(chest.Items or {})
	local slots, crew = PartDefs[chest.N].Slots :: number, ShipService:GetLootCrew(captain)
	local receiver, receiverChest = captain, key :: string?
	if not isStoring then
		from, to = to, from
		slots, crew = Stacks.BackpackSlots, nil
		receiver, receiverChest = player, nil
	end
	for _, stack in MailService:GetArriving(receiver, receiverChest) do
		Stacks.Add(to, stack, math.huge)
	end

	-- Takes as much of each stack as fits. Items without a Crew get this one.
	local moved: { Grid.Stack } = {}
	for i = #from, 1, -1 do
		local stack = from[i]
		local def = ItemDefs[stack.N]
		if (not index or i == index) and def and def.Kind == "Minor" then
			local new: Grid.Stack = { N = stack.N, Q = stack.Q, Crew = stack.Crew or crew }
			new.Q -= Stacks.Add(to, new, slots)
			if new.Q > 0 then
				Stacks.Take(from, i, new.Q)
				table.insert(moved, new)
			end
		end
	end
	if #moved == 0 then
		return
	end

	if isStoring then
		PlayerDataService:Set(player, "Inventory", from)
	else
		ShipService:SetItems(captain, key, from)
	end
	MailService:Send(
		if isStoring then player else captain,
		receiver.UserId,
		PlayerDataService:GetSlotNumber(receiver),
		{ Items = moved, Chest = receiverChest }
	)
end

-- Gives the player one of an item that's stored as materials. It only goes back on its own
-- when they come aboard again (see ShipService).
function ChestService:Take(player: Player, name: string): ()
	local captain, data = getShip(player, "Hold")
	local def = ItemDefs[name]
	if
		captain
		and data
		and def
		and def.Materials
		and Grid.CanAfford(data, def.Materials)
		and CarryService:Add(player, name)
	then
		ShipService:AddMaterials(captain, def.Materials, -1)
	end
end

function ChestService:Init(): ()
	ChestNetworking.Move:Connect(function(player: Player, key: string, isStoring: boolean, index: number?)
		ChestService:Move(player, key, isStoring, index)
	end)
	ChestNetworking.Take:Connect(function(player: Player, name: string)
		ChestService:Take(player, name)
	end)
end

return ChestService
