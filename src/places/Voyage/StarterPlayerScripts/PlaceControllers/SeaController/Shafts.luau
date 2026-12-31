--!strict
--!native
-- Faint beams of sunlight in the water around the camera. They have no edges, as they fade out on
-- all sides, and there are none where a ship is in the way or keeps the sun off.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Clear = require(script.Parent:WaitForChild("Clear"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))

local DEFS = SeaDefs.Shafts
local AREA = SeaDefs.Clear.Reach * 1.6 -- How wide it is around the camera. They come back in on the other side.
local TOP = 1.5 -- How deep they start, which is below any waves
local ROWS = { { 0, 0 }, { 0.12, 1 }, { 0.45, 0.55 }, { 1, 0 } } -- How far down they go, and how strong they are there
local BEND = 1.33 -- Light gets steeper in water
local SWAY = 0.07
local HULL = Vector3.new(11, 0, 38) -- How far ships go from their middle
local HULL_FROM, HULL_TO = 5, 14 -- How far from there they begin to show
local SUN_FROM, SUN_TO = 0.05, 0.35 -- How high the sun has to be
local SUN_REACH = 150 -- How far off something can be in the way of it
local CHANGE = 0.12 -- How much of the way to how strong they should be they get each time

type Shaft = { At: Vector2, Width: number, Offset: number, Light: number }

local Shafts = {}

Shafts.Height = -1 -- Where the middle of its mesh is (see Motes)

local random = Random.new(8)
local shafts: { Shaft } = {}
local mesh: EditableMesh, vertices: { number }, shades: { number } = nil :: any, {}, {}
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include

-- For the middle of a sea that's this big. Yields.
function Shafts.Load(size: number): MeshPart
	local triangles: { { number } }, tones: { Color3 } = {}, {}
	for i = 1, DEFS.Count do
		shafts[i] = {
			At = Vector2.new(random:NextNumber(0, AREA), random:NextNumber(0, AREA)),
			Width = random:NextNumber(0.5, 1.5) * DEFS.Width,
			Offset = random:NextNumber(0, 100),
			Light = 0,
		}
		for row in ROWS do
			for column = 1, 3 do
				table.insert(tones, DEFS.Color)
				local a = #tones
				if row > 1 and column > 1 then
					table.insert(triangles, { a - 4, a - 1, a })
					table.insert(triangles, { a - 4, a, a - 3 })
				end
			end
		end
	end
	local part
	part, mesh, vertices, shades = Meshes.CreateSoft(#tones, size, triangles)
	mesh:BatchSetValues(shades, tones)
	part.Name = "Shafts"
	return part
end

-- How strong one can be at a point, given where that is in the world.
local function getLight(at: Vector3, sun: Vector3, ships: { BasePart }): number
	local light = 1
	for _, deck in ships do
		local place = deck.CFrame:PointToObjectSpace(at):Abs() - HULL
		local distance = Vector2.new(math.max(place.X, 0), math.max(place.Z, 0)).Magnitude
		light = math.min(light, math.clamp((distance - HULL_FROM) / (HULL_TO - HULL_FROM), 0, 1))
	end
	return if light > 0 and workspace:Raycast(at, sun * SUN_REACH, ray) then 0 else light
end

-- `camera` and `middle` are in the water, which is `drift` away.
function Shafts.Move(camera: Vector3, middle: Vector3, drift: Vector3, ships: { BasePart }): ()
	local time = workspace:GetServerTimeNow() % 10000
	local sun = Lighting:GetSunDirection()
	local strength = DEFS.Strength * math.clamp((sun.Y - SUN_FROM) / (SUN_TO - SUN_FROM), 0, 1)
	local slant = Vector3.new(sun.X, 0, sun.Z) / BEND
	local down = -(slant + Vector3.yAxis * math.sqrt(1 - slant:Dot(slant)))
	ray.FilterDescendantsInstances = { workspace:WaitForChild("Ships") }

	local corner = Vector3.new(camera.X - AREA / 2, 0, camera.Z - AREA / 2)
	local positions: { Vector3 }, alphas: { number } = {}, {}
	for _, shaft in shafts do
		local at = corner + Vector3.new((shaft.At.X - corner.X) % AREA, -TOP, (shaft.At.Y - corner.Z) % AREA)
		local light = if strength > 0 then getLight(at - drift, sun, ships) else 0
		shaft.Light += (light - shaft.Light) * CHANGE

		local angle = time * 0.23 + shaft.Offset
		local along = down + Vector3.new(math.sin(angle), 0, math.cos(angle * 0.8)) * SWAY
		local toCamera = camera - at
		local across = along:Cross(toCamera.Unit)
		local side = across:Dot(across) -- How much it's seen from the side. Along it, it'd be a blot.
		across = across.Unit * shaft.Width * (1 + math.sin(angle * 1.7) * 0.25)
		local alpha = strength
			* shaft.Light
			* side
			* side
			* (0.6 + math.sin(angle * 2.3) * 0.4)
			* Clear.GetClarity(toCamera.Magnitude, camera.Y)
		for _, row in ROWS do
			local center = at + along * row[1] * DEFS.Depth - middle - Vector3.yAxis * Shafts.Height
			local width = across * (1 + row[1]) -- They spread
			table.insert(positions, center - width)
			table.insert(positions, center)
			table.insert(positions, center + width)
			table.insert(alphas, 0)
			table.insert(alphas, alpha * row[2])
			table.insert(alphas, 0)
		end
	end
	mesh:BatchSetValues(vertices, positions)
	mesh:BatchSetValues(shades, alphas)
end

return Shafts
