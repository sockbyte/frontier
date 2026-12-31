--!strict
--[[
	Placement rules for a ship's grid. Shared, so the client can preview what the
	server will allow.

	Everything sits on whole studs from the middle of the deck: X across, and Y
	along with the bow at the low end. Things are put down with a footprint, on the
	deck or in the hold. Partitions divide up the hold, and are drawn from one corner
	to another. Doors are part of the partition they're cut into.
]]

local Geometry = require(script.Parent:WaitForChild("Geometry"))
local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))
local PartDefs = require(script.Parent:WaitForChild("PartDefs"))
local ShipDefs = require(script.Parent:WaitForChild("ShipDefs"))
local VoyageDefs = require(script.Parent:WaitForChild("VoyageDefs"))

-- A pile of one item. Crew is who shares its sale, or nil if it's all its owner's.
export type Stack = { N: string, Q: number, Crew: VoyageDefs.Crew? }

export type Opening = {
	N: string, --Name, from PartDefs
	X: number, --Its near side, from where the partition is drawn from
}

export type Part = {
	N: string, --Name, from PartDefs or a placeable item from ItemDefs
	X: number, --Its lowest corner, or where it was drawn from
	Y: number,
	X2: number?, --Where it was drawn to
	Y2: number?,
	F: number, --Floor, 1 is the deck and 0 the hold
	R: number, --Quarter turns
	Openings: { Opening }?,
	Items: { Stack }?, --Chest contents
	Crew: VoyageDefs.Crew?, --Who shares its sale, if it's loot
}

export type Ship = {
	Class: string,
	Materials: { [string]: number }, -- For building
	Builders: { number }, -- UserIds the captain lets build
	Parts: { Part },
}

-- How far a partition goes at a height above the hold's floor, from where it's drawn from.
export type Level = { Height: number, From: number, To: number }

-- A part and the ground it covers.
type Placed = { Part: Part, Shape: Geometry.Shape }

local Grid = {}

local EDGE = 0.6 -- How far things can stick into the ship's sides
local HULL_ANGLE = 0.3 -- How squarely partitions have to meet the hull to go on into it

local function isDrawn(part: Part): boolean
	local def = PartDefs[part.N]
	return def ~= nil and def.Length ~= nil
end

local function getDef(name: string): { Size: Vector2? }?
	return (PartDefs[name] or ItemDefs[name]) :: any
end

local function getFootprint(name: string, rotation: number): Vector2
	local size = (getDef(name) :: any).Size :: Vector2
	return if rotation % 2 == 0 then size else Vector2.new(size.Y, size.X)
end

-- Where it starts and ends.
local function getCorners(part: Part): (Vector2, Vector2)
	local from = Vector2.new(part.X, part.Y)
	return from, if part.X2 then Vector2.new(part.X2, part.Y2) else from + getFootprint(part.N, part.R)
end

local function getLength(partition: Part): number
	local from, to = getCorners(partition)
	return (to - from).Magnitude
end

local function getDeck(class: string, floor: number): { Vector2 }
	local def = ShipDefs[class]
	return if floor == 0 then def.Hold.Deck else def.Deck
end

-- How far out a floor goes on either side at a point along it. Negative past its ends.
function Grid.GetHalfWidth(class: string, floor: number, y: number): number
	local deck = getDeck(class, floor)
	for i = 1, #deck - 1 do
		local from, to = deck[i], deck[i + 1]
		if y >= from.Y and y <= to.Y then
			return from:Lerp(to, (y - from.Y) / (to.Y - from.Y)).X
		end
	end
	return -math.huge
end

-- The first and last rows of a floor's grid.
function Grid.GetRows(class: string, floor: number): (number, number)
	local deck = getDeck(class, floor)
	return math.ceil(deck[1].Y), math.floor(deck[#deck].Y)
end

-- How high a floor is, from the deck.
function Grid.GetFloorOffset(class: string, floor: number): number
	return if floor == 0 then -ShipDefs[class].Hold.Depth else 0
end

-- Both halves of an outline.
local function mirror(outline: { Vector2 }): { Vector2 }
	local points = table.clone(outline)
	for i = #outline, 1, -1 do
		table.insert(points, outline[i] * Vector2.new(-1, 1))
	end
	return points
end

-- Whether a partition that ends here goes on into the hull: it's less than a square away
-- from the side it's heading for, and doesn't just run along it.
local function meetsHull(class: string, corner: Vector2, direction: Vector2): boolean
	local reach, square = Geometry.GetReach(mirror(ShipDefs[class].Hold.Deck), corner, direction)
	return square > HULL_ANGLE and reach * square < 1
end

-- The shape of a partition, from the bottom up. Its ends lean out with the hull where they meet it.
function Grid.GetLevels(class: string, partition: Part): { Level }
	local from, to = getCorners(partition)
	local length, along = (to - from).Magnitude, (to - from).Unit
	local isFromHull, isToHull = meetsHull(class, from, -along), meetsHull(class, to, along)

	local hold, levels = ShipDefs[class].Hold, {}
	for i = #hold.Sides, 1, -1 do
		local outline = mirror(hold.Sides[i].Outline)
		table.insert(levels, {
			Height = hold.Depth - hold.Sides[i].Depth,
			From = if isFromHull then -(Geometry.GetReach(outline, from, -along)) else 0,
			To = if isToHull then length + Geometry.GetReach(outline, to, along) else length,
		})
	end
	return levels
end

local function getShape(class: string, part: Part): Geometry.Shape
	local from, to = getCorners(part)
	if isDrawn(part) then
		local along, level = (to - from).Unit, Grid.GetLevels(class, part)[1]
		return Geometry.New({ from + along * level.From, from + along * level.To })
	end
	return Geometry.New({ from, Vector2.new(from.X, to.Y), to, Vector2.new(to.X, from.Y) })
end

local function getPlaced(ship: Ship): { Placed }
	local placed = {}
	for _, part in ship.Parts do
		table.insert(placed, { Part = part, Shape = getShape(ship.Class, part) })
	end
	return placed
end

-- Decks only get narrower towards their ends, so just the corners matter.
local function isOnDeck(class: string, part: Part): boolean
	local from, to = getCorners(part)
	local edge = if isDrawn(part) then 0 else EDGE
	local function isInside(x: number, y: number): boolean
		return math.abs(x) <= Grid.GetHalfWidth(class, part.F, y) + edge
	end
	return isInside(from.X, from.Y)
		and isInside(to.X, to.Y)
		and (isDrawn(part) or (isInside(from.X, to.Y) and isInside(to.X, from.Y)))
end

local function isInTheWay(a: Placed, b: Placed): boolean
	if a.Part.F ~= b.Part.F then
		return false
	elseif isDrawn(a.Part) and isDrawn(b.Part) then
		return Geometry.IsAlong(a.Shape, b.Shape)
	end
	return Geometry.Overlaps(a.Shape, b.Shape)
end

-- Whether it's on the ship with nothing in its way.
local function hasRoom(ship: Ship, placed: { Placed }, part: Part): boolean
	if not isOnDeck(ship.Class, part) then
		return false
	end

	local new = { Part = part, Shape = getShape(ship.Class, part) }
	for _, obstacle in ShipDefs[ship.Class].Obstacles do
		local rect = obstacle.Rect
		local isHere = if obstacle.Floor then part.F == obstacle.Floor else not isDrawn(part)
		local corners = { rect.Min, Vector2.new(rect.Min.X, rect.Max.Y), rect.Max, Vector2.new(rect.Max.X, rect.Min.Y) }
		if isHere and Geometry.Overlaps(new.Shape, Geometry.New(corners)) then
			return false
		end
	end
	for _, other in placed do
		if isInTheWay(new, other) then
			return false
		end
	end
	return true
end

-- Whether it has everything its kind needs, as clients can send anything.
local function isValid(part: Part): boolean
	local def = getDef(part.N)
	if not Grid.IsForFloor(part.N, part.F) then
		return false
	elseif isDrawn(part) then
		return part.X2 ~= nil and part.Y2 ~= nil and (part.X ~= part.X2 or part.Y ~= part.Y2)
	end
	return def ~= nil and def.Size ~= nil and part.X2 == nil
end

local function fits(ship: Ship, placed: { Placed }, part: Part): boolean
	return (part.F == 0 or part.F == 1) and #ship.Parts < ShipDefs[ship.Class].MaxParts and hasRoom(ship, placed, part)
end

-- Identifies a part on its ship. Unique, as no two can be in the same place. Doors don't change it.
function Grid.GetKey(part: Part): string
	return `{part.N},{part.X},{part.Y},{part.X2 or ""},{part.Y2 or ""},{part.R},{part.F}`
end

-- The floor a part is on, or nil if this isn't a part's key.
function Grid.GetFloor(partKey: string): number?
	return tonumber(partKey:match("^%a+,.*,(%d+)$"))
end

-- Whether something is ever built on this floor.
function Grid.IsForFloor(name: string, floor: number): boolean
	local def = PartDefs[name]
	return not def or not def.Floor or def.Floor == floor
end

function Grid.CanPlace(ship: Ship, part: Part): boolean
	return isValid(part) and fits(ship, getPlaced(ship), part)
end

-- Chests have to be empty.
function Grid.CanRemove(part: Part): boolean
	return not part.Items or #part.Items == 0
end

-- What a part costs, with its doors.
function Grid.GetCost(part: Part): { [string]: number }
	local def = PartDefs[part.N]
	local times = if def.Length and part.X2 then math.ceil(getLength(part) / def.Length - 0.01) else 1

	local cost: { [string]: number } = {}
	for material, amount in def.Cost do
		cost[material] = amount * times
	end
	for _, opening in part.Openings or {} do
		for material, amount in PartDefs[opening.N].Cost do
			cost[material] = (cost[material] or 0) + amount
		end
	end
	return cost
end

-- Whether the ship has the materials for something.
function Grid.CanAfford(ship: Ship, cost: { [string]: number }): boolean
	for material, amount in cost do
		if (ship.Materials[material] or 0) < amount then
			return false
		end
	end
	return true
end

-- Whether a door can be cut into a partition. They stay between its corners, as the hull
-- gets in the way past those.
function Grid.CanOpen(partition: Part, opening: Opening): boolean
	local def = PartDefs[opening.N]
	local width = def and def.Opening
	if not width or not isDrawn(partition) or opening.X < 0 or opening.X + width > getLength(partition) then
		return false
	end
	for _, other in partition.Openings or {} do
		if opening.X < other.X + (PartDefs[other.N].Opening :: number) and other.X < opening.X + width then
			return false
		end
	end
	return true
end

-- Which of a partition's doors is here.
function Grid.FindOpening(partition: Part, x: number): number?
	for i, opening in partition.Openings or {} do
		if opening.X == x then
			return i
		end
	end
	return nil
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

-- Returns the first free place for a thing, or nil if the ship has no room.
function Grid.FindSpace(ship: Ship, name: string): Part?
	if not isValid({ N = name, X = 0, Y = 0, F = 1, R = 0 }) then
		return nil
	end

	local placed = getPlaced(ship)
	for f = 1, 0, -1 do
		local first, last = Grid.GetRows(ship.Class, f)
		for r = 0, 1 do
			for y = first, last do
				local halfWidth = math.floor(Grid.GetHalfWidth(ship.Class, f, y) + EDGE)
				for x = -halfWidth, halfWidth do
					local part: Part = { N = name, X = x, Y = y, F = f, R = r }
					if fits(ship, placed, part) then
						return part
					end
				end
			end
		end
	end
	return nil
end

-- Takes a ship apart if the rules have changed since it was built. Materials are refunded,
-- and chests and items go wherever there's room, or stay where they were.
function Grid.Refit(ship: Ship): ()
	local old, isFine = ship.Parts, true
	local placed: { Placed } = {}
	for _, part in old do
		if not isValid(part) or not hasRoom(ship, placed, part) then
			isFine = false
			break
		end
		table.insert(placed, { Part = part, Shape = getShape(ship.Class, part) })
	end
	if isFine then
		return
	end

	ship.Parts = {}
	for _, part in old do
		local def = PartDefs[part.N]
		if def and not def.Slots then
			for material, amount in Grid.GetCost(part) do
				ship.Materials[material] = (ship.Materials[material] or 0) + amount
			end
		else
			local new = Grid.FindSpace(ship, part.N) or part
			new.Items, new.Crew = part.Items, part.Crew
			table.insert(ship.Parts, new)
		end
	end
end

-- Where the bottom of a part's middle sits, relative to the center of the deck's surface. For
-- partitions it's where they're drawn from instead, and X runs along them.
function Grid.GetOffset(ship: Ship, part: Part): CFrame
	local from, to = getCorners(part)
	local at = if isDrawn(part) then from else (from + to) / 2
	local angle = if isDrawn(part) then math.atan2(from.Y - to.Y, to.X - from.X) else part.R * math.pi / 2
	return CFrame.new(at.X, Grid.GetFloorOffset(ship.Class, part.F), at.Y) * CFrame.Angles(0, angle, 0)
end

-- The corner of a floor's grid closest to a point, which is relative to the center of the deck.
function Grid.SnapCorner(ship: Ship, point: Vector3, floor: number): Vector2
	local first, last = Grid.GetRows(ship.Class, floor)
	local y = math.clamp(math.round(point.Z), first, last)
	local halfWidth = math.floor(Grid.GetHalfWidth(ship.Class, floor, y))
	return Vector2.new(math.clamp(math.round(point.X), -halfWidth, halfWidth), y)
end

-- The placement of a thing closest to a point like that.
function Grid.Snap(name: string, point: Vector3, floor: number, rotation: number): Part
	local corner = Vector2.new(point.X, point.Z) - getFootprint(name, rotation) / 2
	return { N = name, X = math.round(corner.X), Y = math.round(corner.Y), F = floor, R = rotation }
end

-- The door closest to a point relative to where a partition is drawn from.
function Grid.SnapOpening(name: string, partition: Part, point: Vector3): Opening
	local width = PartDefs[name].Opening :: number
	local last = math.max(0, math.floor(getLength(partition) - width))
	return { N = name, X = math.clamp(math.round(point.X - width / 2), 0, last) }
end

-- What's drawn between two corners.
function Grid.Draw(name: string, from: Vector2, to: Vector2): Part
	return { N = name, X = from.X, Y = from.Y, X2 = to.X, Y2 = to.Y, F = PartDefs[name].Floor or 1, R = 0 }
end

return Grid
