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
local CHANGE_TIME = 20

-- Waves come in from all around, toward the middle of the world. They're a bit off from that,
-- each in its own way that changes this many times around the world, so that they cross.
local SPREAD = 0.5
local SPREAD_TURNS = 4

export type Phases = { { number } } -- For each wave, how far into it each point is

local Waves = {}

local all: { SeaDefs.Wave } = table.clone(SeaDefs.Swell)
table.move(SeaDefs.Chop, 1, #SeaDefs.Chop, #all + 1, all)

-- What GetHeights needs to know about points. It stays the same, so keep it.
function Waves.GetPhases(xs: { number }, zs: { number }): Phases
	local phases: Phases = {}
	for i in all do
		phases[i] = table.create(#xs, 0)
	end
	for point, x in xs do
		local z = zs[point]
		local distance, angle = math.sqrt(x * x + z * z), math.atan2(z, x) * SPREAD_TURNS
		for i, wave in all do
			local stretch = 1 + math.sin(angle + i * 2.4) * SPREAD / SPREAD_TURNS
			phases[i][point] = distance * stretch * 2 * math.pi / wave.Length
		end
	end
	return phases
end

local function add(heights: { number }, phases: { number }, wave: SeaDefs.Wave, scale: number): ()
	local time = math.sqrt(GRAVITY * 2 * math.pi / wave.Length) * workspace:GetServerTimeNow() % (2 * math.pi)
	local height = wave.Height * scale * 2
	for point, phase in phases do
		-- Crests are narrow and high, and troughs are wide. This is 5 / 16 on average.
		local x = (1 + math.sin(phase + time)) / 2
		heights[point] += height * (x * x * x - 0.3125)
	end
end

-- How far above its level the sea is at each point, from the swell and from the chop.
function Waves.GetHeights(phases: Phases, state: Vector2): ({ number }, { number })
	local swell, chop = table.create(#phases[1], 0), table.create(#phases[1], 0)
	for i, wave in SeaDefs.Swell do
		add(swell, phases[i], wave, state.X)
	end
	for i, wave in SeaDefs.Chop do
		add(chop, phases[#SeaDefs.Swell + i], wave, state.Y)
	end
	return swell, chop
end

-- How rough it is around a ship.
function Waves.GetState(ship: Model): Vector2
	local state = SeaDefs.States[ship:GetAttribute("Sea") :: string]
	local time = workspace:GetServerTimeNow() - (ship:GetAttribute("SeaChangedAt") :: number)
	local x = math.clamp(time / CHANGE_TIME, 0, 1)
	return (ship:GetAttribute("SeaBefore") :: Vector2):Lerp(state, x * x * (3 - 2 * x))
end

return Waves
