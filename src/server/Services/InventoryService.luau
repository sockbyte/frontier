--!strict
-- The backpack, where Minor items go.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Util = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Util"))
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

return InventoryService
