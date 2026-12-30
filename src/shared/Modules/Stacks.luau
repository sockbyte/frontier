--!strict
-- Adds to and takes from a list of stacks, which is what backpacks and chests are.
-- These change the list, so give them a copy of saved data.

local Grid = require(script.Parent:WaitForChild("Grid"))
local VoyageDefs = require(script.Parent:WaitForChild("VoyageDefs"))

local STACK_SIZE = 20

local Stacks = {}

Stacks.BackpackSlots = 12

local function isSameCrew(a: VoyageDefs.Crew?, b: VoyageDefs.Crew?): boolean
	if not a or not b then
		return a == b
	end
	for userId, slot in a do
		if b[userId] ~= slot then
			return false
		end
	end
	for userId in b do
		if not a[userId] then
			return false
		end
	end
	return true
end

-- Adds as much of `new` as fits in this many slots, and returns how much didn't.
function Stacks.Add(stacks: { Grid.Stack }, new: Grid.Stack, slots: number): number
	local left = new.Q
	for _, stack in stacks do
		if stack.N == new.N and isSameCrew(stack.Crew, new.Crew) then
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
