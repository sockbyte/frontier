--!strict
--!native
-- Specks that float in the water around the camera. You only notice them when you look for them,
-- but they show how deep it is and how fast it moves. They all have the same light on them, as
-- they'd glitter otherwise.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Underwater = require(ReplicatedStorage:WaitForChild("Underwater"))
local Clear = require(script.Parent:WaitForChild("Clear"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))

local DEFS = SeaDefs.Motes
local AREA = SeaDefs.Clear.Reach * 2 -- How wide it is around the camera. They come back in on the other side.
local CORNERS = { Vector3.new(-1, 0, -0.5), Vector3.new(0.7, 0, -0.7), Vector3.new(0.1, 0, 0.8) }
local SWAY = 1.2 -- How far they go around
local FULL_SIZE = 16 -- How far away they aren't smaller anymore, as they're only specks up close too

type Mote = { At: Vector3, Turn: CFrame, Size: number, Speed: number, Strength: number }

local Motes = {}

Motes.Height = -2 -- Where the middle of its mesh is, so that it's drawn after what's deeper and before Clear

local random = Random.new(5)
local motes: { Mote } = {}
local mesh: EditableMesh, vertices: { number }, shades: { number } = nil :: any, {}, {}

-- For the middle of a sea that's this big. Yields.
function Motes.Load(size: number): MeshPart
	local tones: { Color3 } = {}
	for i = 1, DEFS.Count do
		local deep = random:NextNumber()
		local depth = math.lerp(DEFS.Top.Depth, DEFS.Bottom.Depth, deep)
		motes[i] = {
			At = Vector3.new(random:NextNumber(0, AREA), -depth, random:NextNumber(0, AREA)),
			Turn = CFrame.fromAxisAngle(random:NextUnitVector(), random:NextNumber(0, 6)),
			Size = math.lerp(DEFS.Top.Size, DEFS.Bottom.Size, deep) * random:NextNumber(0.6, 1.4),
			Speed = random:NextNumber(0.15, 0.5),
			Strength = random:NextNumber(0.5, 1) * DEFS.Strength,
		}
		for _ in CORNERS do
			table.insert(tones, Underwater.GetColor(DEFS.Color, depth))
		end
	end
	local part
	part, mesh, vertices, shades = Meshes.CreateSoft(#tones, size)
	mesh:BatchSetValues(shades, tones)
	part.Name = "Motes"
	return part
end

-- Both are in the water. `isUnder` is whether the camera is below the surface.
function Motes.Move(camera: Vector3, middle: Vector3, isUnder: boolean): ()
	local time = workspace:GetServerTimeNow() % 10000
	local corner = Vector3.new(camera.X - AREA / 2, 0, camera.Z - AREA / 2)
	local positions: { Vector3 }, alphas: { number } = {}, {}
	for i, mote in motes do
		local angle = time * mote.Speed + i
		local at = mote.At + Vector3.new(math.sin(angle), math.sin(angle * 0.7) * 0.5, math.cos(angle)) * SWAY
		local offset = at - corner
		at = corner + Vector3.new(offset.X % AREA, at.Y, offset.Z % AREA)
		local distance = (at - camera).Magnitude
		local alpha = mote.Strength
			* (if isUnder then Clear.GetFade(distance) else Clear.GetClarity(distance, camera.Y))
		local turn = CFrame.Angles(angle, 0, angle * 0.6) * mote.Turn
		local size = mote.Size * math.min(distance / FULL_SIZE, 1)
		for _, side in CORNERS do
			table.insert(positions, at + turn * side * size - middle - Vector3.yAxis * Motes.Height)
			table.insert(alphas, alpha)
		end
	end
	mesh:BatchSetValues(vertices, positions)
	mesh:BatchSetValues(shades, alphas)
end

return Motes
