--!strict
-- Lines along the edge of the water, seen from above with X to the right and Z down.

local MITER = 1.7 -- The furthest that sharp corners stick out

-- What's dry is on the right going along it.
export type Line = { Points: { Vector2 }, IsLoop: boolean }

local Outline = {}

-- Which way the water is at each point. It's further at corners, so that whatever's set out
-- from the line stays parallel to it.
function Outline.GetOutward(line: Line): { Vector2 }
	local points, count = line.Points, #line.Points
	local outward: { Vector2 } = {}
	for i, point in points do
		local before = if i > 1 or line.IsLoop then points[(i - 2) % count + 1] else nil
		local after = if i < count or line.IsLoop then points[i % count + 1] else nil
		local along = (if before then (point - before).Unit else Vector2.zero)
			+ (if after then (after - point).Unit else Vector2.zero)
		local length = if before and after then math.min(2 / along.Magnitude, MITER) else 1
		outward[i] = Vector2.new(along.Y, -along.X).Unit * length
	end
	return outward
end

return Outline
