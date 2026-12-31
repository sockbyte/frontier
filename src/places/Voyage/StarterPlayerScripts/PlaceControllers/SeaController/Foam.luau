--!strict
-- Foam along the edge of the water: a line that laps at it, and waves that come in.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Outline = require(ReplicatedStorage:WaitForChild("Outline"))
local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))
local Surface = require(script.Parent:WaitForChild("Surface"))

local WIDTH = 0.35 -- How thick all of it is
local WAVE_REACH = 5.5 -- How far out waves start
local LIFT = 0.07 -- Above the surface, so it doesn't flicker
local MARGIN = 8 -- More than it ever moves

type Point = {
	At: Vector3, -- From the middle, as with all of these
	Out: Vector3,
	Wave: number, -- When waves come in, and it's nearly the same for points close by
}

export type Foam = {
	Part: BasePart,
	Mesh: EditableMesh,
	Middle: Vector2, -- Of the line, and where the part goes
	Points: { Point },
	Vertices: { number }, -- Four for each: how far it goes in, the line, and both sides of the wave
	Depth: number,
}

local Foam = {}

local function getRagged(x: number, z: number): number
	return math.noise(x / 5, z / 5, 2.2) + math.noise(x / 2.3, z / 2.3, 8) * 0.6
end

-- Its dry side is hidden, so that goes in as deep as it can without coming out. Yields.
function Foam.Create(line: Outline.Line, outward: { Vector2 }, depth: number): Foam
	local low, high = line.Points[1], line.Points[1]
	for _, point in line.Points do
		low, high = low:Min(point), high:Max(point)
	end
	local middle = (low + high) / 2

	local mesh = AssetService:CreateEditableMesh()
	local up = mesh:AddNormal(Vector3.yAxis)
	local points: { Point }, vertices: { number } = {}, {}
	for i, point in line.Points do
		local at = Vector3.new(point.X - middle.X, 0, point.Y - middle.Y)
		local out = Vector3.new(outward[i].X, 0, outward[i].Y)
		points[i] = { At = at, Out = out, Wave = math.noise(point.X / 46, point.Y / 46, 6) * 7 }
		for side = 1, 4 do
			table.insert(vertices, mesh:AddVertex(at + out * side))
		end
	end
	for i = 1, if line.IsLoop then #points else #points - 1 do
		local a, b = (i - 1) * 4, i % #points * 4
		for side = 1, 3, 2 do
			local a1, a2, b1, b2 =
				vertices[a + side], vertices[a + side + 1], vertices[b + side], vertices[b + side + 1]
			mesh:SetFaceNormals(mesh:AddTriangle(a1, b1, b2), { up, up, up })
			mesh:SetFaceNormals(mesh:AddTriangle(a1, b2, a2), { up, up, up })
		end
	end

	local fixed = Meshes.Finish(mesh, high - low + Vector2.one * MARGIN * 2)
	local part = Meshes.CreatePart(fixed)
	part.Name = "Foam"
	part.Color = SeaDefs.FoamColor
	return { Part = part, Mesh = fixed, Middle = middle, Points = points, Vertices = vertices, Depth = depth }
end

-- Moves it with the water, which is `drift` away. Ships that move get more of it, streaming
-- along them. Their speed goes up to 1, and `travel` is how far they've gone.
function Foam.Move(foam: Foam, drift: Vector3, speed: number, travel: number): ()
	local now = workspace:GetServerTimeNow() % 10000
	local frame = foam.Part.CFrame + drift
	local positions: { Vector3 } = {}
	for _, point in foam.Points do
		local ragged = getRagged(point.At.X, point.At.Z - travel)
		local still = (1.7 + ragged * 1.5 - math.sin(now * 0.95 + point.Wave) * 0.8) * WIDTH
		local moving = (3.4 + ragged * 5) * WIDTH
		local width = math.max(still + (moving - still) * speed, 0.1)

		local along = (now * 0.11 + point.Wave * 0.16) % 1
		local near = WAVE_REACH * (1 - along) + 0.6 + ragged * 0.8
		local thickness = math.sin(along * math.pi) * (0.9 + ragged * 0.9) * WIDTH * (1 - speed)
		for _, distance in { -foam.Depth, width, near, if thickness < 0.07 then near else near + thickness } do
			local at = point.At + point.Out * distance
			local place = frame * at
			table.insert(positions, at + Vector3.yAxis * (Surface.GetHeight(place.X, place.Z) + LIFT))
		end
	end
	foam.Mesh:BatchSetValues(foam.Vertices, positions)
end

function Foam.Destroy(foam: Foam): ()
	foam.Part:Destroy()
	foam.Mesh:Destroy()
end

return Foam
