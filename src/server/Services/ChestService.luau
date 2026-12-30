--!strict
-- Moves Minor items between players' backpacks and the chests on their crew's ship.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local Stacks = require(Modules:WaitForChild("Stacks"))
local Util = require(Modules:WaitForChild("Util"))
local VoyageDefs = require(Modules:WaitForChild("VoyageDefs"))
local ChestNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("ChestNetworking"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local ShipService = require(script.Parent:WaitForChild("ShipService"))

local REACH = 12 -- A bit further than BackpackController lets go

local ChestService = {}

-- Returns the chest and its captain, if the player can use it right now.
local function getChest(player: Player, key: string): (Grid.Part?, Player?)
	local captainId = (player:GetAttribute("CaptainId") or player.UserId) :: number
	local captain = Players:GetPlayerByUserId(captainId)
	local ship, character = ShipService:Get(captainId), player.Character
	if not captain or not ship or not character or ship:GetAttribute("Phase") == "Docking" then
		return nil, nil
	end

	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	local part = data and Grid.FindPart(data, key)
	if not part or not PartDefs[part.N] or not PartDefs[part.N].Slots then
		return nil, nil
	end

	-- Not the model's pivot, as that stays behind when physics moves the ship
	local block = (ship:FindFirstChild(key) :: Instance):FindFirstChildWhichIsA("BasePart") :: BasePart
	if (block.Position - character:GetPivot().Position).Magnitude > REACH then
		return nil, nil
	end
	return part, captain
end

-- Moves as much of a stack as fits. Items without a Crew get this one.
local function moveStack(
	from: { Grid.Stack },
	index: number,
	to: { Grid.Stack },
	slots: number,
	crew: VoyageDefs.Crew?
): ()
	local stack = from[index]
	local def = stack and ItemDefs[stack.N]
	if def and def.Kind == "Minor" then
		local left = Stacks.Add(to, { N = stack.N, Q = stack.Q, Crew = stack.Crew or crew }, slots)
		Stacks.Take(from, index, stack.Q - left)
	end
end

-- Moves one stack into or out of a chest, or all of them if there's no index.
function ChestService:Move(player: Player, key: string, isStoring: boolean, index: number?): ()
	local chest, captain = getChest(player, key)
	local inventory = PlayerDataService:Get(player, "Inventory") :: { Grid.Stack }?
	if not chest or not captain or not inventory then
		return
	end

	local backpack, items = Util.deepcopy(inventory), Util.deepcopy(chest.Items or {})
	local from, to, slots, crew = items, backpack, Stacks.BackpackSlots, nil :: VoyageDefs.Crew?
	if isStoring then
		from, to = backpack, items
		slots, crew = PartDefs[chest.N].Slots :: number, ShipService:GetLootCrew(captain)
	end

	if index then
		moveStack(from, index, to, slots, crew)
	else
		for i = #from, 1, -1 do
			moveStack(from, i, to, slots, crew)
		end
	end

	PlayerDataService:Set(player, "Inventory", backpack)
	ShipService:SetItems(captain, key, items)
end

function ChestService:Init(): ()
	ChestNetworking.Move:Connect(function(player: Player, key: string, isStoring: boolean, index: number?)
		ChestService:Move(player, key, isStoring, index)
	end)
end

return ChestService
