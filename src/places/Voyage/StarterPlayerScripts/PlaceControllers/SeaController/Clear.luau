--!strict
--!native
--[[
	The water around the camera, which you can see into. It gets as solid as the rest further out.

	See-through layers can't hide each other, so it's a single one that's colored like the solid
	layer with its sheets on top. It's cut along the lines where that comes out through each of
	them, so it looks just like them where it ends. Closer by it's lifted to the first sheet,
	so that everything in the water is below it.

	Below it is one more see-through layer, over an uneven solid bed that comes out through it.
	See-through parts are drawn from the one with the furthest middle on, and what's in a mesh
	from its last triangle on.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Underwater = require(ReplicatedStorage:WaitForChild("Underwater"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))
local Pieces = require(script.Parent:WaitForChild("Pieces"))

local DEFS = SeaDefs.Clear
local SHALLOW_CLEAREST = SeaDefs.Shallows.Clearest
local STILL, LOOSE = 3700, 1800 -- How many triangles there can be
local LIFT = 0.05 -- Above the solid layer, so it doesn't flicker where both are drawn

local BED_SQUARE = 42 -- How big the squares of the solid layer below are
local BED_LINES = 21 -- And how many there are
local BED_EDGE = 3 -- How deep it is at the edge, which goes up so that nothing shows past it
local BED_WIDTH = 95 -- Of what's uneven in it
local BED_STEP = 2 * BED_SQUARE -- How far the camera goes before it follows. This way no triangles turn around.

local Clear = {}

Clear.Height = 6 -- Where the middle of its mesh is, so that it's drawn after the sheets
Clear.Lift = LIFT - Clear.Height -- What to add to how high it is there
local TONES = 32 -- Between deep and shallow water

local sheets = table.clone(SeaDefs.Layers)
local solid = table.remove(sheets) :: any

local depths: { number } = {} -- Of the sheets
for i, sheet in sheets do
	depths[i] = sheet.Depth
end
local colors: { { Color3 } } = {} -- By how many sheets are over the solid layer, and how shallow it is

-- Where some of the triangles go. Everything is counted in corners, and each triangle has its own.
export type Pool = {
	Size: number,
	Used: number, -- By what's drawn
	Count: number, -- And by what's added for the next time
	Mesh: EditableMesh,
	AllVertices: { number },
	AllShades: { number },
	Vertices: { number }, -- As many as were drawn last, like the rest of these
	Positions: { Vector3 },
	Shades: { number },
	Tones: { Color3 },
	Alphas: { number },
	Slots: { [number]: Vector2 },
}

local function createPool(triangles: number): Pool
	return {
		Size = triangles * 3,
		Used = 0,
		Count = 0,
		Mesh = nil :: any,
		AllVertices = {},
		AllShades = {},
		Vertices = {},
		Positions = {},
		Shades = {},
		Tones = {},
		Alphas = {},
		Slots = {},
	}
end

-- They're separate meshes, as changing anything in one is slower the bigger it is
Clear.Still = createPool(STILL)
Clear.Loose = createPool(LOOSE) -- For what changes in between ticks

local bed: EditableMesh = nil :: any
local bedVertices: { number } = {}
local bedMiddle = Vector3.one -- Nowhere yet

for count = 0, #sheets do
	colors[count + 1] = {}
	for step = 0, TONES do
		local color = solid.Color:Lerp(SeaDefs.Shallows.Solid, step / TONES)
		for i = count, 1, -1 do
			color = Underwater.Blend(
				sheets[i].Color:Lerp(SeaDefs.Shallows.Sheets, step / TONES),
				color,
				sheets[i].Transparency
			)
		end
		colors[count + 1][step + 1] = color
	end
end

local function createBed(): MeshPart
	local new = AssetService:CreateEditableMesh()
	local up = new:AddNormal(Vector3.yAxis)
	for i = 0, BED_LINES * BED_LINES - 1 do
		table.insert(bedVertices, new:AddVertex(Vector3.new(i % BED_LINES, 0, i // BED_LINES)))
	end
	for z = 0, BED_LINES - 2 do
		for x = 1, BED_LINES - 1 do
			local a = z * BED_LINES + x
			local b, c, d = a + 1, a + BED_LINES + 1, a + BED_LINES
			for _, triangle in if (x + z) % 2 == 0 then { { a, d, c }, { a, c, b } } else { { a, d, b }, { b, d, c } } do
				local face =
					new:AddTriangle(bedVertices[triangle[1]], bedVertices[triangle[2]], bedVertices[triangle[3]])
				new:SetFaceNormals(face, { up, up, up })
			end
		end
	end
	bed = Meshes.Finish(new, Vector2.one * BED_LINES * BED_SQUARE)
	local part = Meshes.CreatePart(bed)
	part.Name = "Bed"
	part.Color = Underwater.Cover(DEFS.Bed.Color, DEFS.Bed.Depth)
	return part
end

local function createWater(pool: Pool, size: number): MeshPart
	local part
	part, pool.Mesh, pool.AllVertices, pool.AllShades = Meshes.CreateSoft(pool.Size, size)
	part.Name = "Clear"
	return part
end

-- Returns both parts of the water itself, for the middle of a sea that's this big, and its bed,
-- which goes wherever Clear.MoveBed says. Yields.
function Clear.Load(size: number): (MeshPart, MeshPart, MeshPart)
	return createWater(Clear.Still, size), createWater(Clear.Loose, size), createBed()
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- How well you can see in the water at a distance from the camera, up to 1.
function Clear.GetFade(distance: number): number
	return smooth((DEFS.Reach - distance) / (DEFS.Reach - DEFS.From))
end

-- The same from above it. `height` is how far the camera is above it: the flatter you look at water,
-- the more it only mirrors the sky. From close to it that's all it does, or you'd see through it
-- right in front of you. Also returns what GetFade does.
function Clear.GetClarity(distance: number, height: number): (number, number)
	local steepness, fade = math.clamp(height / math.max(distance, 0.01), 0, 1), Clear.GetFade(distance)
	local clarity = fade * smooth((height - DEFS.Low) / (DEFS.High - DEFS.Low)) * (1 - (1 - steepness) ^ DEFS.Mirror)
	return clarity, fade
end

local spares: { Pieces.Piece } = { {}, {}, {} } -- For what Clear.Add splits

local function addPiece(
	pool: Pool,
	piece: Pieces.Piece,
	size: number,
	sheetCount: number,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	clarity: Vector3,
	shallow: Vector3
): ()
	local positions, tones, alphas, count = pool.Positions, pool.Tones, pool.Alphas, pool.Count
	local choices, clearest = colors[sheetCount + 1], DEFS.Clearest[sheetCount + 1]
	local first, last = Vector3.zero, Vector3.zero
	local firstAlpha, lastAlpha, firstTone, lastTone = 0, 0, choices[1], choices[1]
	for i = 1, size do
		local corner = piece[i]
		local at = a * corner.X + b * corner.Y + c * corner.Z
		local shallowness = shallow:Dot(corner)
		local alpha = 1 - clarity:Dot(corner) * (clearest + (SHALLOW_CLEAREST - clearest) * shallowness)
		local tone = choices[shallowness * TONES // 1 + 1]
		if i == 1 then
			first, firstAlpha, firstTone = at, alpha, tone
		elseif i > 2 then
			positions[count + 1], positions[count + 2], positions[count + 3] = first, last, at
			tones[count + 1], tones[count + 2], tones[count + 3] = firstTone, lastTone, tone
			alphas[count + 1], alphas[count + 2], alphas[count + 3] = firstAlpha, lastAlpha, alpha
			count += 3
		end
		last, lastAlpha, lastTone = at, alpha, tone
	end
	pool.Count = count
end

-- The same for a whole triangle. Most are, so it's worth being faster.
local function addWhole(
	pool: Pool,
	sheetCount: number,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	clarity: Vector3,
	shallow: Vector3
): ()
	local positions, tones, alphas, count = pool.Positions, pool.Tones, pool.Alphas, pool.Count
	local choices, clearest = colors[sheetCount + 1], DEFS.Clearest[sheetCount + 1]
	positions[count + 1], positions[count + 2], positions[count + 3] = a, b, c
	if shallow == Vector3.zero then
		local tone = choices[1]
		tones[count + 1], tones[count + 2], tones[count + 3] = tone, tone, tone
		clarity *= clearest
	else
		local steps = shallow * TONES // 1
		clarity *= Vector3.one * clearest + shallow * (SHALLOW_CLEAREST - clearest)
		tones[count + 1], tones[count + 2], tones[count + 3] =
			choices[steps.X + 1], choices[steps.Y + 1], choices[steps.Z + 1]
	end
	alphas[count + 1], alphas[count + 2], alphas[count + 3] = 1 - clarity.X, 1 - clarity.Y, 1 - clarity.Z
	pool.Count = count + 3
end

-- Adds a triangle to a pool, in which the closest to the camera have to come first. `above` is how
-- far the solid layer is above the first sheet at each corner, `shallow` how shallow it is there,
-- and `spread` how far the sheets are apart.
function Clear.Add(
	pool: Pool,
	index: number,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	above: Vector3,
	clarity: Vector3,
	shallow: Vector3,
	spread: number,
	pieces: { Pieces.Piece }
): ()
	local before = pool.Count
	local low, high = math.min(above.X, above.Y, above.Z), math.max(above.X, above.Y, above.Z)
	local outside, inside, spare = spares[1], spares[2], spares[3]
	for _, piece in pieces do
		local rest, size, sheetCount = piece, #piece, #sheets
		for i = 1, #sheets do
			local depth = depths[i] * spread
			if low + depth > 0 then
				sheetCount = i - 1 -- What's left is above this sheet
				break
			elseif high + depth > 0 then
				local outs, ins = Pieces.Split(rest, size, above + Vector3.one * depth, outside, inside)
				addPiece(pool, outside, outs, i - 1, a, b, c, clarity, shallow)
				rest, size = inside, ins
				inside, spare = spare, inside
				if size < 3 then
					break
				end
			end
		end
		if rest == Pieces.Whole[1] then
			addWhole(pool, sheetCount, a, b, c, clarity, shallow)
		else
			addPiece(pool, rest, size, sheetCount, a, b, c, clarity, shallow)
		end
	end
	pool.Slots[index] = Vector2.new(before, pool.Count)
end

-- Makes a list this long, with what's missing from another one.
local function fit<T>(list: { T }, length: number, all: { T }): ()
	for i = #list, length + 1, -1 do
		list[i] = nil
	end
	for i = #list + 1, length do
		list[i] = all[i]
	end
end

-- Draws what was added to a pool instead of what was in it before.
function Clear.Show(pool: Pool): ()
	local count = math.min(pool.Count, pool.Size)
	local all = math.max(count, pool.Used)
	for i = count + 1, all do
		pool.Positions[i] = Vector3.zero
	end
	if all > 0 then
		fit(pool.Vertices, all, pool.AllVertices)
		fit(pool.Positions, all, pool.Positions)
		pool.Mesh:BatchSetValues(pool.Vertices, pool.Positions)
	end
	if count > 0 then
		fit(pool.Shades, count, pool.AllShades)
		fit(pool.Tones, count, pool.Tones)
		fit(pool.Alphas, count, pool.Alphas)
		pool.Mesh:BatchSetValues(pool.Shades, pool.Tones)
		pool.Mesh:BatchSetValues(pool.Shades, pool.Alphas)
	end
	pool.Used, pool.Count = count, 0
end

-- Takes one away that's still there until the next tick.
function Clear.Hide(index: number): ()
	local pool = Clear.Still
	local slot = pool.Slots[index]
	for i = slot.X + 1, math.min(slot.Y, pool.Size) do
		pool.Mesh:SetPosition(pool.AllVertices[i], Vector3.zero)
	end
end

-- Returns where the bottom goes for a camera, in the water.
function Clear.MoveBed(camera: Vector3): Vector3
	local middle = Vector3.new(math.round(camera.X / BED_STEP), 0, math.round(camera.Z / BED_STEP)) * BED_STEP
	if middle ~= bedMiddle then
		bedMiddle = middle
		local positions: { Vector3 } = {}
		local half = BED_LINES // 2
		for z = -half, half do
			for x = -half, half do
				local at = Vector3.new(x, 0, z) * BED_SQUARE
				local place = (bedMiddle + at) / BED_WIDTH
				local isEdge = math.abs(x) == half or math.abs(z) == half
				local height = math.noise(place.X, place.Z, 0.5) * DEFS.Bed.Height - DEFS.Bed.Depth
				table.insert(positions, at + Vector3.yAxis * if isEdge then -BED_EDGE else height)
			end
		end
		bed:BatchSetValues(bedVertices, positions)
	end
	return bedMiddle
end

return Clear
