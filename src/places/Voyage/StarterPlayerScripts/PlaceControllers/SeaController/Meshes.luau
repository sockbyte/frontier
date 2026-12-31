--!strict
-- What the sea and its foam are drawn with. They're all meshes that can't grow, as clients
-- only have room for a few that can.

local AssetService = game:GetService("AssetService")

local HEADROOM = 80 -- How far up and down they can go
local HIDDEN = 0.011 -- The least that a part can be see-through for its mesh to be

local Meshes = {}

-- Something in the water that nothing can touch.
function Meshes.SetUp(part: BasePart): ()
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

-- Makes a part of a mesh, seen from both sides. Yields.
function Meshes.CreatePart(mesh: EditableMesh): MeshPart
	local part =
		AssetService:CreateMeshPartAsync(Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	Meshes.SetUp(part)
	part.DoubleSided = true
	return part
end

-- Takes a mesh that's done growing, and returns what to use instead of it. Its parts stay this
-- size and around the middle, whatever moves in it. Yields.
function Meshes.Finish(mesh: EditableMesh, size: Vector2): EditableMesh
	local corner = Vector3.new(size.X / 2, HEADROOM, size.Y / 2)
	for side = -1, 1, 2 do
		local a = mesh:AddVertex(corner * side)
		local b = mesh:AddVertex((corner - Vector3.xAxis * 0.01) * side)
		mesh:AddTriangle(a, b, mesh:AddVertex((corner - Vector3.zAxis * 0.01) * side))
	end
	local fixed = AssetService:CreateEditableMeshAsync(Content.fromObject(mesh), { FixedSize = true })
	mesh:Destroy()
	return fixed
end

-- Makes a part whose corners each have their own color and are as see-through as you like. It's as
-- big as the sea, and its corners are its triangles' own unless you say which ones those have.
-- Returns their vertices and colors too. Yields.
function Meshes.CreateSoft(
	corners: number,
	size: number,
	triangles: { { number } }?
): (MeshPart, EditableMesh, { number }, { number })
	local mesh = AssetService:CreateEditableMesh()
	local up = mesh:AddNormal(Vector3.yAxis)
	local vertices: { number }, shades: { number } = {}, {}
	for i = 1, corners do -- They can't start out as nothing
		vertices[i] = mesh:AddVertex(Vector3.new(i % 90, 0, (i % 90) ^ 2) * 0.01)
		shades[i] = mesh:AddColor(Color3.new(), 0)
	end
	local function addTriangle(a: number, b: number, c: number): ()
		local face = mesh:AddTriangle(vertices[a], vertices[b], vertices[c])
		mesh:SetFaceNormals(face, { up, up, up })
		mesh:SetFaceColors(face, { shades[a], shades[b], shades[c] })
	end
	if triangles then
		for _, triangle in triangles do
			addTriangle(triangle[1], triangle[2], triangle[3])
		end
	else
		for i = 1, corners, 3 do
			addTriangle(i, i + 1, i + 2)
		end
	end

	local fixed = Meshes.Finish(mesh, Vector2.one * size)
	local part = Meshes.CreatePart(fixed)
	part.Transparency = HIDDEN
	part.Color = Color3.new(1, 1, 1)
	return part, fixed, vertices, shades
end

return Meshes
