--!strict
-- The backpack, where Minor items go.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Stacks = require(Modules:WaitForChild("Stacks"))
local Util = require(Modules:WaitForChild("Util"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local InventoryService = {}

-- Returns false if there's no room.
function InventoryService:Add(player: Player, name: string): boolean
	local data = PlayerDataService:Get(player, "Inventory")
	if not data then
		return false
	end

	local new = Util.deepcopy(data)
	if Stacks.Add(new, { N = name, Q = 1 }, Stacks.BackpackSlots) > 0 then
		return false
	end
	PlayerDataService:Set(player, "Inventory", new)
	return true
end

return InventoryService
