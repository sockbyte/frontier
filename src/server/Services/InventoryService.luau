--!strict
-- The backpack, where Minor items go.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local Loot = require(Modules:WaitForChild("Loot"))
local Util = require(Modules:WaitForChild("Util"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local MAX_STACKS = 12
local STACK_SIZE = 20

local InventoryService = {}

-- Returns false if there's no room.
function InventoryService:Add(player: Player, name: string): boolean
	local data = PlayerDataService:Get(player, "Inventory")
	if not data then
		return false
	end

	local new = Util.deepcopy(data)
	for _, stack in new do
		if stack.N == name and stack.Q < STACK_SIZE then
			stack.Q += 1
			PlayerDataService:Set(player, "Inventory", new)
			return true
		end
	end

	if #new >= MAX_STACKS then
		return false
	end
	table.insert(new, { N = name, Q = 1 })
	PlayerDataService:Set(player, "Inventory", new)
	return true
end

-- Moves everything that's sold into `sold` (see Loot.Matches).
function InventoryService:TakeLoot(player: Player, sold: { Grid.Stack }, key: string?): ()
	local new = Util.deepcopy(PlayerDataService:Get(player, "Inventory") :: { Grid.Stack })
	local before = #sold
	Loot.Take(new, sold, key)
	if #sold > before then
		PlayerDataService:Set(player, "Inventory", new)
	end
end

return InventoryService
