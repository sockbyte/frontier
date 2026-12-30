--!strict
-- What a player is holding in their hands, from the attributes CarryService sets.

local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))

local Carry = {}

function Carry.Get(player: Player): (string?, number)
	return player:GetAttribute("Carrying") :: string?, (player:GetAttribute("CarryCount") or 0) :: number
end

function Carry.HasRoom(player: Player, name: string): boolean
	local held, count = Carry.Get(player)
	return held == nil or (held == name and count < (ItemDefs[name].Carry or 1))
end

return Carry
