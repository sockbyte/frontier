--!strict
-- Where the water meets a ship's hull, from the middle of its deck.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShipDefs = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ShipDefs"))
local Outline = require(ReplicatedStorage:WaitForChild("Outline"))
local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Foam = require(script.Parent:WaitForChild("Foam"))
local Surface = require(script.Parent:WaitForChild("Surface"))

local INSET = 0.1 -- How far water and foam go into the sides, which is less than planks are thick
local FOAM_LENGTH = 4 -- Of the longest pieces
local WATERLINE = 3 -- Which outline it usually is

type Level = { Depth: number, Points: { Vector2 } } -- Where the side is at a depth below the deck

export type HullFoam = Foam.Foam & {
	Levels: { Level },
}

local Hull = {}

local insides: { [string]: { Level } } = {} -- By class

-- All the way around the hull.
local function getOutline(half: { Vector2 }): Outline.Line
	local points = table.clone(half)
	for i = #points, 1, -1 do
		if points[i].X > 0 then
			table.insert(points, Vector2.new(-points[i].X, points[i].Y))
		end
	end
	return { Points = points, IsLoop = true }
end

local function createInside(class: string): { Level }
	local levels: { Level } = {}
	for i, def in ShipDefs[class].Hull do
		local line = getOutline(def.Outline)
		for point, out in Outline.GetOutward(line) do
			line.Points[point] -= out * INSET
		end
		levels[i] = { Depth = def.Depth, Points = line.Points }
	end
	insides[class] = levels
	return levels
end

-- Where the water comes up to now, at one of the points of a hull.
local function getEdge(levels: { Level }, index: number, deck: BasePart, drift: Vector3): Vector3
	local surface, waterline = deck.Size.Y / 2, levels[WATERLINE]
	local usual = waterline.Points[index]
	local at = deck.CFrame * Vector3.new(usual.X, surface - waterline.Depth, usual.Y)
	local depth = waterline.Depth + at.Y - Surface.GetHeight(at.X + drift.X, at.Z + drift.Z)

	local low = 1
	while low < #levels - 1 and depth > levels[low + 1].Depth do
		low += 1
	end
	local top, bottom = levels[low], levels[low + 1]
	local x = math.clamp((depth - top.Depth) / (bottom.Depth - top.Depth), 0, 1)
	local edge = top.Points[index]:Lerp(bottom.Points[index], x)
	return deck.CFrame * Vector3.new(edge.X, surface - depth, edge.Y)
end

-- What has to stay dry, in slices from bow to stern as they have to be convex.
function Hull.AddHoles(holes: { Surface.Hole }, class: string, deck: BasePart, drift: Vector3): ()
	local levels = insides[class] or createInside(class)
	local points: { Vector2 }, count = {}, #levels[1].Points
	for i = 1, count do
		local edge = getEdge(levels, i, deck, drift)
		points[i] = Vector2.new(edge.X + drift.X, edge.Z + drift.Z)
	end
	for i = 1, count // 2 do
		local hole = { points[i], points[i + 1], points[count + 1 - i] }
		if i > 1 then
			table.insert(hole, points[count + 2 - i])
		end
		table.insert(holes, hole)
	end
end

-- Yields.
function Hull.CreateFoam(class: string): HullFoam
	local levels: { Level }, outward: { Vector2 } = {}, {}
	local waterline = getOutline(ShipDefs[class].Hull[WATERLINE].Outline).Points
	for i, def in ShipDefs[class].Hull do
		local line = getOutline(def.Outline)
		local corners = Outline.GetOutward(line)
		local points: { Vector2 } = {}
		for from, point in line.Points do
			local to = from % #line.Points + 1
			local pieces = math.ceil((waterline[to] - waterline[from]).Magnitude / FOAM_LENGTH)
			for piece = 0, pieces - 1 do
				table.insert(points, point:Lerp(line.Points[to], piece / pieces))
				if i == WATERLINE then
					table.insert(outward, corners[from]:Lerp(corners[to], piece / pieces))
				end
			end
		end
		levels[i] = { Depth = def.Depth, Points = points }
	end

	local foam = Foam.Create({ Points = levels[WATERLINE].Points, IsLoop = true }, outward, INSET) :: any
	foam.Levels = levels
	return foam
end

-- Keeps foam level around a ship, however that leans.
function Hull.PlaceFoam(foam: HullFoam, deck: CFrame, heading: CFrame): ()
	local middle = deck * Vector3.new(foam.Middle.X, 0, foam.Middle.Y)
	foam.Part.CFrame = heading.Rotation + Vector3.new(middle.X, 0, middle.Z)
end

-- Moves foam to where the water comes up to now. See Foam.Move for the rest.
function Hull.MoveFoam(foam: HullFoam, deck: BasePart, drift: Vector3, speed: number, travel: number): ()
	for i, point in foam.Points do
		local place = foam.Part.CFrame:PointToObjectSpace(getEdge(foam.Levels, i, deck, drift))
		point.At = Vector3.new(place.X, 0, place.Z)
	end
	Foam.Move(foam, drift, speed, travel)
end

return Hull
