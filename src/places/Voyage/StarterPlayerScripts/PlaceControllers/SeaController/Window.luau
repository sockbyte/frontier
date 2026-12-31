--!strict
--!native
--[[
	The surface from below. Water bends light, so the whole sky is in a bright circle overhead, about
	97 degrees wide, and around that the surface only mirrors the deep, until it's the same color as the haze. Which of the two you see
	depends on how the surface is tilted right there, so waves move the circle and ripples break up
	its edge into streaks.

	It's a net of rings around the camera, which are closest together where that edge can be.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Underwater = require(ReplicatedStorage:WaitForChild("Underwater"))
local Waves = require(ReplicatedStorage:WaitForChild("Waves"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))

local DEFS = SeaDefs.Under
local SIDES = 72
local ANGLES = { 0, 6, 12, 18, 23, 28, 32 } -- Where the rings are, in degrees from straight up
local FINE_TO, FINE_COUNT = 70, 24 -- Then this many up to here
local OUTER = 6 -- And from there to how far they go
local REACH = 600
local DOWN = 300 -- And then how far down one more does, as the sky would show there
local COARSE_RINGS, COARSE_SIDES = 6, 4 -- Only every so many corners' waves are worked out up to there, as they're a lot bigger
local EDGE = math.rad(48.6)
local SEEN = math.cos(math.rad(74)) -- What's further than that from where the camera looks isn't in view
local SOFTNESS = math.rad(11) -- Over how much to both sides of the edge it changes
local SHALLOWEST = 0.5 -- How deep the camera is for all that at least
local RIPPLES = { -- Those too small for the net are left out
	{ Width = 1.5, Strength = 1.1 },
	{ Width = 3.1, Strength = 0.9 },
	{ Width = 7.3, Strength = 0.45 },
}
local STRETCH = 2 -- How much longer than wide
local TILT = 0.42 -- How far they tilt the surface
local SPEED = 0.45
local SUN_SIZE = 16 -- Higher is smaller
local MIRROR = 2.2 -- How fast the surface outside the circle goes over into the haze
local GLEAM, GLEAM_FADE = 0.45, 4.5 -- How much of the rim's color there is right outside the circle, and how fast that ends

local Window = {}

Window.Height = 60 -- Where the middle of its mesh is, so that it's drawn before what's in the water

local mesh: EditableMesh, vertices: { number }, shades: { number } = nil :: any, {}, {}
local tangents: { number } = {} -- How far out each ring is for how deep the camera is, without the outer ones
local knots: { number } = {} -- The rings whose waves are worked out
local firsts: { number } = {} -- Which of those comes before each ring
local sines: { { number } }, cosines: { { number } } = { {}, {} }, { {}, {} } -- Every other ring is turned by half a side

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- For the middle of a sea that's this big. Yields.
function Window.Load(size: number): MeshPart
	for _, angle in ANGLES do
		table.insert(tangents, math.tan(math.rad(angle)))
	end
	for i = 1, FINE_COUNT do
		table.insert(tangents, math.tan(math.rad(math.lerp(ANGLES[#ANGLES], FINE_TO, i / FINE_COUNT))))
	end
	local rings = #tangents + OUTER
	for ring = 1, rings do
		if ring >= #tangents or ring % COARSE_RINGS == 1 then
			table.insert(knots, ring)
		end
		firsts[ring] = if ring == rings then #knots - 1 else #knots
	end

	local triangles: { { number } } = {}
	for i = 1, SIDES do
		for turn = 1, 2 do
			local angle = (i + (turn - 1) / 2) / SIDES * 2 * math.pi
			sines[turn][i], cosines[turn][i] = math.sin(angle), math.cos(angle)
		end
	end
	for ring = 1, rings do -- There's one more than those
		local isTurned = ring % 2 == 0
		for i = 1, SIDES do
			local a, b = (ring - 1) * SIDES + i, (ring - 1) * SIDES + i % SIDES + 1
			local c, d = a + SIDES, b + SIDES
			table.insert(triangles, if isTurned then { a, d, c } else { a, b, c })
			table.insert(triangles, if isTurned then { a, b, d } else { b, d, c })
		end
	end
	local part
	part, mesh, vertices, shades = Meshes.CreateSoft((rings + 1) * SIDES, size, triangles)
	part.Name = "Window"
	part.Material = Enum.Material.Neon
	return part
end

-- How far out the rings are.
local function getRadii(depth: number): { number }
	local radii: { number } = {}
	for ring, tangent in tangents do
		radii[ring] = depth * tangent
	end
	local last = radii[#radii]
	for i = 1, OUTER do
		table.insert(radii, last * math.max(REACH / last, 1.1) ^ (i / OUTER))
	end
	return radii
end

-- How high the waves are around the camera, for some of the rings and sides.
local function getHeights(camera: Vector3, radii: { number }, state: Vector2): { number }
	local xs: { number }, zs: { number } = {}, {}
	for _, ring in knots do
		for i = COARSE_SIDES, SIDES, COARSE_SIDES do
			table.insert(xs, camera.X + sines[1][i] * radii[ring])
			table.insert(zs, camera.Z + cosines[1][i] * radii[ring])
		end
	end
	return Waves.GetTops(xs, zs, state)
end

local function toVector(color: Color3, light: number): Vector3
	return Vector3.new(color.R, color.G, color.B) * light
end

-- Neon is a lot brighter than haze of the same color, so this is what looks the same.
local function toNeon(haze: Color3): Vector3
	return Vector3.new(math.sqrt(haze.R), math.sqrt(haze.G), math.sqrt(haze.B)) * 0.52
end

-- `camera` and `middle` are in the water, `haze` is its color and `light` how much of that there is.
-- Only what's in view changes color. Colors are vectors here, as mixing those is a lot faster.
function Window.Move(camera: Vector3, look: Vector3, middle: Vector3, state: Vector2, haze: Color3, light: number): ()
	local depth = math.max(Waves.GetTops({ camera.X }, { camera.Z }, state)[1] - camera.Y, SHALLOWEST)
	local radii = getRadii(depth)
	local heights, across = getHeights(camera, radii, state), SIDES // COARSE_SIDES

	local time = workspace:GetServerTimeNow() % 10000 * SPEED
	local sun, day = Underwater.GetSun()
	local sky, rim, deep = toVector(DEFS.Sky, light), toVector(DEFS.Rim, light), toNeon(haze)
	local bright, white, clearness = Vector3.one * light, Vector3.new(1, 1, 0.96), DEFS.Clearness
	local offset = Vector3.new(middle.X, Window.Height, middle.Z)
	local positions = table.create(#vertices, Vector3.zero)
	local seen: { number }, tones: { Color3 }, alphas: { number } = {}, {}, {}
	local count = 0

	for ring, radius in radii do
		local turn = 2 - ring % 2
		local ringSines, ringCosines = sines[turn], cosines[turn]
		local first = firsts[ring]
		local from, row = radii[knots[first]], (first - 1) * across
		local run = radii[knots[first + 1]] - from
		local along = (radius - from) / run
		local gap = radii[math.min(ring + 1, #radii)] - radii[math.max(ring - 1, 1)] -- Over two rings
		local square = math.max(radius * 2 * math.pi / SIDES, gap / 2) -- How big the net's are here
		local scales: { Vector3 }, weights: { number } = {}, {} -- Of the ripples there are here
		for n, def in RIPPLES do
			local weight = smooth(def.Width / square - 1) * def.Strength
			if weight > 0 then
				table.insert(weights, weight)
				table.insert(scales, Vector3.new(1 / def.Width, time / n + n * 7, 1 / (def.Width * STRETCH)))
			end
		end

		for i = 1, SIDES do
			local outX, outZ = ringSines[i], ringCosines[i]
			-- The waves, from the four closest corners where they're known
			local place = (i + (turn - 1) / 2) / COARSE_SIDES - 1
			local side = place // 1
			local beside, left, right = place - side, side % across + 1, (side + 1) % across + 1
			local near = heights[row + left] * (1 - beside) + heights[row + right] * beside
			local far = heights[row + across + left] * (1 - beside) + heights[row + across + right] * beside
			local height = near + (far - near) * along

			local x, z = camera.X + outX * radius, camera.Z + outZ * radius
			local index = (ring - 1) * SIDES + i
			positions[index] = Vector3.new(x, height, z) - offset
			if ring == #radii then -- What goes down from there
				positions[index + SIDES] = Vector3.new(x, -DOWN, z) - offset
			end
			local at = Vector3.new(outX * radius, depth, outZ * radius).Unit
			if at:Dot(look) < SEEN then
				continue
			end

			local ripple = 0
			for n, scale in scales do
				ripple += math.noise(x * scale.X, z * scale.Z, scale.Y) * weights[n]
			end

			local above = math.max(height - camera.Y, SHALLOWEST)
			local angle = math.atan2(radius, above) - (far - near) / run - ripple * TILT
			local open = 1 - smooth((angle - EDGE + SOFTNESS) / (2 * SOFTNESS))
			local tone, alpha = deep, 1
			if open < 1 then
				local past = math.max(angle - EDGE, 0)
				local shown = math.exp(-past * MIRROR)
				tone *= 1 - (1 - DEFS.Mirror) * shown
				tone += (rim - tone) * math.clamp(math.exp(-past * GLEAM_FADE) * GLEAM + ripple * 0.35 * shown, 0, 1)
			end
			if open > 0 then
				local tilted = (at + Vector3.new(ripple, 0, ripple) * 0.25).Unit
				local glow = math.max(tilted:Dot(sun), 0) ^ SUN_SIZE * day
				local toEdge = math.clamp(angle / EDGE, 0, 1) ^ 3
				local inside = sky + (rim - sky) * math.clamp(toEdge * 0.55 - ripple * 0.9, 0, 0.85)
				inside += (bright - inside) * math.clamp(ripple * 0.6, 0, 0.6)
				inside += (white - inside) * math.min(glow * 1.2, 1)
				tone += (inside - tone) * open
				alpha += (math.min(1 - clearness + toEdge * 0.3 + math.abs(ripple) * 0.5 + glow, 1) - 1) * open
			end

			count += 1
			seen[count], tones[count], alphas[count] = shades[index], Color3.new(tone.X, tone.Y, tone.Z), alpha
			if ring == #radii then
				count += 1
				seen[count], tones[count], alphas[count] = shades[index + SIDES], tones[count - 1], 1
			end
		end
	end
	mesh:BatchSetValues(vertices, positions)
	if count > 0 then
		mesh:BatchSetValues(seen, tones)
		mesh:BatchSetValues(seen, alphas)
	end
end

return Window
