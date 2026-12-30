--!strict
-- Adds to and takes from a list of stacks, which is what backpacks and chests are.
-- These change the list, so give them a copy of saved data.

local Grid = require(script.Parent:WaitForChild("Grid"))
local Loot = require(script.Parent:WaitForChild("Loot"))

local STACK_SIZE = 20

local Stacks = {}

Stacks.BackpackSlots = 12
Stacks.HotbarSlots = 7

-- Adds as much of `new` as fits in this many slots, and returns how much didn't.
function Stacks.Add(stacks: { Grid.Stack }, new: Grid.Stack, slots: number): number
	local left, crewKey = new.Q, Loot.GetCrewKey(new.Crew)
	for _, stack in stacks do
		if stack.N == new.N and Loot.GetCrewKey(stack.Crew) == crewKey then
			local added = math.min(left, STACK_SIZE - stack.Q)
			stack.Q += added
			left -= added
		end
	end
	while left > 0 and #stacks < slots do
		local added = math.min(left, STACK_SIZE)
		table.insert(stacks, { N = new.N, Q = added, Crew = new.Crew })
		left -= added
	end
	return left
end

function Stacks.Take(stacks: { Grid.Stack }, index: number, quantity: number): ()
	local stack = stacks[index]
	stack.Q -= quantity
	if stack.Q == 0 then
		table.remove(stacks, index)
	end
end

return Stacks
