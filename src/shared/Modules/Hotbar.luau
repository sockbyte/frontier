--!strict
-- What's in the hotbar's slots, on the client. Slots remember an item after it's gone,
-- so it's back in the same place when there's more, unless something else needs the slot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))
local Stacks = require(script.Parent:WaitForChild("Stacks"))
local HotbarNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("HotbarNetworking"))

local peek = Fusion.peek :: (any) -> any -- Its own type trips up the checker
local scope = Fusion.scoped(Fusion)

local Hotbar = {}

Hotbar.Slots = scope:Value(table.create(Stacks.HotbarSlots, "")) -- Names of tools and items, or ""
Hotbar.Tools = scope:Value({} :: { [string]: Tool }) -- The ones the player has, by name

local function getFree(slots: { string }): number?
	local empty = table.find(slots, "")
	if empty then
		return empty
	end
	for i, name in slots do
		if not peek(Hotbar.Tools)[name] then
			return i
		end
	end
	return nil
end

local function set(slots: { string }): ()
	Hotbar.Slots:set(slots)
	HotbarNetworking.Save:FireServer(slots)
end

-- Whatever was in the slot takes the old one, or a free one.
function Hotbar.Place(name: string, index: number): ()
	local slots = table.clone(peek(Hotbar.Slots)) :: { string }
	local replaced = slots[index]
	local other = table.find(slots, name) or getFree(slots)
	if other then
		slots[other] = replaced
	elseif not ItemDefs[replaced] then
		return -- Tools have nowhere else to be
	end
	slots[index] = name
	set(slots)
end

-- Uses a free slot, if it isn't in one yet.
function Hotbar.Add(name: string): ()
	local slots = peek(Hotbar.Slots) :: { string }
	local free = getFree(slots)
	if free and not table.find(slots, name) then
		Hotbar.Place(name, free)
	end
end

function Hotbar.Remove(name: string): ()
	local slots = table.clone(peek(Hotbar.Slots)) :: { string }
	slots[table.find(slots, name) :: number] = ""
	set(slots)
end

return Hotbar
