--!strict
--[[
	Placement rules for a ship's grid. Shared, so the client can preview what the
	server will allow.

	Everything sits on whole studs from the middle of the deck: X across, and Y
	along with the bow at the low end. Things are put down with a footprint, while
	walls and floors are drawn from one corner to another. Doors and windows are
	part of the wall they're cut into.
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
	X: number, --Its near side, from where the wall starts
	Y: number, --Its bottom, from the bottom of the wall
}

export type Part = {
	N: string, --Name, from PartDefs or a placeable item from ItemDefs
	X: number, --Its lowest corner, or where it was drawn from
	Y: number,
	X2: number?, --Where it was drawn to. Past the first corner both ways for floors.
	Y2: number?,
	F: number, --Floor, 1 is the deck and 0 the hold
	R: number, --Quarter turns
	H: number?, --How high walls are, or slopes rise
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

-- A part and the ground it covers.
type Placed = { Part: Part, Shape: Geometry.Shape }

local Grid = {}

Grid.FloorHeight = 9

local EDGE = 0.6 -- How far things can stick into the ship's sides
local HEADROOM = 3 -- What things need above them

-- How things are placed, or nil if they can't be.
local function getKind(part: Part): string?
	local def = PartDefs[part.N]
	if def then
		return def.Drawn or (def.Size and "Thing")
	end
	return if ItemDefs[part.N] and ItemDefs[part.N].Size then "Thing" else nil
end

local function isFlat(part: Part): boolean
	return getKind(part) == "Area" and (part.H or 0) == 0
end

local function isTriangle(part: Part): boolean
	local def = PartDefs[part.N]
	return def ~= nil and def.IsTriangle == true
end

local function isStairs(part: Part): boolean
	local def = PartDefs[part.N]
	return def ~= nil and def.IsStairs == true
end

local function isColumn(part: Part): boolean
	local def = PartDefs[part.N]
	return def ~= nil and def.IsColumn == true
end

local function getHeight(part: Part): number
	return part.H or (if isStairs(part) or isColumn(part) then Grid.FloorHeight else HEADROOM)
end

local function getFootprint(name: string, rotation: number): Vector2
	local size = (PartDefs[name] or ItemDefs[name] :: any).Size :: Vector2
	return if rotation % 2 == 0 then size else Vector2.new(size.Y, size.X)
end

-- Where it starts and ends.
local function getCorners(part: Part): (Vector2, Vector2)
	local from = Vector2.new(part.X, part.Y)
	return from, if part.X2 then Vector2.new(part.X2, part.Y2) else from + getFootprint(part.N, part.R)
end

local function getShape(part: Part): Geometry.Shape
	local from, to = getCorners(part)
	if getKind(part) == "Line" then
		return Geometry.New({ from, to })
	end

	local corners = { from, Vector2.new(from.X, to.Y), to, Vector2.new(to.X, from.Y) }
	if isTriangle(part) then
		table.remove(corners, (part.R + 2) % 4 + 1) -- Across from its square corner
	end
	return Geometry.New(corners)
end

local function getPlaced(ship: Ship, except: Part?): { Placed }
	local placed = {}
	for _, part in ship.Parts do
		if part ~= except then
			table.insert(placed, { Part = part, Shape = getShape(part) })
		end
	end
	return placed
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
	return if floor == 0 then -ShipDefs[class].Hold.Depth else (floor - 1) * Grid.FloorHeight
end

-- Decks only get narrower towards their ends, so just the corners matter.
local function isOnDeck(class: string, floor: number, shape: Geometry.Shape): boolean
	for _, point in shape.Points do
		if not (math.abs(point.X) <= Grid.GetHalfWidth(class, floor, point.Y) + EDGE) then
			return false
		end
	end
	return true
end

-- How high a slope is at the lowest point something reaches under it.
local function getClearance(slope: Part, shape: Geometry.Shape): number
	local from, to = getCorners(slope)
	local low, high = (shape.Min - from) / (to - from), (shape.Max - from) / (to - from)
	local rise = if slope.R == 0
		then low.Y
		elseif slope.R == 1 then low.X
		elseif slope.R == 2 then 1 - high.Y
		else 1 - high.X
	return math.max(rise, 0) * (slope.H :: number)
end

local function isInTheWay(a: Placed, b: Placed): boolean
	local partA, partB = a.Part, b.Part
	local kindA, kindB = getKind(partA), getKind(partB)
	if isStairs(partA) and isFlat(partB) then
		return partB.F == partA.F + 1 and Geometry.Overlaps(a.Shape, b.Shape)
	elseif partA.F ~= partB.F or not kindA or not kindB then
		return false
	elseif kindA == "Line" and kindB == "Line" then
		return Geometry.IsAlong(a.Shape, b.Shape)
	elseif kindA == "Area" and kindB == "Area" then
		return isFlat(partA) == isFlat(partB) and Geometry.Overlaps(a.Shape, b.Shape)
	elseif kindA == "Area" then
		return kindB == "Thing"
			and not isFlat(partA)
			and Geometry.Overlaps(a.Shape, b.Shape)
			and getClearance(partA, b.Shape) < getHeight(partB)
	end
	return kindB ~= "Area" and Geometry.Overlaps(a.Shape, b.Shape)
end

-- Whether it's on the ship with nothing in its way.
local function hasRoom(ship: Ship, placed: { Placed }, part: Part): boolean
	local new, kind = { Part = part, Shape = getShape(part) }, getKind(part)
	if not isOnDeck(ship.Class, part.F, new.Shape) then
		return false
	end

	for _, obstacle in ShipDefs[ship.Class].Obstacles do
		local rect = obstacle.Rect
		local isHere = if obstacle.Floor then part.F == obstacle.Floor and kind ~= "Area" else kind == "Thing"
		local corners = { rect.Min, Vector2.new(rect.Min.X, rect.Max.Y), rect.Max, Vector2.new(rect.Max.X, rect.Min.Y) }
		if isHere and Geometry.Overlaps(new.Shape, Geometry.New(corners)) then
			return false
		end
	end
	for _, other in placed do
		if isInTheWay(new, other) or isInTheWay(other, new) then
			return false
		end
	end
	return true
end

-- Above the deck, floors need a full wall or a column below or another floor beside them.
-- Walls need a floor or a wall below all of them, and things a floor.
local function isSupported(placed: { Placed }, part: Part): boolean
	local kind, shape = getKind(part), getShape(part)
	if part.F <= 1 then
		return not isFlat(part)
	end

	local function isFullWall(other: Part): boolean
		return getKind(other) == "Line" and other.F == part.F - 1 and other.H == Grid.FloorHeight
	end
	if kind == "Area" then
		for _, other in placed do
			local isBelow = isFullWall(other.Part) or (isColumn(other.Part) and other.Part.F == part.F - 1)
			local isBeside = getKind(other.Part) == "Area" and other.Part.F == part.F
			local top = if isBelow and isTriangle(other.Part)
				then Geometry.New({ other.Shape.Points[2] }) -- Only its high end gets there
				else other.Shape
			if (isBelow or isBeside) and Geometry.Touches(shape, top) then
				return true
			end
		end
		return false
	end

	local function isHeld(point: Vector2): boolean
		local at = Geometry.New({ point })
		for _, other in placed do
			local canHold = (isFlat(other.Part) and other.Part.F == part.F)
				or (kind == "Line" and isFullWall(other.Part) and not isTriangle(other.Part))
			if canHold and Geometry.Touches(at, other.Shape) then
				return true
			end
		end
		return false
	end

	local from, to = getCorners(part)
	if kind == "Line" then
		local steps = math.ceil((to - from).Magnitude)
		for i = 0, steps do
			if not isHeld(from:Lerp(to, i / steps)) then
				return false
			end
		end
	else
		for x = from.X + 0.5, to.X do
			for y = from.Y + 0.5, to.Y do
				if not isHeld(Vector2.new(x, y)) then
					return false
				end
			end
		end
	end
	return true
end

-- Whether it has everything its kind needs, as clients can send anything.
local function isValid(part: Part): boolean
	local kind, def = getKind(part), PartDefs[part.N]
	if kind == "Thing" then
		return part.X2 == nil
	elseif not kind or not part.X2 or not part.Y2 then
		return false
	elseif not table.find(def.Heights or { 0 }, part.H or 0) then
		return false
	elseif kind == "Line" then
		return part.X ~= part.X2 or part.Y ~= part.Y2
	end
	return part.X < part.X2 and part.Y < part.Y2
end

local function fits(ship: Ship, placed: { Placed }, part: Part): boolean
	local def = ShipDefs[ship.Class]
	-- Only what makes a roof goes on top of the highest floor's walls
	local isRoof = getKind(part) == "Area" or (getKind(part) == "Line" and isTriangle(part))
	local topFloor = if isStairs(part) then part.F + 1 else part.F
	return part.F >= 0
		and (part.F > 0 or getHeight(part) <= def.Hold.Depth)
		and topFloor <= (if isRoof then def.Floors + 1 else def.Floors)
		and #ship.Parts < def.MaxParts
		and hasRoom(ship, placed, part)
		and isSupported(placed, part)
end

-- Identifies a part on its ship. Unique, as no two can be in the same place. Doors and
-- windows don't change it.
function Grid.GetKey(part: Part): string
	return `{part.N},{part.X},{part.Y},{part.X2 or ""},{part.Y2 or ""},{part.R},{part.F}`
end

-- The floor a part is on, or nil if this isn't a part's key.
function Grid.GetFloor(partKey: string): number?
	return tonumber(partKey:match("^%a+,.*,(%d+)$"))
end

function Grid.CanPlace(ship: Ship, part: Part): boolean
	return isValid(part) and fits(ship, getPlaced(ship), part)
end

-- Chests have to be empty, and floors stay while something relies on them. `part` must be from `ship.Parts`.
function Grid.CanRemove(ship: Ship, part: Part): boolean
	if part.Items and #part.Items > 0 then
		return false
	elseif not isFlat(part) then
		return true
	end

	local before, after, shape = getPlaced(ship), getPlaced(ship, part), getShape(part)
	for _, other in before do
		if
			other.Part.F == part.F
			and getKind(other.Part) ~= "Area"
			and Geometry.Touches(shape, other.Shape)
			and isSupported(before, other.Part)
			and not isSupported(after, other.Part)
		then
			return false
		end
	end
	return true
end

-- How big something drawn is: how long, high and wide it is before it's turned. Nil for anything else.
function Grid.GetSize(part: Part): Vector3?
	if not part.X2 then
		return nil
	end
	local from, to = getCorners(part)
	local size = to - from
	if getKind(part) == "Line" then
		return Vector3.new(size.Magnitude, part.H, 0)
	end
	return if part.R % 2 == 0
		then Vector3.new(size.X, part.H or 0, size.Y)
		else Vector3.new(size.Y, part.H or 0, size.X)
end

-- What a part costs, with its doors and windows.
function Grid.GetCost(part: Part): { [string]: number }
	local def, size = PartDefs[part.N], Grid.GetSize(part)
	local times = 1
	if def.Area and size then
		local area = size.X * (if def.Drawn == "Line" then size.Y else size.Z) * (if def.IsTriangle then 0.5 else 1)
		times = math.max(1, math.ceil(area / def.Area - 0.01))
	end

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

-- The heights something can be drawn with on a floor, starting with the usual one. Nil if it has none.
function Grid.GetHeights(class: string, name: string, floor: number): { number }?
	local heights = PartDefs[name].Heights
	if not heights or floor > 0 then
		return heights
	end
	local fitting = {}
	for _, height in heights do
		if height <= ShipDefs[class].Hold.Depth then
			table.insert(fitting, height)
		end
	end
	return fitting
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

-- Whether a door or window can be cut into a wall.
function Grid.CanOpen(wall: Part, opening: Opening): boolean
	local def, wallSize = PartDefs[opening.N], Grid.GetSize(wall)
	local size = def and def.Opening
	if not size or not wallSize or getKind(wall) ~= "Line" or (def.IsDoor and opening.Y ~= 0) then
		return false
	end

	local top = wallSize.Y * (if isTriangle(wall) then opening.X / wallSize.X else 1) -- At its lower side
	if not (opening.X >= 0 and opening.Y >= 0 and opening.X + size.X <= wallSize.X and opening.Y + size.Y <= top) then
		return false
	end
	for _, other in wall.Openings or {} do
		local otherSize = PartDefs[other.N].Opening :: Vector2
		if
			opening.X < other.X + otherSize.X
			and other.X < opening.X + size.X
			and opening.Y < other.Y + otherSize.Y
			and other.Y < opening.Y + size.Y
		then
			return false
		end
	end
	return true
end

-- Which of a wall's doors and windows is here.
function Grid.FindOpening(wall: Part, x: number, y: number): number?
	for i, opening in wall.Openings or {} do
		if opening.X == x and opening.Y == y then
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
	if getKind({ N = name, X = 0, Y = 0, F = 1, R = 0 }) ~= "Thing" then
		return nil
	end

	local placed, floors = getPlaced(ship), ShipDefs[ship.Class].Floors
	for i = 1, floors + 1 do
		local f = i % (floors + 1) -- The hold comes last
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
		table.insert(placed, { Part = part, Shape = getShape(part) })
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

-- Where the bottom of a part's middle sits, relative to the center of the deck's surface. X runs along walls.
function Grid.GetOffset(ship: Ship, part: Part): CFrame
	local from, to = getCorners(part)
	local center, along = (from + to) / 2, to - from
	local angle = if getKind(part) == "Line" then math.atan2(-along.Y, along.X) else part.R * math.pi / 2
	return CFrame.new(center.X, Grid.GetFloorOffset(ship.Class, part.F), center.Y) * CFrame.Angles(0, angle, 0)
end

-- Where the bottom of a door or window sits, relative to its wall's.
function Grid.GetOpeningOffset(length: number, opening: Opening): CFrame
	local size = PartDefs[opening.N].Opening :: Vector2
	return CFrame.new(opening.X + (size.X - length) / 2, opening.Y, 0)
end

-- The corner of a floor's grid closest to a point, which is relative to the center of the deck.
function Grid.SnapCorner(ship: Ship, point: Vector3, floor: number): Vector2
	local y = math.clamp(math.round(point.Z), Grid.GetRows(ship.Class, floor))
	local halfWidth = math.floor(Grid.GetHalfWidth(ship.Class, floor, y) + EDGE)
	return Vector2.new(math.clamp(math.round(point.X), -halfWidth, halfWidth), y)
end

-- The placement of a thing closest to a point like that.
function Grid.Snap(name: string, point: Vector3, floor: number, rotation: number): Part
	local corner = Vector2.new(point.X, point.Z) - getFootprint(name, rotation) / 2
	return { N = name, X = math.round(corner.X), Y = math.round(corner.Y), F = floor, R = rotation }
end

-- The door or window closest to a point relative to the bottom of a wall's middle.
function Grid.SnapOpening(name: string, wall: Part, point: Vector3): Opening
	local size, wallSize = PartDefs[name].Opening :: Vector2, Grid.GetSize(wall) :: Vector3
	local x, y = point.X + (wallSize.X - size.X) / 2, point.Y - size.Y / 2
	return {
		N = name,
		X = math.clamp(math.round(x), 0, math.max(0, math.floor(wallSize.X - size.X))),
		Y = if PartDefs[name].IsDoor then 0 else math.clamp(math.round(y), 0, math.max(0, wallSize.Y - size.Y)),
	}
end

-- What's drawn between two corners. Rotating turns slopes and flips triangles.
function Grid.Draw(name: string, from: Vector2, to: Vector2, floor: number, height: number, rotation: number): Part
	local def, turns = PartDefs[name], 0
	if def.Drawn == "Line" then
		if def.IsTriangle and rotation % 2 == 1 then
			from, to = to, from
		end
	else
		local isDiagonal = (to.X - from.X) * (to.Y - from.Y) > 0
		from, to = from:Min(to), from:Max(to)
		if def.IsTriangle then
			turns = (if isDiagonal then 1 else 0) + rotation % 2 * 2 -- So it's cut from corner to corner
		elseif height > 0 then
			turns = rotation % 4
		end
	end
	return { N = name, X = from.X, Y = from.Y, X2 = to.X, Y2 = to.Y, F = floor, R = turns, H = height }
end

return Grid
