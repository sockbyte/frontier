--!strict
--!native
--[[
	The shape of the sea. It only depends on the place, the time and how rough it is, so the
	server can rock ships on the same waves that clients draw.

	How rough it is differs per ship, and SeaService sets it. A ship's attributes are the
	state's name ("Sea", from SeaDefs), and what it was before ("SeaBefore") and until when
	("SeaChangedAt"), as it takes a while to change.

	For testing, this script's attributes change all waves (see Waves.Tuning).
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

-- How much of everything there is, which only WaveMenuController changes. It's the same for everyone.
Waves.Tuning = {
	Roughness = 1,
	Speed = 1,
	SwellHeight = 1,
	SwellLength = 1,
	ChopHeight = 1,
	ChopLength = 1,
}
Waves.Version = 0 -- Goes up when phases from before are wrong

local tuning = Waves.Tuning

local function toVector(list: { number }): Vector3
	return Vector3.new(list[1] or 0, list[2] or 0, list[3] or 0)
end

local function getPhase(xs: { number }, zs: { number }, waves: { SeaDefs.Wave }, first: number, lengthen: number): Phase
	local phase: Phase = { Sin = {}, Cos = {} }
	for point, x in xs do
		local z = zs[point]
		local distance, angle = math.sqrt(x * x + z * z), math.atan2(z, x) * SPREAD_TURNS
		local sines: { number }, cosines: { number } = {}, {}
		for i, wave in waves do
			local stretch = 1 + math.sin(angle + (first + i) * 2.4) * SPREAD / SPREAD_TURNS
			local at = distance * stretch * 2 * math.pi / (wave.Length * lengthen)
			sines[i], cosines[i] = math.sin(at), math.cos(at)
		end
		phase.Sin[point], phase.Cos[point] = toVector(sines), toVector(cosines)
	end
	return phase
end

-- What GetHeights needs to know about points. It stays the same, so keep it.
function Waves.GetPhases(xs: { number }, zs: { number }): Phases
	return {
		Swell = getPhase(xs, zs, SeaDefs.Swell, 0, tuning.SwellLength),
		Chop = getPhase(xs, zs, SeaDefs.Chop, #SeaDefs.Swell, tuning.ChopLength),
	}
end

local function getHeights(
	phase: Phase,
	waves: { SeaDefs.Wave },
	scale: number,
	lengthen: number,
	points: { number }?
): { number }
	local sines, cosines, sizes: { number } = {}, {}, {}
	for i, wave in waves do
		local speed = math.sqrt(GRAVITY * 2 * math.pi / (wave.Length * lengthen)) * tuning.Speed
		local time = speed * workspace:GetServerTimeNow() % (2 * math.pi)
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
	return getHeights(phases.Swell, SeaDefs.Swell, state.X * tuning.SwellHeight, tuning.SwellLength, points),
		getHeights(phases.Chop, SeaDefs.Chop, state.Y * tuning.ChopHeight, tuning.ChopLength, points)
end

-- How rough it is around a ship.
function Waves.GetState(ship: Model): Vector2
	local state = SeaDefs.States[ship:GetAttribute("Sea") :: string]
	local time = workspace:GetServerTimeNow() - (ship:GetAttribute("SeaChangedAt") :: number)
	local x = math.clamp(time / Waves.ChangeTime, 0, 1)
	return (ship:GetAttribute("SeaBefore") :: Vector2):Lerp(state, x * x * (3 - 2 * x)) * tuning.Roughness
end

-- How far the layers in SeaDefs are apart when it's this rough.
function Waves.GetSpread(state: Vector2): number
	return (1 + state.Y) / 2
end

-- How high the water that you see is at each point: the swell, or the solid layer's chop where it's higher.
function Waves.GetTops(xs: { number }, zs: { number }, state: Vector2): { number }
	local tops, chop = Waves.GetHeights(Waves.GetPhases(xs, zs), state)
	local depth = SeaDefs.Layers[#SeaDefs.Layers].Depth * Waves.GetSpread(state)
	for i, height in chop do
		tops[i] += math.max(height - depth, 0)
	end
	return tops
end

local function tune(name: string): ()
	local value = script:GetAttribute(name)
	if tuning[name] and typeof(value) == "number" then
		tuning[name] = value
		Waves.Version += 1
	end
end

script.AttributeChanged:Connect(tune)
for name in tuning do
	tune(name)
end

return Waves
