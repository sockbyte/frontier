--!strict
--[[
	Builds the model of a ship part, item or tool, standing on the origin. Shared, so
	the client can preview it. All but the hulls are grey-box until there are real models.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Grid = require(script.Parent:WaitForChild("Grid"))
local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))
local PartDefs = require(script.Parent:WaitForChild("PartDefs"))
local ShipDefs = require(script.Parent:WaitForChild("ShipDefs"))
local Util = require(script.Parent:WaitForChild("Util"))

local WALL = Grid.FloorHeight
local THICKNESS = 0.5
local FRAME = Vector2.new(0.25, 0.75) -- Around doors and windows, sticking out of the wall

-- How big things are in pictures, if that's up to who's drawing them
local EXAMPLES: { [string]: Vector3 } = {
	Wall = Vector3.new(7, WALL, 0),
	Wedge = Vector3.new(9, WALL, 0),
	Floor = Vector3.new(6, 0, 6),
	TriangleFloor = Vector3.new(6, 0, 6),
}

type Look = { Color: Color3, Material: Enum.Material, Transparency: number? }

local WOOD: Look = { Color = Color3.fromRGB(112, 82, 64), Material = Enum.Material.Wood }
local TRIM: Look = { Color = Color3.fromRGB(138, 80, 54), Material = Enum.Material.Wood }
local PANEL: Look = { Color = Color3.fromRGB(168, 130, 102), Material = Enum.Material.Wood }
local BIRCH: Look = { Color = Color3.fromRGB(205, 189, 145), Material = Enum.Material.Wood }
local BARK: Look = { Color = Color3.fromRGB(94, 74, 64), Material = Enum.Material.Wood }
local IRON: Look = { Color = Color3.fromRGB(116, 112, 116), Material = Enum.Material.SmoothPlastic }
local BLADE: Look = { Color = Color3.fromRGB(196, 200, 208), Material = Enum.Material.SmoothPlastic }
local STEEL: Look = { Color = Color3.fromRGB(84, 87, 92), Material = Enum.Material.SmoothPlastic }
local GLASS: Look = { Color = Color3.fromRGB(225, 240, 246), Material = Enum.Material.Glass, Transparency = 0.5 }
local LEATHER: Look = { Color = Color3.fromRGB(122, 72, 48), Material = Enum.Material.Leather }
local RED: Look = { Color = Color3.fromRGB(200, 44, 48), Material = Enum.Material.SmoothPlastic }
local LEAF: Look = { Color = Color3.fromRGB(84, 132, 62), Material = Enum.Material.SmoothPlastic }
local STONE: Look = { Color = Color3.fromRGB(104, 100, 104), Material = Enum.Material.Slate }
local ORE: Look = { Color = Color3.fromRGB(202, 128, 88), Material = Enum.Material.SmoothPlastic }
local WINE: Look = { Color = Color3.fromRGB(142, 58, 54), Material = Enum.Material.Fabric }
local CANVAS: Look = { Color = Color3.fromRGB(206, 188, 146), Material = Enum.Material.Fabric }
local STRAP: Look = { Color = Color3.fromRGB(78, 48, 36), Material = Enum.Material.Leather }
local BRASS: Look = { Color = Color3.fromRGB(222, 178, 84), Material = Enum.Material.SmoothPlastic }
local LOOT: Look = { Color = Color3.fromRGB(214, 170, 72), Material = Enum.Material.Plastic }

local PartModels = {}

local function add(model: Model, look: Look, size: Vector3, x: number, y: number, class: string?): BasePart
	local block = Instance.new(class or "Part" :: any) :: BasePart
	block.Size = size
	block.CFrame = CFrame.new(x, y + size.Y / 2, 0)
	block.Color = look.Color
	block.Material = look.Material
	block.Transparency = look.Transparency or 0
	block.CastShadow = not look.Transparency
	block.Anchored = true
	block.Parent = model
	return block
end

-- A cylinder lying along X.
local function addRoll(model: Model, look: Look, length: number, width: number, x: number, y: number): BasePart
	local roll = add(model, look, Vector3.new(length, width, width), x, y) :: Part
	roll.Shape = Enum.PartType.Cylinder
	return roll
end

-- A frame around an opening, with glass in it if it's a window.
local function addFrame(model: Model, name: string): ()
	local def = PartDefs[name]
	local size, side, depth = def.Opening :: Vector2, FRAME.X, FRAME.Y
	add(model, TRIM, Vector3.new(side, size.Y, depth), (side - size.X) / 2, 0)
	add(model, TRIM, Vector3.new(side, size.Y, depth), (size.X - side) / 2, 0)
	add(model, TRIM, Vector3.new(size.X - side * 2, side, depth), 0, size.Y - side)
	if not def.IsDoor then
		add(model, TRIM, Vector3.new(size.X - side * 2, side, depth), 0, 0)
		add(model, GLASS, Vector3.new(size.X - side * 2, size.Y - side * 2, side), 0, side)
	end
end

-- A wall along X, split up at the sides of its openings so there's a hole behind each.
-- Its blocks say which opening they belong to.
local function addWall(model: Model, size: Vector3, openings: { Grid.Opening }, isTriangle: boolean): ()
	local sides: { number } = { 0, size.X }
	for _, opening in openings do
		table.insert(sides, opening.X)
		table.insert(sides, opening.X + (PartDefs[opening.N].Opening :: Vector2).X)
	end
	table.sort(sides)
	local rising = table.clone(openings)
	table.sort(rising, function(a: Grid.Opening, b: Grid.Opening)
		return a.Y < b.Y
	end)

	local function getTop(x: number): number
		return if isTriangle then size.Y * x / size.X else size.Y
	end
	for i = 1, #sides - 1 do
		local from, to = sides[i], sides[i + 1]
		local width, x = to - from, (from + to - size.X) / 2
		if width < 0.01 then
			continue
		end

		local y, top = 0, getTop(from)
		local function fill(height: number)
			if height > y then
				add(model, WOOD, Vector3.new(width, height - y, THICKNESS), x, y)
			end
		end
		for _, opening in rising do
			local hole = PartDefs[opening.N].Opening :: Vector2
			if opening.X <= from and opening.X + hole.X >= to then
				fill(opening.Y)
				y = opening.Y + hole.Y
			end
		end
		fill(top)
		if isTriangle then
			local slope = Vector3.new(THICKNESS, getTop(to) - top, width)
			add(model, WOOD, slope, x, top, "WedgePart").CFrame *= CFrame.Angles(0, math.pi / 2, 0)
		end
	end

	-- Round ends close the corners between walls
	for x = if isTriangle then 1 else -1, 1, 2 do
		local post = addRoll(model, WOOD, size.Y - 0.02, THICKNESS, 0, 0)
		post.CFrame = CFrame.new(x * size.X / 2, post.Size.X / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	end

	for i, opening in openings do
		local frame = Instance.new("Model")
		addFrame(frame, opening.N)
		for _, block in frame:GetChildren() :: { any } do
			block.CFrame = Grid.GetOpeningOffset(size.X, opening) * block.CFrame
			block:SetAttribute("Opening", i)
			block.Parent = model
		end
	end
end

-- Rises along Z. It lies on top of what's below it, and its high end is cut off straight.
local function addSlope(model: Model, size: Vector3): ()
	local angle = math.atan2(size.Y, size.Z)
	local length = Vector2.new(size.Y, size.Z).Magnitude + THICKNESS * math.tan(angle)
	add(model, TRIM, Vector3.new(size.X, THICKNESS, length), 0, 0).CFrame = CFrame.new(0, 0, -size.Z / 2)
		* CFrame.Angles(-angle, 0, 0)
		* CFrame.new(0, THICKNESS / 2, length / 2)
end

local builders: { [string]: (Model, Vector3, { Grid.Opening }) -> () } = {
	Wall = function(model, size, openings)
		addWall(model, size, openings, false)
	end,

	Wedge = function(model, size, openings)
		addWall(model, size, openings, true)
	end,

	Floor = function(model, size)
		if size.Y > 0 then
			addSlope(model, size)
		else
			-- Hangs below its floor, and just under the tops of the walls there so they don't flicker
			add(model, BIRCH, Vector3.new(size.X, THICKNESS, size.Z), 0, -0.52)
		end
	end,

	TriangleFloor = function(model, size)
		-- A wedge on its side, with its square corner at the low end of X and Z
		add(model, BIRCH, Vector3.new(THICKNESS, size.X, size.Z), 0, 0, "WedgePart").CFrame =
			CFrame.fromMatrix(Vector3.new(0, -0.27, 0), Vector3.yAxis, Vector3.xAxis, -Vector3.zAxis)
	end,

	Stairs = function(model)
		add(model, WOOD, Vector3.new(3, WALL, 9), 0, 0, "WedgePart")
	end,

	Chest = function(model)
		-- The panels run through it and stick out just enough to show on both sides
		add(model, TRIM, Vector3.new(5.9, 2.45, 2.9), 0, 0)
		add(model, PANEL, Vector3.new(6, 1.5, 2), 0, 0.5)
		add(model, PANEL, Vector3.new(5, 1.5, 3), 0, 0.5)
		add(model, PANEL, Vector3.new(5, 2.5, 2), 0, 0)
	end,

	Truss = function(model)
		-- Trusses only come in multiples of 2, so plates make up the rest
		add(model, STEEL, Vector3.new(2, 0.5, 2), 0, 0)
		add(model, STEEL, Vector3.new(2, 8, 2), 0, 0.5, "TrussPart")
		add(model, STEEL, Vector3.new(2, WALL - 8.54, 2), 0, 8.5)
	end,

	-- Items and tools. The first block is the one that's held.
	Apple = function(model)
		(add(model, RED, Vector3.one, 0, 0) :: Part).Shape = Enum.PartType.Ball
		add(model, BARK, Vector3.new(0.12, 0.4, 0.12), 0, 0.9)
		add(model, LEAF, Vector3.new(0.4, 0.1, 0.25), 0.2, 1.1)
	end,

	Rose = function(model)
		add(model, LEAF, Vector3.new(0.15, 1.4, 0.15), 0, 0)
		add(model, LEAF, Vector3.new(0.6, 0.1, 0.25), 0, 0.7)
		add(model, RED, Vector3.new(0.5, 0.5, 0.5), 0, 1.3)
		add(model, RED, Vector3.new(0.7, 0.3, 0.7), 0, 1.35)
	end,

	IronOre = function(model)
		add(model, STONE, Vector3.new(1.2, 0.8, 1), 0, 0)
		add(model, STONE, Vector3.new(0.8, 0.5, 0.7), -0.1, 0.6)
		add(model, ORE, Vector3.new(0.35, 0.3, 1.1), 0.25, 0.3)
		add(model, ORE, Vector3.new(0.3, 0.3, 0.8), -0.2, 0.7)
		add(model, ORE, Vector3.new(1.3, 0.25, 0.3), 0, 0.15)
	end,

	ShortSword = function(model)
		add(model, LEATHER, Vector3.new(0.25, 0.8, 0.25), 0, 0)
		add(model, STEEL, Vector3.new(1, 0.2, 0.3), 0, 0.8)
		add(model, BLADE, Vector3.new(0.4, 2.2, 0.12), 0, 1)
	end,

	Axe = function(model)
		add(model, PANEL, Vector3.new(0.35, 3.6, 0.35), 0, 0)
		add(model, IRON, Vector3.new(0.4, 0.9, 1.5), 0, 2.65).CFrame *= CFrame.new(0, 0, -0.5)
	end,

	Pickaxe = function(model)
		add(model, PANEL, Vector3.new(0.35, 3.6, 0.35), 0, 0)
		add(model, IRON, Vector3.new(0.4, 0.4, 3), 0, 2.9)
	end,

	-- Only a picture, for the menus
	Backpack = function(model)
		-- Its front faces -Z
		local function addFront(look: Look, size: Vector3, x: number, y: number, z: number)
			add(model, look, size, x, y).CFrame += Vector3.new(0, 0, z)
		end
		add(model, WINE, Vector3.new(3, 3, 1.8), 0, 0.2)
		add(model, LEATHER, Vector3.new(3.15, 0.7, 1.95), 0, 0)

		-- The flap, and what holds it down
		add(model, LEATHER, Vector3.new(3.2, 0.3, 2.05), 0, 3.1)
		addFront(LEATHER, Vector3.new(3.2, 1.1, 0.15), 0, 2.1, -0.95)
		for side = -1, 1, 2 do
			addFront(STRAP, Vector3.new(0.35, 2.4, 0.15), side * 1.15, 0.9, -1.02)
			addFront(BRASS, Vector3.new(0.55, 0.45, 0.15), side * 1.15, 1.5, -1.08)
			add(model, WINE, Vector3.new(0.6, 1.5, 1.2), side * 1.7, 0.2)
			add(model, LEATHER, Vector3.new(0.7, 0.35, 1.3), side * 1.7, 1.5)
		end

		-- The pocket
		addFront(WINE, Vector3.new(1.6, 1.1, 0.5), 0, 0.35, -1.1)
		addFront(LEATHER, Vector3.new(1.7, 0.4, 0.6), 0, 1.25, -1.1)
		addFront(BRASS, Vector3.new(0.3, 0.3, 0.1), 0, 1.15, -1.42)

		-- A bedroll on top, and a map at the side
		addRoll(model, CANVAS, 3.4, 1.2, 0, 3.4)
		addRoll(model, PANEL, 3.44, 0.8, 0, 3.6)
		addRoll(model, CANVAS, 3.48, 0.45, 0, 3.775)
		addRoll(model, STRAP, 0.3, 1.28, -1.05, 3.36)
		addRoll(model, STRAP, 0.3, 1.28, 1.05, 3.36)
		addRoll(model, BIRCH, 2.2, 0.45, 1.75, 2.2).CFrame *= CFrame.Angles(0, 0, math.pi / 2)
	end,

	Log = function(model)
		add(model, BARK, Vector3.new(4.5, 1.2, 1.2), 0, 0)
		add(model, BIRCH, Vector3.new(4.6, 0.8, 0.8), 0, 0.2)
	end,
}

-- What's drawn needs a size (see Grid.GetSize), and walls also their doors and windows.
function PartModels.Create(name: string, size: Vector3?, openings: { Grid.Opening }?): Model
	local model = Instance.new("Model")
	if builders[name] then
		builders[name](model, size or EXAMPLES[name], openings or {})
	elseif PartDefs[name] and PartDefs[name].Opening then
		addFrame(model, name)
	else
		local def = ItemDefs[name]
		local footprint = def and def.Size
		add(model, LOOT, if footprint then Vector3.new(footprint.X, 2.5, footprint.Y) else Vector3.one, 0, 0)
	end
	model.WorldPivot = CFrame.identity
	return model
end

-- Something on a ship, where it goes relative to the center of the deck's surface.
function PartModels.CreatePart(ship: Grid.Ship, part: Grid.Part): Model
	local model = PartModels.Create(part.N, Grid.GetSize(part), part.Openings)
	model:PivotTo(Grid.GetOffset(ship, part))
	return model
end

-- What a ship is built on, with its deck as PrimaryPart. The bow points along -Z.
function PartModels.CreateHull(class: string): Model
	return ReplicatedStorage:WaitForChild("Assets"):WaitForChild(ShipDefs[class].Model):Clone() :: Model
end

-- A whole ship, only for pictures. Without its rigging, which would leave the rest tiny.
function PartModels.CreateShip(ship: Grid.Ship): Model
	local model = PartModels.CreateHull(ship.Class)
	model:PivotTo(CFrame.identity)
	local surface = Vector3.new(0, (model.PrimaryPart :: BasePart).Size.Y / 2, 0)
	for _, block in model:GetChildren() :: { any } do
		if block.Transparency == 1 or block:HasTag("Rigging") then
			block:Destroy()
		end
	end
	for _, part in ship.Parts do
		for _, block in PartModels.CreatePart(ship, part):GetChildren() :: { any } do
			block.CFrame += surface
			block.Parent = model
		end
	end
	model.WorldPivot = CFrame.identity
	return model
end

-- A single item, to hold in a hand.
function PartModels.CreateTool(name: string): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = false

	local blocks = PartModels.Create(name):GetChildren() :: { any }
	local handle = blocks[1]
	handle.Name = "Handle"
	for _, block in blocks do
		if block ~= handle then
			Util.attach(handle, block, block.CFrame)
		end
		block.CanCollide = false
		block.Anchored = false
		block.Parent = tool
	end
	return tool
end

return PartModels
