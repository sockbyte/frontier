--!strict
-- Flat convex shapes, which can also be a line or a single point.

export type Shape = { Points: { Vector2 }, Min: Vector2, Max: Vector2 }

local EPSILON = 0.01

local Geometry = {}

function Geometry.New(points: { Vector2 }): Shape
	local low, high = points[1], points[1]
	for _, point in points do
		low, high = low:Min(point), high:Max(point)
	end
	return { Points = points, Min = low, Max = high }
end

local function project(shape: Shape, axis: Vector2): (number, number)
	local low, high = math.huge, -math.huge
	for _, point in shape.Points do
		local at = point:Dot(axis)
		low, high = math.min(low, at), math.max(high, at)
	end
	return low, high
end

-- How far they'd have to move along an axis to come apart. Negative if they already are.
local function getDepth(a: Shape, b: Shape, axis: Vector2): number
	local lowA, highA = project(a, axis)
	local lowB, highB = project(b, axis)
	return math.min(highA - lowB, highB - lowA)
end

-- Whether they share more than their sides.
function Geometry.Overlaps(a: Shape, b: Shape): boolean
	if
		math.min(a.Max.X - b.Min.X, b.Max.X - a.Min.X) <= EPSILON
		or math.min(a.Max.Y - b.Min.Y, b.Max.Y - a.Min.Y) <= EPSILON
	then
		return false
	end

	for _, points in { a.Points, b.Points } do
		for i, point in points do
			local side = points[i % #points + 1] - point
			if side.Magnitude > 0 and getDepth(a, b, Vector2.new(-side.Y, side.X).Unit) <= EPSILON then
				return false
			end
		end
	end
	return true
end

-- Whether two lines run along each other, rather than cross or meet.
function Geometry.IsAlong(a: Shape, b: Shape): boolean
	local along = (a.Points[2] - a.Points[1]).Unit
	for _, point in b.Points do
		if math.abs(along:Cross(point - a.Points[1])) > EPSILON then
			return false
		end
	end
	return getDepth(a, b, along) > EPSILON
end

-- How far it is from a point inside a shape to its side, going one way. Also returns how
-- squarely that side is met: 1 is head-on, and 0 along it.
function Geometry.GetReach(points: { Vector2 }, from: Vector2, direction: Vector2): (number, number)
	local nearest, square = math.huge, 0
	for i, point in points do
		local side, offset = points[i % #points + 1] - point, point - from
		local cross = direction:Cross(side)
		if math.abs(cross) > 1e-6 then
			local distance, along = offset:Cross(side) / cross, offset:Cross(direction) / cross
			if distance > -EPSILON and distance < nearest and along >= -1e-6 and along <= 1 + 1e-6 then
				nearest, square = distance, math.abs(cross) / side.Magnitude
			end
		end
	end
	return nearest, square
end

return Geometry
