--!strict
--[[
	Placement rules for a ship's deck grid. Shared, so the client can preview
	what the server will allow. Occupancy is worked out from the items.
]]

local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))
local ShipDefs = require(script.Parent:WaitForChild("ShipDefs"))

export type Item = {
	N: string, --Name
	X: number, --Cell of its lowest corner, from 1
	Y: number,
	R: number, --Quarter turns
}

export type Ship = {
	Class: string,
	Cargo: { Item }, -- Haul
	Decor: { Item }, -- Bolted down
}

local Grid = {}

Grid.CellSize = 3

local function footprint(item: Item): Vector2
	local size = ItemDefs[item.N].Size
	return if item.R % 2 == 0 then size else Vector2.new(size.Y, size.X)
end

local function overlaps(a: Item, b: Item): boolean
	local sizeA, sizeB = footprint(a), footprint(b)
	return a.X < b.X + sizeB.X and b.X < a.X + sizeA.X and a.Y < b.Y + sizeB.Y and b.Y < a.Y + sizeA.Y
end

function Grid.CanPlace(ship: Ship, item: Item): boolean
	if not ItemDefs[item.N] then
		return false
	end

	local grid = ShipDefs[ship.Class].Grid
	local size = footprint(item)
	local inside = item.X >= 1 and item.Y >= 1 and item.X + size.X - 1 <= grid.X and item.Y + size.Y - 1 <= grid.Y
	if not inside then
		return false
	end

	for _, items in { ship.Cargo, ship.Decor } do
		for _, other in items do
			if overlaps(item, other) then
				return false
			end
		end
	end
	return true
end

-- Returns the first free placement for an item, or nil if the ship has no room.
function Grid.FindSpace(ship: Ship, name: string): Item?
	local grid = ShipDefs[ship.Class].Grid
	for r = 0, 1 do
		for y = 1, grid.Y do
			for x = 1, grid.X do
				local item = { N = name, X = x, Y = y, R = r }
				if Grid.CanPlace(ship, item) then
					return item
				end
			end
		end
	end
	return nil
end

-- Where an item sits, relative to the center of the deck's surface.
function Grid.GetOffset(ship: Ship, item: Item): CFrame
	local corner = Vector2.new(item.X - 1, item.Y - 1)
	local center = (corner + (footprint(item) - ShipDefs[ship.Class].Grid) / 2) * Grid.CellSize
	return CFrame.new(center.X, 0, center.Y) * CFrame.Angles(0, item.R * math.pi / 2, 0)
end

return Grid
