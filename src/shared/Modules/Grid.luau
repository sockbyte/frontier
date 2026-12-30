--!strict
--[[
	Placement rules for a ship's grid. Shared, so the client can preview what the
	server will allow.

	Every part claims squares, floor tiles or edges, and no two parts can claim the
	same one. Edges are the lines between squares: "EdgeX" runs along X on a square's
	low Y side, and "EdgeY" runs along Y on its low X side.
]]

local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))
local PartDefs = require(script.Parent:WaitForChild("PartDefs"))
local ShipDefs = require(script.Parent:WaitForChild("ShipDefs"))
local VoyageDefs = require(script.Parent:WaitForChild("VoyageDefs"))

-- A pile of one item. Crew is who shares its sale, or nil if it's all its owner's.
export type Stack = { N: string, Q: number, Crew: VoyageDefs.Crew? }

export type Part = {
	N: string, --Name, from PartDefs or a placeable item from ItemDefs
	X: number, --Square of its lowest corner, from 1
	Y: number,
	F: number, --Floor, 1 is the deck
	R: number, --Quarter turns
	Items: { Stack }?, --Chest contents
	Crew: VoyageDefs.Crew?, --Who shares its sale, if it's loot
}

export type Ship = {
	Class: string,
	Materials: { [string]: number }, -- For building
	Builders: { number }, -- UserIds the captain lets build
	Parts: { Part },
}

type Layer = "Square" | "Floor" | "EdgeX" | "EdgeY"
type Claims = { [string]: Part }

local Grid = {}

Grid.CellSize = 3
Grid.FloorHeight = 9

local function getSize(name: string): Vector2?
	local def = PartDefs[name] or ItemDefs[name] :: any
	return def and def.Size
end

-- How many squares a class spans across and along, whether they're part of its deck or not.
local function getGrid(class: string): Vector2
	local deck = ShipDefs[class].Deck
	return Vector2.new(#deck[1], #deck)
end

local function footprint(part: Part): Vector2
	local size = getSize(part.N) :: Vector2
	return if part.R % 2 == 0 then size else Vector2.new(size.Y, size.X)
end

local function isFloor(part: Part?): boolean
	local def = part and PartDefs[part.N]
	return def ~= nil and def.IsFloor == true
end

local function isRoof(part: Part?): boolean
	local def = part and PartDefs[part.N]
	return def ~= nil and def.IsRoof == true
end

local function isEdge(part: Part?): boolean
	return part ~= nil and (getSize(part.N) :: Vector2).Y == 0
end

-- What a class has at a square, see ShipDefs.
local function getSquare(class: string, x: number, y: number): string
	local row = ShipDefs[class].Deck[y]
	return if row and x >= 1 and x <= #row then row:sub(x, x) else "."
end

local function key(layer: Layer, x: number, y: number, f: number): string
	return `{layer},{x},{y},{f}`
end

local function getClaims(part: Part): { string }
	local size = footprint(part)
	local claims = {}

	local function claim(layer: Layer, f: number, fromX: number, fromY: number, toX: number, toY: number)
		for x = part.X + fromX, part.X + toX do
			for y = part.Y + fromY, part.Y + toY do
				table.insert(claims, key(layer, x, y, f))
			end
		end
	end

	local lastX, lastY = size.X - 1, size.Y - 1
	if size.Y == 0 then
		claim("EdgeX", part.F, 0, 0, lastX, 0)
	elseif size.X == 0 then
		claim("EdgeY", part.F, 0, 0, 0, lastY)
	elseif isFloor(part) then
		claim("Floor", part.F, 0, 0, lastX, lastY)
	else
		claim("Square", part.F, 0, 0, lastX, lastY)
		-- The edges inside it, so walls can't cut through
		claim("EdgeX", part.F, 0, 1, lastX, lastY)
		claim("EdgeY", part.F, 1, 0, lastX, lastY)

		local def = PartDefs[part.N]
		if def and def.IsStairs then
			claim("Floor", part.F + 1, 0, 0, lastX, lastY)
		elseif isRoof(part) then
			claim("Floor", part.F, 0, 0, lastX, lastY)
		end
	end
	return claims
end

local function getAllClaims(ship: Ship, except: Part?): Claims
	local all = {}
	for _, part in ship.Parts do
		if part ~= except then
			for _, claim in getClaims(part) do
				all[claim] = part
			end
		end
	end
	return all
end

-- Above the deck, tiles and roofs need a wall or column below or another one beside them,
-- walls need a tile beside or a wall below them, and everything else needs tiles.
local function isSupported(claims: Claims, part: Part): boolean
	local f = part.F
	if f == 1 then
		return not isFloor(part) and not isRoof(part)
	end

	local function hasTile(x: number, y: number): boolean
		return isFloor(claims[key("Floor", x, y, f)])
	end
	local function hasCover(x: number, y: number): boolean
		return hasTile(x, y) or isRoof(claims[key("Floor", x, y, f)])
	end
	local function hasWallBelow(layer: Layer, x: number, y: number): boolean
		return isEdge(claims[key(layer, x, y, f - 1)])
	end
	local function hasColumnBelow(x: number, y: number): boolean
		local below = claims[key("Square", x, y, f - 1)]
		local def = below and PartDefs[below.N]
		return def ~= nil and def.IsColumn == true
	end

	local size = footprint(part)
	for x = part.X, part.X + math.max(size.X, 1) - 1 do
		for y = part.Y, part.Y + math.max(size.Y, 1) - 1 do
			local supported
			if isFloor(part) or isRoof(part) then
				supported = hasWallBelow("EdgeX", x, y)
					or hasWallBelow("EdgeX", x, y + 1)
					or hasWallBelow("EdgeY", x, y)
					or hasWallBelow("EdgeY", x + 1, y)
					or hasColumnBelow(x, y)
					or hasCover(x - 1, y)
					or hasCover(x + 1, y)
					or hasCover(x, y - 1)
					or hasCover(x, y + 1)
			elseif size.Y == 0 then
				supported = hasTile(x, y) or hasTile(x, y - 1) or hasWallBelow("EdgeX", x, y)
			elseif size.X == 0 then
				supported = hasTile(x, y) or hasTile(x - 1, y) or hasWallBelow("EdgeY", x, y)
			else
				supported = hasTile(x, y)
			end

			if not supported then
				return false
			end
		end
	end
	return true
end

-- Whether a part is over the deck, with nothing of the ship itself in its way.
local function isOnDeck(class: string, part: Part): boolean
	local size, grid = footprint(part), getGrid(class)
	-- Also keeps out anything that isn't a real number
	if not (part.X >= 1 and part.Y >= 1 and part.X <= grid.X + 1 and part.Y <= grid.Y + 1) then
		return false
	end

	for x = part.X, part.X + math.max(size.X, 1) - 1 do
		for y = part.Y, part.Y + math.max(size.Y, 1) - 1 do
			local isFree
			if size.Y == 0 then
				isFree = Grid.HasSquare(class, x, y) or Grid.HasSquare(class, x, y - 1)
			elseif size.X == 0 then
				isFree = Grid.HasSquare(class, x, y) or Grid.HasSquare(class, x - 1, y)
			elseif isFloor(part) or isRoof(part) then
				isFree = Grid.HasSquare(class, x, y)
			else
				local square = getSquare(class, x, y)
				isFree = square == "#" or (square == "o" and part.F > 1)
			end

			if not isFree then
				return false
			end
		end
	end
	return true
end

local function fits(ship: Ship, claims: Claims, part: Part): boolean
	local def = ShipDefs[ship.Class]
	local partDef = PartDefs[part.N]
	local topFloor = if partDef and partDef.IsStairs then part.F + 1 else part.F

	local isInside = part.F >= 1
		and topFloor <= (if isRoof(part) then def.Floors + 1 else def.Floors)
		and isOnDeck(ship.Class, part)
	if not isInside or #ship.Parts >= def.MaxParts then
		return false
	end

	for _, claim in getClaims(part) do
		if claims[claim] then
			return false
		end
	end
	return isSupported(claims, part)
end

-- Whether there's any deck at a square.
function Grid.HasSquare(class: string, x: number, y: number): boolean
	return getSquare(class, x, y) ~= "."
end

-- Identifies a part on its ship. Unique, as no other part can claim the same place.
function Grid.GetKey(part: Part): string
	return getClaims(part)[1]
end

-- The floor a part is on, or nil if this isn't a part's key.
function Grid.GetFloor(partKey: string): number?
	return tonumber(partKey:match(",(%d+)$"))
end

function Grid.CanPlace(ship: Ship, part: Part): boolean
	return getSize(part.N) ~= nil and fits(ship, getAllClaims(ship), part)
end

-- Chests have to be empty, and floor tiles stay while something relies on them. `part` must be from `ship.Parts`.
function Grid.CanRemove(ship: Ship, part: Part): boolean
	if part.Items and #part.Items > 0 then
		return false
	end
	if not isFloor(part) then
		return true
	end

	local before, after = getAllClaims(ship), getAllClaims(ship, part)
	for _, other in ship.Parts do
		if other.F == part.F and not isFloor(other) then
			if isSupported(before, other) and not isSupported(after, other) then
				return false
			end
		end
	end
	return true
end

-- Whether the ship has the materials for a part. Items are free.
function Grid.CanAfford(ship: Ship, name: string): boolean
	local def = PartDefs[name]
	for material, amount in if def then def.Cost else {} do
		if (ship.Materials[material] or 0) < amount then
			return false
		end
	end
	return true
end

-- Finds the part with this key.
function Grid.FindPart(ship: Ship, partKey: string): Part?
	for _, part in ship.Parts do
		if Grid.GetKey(part) == partKey then
			return part
		end
	end
	return nil
end

-- A copy of the ship without one of its parts, for moving it.
function Grid.Without(ship: Ship, part: Part): Ship
	local new = table.clone(ship)
	new.Parts = table.clone(ship.Parts)
	table.remove(new.Parts, table.find(new.Parts, part))
	return new
end

-- Returns the first free placement for a part, or nil if the ship has no room.
function Grid.FindSpace(ship: Ship, name: string): Part?
	if not getSize(name) then
		return nil
	end

	local grid = getGrid(ship.Class)
	local claims = getAllClaims(ship)
	for f = 1, ShipDefs[ship.Class].Floors do
		for r = 0, 1 do
			for y = 1, grid.Y + 1 do
				for x = 1, grid.X + 1 do
					local part: Part = { N = name, X = x, Y = y, F = f, R = r }
					if fits(ship, claims, part) then
						return part
					end
				end
			end
		end
	end
	return nil
end

-- Takes a ship apart if its class has changed shape since it was built. Materials are refunded,
-- and chests and items go wherever there's room, or stay where they were.
function Grid.Refit(ship: Ship): ()
	local fitsAll = true
	for _, part in ship.Parts do
		fitsAll = fitsAll and isOnDeck(ship.Class, part)
	end
	if fitsAll then
		return
	end

	local old = ship.Parts
	ship.Parts = {}
	for _, part in old do
		local def = PartDefs[part.N]
		if def and not def.Slots then
			for material, amount in def.Cost do
				ship.Materials[material] = (ship.Materials[material] or 0) + amount
			end
		else
			local new = Grid.FindSpace(ship, part.N) or part
			new.Items, new.Crew = part.Items, part.Crew
			table.insert(ship.Parts, new)
		end
	end
end

-- Where the bottom of a part sits, relative to the center of the deck's surface.
function Grid.GetOffset(ship: Ship, part: Part): CFrame
	local corner = Vector2.new(part.X - 1, part.Y - 1)
	local center = (corner + (footprint(part) - getGrid(ship.Class)) / 2) * Grid.CellSize
	return CFrame.new(center.X, (part.F - 1) * Grid.FloorHeight, center.Y) * CFrame.Angles(0, part.R * math.pi / 2, 0)
end

-- The placement closest to a point, which is relative to the center of the deck's
-- surface. Pieces with no depth turn to face the nearest edge, and rotating flips them.
function Grid.Snap(ship: Ship, name: string, point: Vector3, floor: number, rotation: number): Part
	local corner = Vector2.new(point.X, point.Z) / Grid.CellSize + getGrid(ship.Class) / 2
	local part: Part = { N = name, X = 0, Y = 0, F = floor, R = rotation }
	if isEdge(part) then
		local toEdgeY, toEdgeX = math.abs(corner.X - math.round(corner.X)), math.abs(corner.Y - math.round(corner.Y))
		part.R = (if toEdgeY < toEdgeX then 1 else 0) + rotation % 2 * 2
	end

	corner -= footprint(part) / 2
	part.X, part.Y = math.round(corner.X) + 1, math.round(corner.Y) + 1
	return part
end

return Grid
