--!strict
--!native
--[[
	The surface of the sea around the camera, which is two meshes with the same holes. One is for
	the see-through sheets, which only have the swell. The other is for the solid layer, which has
	the chop too: its crests come out through the sheets, and that's what makes waves show.

	They're nets of squares that get bigger further out, with crooked corners so that they don't
	look like tiles. Those stay where they are in the water and only go up and down, so the water
	visibly moves past ships. Triangles that a hole touches are hidden, and what's left of them is
	drawn on its own.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Waves = require(ReplicatedStorage:WaitForChild("Waves"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))

-- How big the squares are, up to how far from the middle
local NEAR, NEAR_REACH = 8, 96
local MIDDLE, MIDDLE_REACH = 16, 320
local FAR = 48
local CROOKED = 2.6 -- How far off corners can be
local NEAR_STEP = 48 -- How far the camera goes before the small squares follow. This way none turn around.
local FAR_STEP = 192 -- And the rest
local SWELL_FROM, SWELL_TO = 240, 570 -- It ends in between, as the water further out is flat
local CHOP_FROM, CHOP_TO = 200, 320 -- Where the squares get too big for it
local MAX_PIECES = 1400 -- Triangles around holes
local AROUND = {
	Vector2.zero,
	Vector2.xAxis,
	Vector2.yAxis,
	-Vector2.xAxis,
	-Vector2.yAxis,
	Vector2.one,
	Vector2.new(1, -1),
	-Vector2.one,
	Vector2.new(-1, 1),
}
local STRAY = 0.05 -- How far holes can be off

-- Convex, and goes round so that what's dry is on the right
export type Hole = { Vector2 }
type Lines = { At: { number }, Near: number, Far: number }
type Piece = { Vector3 } -- Corners, as how much they are of each of the triangle's own

local Surface = {}

Surface.Size = 2 * 672

local meshes: { EditableMesh } = {} -- For the sheets, and for the solid layer
local corners: { number } = {} -- The net's vertices, row by row along X
local triangles: { { number } } = {} -- The net's corners that each has, by square
local faces: { number } = {}
local pieceVertices: { number } = {}

local xLines: Lines = { At = {}, Near = 0, Far = 0 }
local zLines: Lines = { At = {}, Near = 0, Far = 0 }
local count = 0 -- Lines in each direction
local xs: { number }, zs: { number } = {}, {} -- Where each corner is in the water
local phases: Waves.Phases = {}
local positions: { { Vector3 } } = { {}, {} } -- And from the middle of the meshes, for each of them
local solidDepth = 0

local cutHoles: { Hole } = {}
local cutTriangles: { [number]: { Piece } } = {} -- What's left of them
local usedVertices = 0

local function getLines(at: number): Lines
	local near, far = math.round(at / NEAR_STEP) * NEAR_STEP, math.round(at / FAR_STEP) * FAR_STEP
	local lines: { number } = {}
	local line, last = far - Surface.Size / 2, far + Surface.Size / 2
	while line <= last do
		table.insert(lines, line)
		line += if line >= near - NEAR_REACH and line < near + NEAR_REACH
			then NEAR
			elseif line >= far - MIDDLE_REACH and line < far + MIDDLE_REACH then MIDDLE
			else FAR
	end
	return { At = lines, Near = near, Far = far }
end

-- Always the same for a place in the water.
local function getCrooked(x: number, z: number, seed: number): number
	return math.clamp(math.noise(x * 0.57, z * 0.57, seed) * 2, -1, 1) * CROOKED
end

-- The last line before a point.
local function findLine(lines: { number }, at: number): number
	local low, high = 1, #lines - 1
	while low < high do
		local middle = (low + high + 1) // 2
		if lines[middle] <= at then
			low = middle
		else
			high = middle - 1
		end
	end
	return low
end

-- Returns what to draw the sheets and the solid layer with. Yields. They have to be moved to
-- somewhere before they can be used.
function Surface.Load(): (EditableMesh, EditableMesh)
	count = #getLines(0).At
	local new = assert(AssetService:CreateEditableMesh(), "there's no memory left for meshes")
	local up = new:AddNormal(Vector3.yAxis)
	local function addTriangle(a: number, b: number, c: number): number
		local face = new:AddTriangle(a, b, c)
		new:SetFaceNormals(face, { up, up, up }) -- All in one tone
		return face
	end

	for i = 1, count * count do
		corners[i] = new:AddVertex(Vector3.new((i - 1) % count, 0, (i - 1) // count))
	end
	for z = 1, count - 1 do
		for x = 1, count - 1 do
			local a = (z - 1) * count + x
			local b, c, d = a + 1, a + count + 1, a + count
			for _, triangle in if (x + z) % 2 == 0 then { { a, d, c }, { a, c, b } } else { { a, d, b }, { b, d, c } } do
				table.insert(triangles, triangle)
				table.insert(faces, addTriangle(corners[triangle[1]], corners[triangle[2]], corners[triangle[3]]))
			end
		end
	end
	for _ = 1, MAX_PIECES do
		local piece: { number } = {}
		for corner = 1, 3 do -- They can't start out as nothing
			piece[corner] = new:AddVertex(Vector3.new(corner % 2, 0, corner // 2) * 0.01)
			table.insert(pieceVertices, piece[corner])
		end
		addTriangle(piece[1], piece[2], piece[3])
	end
	usedVertices = #pieceVertices

	local sheets = Meshes.Finish(new, Vector2.one * Surface.Size)
	local solid = AssetService:CreateEditableMeshAsync(Content.fromObject(sheets), { FixedSize = true })
	meshes = { sheets, solid }
	return sheets, solid
end

-- Splits a piece along a line, given how far each of its triangle's corners is out from it.
local function split(piece: Piece, side: Vector3): (Piece, Piece)
	local outside: Piece, inside: Piece = {}, {}
	local last = piece[#piece]
	local lastOut = side:Dot(last)
	for _, corner in piece do
		local out = side:Dot(corner)
		if (out > 0) ~= (lastOut > 0) then
			local between = last:Lerp(corner, lastOut / (lastOut - out))
			table.insert(outside, between)
			table.insert(inside, between)
		end
		table.insert(if out > 0 then outside else inside, corner)
		last, lastOut = corner, out
	end
	return outside, inside
end

-- Takes a hole out of a triangle.
local function cutTriangle(index: number, hole: Hole): ()
	local triangle = triangles[index]
	local a, b, c = triangle[1], triangle[2], triangle[3]
	local ax, az, bx, bz, cx, cz = xs[a], zs[a], xs[b], zs[b], xs[c], zs[c]
	local sides: { Vector3 } = {}
	local from = hole[#hole]
	for _, to in hole do
		local outX, outZ = to.Y - from.Y, from.X - to.X
		local x, z = from.X, from.Y
		local side = Vector3.new(
			(ax - x) * outX + (az - z) * outZ,
			(bx - x) * outX + (bz - z) * outZ,
			(cx - x) * outX + (cz - z) * outZ
		)
		if side.X >= 0 and side.Y >= 0 and side.Z >= 0 then
			return -- It doesn't touch
		elseif side.X > 0 or side.Y > 0 or side.Z > 0 then
			table.insert(sides, side)
		end
		from = to
	end

	local left: { Piece } = {}
	for _, piece in cutTriangles[index] or { { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } } do
		for _, side in sides do
			local outside, inside = split(piece, side)
			if #outside > 2 then
				table.insert(left, outside)
			end
			piece = inside
			if #piece < 3 then
				break
			end
		end
	end
	cutTriangles[index] = left
end

local function cut(holes: { Hole }): ()
	local before = cutTriangles
	cutHoles, cutTriangles = holes, {}
	for _, hole in holes do
		local low, high = hole[1], hole[1]
		for _, point in hole do
			low, high = low:Min(point), high:Max(point)
		end
		for z = findLine(zLines.At, low.Y - CROOKED), findLine(zLines.At, high.Y + CROOKED) do
			for x = findLine(xLines.At, low.X - CROOKED), findLine(xLines.At, high.X + CROOKED) do
				local square = ((z - 1) * (count - 1) + x) * 2
				cutTriangle(square - 1, hole)
				cutTriangle(square, hole)
			end
		end
	end

	for index in before do
		if not cutTriangles[index] then
			local triangle = triangles[index]
			for _, mesh in meshes do
				mesh:SetFaceVertices(faces[index], { corners[triangle[1]], corners[triangle[2]], corners[triangle[3]] })
			end
		end
	end
	for index in cutTriangles do
		if not before[index] then
			local corner = corners[triangles[index][1]]
			for _, mesh in meshes do
				mesh:SetFaceVertices(faces[index], { corner, corner, corner })
			end
		end
	end
end

local function drawPieces(): ()
	local used = 0
	for side, mesh in meshes do
		local at: { Vector3 }, from = {}, positions[side]
		for index, pieces in cutTriangles do
			local triangle = triangles[index]
			local a, b, c = from[triangle[1]], from[triangle[2]], from[triangle[3]]
			for _, piece in pieces do
				local first = a * piece[1].X + b * piece[1].Y + c * piece[1].Z
				local last = a * piece[2].X + b * piece[2].Y + c * piece[2].Z
				for i = 3, #piece do
					local corner = a * piece[i].X + b * piece[i].Y + c * piece[i].Z
					table.insert(at, first)
					table.insert(at, last)
					table.insert(at, corner)
					last = corner
				end
			end
		end

		used = math.min(#at, #pieceVertices)
		for i = used + 1, usedVertices do
			at[i] = Vector3.zero
		end
		local all = math.max(used, usedVertices)
		mesh:BatchSetValues(table.move(pieceVertices, 1, all, 1, {}), table.move(at, 1, all, 1, {}))
	end
	usedVertices = used
end

local function isStale(holes: { Hole }): boolean
	if #holes ~= #cutHoles then
		return true
	end
	for i, hole in holes do
		local old = cutHoles[i]
		local middle = #hole // 2 + 1
		if (hole[1] - old[1]).Magnitude > STRAY or (hole[middle] - old[middle]).Magnitude > STRAY then
			return true
		end
	end
	return false
end

-- Where the middle of the sea goes for a camera, in the water like everything else here.
function Surface.GetMiddle(camera: Vector3): Vector3
	return Vector3.new(math.round(camera.X / FAR_STEP), 0, math.round(camera.Z / FAR_STEP)) * FAR_STEP
end

-- Follows the camera and opens up for ships. The water itself only moves on a tick. `depth` is
-- how far the solid layer is below the first sheet.
function Surface.Update(camera: Vector3, state: Vector2, holes: { Hole }, depth: number, isTick: boolean): ()
	solidDepth = depth
	if #meshes == 0 then
		return
	end

	local near = Vector3.new(math.round(camera.X / NEAR_STEP), 0, math.round(camera.Z / NEAR_STEP)) * NEAR_STEP
	local middle = Surface.GetMiddle(camera)
	local isMoved = #xs == 0
		or near.X ~= xLines.Near
		or near.Z ~= zLines.Near
		or middle.X ~= xLines.Far
		or middle.Z ~= zLines.Far
	if isMoved then
		xLines = getLines(camera.X)
		zLines = getLines(camera.Z)
		for z, atZ in zLines.At do
			for x, atX in xLines.At do
				local i = (z - 1) * count + x
				xs[i], zs[i] = atX + getCrooked(atX, atZ, 0.5), atZ + getCrooked(atX, atZ, 9.5)
			end
		end
		phases = Waves.GetPhases(xs, zs)
	end

	local isCut = isMoved or isStale(holes)
	if isCut then
		cut(holes)
	end
	if isMoved or isTick then
		local function getFade(lines: { number }, middle: number, from: number, to: number): { number }
			local fade: { number } = {}
			for i, line in lines do
				fade[i] = 1 - math.clamp((math.abs(line - middle) - from) / (to - from), 0, 1)
			end
			return fade
		end
		local swellX, swellZ =
			getFade(xLines.At, camera.X, SWELL_FROM, SWELL_TO), getFade(zLines.At, camera.Z, SWELL_FROM, SWELL_TO)
		local chopX, chopZ =
			getFade(xLines.At, camera.X, CHOP_FROM, CHOP_TO), getFade(zLines.At, camera.Z, CHOP_FROM, CHOP_TO)
		local swell, chop = Waves.GetHeights(phases, state)
		local i = 0
		for z in zLines.At do
			for x in xLines.At do
				i += 1
				local long, short = swell[i] * swellX[x] * swellZ[z], chop[i] * chopX[x] * chopZ[z]
				positions[1][i] = Vector3.new(xs[i] - middle.X, long, zs[i] - middle.Z)
				positions[2][i] = positions[1][i] + Vector3.yAxis * short
			end
		end
		for side, mesh in meshes do
			mesh:BatchSetValues(corners, positions[side])
		end
	end
	if isCut or isTick then
		drawPieces()
	end
end

-- How high the water that's drawn at a point is.
function Surface.GetHeight(x: number, z: number): number
	if #xs == 0 then
		return 0
	end
	local left, back = findLine(xLines.At, x), findLine(zLines.At, z)
	x -= xLines.Far
	z -= zLines.Far
	for _, square in AROUND do -- As it's crooked, it can also be in one beside it
		local first = ((back + square.Y - 1) * (count - 1) + left + square.X) * 2 - 1
		for i = first, first + 1 do
			local triangle = triangles[i]
			if triangle then
				local a, b, c = positions[1][triangle[1]], positions[1][triangle[2]], positions[1][triangle[3]]
				local bx, bz, cx, cz = b.X - a.X, b.Z - a.Z, c.X - a.X, c.Z - a.Z
				local size = bx * cz - cx * bz
				local u, v = ((x - a.X) * cz - cx * (z - a.Z)) / size, (bx * (z - a.Z) - (x - a.X) * bz) / size
				if u > -0.001 and v > -0.001 and u + v < 1.001 then
					local sheet = a.Y + (b.Y - a.Y) * u + (c.Y - a.Y) * v
					a, b, c = positions[2][triangle[1]], positions[2][triangle[2]], positions[2][triangle[3]]
					return math.max(sheet, a.Y + (b.Y - a.Y) * u + (c.Y - a.Y) * v - solidDepth)
				end
			end
		end
	end
	return 0
end

return Surface
