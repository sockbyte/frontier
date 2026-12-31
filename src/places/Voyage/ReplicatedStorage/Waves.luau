--!strict
--!native
--[[
	The shape of the sea. It only depends on the place, the time and how rough it is, so the
	server can rock ships on the same waves that clients draw.

	How rough it is differs per ship, and SeaService sets it. A ship's attributes are the
	state's name ("Sea", from SeaDefs), and what it was before ("SeaBefore") and until when
	("SeaChangedAt"), as it takes a while to change.
]]

local SeaDefs = require(script.Parent:WaitForChild("SeaDefs"))

local GRAVITY = 14 -- Longer waves are faster. More makes all of them faster.

-- Waves come in from all around, toward the middle of the world. They're a bit off from that,
-- each in its own way that changes this many times around the world, so that they cross.
local SPREAD = 0.5
local SPREAD_TURNS = 4

local MIDDLE = Vector3.one * 0.3125 -- Of what waves are shaped like, on average

-- How far into each wave each point is. It's worked out for all swell or all chop at once, as
-- vectors are a lot faster, so there can be up to three waves of either.
type Phase = { Sin: { Vector3 }, Cos: { Vector3 } }
export type Phases = { Swell: Phase, Chop: Phase }

local Waves = {}

Waves.ChangeTime = 20 -- From one of SeaDefs.States to another

local function toVector(list: { number }): Vector3
	return Vector3.new(list[1] or 0, list[2] or 0, list[3] or 0)
end

local function getPhase(xs: { number }, zs: { number }, waves: { SeaDefs.Wave }, first: number): Phase
	local phase: Phase = { Sin = {}, Cos = {} }
	for point, x in xs do
		local z = zs[point]
		local distance, angle = math.sqrt(x * x + z * z), math.atan2(z, x) * SPREAD_TURNS
		local sines: { number }, cosines: { number } = {}, {}
		for i, wave in waves do
			local stretch = 1 + math.sin(angle + (first + i) * 2.4) * SPREAD / SPREAD_TURNS
			local at = distance * stretch * 2 * math.pi / wave.Length
			sines[i], cosines[i] = math.sin(at), math.cos(at)
		end
		phase.Sin[point], phase.Cos[point] = toVector(sines), toVector(cosines)
	end
	return phase
end

-- What GetHeights needs to know about points. It stays the same, so keep it.
function Waves.GetPhases(xs: { number }, zs: { number }): Phases
	return { Swell = getPhase(xs, zs, SeaDefs.Swell, 0), Chop = getPhase(xs, zs, SeaDefs.Chop, #SeaDefs.Swell) }
end

local function getHeights(phase: Phase, waves: { SeaDefs.Wave }, scale: number, points: { number }?): { number }
	local sines, cosines, sizes: { number } = {}, {}, {}
	for i, wave in waves do
		local time = math.sqrt(GRAVITY * 2 * math.pi / wave.Length) * workspace:GetServerTimeNow() % (2 * math.pi)
		sines[i], cosines[i], sizes[i] = math.sin(time), math.cos(time), wave.Height * scale * 2
	end
	local sin, cos, size, one = toVector(sines), toVector(cosines), toVector(sizes), Vector3.one
	local allSin, allCos = phase.Sin, phase.Cos

	local count = if points then #points else #allSin
	local heights = table.create(count, 0)
	for i = 1, count do
		local point = if points then points[i] else i
		-- Crests are narrow and high, and troughs are wide
		local x = (allSin[point] * cos + allCos[point] * sin + one) * 0.5
		heights[i] = (x * x * x - MIDDLE):Dot(size)
	end
	return heights
end

-- How far above its level the sea is at each point, from the swell and from the chop. It can also be
-- for only some of the points.
function Waves.GetHeights(phases: Phases, state: Vector2, points: { number }?): ({ number }, { number })
	return getHeights(phases.Swell, SeaDefs.Swell, state.X, points),
		getHeights(phases.Chop, SeaDefs.Chop, state.Y, points)
end

-- How rough it is around a ship.
function Waves.GetState(ship: Model): Vector2
	local state = SeaDefs.States[ship:GetAttribute("Sea") :: string]
	local time = workspace:GetServerTimeNow() - (ship:GetAttribute("SeaChangedAt") :: number)
	local x = math.clamp(time / Waves.ChangeTime, 0, 1)
	return (ship:GetAttribute("SeaBefore") :: Vector2):Lerp(state, x * x * (3 - 2 * x))
end

return Waves
