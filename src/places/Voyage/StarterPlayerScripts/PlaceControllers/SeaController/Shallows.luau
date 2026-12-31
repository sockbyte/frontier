--!strict
--!native
--[[
	The bed rising towards the island, with sand and rocks on it, and how shallow that makes the
	water. It's all worked out from the shoreline and the docks (see SeaService:SetGround), and it's
	where the island is, so it comes closer with the sea in transit and nothing changes as we arrive.

	Bays, lagoons and more islands work too. At docks and on the way there it's always deep enough.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Outline = require(ReplicatedStorage:WaitForChild("Outline"))
local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Underwater = require(ReplicatedStorage:WaitForChild("Underwater"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))

local DEFS = SeaDefs.Shallows
local SQUARE = 8
local TILE = 48 -- How many squares go in a mesh, each way
local INLAND = 12 -- How far it goes on under the land
local END_DEPTH = 76 -- Below the rest of the bed, so it comes out of that
local UNEVEN, UNEVEN_WIDTH = 0.3, 90 -- How much further or less far out it gets deep, and over how far
local DUNES, DUNES_WIDTH = 1.1, 34
local SHIP = Vector2.new(11, 31) -- What a hull takes up from the middle of its dock, to the side and ahead
local DOCK_SLOPE = 9 -- How far from there it's still deeper than elsewhere
local STEEPEST = 0.8 -- Next to the shore, for docks that are close to it
local ROCK_CORNERS: { Vector3 } = {
	Vector3.new(-1, 0, -1),
	Vector3.new(1, 0, -1),
	Vector3.new(1, 0, 1),
	Vector3.new(-1, 0, 1),
}
local WORK_TIME = 0.004 -- Per frame, while it's being made

type Side = { From: Vector2, Along: Vector2, FromOut: Vector2, ToOut: Vector2 }

local Shallows = {}

local depths: { number } = {} -- Row by row along X
local first, columns, rows = Vector2.zero, 0, 0 -- The square that the first one is at, and how many there are
local parts: { BasePart }, places: { CFrame } = {}, {}

local function smooth(from: number, to: number, value: number): number
	local x = math.clamp((value - from) / (to - from), 0, 1)
	return x * x * (3 - 2 * x)
end

local function getSides(lines: { Outline.Line }): { Side }
	local sides: { Side } = {}
	for _, line in lines do
		local points, outward = line.Points, Outline.GetOutward(line)
		for i = 1, if line.IsLoop then #points else #points - 1 do
			local to = i % #points + 1
			table.insert(
				sides,
				{ From = points[i], Along = points[to] - points[i], FromOut = outward[i], ToOut = outward[to] }
			)
		end
	end
	return sides
end

-- How far out from the shore a point is, which is less than nothing on land.
local function getDistance(sides: { Side }, point: Vector2): number
	local closest, isLand = math.huge, false
	for _, side in sides do
		local offset = point - side.From
		local x = math.clamp(offset:Dot(side.Along) / side.Along:Dot(side.Along), 0, 1)
		offset -= side.Along * x
		local distance = offset:Dot(offset)
		if distance < closest then
			closest, isLand = distance, offset:Dot(side.FromOut:Lerp(side.ToOut, x)) < 0
		end
	end
	return math.sqrt(closest) * if isLand then -1 else 1
end

-- How much a point is on the way to a dock, up to 1.
local function getDocking(docks: { CFrame }, point: Vector2): number
	local docking = 0
	for _, dock in docks do
		local place = dock:PointToObjectSpace(Vector3.new(point.X, dock.Y, point.Y))
		local beside = Vector2.new(math.abs(place.X), -place.Z) - SHIP
		docking = math.max(docking, 1 - smooth(0, DOCK_SLOPE, beside:Max(Vector2.zero).Magnitude))
	end
	return docking
end

local function getDepth(distance: number, docking: number, point: Vector2): number
	local uneven = 1 + math.noise(point.X / UNEVEN_WIDTH, point.Y / UNEVEN_WIDTH, 3.1) * 2 * UNEVEN
	local shelf = DEFS.Shore + (DEFS.Dock - DEFS.Shore) * smooth(-DEFS.Reach * 0.4, DEFS.Reach, distance / uneven)
	shelf += math.noise(point.X / DUNES_WIDTH, point.Y / DUNES_WIDTH, 7.7) * DUNES
	shelf += (math.max(shelf, DEFS.Dock) - shelf) * docking
	local depth = shelf + (END_DEPTH - shelf) * smooth(DEFS.Reach, DEFS.Reach + DEFS.Drop, distance / uneven)
	return math.max(math.min(depth, DEFS.Shore + distance * STEEPEST), DEFS.Shore / 2)
end

local function getColor(depth: number, point: Vector2): Color3
	local patch = math.noise(point.X / DUNES_WIDTH, point.Y / DUNES_WIDTH, 1.3) * 0.25
	local sand = DEFS.Sand:Lerp(DEFS.Rock, math.max(patch, 0))
	local bed = SeaDefs.Clear.Bed
	local color = Underwater.Tint(sand, depth):Lerp(bed.Color, smooth(DEFS.Dock, bed.Depth, depth))
	return Underwater.Cover(color, depth)
end

local function addTriangle(mesh: EditableMesh, ids: { number }, tones: { number }): ()
	local a, b, c = mesh:GetPosition(ids[1]), mesh:GetPosition(ids[2]), mesh:GetPosition(ids[3])
	local normal = mesh:AddNormal((b - a):Cross(c - a).Unit)
	local face = mesh:AddTriangle(ids[1], ids[2], ids[3])
	mesh:SetFaceNormals(face, { normal, normal, normal })
	mesh:SetFaceColors(face, tones)
end

-- A block with crooked corners, that's partly in the ground.
local function addRock(mesh: EditableMesh, at: Vector3, size: Vector3, random: Random): ()
	local tone = mesh:AddColor(Underwater.GetColor(DEFS.Rock, -at.Y - size.Y), 1)
	local turn = CFrame.Angles(0, random:NextNumber(0, math.pi), 0)
	local ids: { number } = {}
	for _, side in { -1, 1 } do
		for _, corner in ROCK_CORNERS do
			local narrow = if side > 0 then random:NextNumber(0.45, 0.85) else 1
			local height = Vector3.yAxis * side * (if side > 0 then random:NextNumber(0.6, 1) else 1)
			table.insert(ids, mesh:AddVertex(at + turn * ((corner * narrow + height) * size)))
		end
	end
	local tones = { tone, tone, tone }
	addTriangle(mesh, { ids[5], ids[8], ids[7] }, tones)
	addTriangle(mesh, { ids[5], ids[7], ids[6] }, tones)
	for i = 1, 4 do
		local to = i % 4 + 1
		addTriangle(mesh, { ids[i], ids[i + 4], ids[to + 4] }, tones)
		addTriangle(mesh, { ids[i], ids[to + 4], ids[to] }, tones)
	end
end

-- Makes the squares from a corner on. Returns nil if there aren't any.
local function createTile(left: number, back: number, isUsed: { boolean }, docks: { CFrame }): (MeshPart?, Vector3)
	local mesh, random = AssetService:CreateEditableMesh(), Random.new(left * 1000 + back)
	local middle = (first + Vector2.new(left + TILE / 2 - 1, back + TILE / 2 - 1)) * SQUARE
	local ids: { [number]: number }, tones: { [number]: number } = {}, {}
	local function getCorner(index: number): (number, number)
		if not ids[index] then
			local point = (first + Vector2.new((index - 1) % columns, (index - 1) // columns)) * SQUARE
			local depth = depths[index]
			ids[index] = mesh:AddVertex(Vector3.new(point.X - middle.X, -depth, point.Y - middle.Y))
			tones[index] = mesh:AddColor(getColor(depth, point), 1)
		end
		return ids[index], tones[index]
	end

	for z = back, math.min(back + TILE, rows) - 1 do
		for x = left, math.min(left + TILE, columns) - 1 do
			local a = (z - 1) * columns + x
			local b, c, d = a + 1, a + columns + 1, a + columns
			if not (isUsed[a] or isUsed[b] or isUsed[c] or isUsed[d]) then
				continue
			end
			for _, triangle in if (x + z) % 2 == 0 then { { a, d, c }, { a, c, b } } else { { a, d, b }, { b, d, c } } do
				local corners: { number }, shades: { number } = {}, {}
				for i, index in triangle do
					corners[i], shades[i] = getCorner(index)
				end
				addTriangle(mesh, corners, shades)
			end
			if random:NextNumber() < DEFS.Rocks and isUsed[a] then
				local point = (first + Vector2.new(x - 1, z - 1)) * SQUARE
				local room = depths[a] - (if getDocking(docks, point) > 0 then DEFS.Dock - 1 else 1)
				if room > 0.6 and depths[a] < DEFS.Dock * 2 then
					local size = random:NextNumber(0.8, 1.7)
					for _ = 1, random:NextInteger(1, 3) do
						local offset = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * size * 3
						local height = math.min(size * 2.4, room)
						addRock(
							mesh,
							mesh:GetPosition(ids[a]) + offset,
							Vector3.new(size * 1.7, height, size * 1.3),
							random
						)
						size *= random:NextNumber(0.4, 0.7) -- With smaller ones around it
					end
				end
			end
		end
	end
	if #mesh:GetVertices() == 0 then
		mesh:Destroy()
		return nil, Vector3.zero
	end
	local part = Meshes.CreatePart(Meshes.Finish(mesh, Vector2.one * (TILE + 2) * SQUARE))
	part.Name = "Shallows"
	part.Material = Enum.Material.Sand
	part.DoubleSided = false
	return part, Vector3.new(middle.X, SeaDefs.Level, middle.Y)
end

-- Yields.
function Shallows.Create(lines: { Outline.Line }, docks: { CFrame }, parent: Instance): ()
	local reach = (DEFS.Reach + DEFS.Drop) * (1 + UNEVEN * 2)
	local low, high = Vector2.one * math.huge, -Vector2.one * math.huge
	for _, line in lines do
		for _, point in line.Points do
			low, high = low:Min(point), high:Max(point)
		end
	end
	if low.X > high.X then
		return
	end
	low, high = (low - Vector2.one * reach) / SQUARE, (high + Vector2.one * reach) / SQUARE
	first = low:Floor()
	columns, rows = math.ceil(high.X) - first.X + 1, math.ceil(high.Y) - first.Y + 1

	local sides, isUsed: { boolean }, found: { number } = getSides(lines), {}, {}
	local start = os.clock()
	for z = 0, rows - 1 do
		for x = 0, columns - 1 do
			local point = (first + Vector2.new(x, z)) * SQUARE
			local distance = getDistance(sides, point)
			local depth = getDepth(distance, if distance > 0 then getDocking(docks, point) else 0, point)
			table.insert(found, depth)
			table.insert(isUsed, distance > -INLAND and depth < END_DEPTH)
		end
		if os.clock() - start > WORK_TIME then
			task.wait()
			start = os.clock()
		end
	end
	depths = found

	for back = 1, rows - 1, TILE do
		for left = 1, columns - 1, TILE do
			local part, place = createTile(left, back, isUsed, docks)
			if part then
				part.Position = place
				part.Parent = parent
				table.insert(parts, part)
				table.insert(places, CFrame.new(place))
			end
			task.wait()
		end
	end
end

-- Keeps it where the island is, for how far that seems to be from where it really is.
function Shallows.Move(drift: Vector3): ()
	if #parts > 0 and parts[1].Position ~= places[1].Position - drift then
		local cframes: { CFrame } = {}
		for i, place in places do
			cframes[i] = place - drift
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- How shallow the water is at a point, up to 1, and the same for only what's as shallow as at a shore.
function Shallows.GetShallowness(x: number, z: number): (number, number)
	x = x / SQUARE - first.X
	z = z / SQUARE - first.Y
	if x < 0 or z < 0 or x >= columns - 1 or z >= rows - 1 then
		return 0, 0
	end
	local index, u, v = z // 1 * columns + x // 1 + 1, x % 1, z % 1
	local depth = (depths[index] * (1 - u) + depths[index + 1] * u) * (1 - v)
		+ (depths[index + columns] * (1 - u) + depths[index + columns + 1] * u) * v
	return 1 - smooth(DEFS.Dock * 0.5, DEFS.Fade, depth), 1 - smooth(DEFS.Shore * 2, DEFS.Shore * 4, depth)
end

return Shallows
