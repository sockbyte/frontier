--!strict
--!native
--[[
	The surface of the sea around the camera, which is two meshes with the same holes. One is for
	the see-through sheets, which only have the swell. The other is for the solid layer, which has
	the chop too: its crests come out through the sheets, and that's what makes waves show.

	They're nets of squares that get bigger further out, with crooked corners so that they don't
	look like tiles. Those stay where they are in the water and only go up and down, so the water
	visibly moves past ships. Triangles that a hole touches are hidden, and what's left of them is
	drawn on its own. So are the ones close to the camera, where Clear draws the water instead.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Waves = require(ReplicatedStorage:WaitForChild("Waves"))
local Clear = require(script.Parent:WaitForChild("Clear"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))
local Pieces = require(script.Parent:WaitForChild("Pieces"))
local Shallows = require(script.Parent:WaitForChild("Shallows"))

-- How big the squares are, up to how far from the middle
local NEAR, NEAR_REACH = 8, 128
local MIDDLE, MIDDLE_REACH = 16, 320
local FAR = 48
local CROOKED = 3 -- How far off corners can be
local NEAR_STEP = 32 -- How far the camera goes before the small squares follow. This way no triangles turn around.
local BLEND_FROM, BLEND_TO = 68, 104 -- Where small squares turn into bigger ones, which is before they become those
local FAR_STEP = 192 -- And the rest
local SWELL_FROM, SWELL_TO = 240, 570 -- It ends in between, as the water further out is flat
local CHOP_FROM, CHOP_TO = 200, 320 -- Where the squares get too big for it
local CLEAR_REACH = SeaDefs.Clear.Reach
local MAX_EDGE = 48 -- How far beyond that it's drawn at most
local RING = 3 -- How precisely that's sorted by distance
local SURE_REACH, SURE_ANGLE = 24, math.cos(math.rad(74)) -- What's further than both from where the camera looks isn't drawn
local TILE = 8 -- How many lines of the net move together, as what can't be seen doesn't
local RARE = 200 -- Tiles further away than that only move half as often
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
local LIFT = Clear.Lift
local RISE = 4 -- How much sooner the water is as high as the first sheet than it could be clear, coming closer
local TONES = 64 -- Between deep and shallow water
local STRAY = 0.05 -- How far holes can be off

-- Convex, and goes round so that what's dry is on the right
export type Hole = { Vector2 }
type Lines = { At: { number }, Near: number, Far: number, First: number } -- First is the first small square
type Run = { Old: number, New: number, Count: number }
type Tile = {
	Corners: { number },
	Vertices: { number },
	Rows: { number }, -- The first corner of each
	Middle: Vector3, -- Also from the middle of the meshes
	Reach: number,
	IsSeen: boolean,
}

local Surface = {}

Surface.Size = 2 * 672

local meshes: { EditableMesh } = {} -- For the sheets, and for the solid layer
local corners: { number } = {} -- The net's vertices, row by row along X
local shades: { number } = {} -- And their colors
local triangles: { number } = {} -- The net's corners, three for each triangle, by square
local faces: { number } = {}
local pieceVertices: { number }, pieceShades: { number } = {}, {}

local xLines: Lines = { At = {}, Near = math.huge, Far = 0, First = 0 } -- Nowhere yet
local zLines: Lines = { At = {}, Near = math.huge, Far = 0, First = 0 }
local count = 0 -- Lines in each direction
local xs: { number }, zs: { number } = {}, {} -- Where each corner is in the water
local places: { Vector3 } = {} -- The same from the middle of the meshes
local phases: Waves.Phases = { Swell = { Sin = {}, Cos = {} }, Chop = { Sin = {}, Cos = {} } }
local tiles: { Tile } = {}
local positions: { { Vector3 } } = { {}, {} } -- And how high they are too, for each of the meshes
local solidDepth = 0
local depths: { number } = {} -- How shallow it really is at each corner, up to 1
local shores: { number } = {} -- The same for only what's next to land
local shallows: { number } = {} -- And how shallow it looks
local isShallow, isColored = true, false -- Whether it is anywhere, and whether the colors are up to date

local colors: { { Color3 } } = { {}, {} } -- For each of the meshes, by how shallow it is
for step = 0, TONES do
	colors[1][step + 1] = SeaDefs.Layers[1].Color:Lerp(SeaDefs.Shallows.Sheets, step / TONES)
	colors[2][step + 1] = SeaDefs.Layers[#SeaDefs.Layers].Color:Lerp(SeaDefs.Shallows.Solid, step / TONES)
end

local cutHoles: { Hole } = {}
local cutTriangles: { [number]: { Pieces.Piece } } = {} -- What's left of them
local tick = 0 -- How many there were
local clearCorners: { Vector3 }, clearTicks: { number } = {}, {} -- Where Clear draws it, and when it last did
local clarities: { number }, distances: { number } = {}, {} -- At each corner, just like these
local entries: { number } = {} -- How far away you'd look through the first sheet to see it
local isSeen: { boolean } = {}
local clearness: { Vector3 } = {} -- How well you can see into each triangle
local clearTriangles: { number } = {} -- The ones you can
local clearOrder: { number } = {} -- Those and the ones around them, from the closest on
local looseOrder: { number } = {} -- The ones that a hole touched since the last tick
local states: { number } = {} -- Whether each triangle is in neither (0), the first one (1) or both (2)
local hiddenTriangles: { number }, isHidden: { boolean } = {}, {}
local usedVertices = 0
local version = 0 -- Of the waves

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
	return { At = lines, Near = near, Far = far, First = table.find(lines, near - NEAR_REACH) :: number }
end

-- Where a corner of the net really is, which is always the same for a place in the water. The ones
-- that only small squares have are halfway between the others (see blend).
local function getPlace(x: number, z: number): (number, number)
	local aside, ahead = x % MIDDLE, z % MIDDLE
	if aside ~= 0 or ahead ~= 0 then
		if aside ~= 0 then
			ahead = 0
		end
		local fromX, fromZ = getPlace(x - aside, z - ahead)
		local toX, toZ = getPlace(x + aside, z + ahead)
		return (fromX + toX) / 2, (fromZ + toZ) / 2
	end
	return x + math.clamp(math.noise(x * 0.57, z * 0.57, 0.5) * 2, -1, 1) * CROOKED,
		z + math.clamp(math.noise(x * 0.57, z * 0.57, 9.5) * 2, -1, 1) * CROOKED
end

-- Where lines that are still there were before.
local function getRuns(before: Lines, after: Lines): { Run }
	local runs: { Run } = {}
	local last: Run? = nil
	for i, at in after.At do
		local old = table.find(before.At, at)
		if not old then
			last = nil
		elseif last and old - last.Old == i - last.New then
			last.Count += 1
		else
			last = { Old = old, New = i, Count = 1 }
			table.insert(runs, last :: Run)
		end
	end
	return runs
end

-- Puts the net around the camera. What was already there keeps what's known about it, as working
-- that out for every corner takes long enough to notice.
local function moveNet(camera: Vector3): ()
	local across, along = xLines, zLines
	xLines, zLines = getLines(camera.X), getLines(camera.Z)

	local lists: { { any } } =
		{ xs, zs, depths, shores, phases.Swell.Sin, phases.Swell.Cos, phases.Chop.Sin, phases.Chop.Cos }
	local xRuns, zRuns = getRuns(across, xLines), getRuns(along, zLines)
	local isOldX: { [number]: boolean }, isOldZ: { [number]: boolean } = {}, {}
	for _, run in xRuns do
		for i = run.New, run.New + run.Count - 1 do
			isOldX[i] = true
		end
	end
	for n, list in lists do
		local new = table.create(count * count, list[1])
		for _, zRun in zRuns do
			for row = 0, zRun.Count - 1 do
				local from, to = (zRun.Old + row - 1) * count, (zRun.New + row - 1) * count
				for _, run in xRuns do
					table.move(list, from + run.Old, from + run.Old + run.Count - 1, to + run.New, new)
				end
			end
		end
		lists[n] = new
	end
	for _, zRun in zRuns do
		for i = zRun.New, zRun.New + zRun.Count - 1 do
			isOldZ[i] = true
		end
	end
	xs, zs, depths, shores = lists[1], lists[2], lists[3], lists[4]
	phases = { Swell = { Sin = lists[5], Cos = lists[6] }, Chop = { Sin = lists[7], Cos = lists[8] } }

	local fresh: { number }, freshX: { number }, freshZ: { number } = {}, {}, {}
	for z, atZ in zLines.At do
		for x, atX in xLines.At do
			if not (isOldX[x] and isOldZ[z]) then
				local i = (z - 1) * count + x
				xs[i], zs[i] = getPlace(atX, atZ)
				depths[i], shores[i] = Shallows.GetShallowness(xs[i], zs[i])
				table.insert(fresh, i)
				table.insert(freshX, xs[i])
				table.insert(freshZ, zs[i])
			end
		end
	end
	local new = Waves.GetPhases(freshX, freshZ)
	for n, i in fresh do
		phases.Swell.Sin[i], phases.Swell.Cos[i] = new.Swell.Sin[n], new.Swell.Cos[n]
		phases.Chop.Sin[i], phases.Chop.Cos[i] = new.Chop.Sin[n], new.Chop.Cos[n]
	end

	local farX, farZ, edge = xLines.Far, zLines.Far, Surface.Size / 2
	for i, x in xs do
		places[i] = Vector3.new(x - farX, 0, zs[i] - farZ)
	end
	for line = 1, count do -- It's straight along the edge, so that nothing shows between it and the flat sea
		local back, front, left, right = line, (count - 1) * count + line, (line - 1) * count + 1, line * count
		places[back] = Vector3.new(places[back].X, 0, -edge)
		places[front] = Vector3.new(places[front].X, 0, edge)
		places[left] = Vector3.new(-edge, 0, places[left].Z)
		places[right] = Vector3.new(edge, 0, places[right].Z)
	end
end

-- The last line before a point.
local function findLine(all: Lines, at: number): number
	local lines = all.At
	local offset = at - all.Near + NEAR_REACH
	if offset >= 0 and offset < NEAR_REACH * 2 then
		return all.First + offset // NEAR
	end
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
	local function addTriangle(ids: { number }, tones: { number }): number
		local face = new:AddTriangle(ids[1], ids[2], ids[3])
		new:SetFaceNormals(face, { up, up, up }) -- All in one tone
		new:SetFaceColors(face, tones)
		return face
	end

	for i = 1, count * count do
		corners[i] = new:AddVertex(Vector3.new((i - 1) % count, 0, (i - 1) // count))
		shades[i] = new:AddColor(Color3.new(), 1)
		clearCorners[i], clearTicks[i] = Vector3.zero, 0
		clarities[i], distances[i], entries[i], isSeen[i], shallows[i] = 0, 0, 0, false, 0
	end
	for back = 1, count, TILE do
		for left = 1, count, TILE do
			local tile: Tile =
				{ Corners = {}, Vertices = {}, Rows = {}, Middle = Vector3.zero, Reach = 0, IsSeen = false }
			for z = back, math.min(back + TILE - 1, count) do
				table.insert(tile.Rows, (z - 1) * count + left)
				for x = left, math.min(left + TILE - 1, count) do
					table.insert(tile.Corners, (z - 1) * count + x)
					table.insert(tile.Vertices, corners[(z - 1) * count + x])
				end
			end
			table.insert(tiles, tile)
		end
	end
	for z = 1, count - 1 do
		for x = 1, count - 1 do
			local a = (z - 1) * count + x
			local b, c, d = a + 1, a + count + 1, a + count
			for _, triangle in if (x + z) % 2 == 0 then { { a, d, c }, { a, c, b } } else { { a, d, b }, { b, d, c } } do
				local ids: { number }, tones: { number } = {}, {}
				for i, corner in triangle do
					table.insert(triangles, corner)
					ids[i], tones[i] = corners[corner], shades[corner]
				end
				table.insert(faces, addTriangle(ids, tones))
				table.insert(clearness, Vector3.zero)
				table.insert(states, 0)
				table.insert(isHidden, false)
			end
		end
	end
	for _ = 1, MAX_PIECES do
		local ids: { number }, tones: { number } = {}, {}
		for i = 1, 3 do -- They can't start out as nothing
			ids[i] = new:AddVertex(Vector3.new(i % 2, 0, i // 2) * 0.01)
			tones[i] = new:AddColor(Color3.new(), 1)
			table.insert(pieceVertices, ids[i])
			table.insert(pieceShades, tones[i])
		end
		addTriangle(ids, tones)
	end
	usedVertices = #pieceVertices

	local sheets = Meshes.Finish(new, Vector2.one * Surface.Size)
	local solid = AssetService:CreateEditableMeshAsync(Content.fromObject(sheets), { FixedSize = true })
	meshes = { sheets, solid }
	return sheets, solid
end

local function getCorners(index: number): (number, number, number)
	return triangles[index * 3 - 2], triangles[index * 3 - 1], triangles[index * 3]
end

-- Takes a hole out of a triangle.
local function cutTriangle(index: number, hole: Hole): ()
	local a, b, c = getCorners(index)
	local x, z = Vector3.new(xs[a], xs[b], xs[c]), Vector3.new(zs[a], zs[b], zs[c])
	local sides: { Vector3 } = {}
	local from = hole[#hole]
	for _, to in hole do
		local out = to - from
		local side = x * out.Y - z * out.X + Vector3.one * (from.Y * out.X - from.X * out.Y)
		if side:Min(Vector3.zero) == Vector3.zero then
			return -- It doesn't touch
		elseif side:Max(Vector3.zero) ~= Vector3.zero then
			table.insert(sides, side)
		end
		from = to
	end

	local left: { Pieces.Piece } = {}
	for _, piece in cutTriangles[index] or Pieces.Whole do
		for _, side in sides do
			local outside: Pieces.Piece, inside: Pieces.Piece = {}, {}
			Pieces.Split(piece, #piece, side, outside, inside)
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
	cutHoles, cutTriangles = holes, {}
	for _, hole in holes do
		local low, high = hole[1], hole[1]
		for _, point in hole do
			low, high = low:Min(point), high:Max(point)
		end
		for z = findLine(zLines, low.Y - CROOKED), findLine(zLines, high.Y + CROOKED) do
			for x = findLine(xLines, low.X - CROOKED), findLine(xLines, high.X + CROOKED) do
				local square = ((z - 1) * (count - 1) + x) * 2
				cutTriangle(square - 1, hole)
				cutTriangle(square, hole)
			end
		end
	end
end

-- Finds what's close to the camera. That's also what you can't see into anymore but do see through
-- where the sheets are missing. `eye` is where the camera is from the middle.
local function findClear(camera: Vector3, eye: Vector3, look: Vector3): ()
	for _, index in clearTriangles do
		clearness[index] = Vector3.zero
	end
	for _, index in clearOrder do
		states[index] = 0
	end
	clearTriangles, clearOrder = {}, {}
	local reach = CLEAR_REACH + MAX_EDGE
	if camera.Y > reach then
		return
	end

	local left, right = findLine(xLines, camera.X - reach), findLine(xLines, camera.X + reach)
	local back, front = findLine(zLines, camera.Z - reach), findLine(zLines, camera.Z + reach)
	local swells, solids = positions[1], positions[2]
	for z = back, front + 1 do
		for i = (z - 1) * count + left, (z - 1) * count + right + 1 do
			local swell, solid = swells[i], solids[i].Y - solidDepth
			local offset = swell - eye
			local distance, above = offset.Magnitude, -offset.Y
			local clarity, rise, entry = 0, shores[i], 0 -- Land comes up higher than the solid layer
			if distance < CLEAR_REACH then
				local fade
				clarity, fade = Clear.GetClarity(distance, above)
				rise = math.max(rise, math.min(fade * RISE, 1)) -- However clear it is, or it'd be below whoever swims in it
			else
				entry = distance * math.min(math.max(above, 0) / math.max(eye.Y - solid, 0.01), 1)
			end
			distances[i], clarities[i], entries[i] = distance, clarity, entry
			clearCorners[i] = Vector3.new(swell.X, solid + math.max(swell.Y - solid, 0) * rise + LIFT, swell.Z)
			clearTicks[i] = tick
			isSeen[i] = distance < SURE_REACH or look:Dot(offset) > distance * SURE_ANGLE
		end
	end

	local open = 0 -- How far sheets are missing
	local seen: { number }, rings: { number } = {}, {}
	for z = back, front do
		local first = (z - 1) * (count - 1)
		for index = (first + left) * 2 - 1, (first + right) * 2 do
			local a, b, c = getCorners(index)
			local clear = Vector3.new(clarities[a], clarities[b], clarities[c])
			if clear ~= Vector3.zero then
				clearness[index] = clear
				table.insert(clearTriangles, index)
				open = math.max(open, distances[a], distances[b], distances[c])
			end
			if isSeen[a] or isSeen[b] or isSeen[c] then
				table.insert(seen, index)
				table.insert(rings, (distances[a] + distances[b] + distances[c]) / 3 // RING + 1)
			end
		end
	end

	-- Sorted by counting how many are in each ring
	local starts = table.create(math.ceil((reach + FAR * 2) / RING) + 1, 0)
	local found = 0
	for i, index in seen do
		local a, b, c = getCorners(index)
		if math.min(entries[a], entries[b], entries[c]) < open then
			starts[rings[i] + 1] += 1
			found += 1
		else
			rings[i] = 0
		end
	end
	for ring = 2, #starts do
		starts[ring] += starts[ring - 1]
	end
	clearOrder = table.create(found, 0)
	for i, index in seen do
		local ring = rings[i]
		if ring > 0 then
			starts[ring] += 1
			clearOrder[starts[ring]] = index
			states[index] = 1
		end
	end
end

-- Hides the triangles that are drawn some other way, and shows the ones that no longer are.
local function hideTriangles(): ()
	local before, isKept: { [number]: boolean } = hiddenTriangles, {}
	hiddenTriangles = {}
	local function hide(index: number): ()
		if isKept[index] then
			return
		end
		isKept[index] = true
		table.insert(hiddenTriangles, index)
		if not isHidden[index] then
			isHidden[index] = true
			local corner = corners[triangles[index * 3]]
			for _, mesh in meshes do
				mesh:SetFaceVertices(faces[index], { corner, corner, corner })
			end
		end
	end
	for index in cutTriangles do
		hide(index)
	end
	for _, index in clearTriangles do
		hide(index)
	end
	for _, index in before do
		if not isKept[index] then
			isHidden[index] = false
			local a, b, c = getCorners(index)
			for _, mesh in meshes do
				mesh:SetFaceVertices(faces[index], { corners[a], corners[b], corners[c] })
			end
		end
	end
end

local function addClear(pool: Clear.Pool, index: number, spread: number): ()
	local swell, solid = positions[1], positions[2]
	local a, b, c = getCorners(index)
	Clear.Add(
		pool,
		index,
		clearCorners[a],
		clearCorners[b],
		clearCorners[c],
		Vector3.new(solid[a].Y - swell[a].Y, solid[b].Y - swell[b].Y, solid[c].Y - swell[c].Y)
			- Vector3.one * solidDepth,
		clearness[index],
		Vector3.new(shallows[a], shallows[b], shallows[c]),
		spread,
		cutTriangles[index] or Pieces.Whole
	)
end

-- Holes move past the water in between ticks too, and then only what's around them is drawn again.
local function drawClear(spread: number, isTick: boolean): ()
	local isNew = isTick
	for index in cutTriangles do
		if states[index] == 1 then
			states[index] = 2
			isNew = true
			if not isTick then
				Clear.Hide(index)
			end
		end
	end
	if isNew then
		looseOrder = {}
		for _, index in clearOrder do
			if states[index] == 2 then
				table.insert(looseOrder, index)
			elseif isTick then
				addClear(Clear.Still, index, spread)
			end
		end
	end
	for _, index in looseOrder do
		addClear(Clear.Loose, index, spread)
	end
	if isTick then
		Clear.Show(Clear.Still)
	end
	Clear.Show(Clear.Loose)
end

local function getTone(side: number, shallowness: number): Color3
	return colors[side][shallowness * TONES // 1 + 1]
end

local function drawPieces(): ()
	local used = 0
	for side, mesh in meshes do
		local at: { Vector3 }, tones: { Color3 }, from = {}, {}, positions[side]
		for index, pieces in cutTriangles do
			if clearness[index] ~= Vector3.zero then
				continue
			end
			local i, j, k = getCorners(index)
			local a, b, c = from[i], from[j], from[k]
			local shallow = Vector3.new(shallows[i], shallows[j], shallows[k])
			for _, piece in pieces do
				local first, last = piece[1], piece[2]
				for _, corner in table.move(piece, 3, #piece, 1, {}) do
					table.insert(at, a * first.X + b * first.Y + c * first.Z)
					table.insert(at, a * last.X + b * last.Y + c * last.Z)
					table.insert(at, a * corner.X + b * corner.Y + c * corner.Z)
					if isShallow then
						table.insert(tones, getTone(side, shallow:Dot(first)))
						table.insert(tones, getTone(side, shallow:Dot(last)))
						table.insert(tones, getTone(side, shallow:Dot(corner)))
					end
					last = corner
				end
			end
		end

		used = math.min(#at, #pieceVertices)
		for spare = used + 1, usedVertices do
			at[spare] = Vector3.zero
		end
		local all = math.max(used, usedVertices)
		if all > 0 then
			mesh:BatchSetValues(table.move(pieceVertices, 1, all, 1, {}), table.move(at, 1, all, 1, {}))
		end
		if used > 0 and isShallow then
			mesh:BatchSetValues(table.move(pieceShades, 1, used, 1, {}), table.move(tones, 1, used, 1, {}))
		end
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

-- How much is left of something that's this far off from the camera.
local function getFade(offset: Vector3, from: number, to: number): number
	return math.clamp((to - offset.X) / (to - from), 0, 1) * math.clamp((to - offset.Z) / (to - from), 0, 1)
end

-- Makes small squares as flat as bigger ones the further away they are, so that nothing changes at
-- once where they become those. The lines that only they have go halfway between the others.
local function blend(eye: Vector3): ()
	local swells, solids = positions[1], positions[2]
	for axis, lines in { xLines, zLines } do
		local others = if axis == 1 then zLines else xLines
		local step, side = if axis == 1 then 1 else count, if axis == 1 then count else 1
		local at = if axis == 1 then eye.X + xLines.Far else eye.Z + zLines.Far
		local middle = if axis == 1 then eye.Z + zLines.Far else eye.X + xLines.Far
		local from, to = findLine(others, middle - CHOP_FROM), findLine(others, middle + CHOP_FROM)
		for line = lines.First + 1, lines.First + NEAR_REACH * 2 // NEAR - 1, 2 do
			local x = math.clamp((math.abs(lines.At[line] - at) - BLEND_FROM) / (BLEND_TO - BLEND_FROM), 0, 1)
			if x == 0 then
				continue
			end
			local first = (line - 1) * step + 1
			for i = first + (from - 1) * side, first + (to - 1) * side, side do
				swells[i] = swells[i] * (1 - x) + (swells[i - step] + swells[i + step]) * (x / 2)
				solids[i] = solids[i] * (1 - x) + (solids[i - step] + solids[i + step]) * (x / 2)
			end
		end
	end
end

-- Moves the water that's in view. `eye` is where the camera is from the middle.
local function move(eye: Vector3, look: Vector3, state: Vector2, isAll: boolean): ()
	local points: { number }, vertices: { number }, nearCount = {}, {}, 0
	local moved: { Tile } = {}
	for _, isNear in { true, false } do
		for i, tile in tiles do
			local offset = tile.Middle - eye
			local distance = offset.Magnitude
			if (distance + tile.Reach < CHOP_FROM) ~= isNear then
				continue
			end
			local isInView = distance - tile.Reach < SURE_REACH
				or look:Dot(offset) + tile.Reach * 1.3 > distance * SURE_ANGLE
			local isDue = distance - tile.Reach < RARE or (tick + i) % 2 == 0 or not tile.IsSeen
			if isAll or isInView and isDue then
				table.move(tile.Corners, 1, #tile.Corners, #points + 1, points)
				table.move(tile.Vertices, 1, #tile.Vertices, #vertices + 1, vertices)
				table.insert(moved, tile)
			end
			tile.IsSeen = isInView
		end
		if isNear then
			nearCount = #points
		end
	end

	local swell, chop = Waves.GetHeights(phases, state, points)
	local swells, solids, up = positions[1], positions[2], Vector3.yAxis
	for i, corner in points do
		local at, long, short = places[corner], swell[i], chop[i]
		if i > nearCount then
			local offset = (at - eye):Abs()
			long *= getFade(offset, SWELL_FROM, SWELL_TO)
			short *= getFade(offset, CHOP_FROM, CHOP_TO)
		end
		local low = at + up * long
		swells[corner], solids[corner] = low, low + up * short
	end
	blend(eye)

	local lows: { Vector3 }, highs: { Vector3 } = {}, {}
	for _, tile in moved do
		local width = #tile.Corners // #tile.Rows
		for _, first in tile.Rows do
			local to = #lows + 1
			table.move(swells, first, first + width - 1, to, lows)
			table.move(solids, first, first + width - 1, to, highs)
		end
	end
	meshes[1]:BatchSetValues(vertices, lows)
	meshes[2]:BatchSetValues(vertices, highs)
end

-- Colors the sea by how shallow it is, except for its edge as what's further out isn't either.
local function color(eye: Vector3): ()
	isColored = true
	local wasShallow = isShallow
	isShallow = false
	for i, shallowness in depths do
		if shallowness > 0 then
			shallowness *= getFade((places[i] - eye):Abs(), SWELL_FROM, SWELL_TO)
			isShallow = true
		end
		shallows[i] = shallowness
	end
	if isShallow or wasShallow then
		for side, mesh in meshes do
			local tones: { Color3 } = {}
			for i, shallowness in shallows do
				tones[i] = getTone(side, shallowness)
			end
			mesh:BatchSetValues(shades, tones)
			mesh:BatchSetValues(pieceShades, table.create(#pieceShades, getTone(side, 0)))
		end
	end
end

-- For when it's no longer as shallow as it was.
function Surface.Recolor(): ()
	for i, x in xs do
		depths[i], shores[i] = Shallows.GetShallowness(x, zs[i])
	end
	isColored = false
end

-- Where the middle of the sea goes for a camera, in the water like everything else here.
function Surface.GetMiddle(camera: Vector3): Vector3
	return Vector3.new(math.round(camera.X / FAR_STEP), 0, math.round(camera.Z / FAR_STEP)) * FAR_STEP
end

-- Follows the camera and opens up for ships. The water itself only moves on a tick. `spread` is
-- how far the layers are apart.
function Surface.Update(
	camera: Vector3,
	look: Vector3,
	state: Vector2,
	holes: { Hole },
	spread: number,
	isTick: boolean
): ()
	solidDepth = SeaDefs.Layers[#SeaDefs.Layers].Depth * spread
	if #meshes == 0 then
		return
	end

	local near = Vector3.new(math.round(camera.X / NEAR_STEP), 0, math.round(camera.Z / NEAR_STEP)) * NEAR_STEP
	local middle = Surface.GetMiddle(camera)
	local isMoved = near.X ~= xLines.Near or near.Z ~= zLines.Near or middle.X ~= xLines.Far or middle.Z ~= zLines.Far
	if isMoved then
		moveNet(camera)
		for _, tile in tiles do
			local low, high = places[tile.Corners[1]], places[tile.Corners[#tile.Corners]]
			tile.Middle, tile.Reach = (low + high) / 2, (high - low).Magnitude / 2 + CROOKED * 2
		end
		isColored = false
	end
	if not isColored then
		color(camera - middle)
	end
	if version ~= Waves.Version then
		version, phases = Waves.Version, Waves.GetPhases(xs, zs)
	end

	local isCut = isMoved or isStale(holes)
	if isCut then
		cut(holes)
	end
	if isMoved or isTick then
		move(camera - middle, look, state, isMoved)
		tick += 1
		camera -= Vector3.yAxis * SeaDefs.Level
		findClear(camera, camera - middle, look)
	end
	if isCut or isTick then
		hideTriangles()
		drawPieces()
		drawClear(spread, isMoved or isTick)
	end
end

-- How high the solid layer is drawn at a corner, or what's drawn instead of it.
local function getTop(corner: number): number
	return if clearTicks[corner] == tick then clearCorners[corner].Y - LIFT else positions[2][corner].Y - solidDepth
end

-- How high the water that's drawn at a point is.
function Surface.GetHeight(x: number, z: number): number
	if #xs == 0 then
		return 0
	end
	local left, back = findLine(xLines, x), findLine(zLines, z)
	x -= xLines.Far
	z -= zLines.Far
	for _, square in AROUND do -- As it's crooked, it can also be in one beside it
		local first = ((back + square.Y - 1) * (count - 1) + left + square.X) * 2 - 1
		for index = first, first + 1 do
			if faces[index] then
				local i, j, k = getCorners(index)
				local a, b, c = positions[1][i], positions[1][j], positions[1][k]
				local bx, bz, cx, cz = b.X - a.X, b.Z - a.Z, c.X - a.X, c.Z - a.Z
				local size = bx * cz - cx * bz
				local u, v = ((x - a.X) * cz - cx * (z - a.Z)) / size, (bx * (z - a.Z) - (x - a.X) * bz) / size
				if u > -0.001 and v > -0.001 and u + v < 1.001 then
					local sheet = a.Y + (b.Y - a.Y) * u + (c.Y - a.Y) * v
					return math.max(sheet, getTop(i) * (1 - u - v) + getTop(j) * u + getTop(k) * v)
				end
			end
		end
	end
	return 0
end

return Surface
