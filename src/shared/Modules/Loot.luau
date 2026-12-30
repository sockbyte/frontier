--!strict
-- What can be sold: anything in ItemDefs with a value. Items with the same key sell as one entry.

local Grid = require(script.Parent:WaitForChild("Grid"))
local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))
local VoyageDefs = require(script.Parent:WaitForChild("VoyageDefs"))

local Loot = {}

-- The same for every crew of the same players and slots.
function Loot.GetCrewKey(crew: VoyageDefs.Crew?): string
	local members = {}
	for userId, slot in crew or {} :: VoyageDefs.Crew do
		table.insert(members, `{userId}:{slot}`)
	end
	table.sort(members)
	return table.concat(members, ",")
end

-- Returns nil if the item can't be sold.
function Loot.GetKey(name: string, crew: VoyageDefs.Crew?): string?
	local def = ItemDefs[name]
	return if def and def.Value > 0 then `{name} {Loot.GetCrewKey(crew)}` else nil
end

-- Leave out `key` to match everything that can be sold.
function Loot.Matches(name: string, crew: VoyageDefs.Crew?, key: string?): boolean
	local itemKey = Loot.GetKey(name, crew)
	return itemKey ~= nil and (key == nil or itemKey == key)
end

-- Moves every matching stack from one list to another.
function Loot.Take(from: { Grid.Stack }, to: { Grid.Stack }, key: string?): ()
	for i = #from, 1, -1 do
		if Loot.Matches(from[i].N, from[i].Crew, key) then
			table.insert(to, table.remove(from, i) :: Grid.Stack)
		end
	end
end

return Loot
