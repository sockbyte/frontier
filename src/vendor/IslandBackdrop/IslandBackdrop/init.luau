--!native
-- A very cheap stand-in for an island, for the background of a ship scene while the real one is still being made.
-- It's drawn from the same facts as the real island (see PlaceGen.Stages.Backdrop, which writes them down), so it has
-- the same shape, towns, forests and story structure. Nothing in it can be touched or stood on.
--
--   local IslandBackdrop = require(ReplicatedStorage.IslandBackdrop)
--   local data = IslandBackdrop.wait()                 waits until the server knows the next island
--   local model = IslandBackdrop.build(data)           makes it. This yields for a moment
--   model:PivotTo(CFrame.new(0, SEA_HEIGHT, -2500))    the pivot is the middle of the island, at sea level
--   model:ScaleTo(0.5)                                 if you want it smaller
--   model.Parent = workspace
--   IslandBackdrop.changed(function(data) end)         called for every new island. Gives back a connection
--
-- build(data, { TREES = false, STEP = ... }) changes anything in Config for this one, but STEP belongs to the server.
local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Config)

local Backdrop = { Config = Config }
local NAME = "IslandBackdropData"
local CHUNK, SMALL = 1450, 1000 -- studs, for most things and for ones with very long pieces. A mesh can't be longer than 2,048
local AT_ONCE = 4 -- meshes being stored at the same time
local FULL = 18000 -- triangles in one mesh. It can't hold more than 20,000
local noise, V, C = math.noise, Vector3.new, CFrame.new

-- Data -------------------------------------------------------------------------------------------------------

function Backdrop.send(data) -- server
	local value = ReplicatedStorage:FindFirstChild(NAME) or Instance.new("StringValue")
	value.Name = NAME
	value.Value = HttpService:JSONEncode(data)
	value:SetAttribute("Seed", data.seed)
	value.Parent = ReplicatedStorage
end
function Backdrop.clear() -- server
	local value = ReplicatedStorage:FindFirstChild(NAME)
	if value then
		value.Value = ""
	end
end
function Backdrop.read(text: string): any -- data that was written down, such as the samples
	return HttpService:JSONDecode(text)
end
function Backdrop.latest(): any?
	local value = ReplicatedStorage:FindFirstChild(NAME)
	return if value and value.Value ~= "" then HttpService:JSONDecode(value.Value) else nil
end
function Backdrop.changed(call: (any) -> ()): RBXScriptConnection
	local value = ReplicatedStorage:FindFirstChild(NAME) or ReplicatedStorage:WaitForChild(NAME, 1e6)
	return value:GetPropertyChangedSignal("Value"):Connect(function()
		local data = Backdrop.latest()
		if data then
			call(data)
		end
	end)
end
function Backdrop.wait(): any
	local value = ReplicatedStorage:WaitForChild(NAME, 1e6)
	while value.Value == "" do
		value:GetPropertyChangedSignal("Value"):Wait()
	end
	return Backdrop.latest()
end

-- Both sides use these, so they agree on where the points of the ground are and how colours are written
function Backdrop.nudge(i: number, k: number): (number, number)
	return noise(i * 0.73, k * 0.91, 5.5) * 0.55, noise(i * 0.73, k * 0.91, 91.5) * 0.55
end
function Backdrop.short(color: Color3): number
	return math.round(math.clamp(color.R, 0, 1) * 31) * 2048 + math.round(math.clamp(color.G, 0, 1) * 63) * 32 + math.round(math.clamp(color.B, 0, 1) * 31)
end
local function long(short: number): Color3
	return Color3.new(short // 2048 / 31, short // 32 % 64 / 63, short % 32 / 31)
end

-- Meshes -----------------------------------------------------------------------------------------------------

local Sink = {}
Sink.__index = Sink

local function newSink(options, fade: Color3, wide: number)
	return setmetatable({ wide = wide, chunks = {}, done = {}, options = options, fade = fade, started = os.clock() }, Sink)
end
function Sink:rest()
	if os.clock() - self.started > self.options.BUDGET then
		task.wait()
		self.started = os.clock()
	end
end
-- Whatever's drawn next goes in the mesh for this bit of the map
function Sink:at(x: number, z: number)
	local id = (x // self.wide) * 64 + z // self.wide
	local chunk = self.chunks[id]
	if not chunk or #chunk.faces > FULL * 4 then
		if chunk then
			table.insert(self.done, chunk)
		end
		chunk = { points = {}, faces = {}, made = {} }
		self.chunks[id] = chunk
	end
	self.now = chunk
end
function Sink:point(at: Vector3): number
	local points = self.now.points
	table.insert(points, at)
	return #points
end
function Sink:tri(a: number, b: number, c: number, color: number)
	local faces = self.now.faces
	table.insert(faces, a)
	table.insert(faces, b)
	table.insert(faces, c)
	table.insert(faces, color)
end
function Sink:quad(a: number, b: number, c: number, d: number, color: number)
	self:tri(a, b, c, color)
	self:tri(a, c, d, color)
end

function Sink:finish(parent: Instance): number
	for _, chunk in self.chunks do
		table.insert(self.done, chunk)
	end
	local total, baking, problem = 0, 0, nil
	for _, chunk in self.done do
		local points, faces = chunk.points, chunk.faces
		if #faces == 0 then
			continue
		end
		local low, high = V(math.huge, math.huge, math.huge), V(-math.huge, -math.huge, -math.huge)
		for _, at in points do
			low, high = low:Min(at), high:Max(at)
		end
		local middle = (low + high) / 2
		local mesh = AssetService:CreateEditableMesh()
		assert(mesh, "there's no room for another mesh")
		local ids, colors = table.create(#points), {}
		for index, at in points do
			ids[index] = mesh:AddVertex(at - middle)
			if index % 64 == 0 then
				self:rest()
			end
		end
		for index = 1, #faces, 4 do
			local a, b, c, color = faces[index], faces[index + 1], faces[index + 2], faces[index + 3]
			local normal = (points[b] - points[a]):Cross(points[c] - points[a])
			if normal.Magnitude > 0.001 then
				if not colors[color] then
					colors[color] = mesh:AddColor(long(color):Lerp(self.fade, self.options.FADE), 1)
				end
				local face, facing, paint = mesh:AddTriangle(ids[a], ids[b], ids[c]), mesh:AddNormal(normal.Unit), colors[color]
				mesh:SetFaceNormals(face, { facing, facing, facing }) -- one direction for each keeps the edges hard
				mesh:SetFaceColors(face, { paint, paint, paint })
				total += 1
			end
			if index % 64 == 1 then
				self:rest()
			end
		end
		-- Stored, so the mesh being worked on can go at once. A player's machine has room for only a few of those.
		-- Storing one is mostly waiting, so a few wait at the same time
		while baking >= AT_ONCE do
			task.wait()
		end
		baking += 1
		task.spawn(function()
			local ok, made = pcall(function()
				local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
				mesh:Destroy()
				assert(result == Enum.CreateContentResult.Success, "the mesh wouldn't bake: " .. tostring(result))
				return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
			end)
			if ok then
				local part = made
				part.Name = "Backdrop"
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
				part.Material, part.Color = self.options.MATERIAL, Color3.new(1, 1, 1)
				part.Position = middle
				part.Parent = parent
			else
				problem = made
			end
			baking -= 1
		end)
		self.started = os.clock()
	end
	while baking > 0 do
		task.wait()
	end
	assert(not problem, problem)
	return total
end

-- Shapes -----------------------------------------------------------------------------------------------------

-- Corners: 1 to 4 round the bottom, 5 to 8 round the top
local BOX = { { 5, 8, 7, 6 }, { 1, 2, 3, 4 }, { 1, 5, 6, 2 }, { 2, 6, 7, 3 }, { 3, 7, 8, 4 }, { 4, 8, 5, 1 } }
local function normalOf(a: Vector3, b: Vector3, c: Vector3): Vector3
	return (b - a):Cross(c - a).Unit
end
-- color goes on the sides, and top on whatever faces up
local function solid(sink, points: { Vector3 }, faces, color: number, top: number)
	local ids = {}
	for index, at in points do
		ids[index] = sink:point(at)
	end
	for _, face in faces do
		local paint = if top ~= color and normalOf(points[face[1]], points[face[2]], points[face[3]]).Y > 0.6 then top else color
		sink:tri(ids[face[1]], ids[face[2]], ids[face[3]], paint)
		if face[4] then
			sink:tri(ids[face[1]], ids[face[3]], ids[face[4]], paint)
		end
	end
end
local function box(sink, cf: CFrame, size: Vector3, color: number, top: number)
	local x, y, z = size.X / 2, size.Y / 2, size.Z / 2
	solid(sink, { cf * V(-x, -y, -z), cf * V(x, -y, -z), cf * V(x, -y, z), cf * V(-x, -y, z), cf * V(-x, y, -z), cf * V(x, y, -z), cf * V(x, y, z), cf * V(-x, y, z) }, BOX, color, top)
end
local WEDGE = { { 1, 2, 3, 4 }, { 4, 3, 5, 6 }, { 2, 5, 3 }, { 1, 4, 6 }, { 1, 6, 5, 2 } }
local function wedge(sink, cf: CFrame, size: Vector3, color: number, top: number) -- highest at +Z, like a WedgePart
	local x, y, z = size.X / 2, size.Y / 2, size.Z / 2
	solid(sink, { cf * V(-x, -y, -z), cf * V(x, -y, -z), cf * V(x, -y, z), cf * V(-x, -y, z), cf * V(x, y, z), cf * V(-x, y, z) }, WEDGE, color, top)
end
local function rings(sink, cf: CFrame, list, around: number, color: number, top: number) -- { up, radius } from the bottom. cf's Y is its length
	local points, faces = {}, {}
	for index, ring in list do
		for step = 0, around - 1 do
			local angle = step / around * math.pi * 2
			table.insert(points, cf * V(math.cos(angle) * ring[2], ring[1], math.sin(angle) * ring[2]))
			local a, b = (index - 1) * around + step + 1, (index - 1) * around + (step + 1) % around + 1
			if index < #list then
				table.insert(faces, { a, a + around, b + around, b })
			end
		end
	end
	local last = (#list - 1) * around
	for step = 1, around - 2 do
		table.insert(faces, { last + 1, last + step + 2, last + step + 1 })
		table.insert(faces, { 1, step + 1, step + 2 })
	end
	solid(sink, points, faces, color, top)
end
local BLOCKS = {
	[0] = box, wedge,
	function(sink, cf, size, color, top) -- a ball
		local r = math.min(size.X, size.Y, size.Z) / 2
		rings(sink, C(cf.Position) * CFrame.Angles(0, cf.X, 0), { { -r * 0.72, r * 0.72 }, { r * 0.1, r }, { r * 0.72, r * 0.72 }, { r * 0.98, r * 0.24 } }, 6, color, top)
	end,
	function(sink, cf, size, color, top) -- a cylinder. It lies along X
		local r = math.min(size.Y, size.Z) / 2
		rings(sink, cf * CFrame.Angles(0, 0, -math.pi / 2), { { -size.X / 2, r }, { size.X / 2, r } }, 6, color, top)
	end,
}

-- What it's made of ------------------------------------------------------------------------------------------

local function ground(sink, data)
	local g = data.ground
	local m, step, half = g.m, g.step, g.half
	local bottom = g.under ~= nil
	local side = data.colors.side
	local made = {}
	local function node(i: number, k: number, under: boolean?): number
		local id = k * m + i
		local key = if under then -id - 1 else id
		local home = sink.now.made
		if not home[key] then
			local dx, dz = Backdrop.nudge(i, k)
			home[key] = sink:point(V((i + dx) * step - half, buffer.readi16(if under then g.under else g.height, id * 2) / 50 - data.sea, (k + dz) * step - half))
		end
		return home[key]
	end
	for k = 0, m - 2 do
		for i = 0, m - 2 do
			local id = k * m + i
			local kind = buffer.readu8(g.kind, id)
			if kind == 0 then
				continue
			end
			sink:at((i + 0.5) * step - half, (k + 0.5) * step - half)
			local a, b, c, d = node(i, k), node(i + 1, k), node(i + 1, k + 1), node(i, k + 1)
			local one, two = buffer.readu16(g.color, id * 4), buffer.readu16(g.color, id * 4 + 2)
			if kind == 1 then
				sink:tri(a, c, b, one)
				sink:tri(a, d, c, two)
			else
				sink:tri(a, d, b, one)
				sink:tri(b, d, c, two)
			end
			if bottom then
				a, b, c, d = node(i, k, true), node(i + 1, k, true), node(i + 1, k + 1, true), node(i, k + 1, true)
				sink:quad(a, b, c, d, side)
			end
		end
		sink:rest()
	end
end

-- 29 bytes each: position, turn, size, kind, colour, colour on top
local function blocks(sink, data, list: buffer)
	for at = 0, buffer.len(list) - 1, 29 do
		local function turn(by: number): number
			return buffer.readi16(list, at + by) / 10000
		end
		local function size(by: number): number
			return buffer.readu16(list, at + by) / 20
		end
		local place = V(buffer.readf32(list, at), buffer.readf32(list, at + 4) - data.sea, buffer.readf32(list, at + 8))
		sink:at(place.X, place.Z)
		BLOCKS[buffer.readu8(list, at + 24)](sink, C(place) * CFrame.fromOrientation(turn(12), turn(14), turn(16)), V(size(18), size(20), size(22)), buffer.readu16(list, at + 25), buffer.readu16(list, at + 27))
		sink:rest()
	end
end

-- 22 bytes each: position, way, width, depth, eaves, roof, kind, colours
local ROOF = { { { 5, 8, 9 }, { 6, 10, 7 }, { 5, 9, 10, 6 }, { 7, 10, 9, 8 } }, { { 5, 9, 6 }, { 6, 9, 7 }, { 7, 9, 8 }, { 8, 9, 5 } }, { { 5, 8, 7, 6 } } }
local WALLS = { { 1, 5, 6, 2 }, { 2, 6, 7, 3 }, { 3, 7, 8, 4 }, { 4, 8, 5, 1 } }
local function buildings(sink, data, list: buffer)
	for at = 0, buffer.len(list) - 1, 23 do
		local place = V(buffer.readf32(list, at), buffer.readf32(list, at + 4) - data.sea, buffer.readf32(list, at + 8))
		local cf = C(place) * CFrame.Angles(0, buffer.readi16(list, at + 12) / 10000, 0)
		local w, d = buffer.readu8(list, at + 14) / 8, buffer.readu8(list, at + 15) / 8
		local eaves, roof, kind = buffer.readu8(list, at + 16) / 2, buffer.readu8(list, at + 17) / 2, buffer.readu8(list, at + 18)
		local wall, tile = buffer.readu16(list, at + 19), buffer.readu16(list, at + 21)
		sink:at(place.X, place.Z)
		local points = { cf * V(-w, -8, -d), cf * V(w, -8, -d), cf * V(w, -8, d), cf * V(-w, -8, d), cf * V(-w, eaves, -d), cf * V(w, eaves, -d), cf * V(w, eaves, d), cf * V(-w, eaves, d) }
		solid(sink, points, WALLS, wall, wall)
		local out = if kind == 2 then 0 else 0.8 -- the roof reaches a little past the walls
		local w2, d2 = w + out, d + out
		local top = { V(), V(), V(), V(), cf * V(-w2, eaves, -d2), cf * V(w2, eaves, -d2), cf * V(w2, eaves, d2), cf * V(-w2, eaves, d2) }
		if kind == 0 then
			top[9], top[10] = cf * V(-w2, eaves + roof, 0), cf * V(w2, eaves + roof, 0)
		elseif kind == 1 then
			top[9] = cf * V(0, eaves + roof, 0)
		end
		solid(sink, top, ROOF[kind + 1], tile, tile)
		sink:rest()
	end
end

local TREES = {}
-- Leaves: a rough block with its top turned a little against its bottom, or a spike
local function crown(sink, at: Vector3, turn: number, r: number, from: number, to: number, pointed: boolean, leaf: number, light: number)
	local low, high = {}, {}
	local middle = if pointed then sink:point(at + V(0, to, 0)) else nil
	for step = 0, 3 do
		local a = turn + step * math.pi / 2
		low[step] = sink:point(at + V(math.cos(a) * r, from + (step % 2) * (to - from) * 0.12, math.sin(a) * r))
		if not pointed then
			local b = a + math.pi / 4
			high[step] = sink:point(at + V(math.cos(b) * r, to - (step % 2) * (to - from) * 0.14, math.sin(b) * r))
		end
	end
	for step = 0, 3 do
		local after = (step + 1) % 4
		if middle then
			sink:tri(low[step], middle, low[after], if step < 2 then leaf else light)
		else
			sink:tri(low[step], high[step], low[after], leaf)
			sink:tri(low[after], high[step], high[after], leaf)
		end
	end
	if not middle then
		sink:quad(high[0], high[3], high[2], high[1], light)
	end
end
function TREES.Tris(sink, at: Vector3, turn: number, look, wide: number, tall: number, leaf: number, light: number)
	local bark, trunk, from = look.bark, look.trunk * wide, look.from * tall
	local c, s = math.cos(turn), math.sin(turn)
	local foot = at - V(0, 3, 0)
	local a, b, d = sink:point(foot + V(c, 0, s) * trunk), sink:point(foot + V(-c * 0.5 - s * 0.87, 0, -s * 0.5 + c * 0.87) * trunk), sink:point(foot + V(-c * 0.5 + s * 0.87, 0, -s * 0.5 - c * 0.87) * trunk)
	local up = sink:point(at + V(0, if look.bare then look.top * tall else from + (look.top * tall - from) * 0.5, 0))
	sink:tri(a, up, b, bark)
	sink:tri(b, up, d, bark)
	sink:tri(d, up, a, bark)
	if look.bare then
		return
	end
	local top = look.top * tall
	if look.wide * wide < 58 then
		crown(sink, at, turn, look.wide * wide / 2, from, top, look.pointed, leaf, light)
	else -- the great ones have more than one
		local r, high = look.wide * wide / 2, top - from
		crown(sink, at, turn, r * 0.62, from + high * 0.42, top, false, leaf, light)
		for step = 0, 2 do
			local angle = turn + step * 2.1
			crown(sink, at + V(math.cos(angle), 0, math.sin(angle)) * r * 0.5, angle, r * 0.52, from + high * (0.02 + step * 0.13), from + high * (0.5 + step * 0.13), false, if step == 1 then light else leaf, light)
		end
	end
end
local OPEN = { { 5, 8, 7, 6 }, { 1, 5, 6, 2 }, { 2, 6, 7, 3 }, { 3, 7, 8, 4 }, { 4, 8, 5, 1 } }
local function open(sink, cf: CFrame, r: number, from: number, to: number, color: number, top: number)
	solid(sink, { cf * V(-r, from, -r), cf * V(r, from, -r), cf * V(r, from, r), cf * V(-r, from, r), cf * V(-r, to, -r), cf * V(r, to, -r), cf * V(r, to, r), cf * V(-r, to, r) }, OPEN, color, top)
end
function TREES.Cubes(sink, at: Vector3, turn: number, look, wide: number, tall: number, leaf: number, light: number)
	local cf = C(at) * CFrame.Angles(0, turn, 0)
	local from, top, r = look.from * tall, look.top * tall, look.wide * wide / 2
	open(sink, cf, look.trunk * wide * 0.7, -3, if look.bare then top else from + 2, look.bark, look.bark)
	if not look.bare then
		local mid = from + (top - from) * (if look.pointed then 0.5 else 0.6)
		open(sink, cf, r * 0.86, from, mid, leaf, light)
		open(sink, cf * C(r * 0.1, 0, -r * 0.08), r * (if look.pointed then 0.46 else 0.6), mid, top, leaf, light)
	end
end
function TREES.Planes(sink, at: Vector3, turn: number, look, wide: number, tall: number, leaf: number, light: number)
	local face = (sink.options.FACE - at) * V(1, 0, 1)
	face = if face.Magnitude > 1 then face.Unit else V(0, 0, 1)
	local side = V(-face.Z, 0, face.X)
	local function card(half: number, narrow: number, from: number, to: number, color: number)
		local a, b = at + side * half + V(0, from, 0), at - side * half + V(0, from, 0)
		local c, d = at - side * half * narrow + V(0, to, 0), at + side * half * narrow + V(0, to, 0)
		sink:quad(sink:point(a), sink:point(b), sink:point(c), sink:point(d), color)
	end
	card(look.trunk * wide * 0.8, 0.7, -3, if look.bare then look.top * tall else look.from * tall + 2, look.bark)
	if not look.bare then
		card(look.wide * wide * 0.46, if look.pointed then 0.15 else 0.66, look.from * tall, look.top * tall, leaf)
	end
end

-- 9 bytes each: x, y, z, how wide, how tall, which look
local function trees(sink, data, options)
	local list, looks, draw = data.trees, data.looks, TREES[options.TREE_STYLE] or TREES.Tris
	local count = buffer.len(list) // 9
	local every, wider = 1, 1
	if count > options.MOST_TREES then -- they're written down biggest first
		every, wider = options.MOST_TREES, math.min(1.4, math.sqrt(count / math.max(1, options.MOST_TREES)))
	end
	for index = 0, (if wider > 1 then every else count) - 1 do
		local at = index * 9
		local place = V(buffer.readi16(list, at) / 20, buffer.readi16(list, at + 2) / 50 - data.sea, buffer.readi16(list, at + 4) / 20)
		local look = looks[buffer.readu8(list, at + 8)]
		sink:at(place.X, place.Z)
		-- No two are quite the same colour
		local tone = 1 + noise(place.X / 9.7, place.Z / 9.7, 3.5) * 0.22
		local function tint(short: number): number
			local color = long(short)
			return Backdrop.short(Color3.new(color.R * tone, color.G * tone, color.B * tone))
		end
		local warm = index % 5 == 0 -- some have turned
		draw(sink, place, index * 2.4, look, buffer.readu8(list, at + 6) / 100 * wider, buffer.readu8(list, at + 7) / 100, tint(if warm then look.light else look.leaf), tint(if warm then look.warm else look.light))
		if index % 8 == 0 then
			sink:rest()
		end
	end
end

-- The same as in PlaceGen.Stages.Around, so they stand in the same places
local function farIslands(sink, data)
	local far = data.far
	local function read(list): Color3
		return Color3.new(list[1], list[2], list[3])
	end
	local rng, side, top, fog = Random.new(data.seed + 17), read(far.side), read(far.top), read(far.fade)
	for index = 1, 15 do
		local angle = index / 15 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local near = index % 3 == 0
		local away = if near then rng:NextNumber(1800, 2100) else rng:NextNumber(2400, 3600)
		local wide = if near then rng:NextNumber(50, 110) else rng:NextNumber(140, 420)
		local tall = wide * rng:NextNumber(0.45, 1.1)
		local base = V(math.cos(angle) * away, -8 + (if far.floating then rng:NextNumber(-160, 220) else 0), math.sin(angle) * away)
		local fade = math.clamp(away / 4200, 0.2, 0.7)
		local wave = rng:NextNumber(0, 900)
		local shape = if far.floating
			then { { 0.05, 0.42 }, { 0.42, 0.26 }, { 0.8, 0.06 }, { 1, 0 }, { 0.72, -0.4 }, { 0.38, -0.85 }, { 0.06, -1.35 } }
			else { { 0.04, 1 }, { 0.24, 0.72 }, { 0.46, 0.4 }, { 0.72, 0.18 }, { 1, 0 } }
		sink:at(base.X, base.Z)
		local points, ids = {}, {}
		for ring, item in shape do
			points[ring], ids[ring] = {}, {}
			for step = 1, 13 do
				local turn = step / 13 * math.pi * 2
				local bump = 1 + noise(math.cos(turn) * 1.7, math.sin(turn) * 1.7, wave + ring * 0.35) * 0.5
				local lift = noise(math.cos(turn) * 2.2, math.sin(turn) * 2.2, wave + 40 + ring) * 0.16 * tall
				points[ring][step] = base + V(math.cos(turn) * item[1] * wide * bump, item[2] * tall + (if ring == #shape and not far.floating then 0 else lift), math.sin(turn) * item[1] * wide * bump)
				ids[ring][step] = sink:point(points[ring][step])
			end
		end
		for ring = 1, #shape - 1 do
			for step = 1, 13 do
				local after = step % 13 + 1
				for half = 1, 2 do
					local r2, s2, r3, s3 = if half == 1 then ring else ring + 1, after, ring + 1, if half == 1 then after else step
					local p, q, r = points[ring][step], points[r2][s2], points[r3][s3]
					local color, shade = side, rng:NextNumber(-0.06, 0.04)
					if far.bands then
						color = color:Lerp(read(far.bands.colors[(p.Y + data.sea) // (far.bands.thick * 1.6) % #far.bands.colors + 1]), far.bands.amount)
					end
					color = color:Lerp(if shade > 0 then Color3.new(1, 1, 1) else Color3.new(), math.abs(shade))
					color = if normalOf(p, q, r).Y > 0.55 then top else color
					sink:tri(ids[ring][step], ids[r2][s2], ids[r3][s3], Backdrop.short(color:Lerp(fog, fade)))
				end
			end
		end
		sink:rest()
	end
end

-- Makes one. Its Triangles and Took attributes say what it cost
function Backdrop.build(data, change: { [string]: any }?): Model
	local options = setmetatable(change or {}, { __index = Config })
	local started = os.clock()
	local model = Instance.new("Model")
	model.Name = "IslandBackdrop"
	model.WorldPivot = CFrame.identity
	local total = 0
	local function layer(name: string, wanted: boolean, draw: (any) -> ())
		if wanted then
			local folder = Instance.new("Folder")
			folder.Name = name
			local sink = newSink(options, Color3.new(data.far.fade[1], data.far.fade[2], data.far.fade[3]), if name == "Structures" then SMALL else CHUNK)
			-- If one part of it goes wrong, the rest is still worth having
			local ok, problem = pcall(function()
				draw(sink)
				local count = sink:finish(folder)
				folder:SetAttribute("Triangles", count)
				total += count
			end)
			if not ok then
				warn(`[IslandBackdrop] {name} was left out: {problem}`)
			end
			folder.Parent = model
		end
	end
	layer("Land", true, function(sink) -- one set of meshes, as fewer is cheaper
		ground(sink, data)
		if options.ROCKS and data.rocks then
			blocks(sink, data, data.rocks)
		end
		if options.TOWNS and data.buildings then
			buildings(sink, data, data.buildings)
		end
		if options.TOWNS and data.walls then
			blocks(sink, data, data.walls)
		end
	end)
	layer("Trees", options.TREES and data.trees ~= nil, function(sink)
		trees(sink, data, options)
	end)
	layer("Structures", options.STRUCTURES and data.structures ~= nil, function(sink)
		blocks(sink, data, data.structures)
	end)
	layer("FarIslands", options.FAR_ISLANDS, function(sink)
		farIslands(sink, data)
	end)
	model:SetAttribute("Seed", data.seed)
	model:SetAttribute("Triangles", total)
	model:SetAttribute("Took", math.round((os.clock() - started) * 100) / 100)
	return model
end

return Backdrop