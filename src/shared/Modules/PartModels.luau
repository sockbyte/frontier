--!strict
--[[
	Builds the model of a ship part, item or tool, standing on the origin. Shared, so
	the client can preview it. All grey-box until there are real models.
]]

local Grid = require(script.Parent:WaitForChild("Grid"))
local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))
local Util = require(script.Parent:WaitForChild("Util"))

local CELL = Grid.CellSize
local WALL = Grid.FloorHeight
local THICKNESS = 0.5
local ROOF = 2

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

-- A pane with a frame around it, `side` wide at the sides.
local function addWindow(model: Model, look: Look, thickness: number, side: number, sill: number, top: number): ()
	local height = top - sill
	add(model, look, Vector3.new(CELL, sill, thickness), 0, 0)
	add(model, look, Vector3.new(CELL, WALL - top, thickness), 0, top)
	add(model, look, Vector3.new(side, height, thickness), (side - CELL) / 2, sill)
	add(model, look, Vector3.new(side, height, thickness), (CELL - side) / 2, sill)
	add(model, GLASS, Vector3.new(CELL - side * 2, height, 0.2), 0, sill)
end

-- An I-beam at the top of its floor, just under the tiles above it.
local function addBeam(model: Model, length: number, height: number): ()
	local top = WALL - 0.04
	add(model, STEEL, Vector3.new(length, 0.3, 1.2), 0, top - 0.3)
	add(model, STEEL, Vector3.new(length, height - 0.6, 0.4), 0, top - height + 0.3)
	add(model, STEEL, Vector3.new(length, 0.3, 1.2), 0, top - height)
end

local builders: { [string]: (Model) -> () } = {
	Wall = function(model)
		add(model, WOOD, Vector3.new(CELL, WALL, THICKNESS), 0, 0)
	end,

	Door = function(model)
		add(model, WOOD, Vector3.new(0.5, WALL, THICKNESS), 0.25 - CELL, 0)
		add(model, WOOD, Vector3.new(0.5, WALL, THICKNESS), CELL - 0.25, 0)
		add(model, WOOD, Vector3.new(CELL * 2 - 1, WALL - 7, THICKNESS), 0, 7)
	end,

	Floor = function(model)
		-- Hangs below its floor, and just under the tops of the walls there so they don't flicker
		add(model, BIRCH, Vector3.new(CELL, 0.5, CELL), 0, -0.52)
	end,

	Stairs = function(model)
		add(model, WOOD, Vector3.new(CELL, Grid.FloorHeight, CELL * 3), 0, 0, "WedgePart")
	end,

	Roof = function(model)
		add(model, TRIM, Vector3.new(CELL, ROOF, CELL), 0, 0)
	end,

	RoofSlope = function(model)
		add(model, TRIM, Vector3.new(CELL, ROOF, CELL), 0, 0, "WedgePart")
	end,

	Chest = function(model)
		-- The panels run through it and stick out just enough to show on both sides
		add(model, TRIM, Vector3.new(CELL * 2 - 0.1, 2.45, CELL - 0.1), 0, 0)
		add(model, PANEL, Vector3.new(CELL * 2, 1.5, CELL - 1), 0, 0.5)
		add(model, PANEL, Vector3.new(CELL * 2 - 1, 1.5, CELL), 0, 0.5)
		add(model, PANEL, Vector3.new(CELL * 2 - 1, 2.5, CELL - 1), 0, 0)
	end,

	Window = function(model)
		addWindow(model, WOOD, THICKNESS, 0.5, 3, 7)
	end,

	ReinforcedWindow = function(model)
		addWindow(model, IRON, 0.8, 0.7, 3, 7)
	end,

	SteelWindow = function(model)
		addWindow(model, STEEL, THICKNESS, 0.3, 1, 8)
	end,

	EdgelessGlass = function(model)
		add(model, GLASS, Vector3.new(CELL, WALL, 0.3), 0, 0)
	end,

	EdgelessGlassSlope = function(model)
		add(model, GLASS, Vector3.new(0.3, WALL, CELL), 0, 0, "WedgePart").CFrame *= CFrame.Angles(0, math.pi / 2, 0)
	end,

	SmallEdgelessGlass = function(model)
		add(model, GLASS, Vector3.new(CELL / 2, WALL, 0.3), 0, 0)
	end,

	LargeEdgelessGlass = function(model)
		add(model, GLASS, Vector3.new(CELL * 2, WALL, 0.3), 0, 0)
	end,

	Truss = function(model)
		-- Trusses only come in multiples of 2, so plates make up the rest
		add(model, STEEL, Vector3.new(2, 0.5, 2), 0, 0)
		add(model, STEEL, Vector3.new(2, 8, 2), 0, 0.5, "TrussPart")
		add(model, STEEL, Vector3.new(2, WALL - 8.54, 2), 0, 8.5)
	end,

	SteelBeam = function(model)
		addBeam(model, CELL * 2, 1.4)
	end,

	LargeSteelBeam = function(model)
		addBeam(model, CELL * 4, 2)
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

	-- Only pictures, for the menus
	Boat = function(model)
		add(model, BIRCH, Vector3.new(2.4, 0.2, 2), -0.6, 0.3)
		add(model, BIRCH, Vector3.new(1, 0.2, 1.1), 1, 0.3)
		add(model, WOOD, Vector3.new(0.3, 1.5, 2.3), -1.8, 0)
		add(model, WOOD, Vector3.new(0.4, 1.7, 0.4), 2.1, 0)

		-- Planks along both sides, which meet at the bow
		for side = -1, 1, 2 do
			local straight = CFrame.new(-0.6, 0, side)
			local bow = CFrame.new(1.3, 0, side * 0.5) * CFrame.Angles(0, side * math.rad(32), 0)
			for length, at in { [2.4] = straight, [1.9] = bow } do
				local function addPlank(look: Look, height: number, width: number, y: number)
					local plank = add(model, look, Vector3.new(length, height, width), 0, y)
					plank.CFrame = at * plank.CFrame
				end
				addPlank(PANEL, 1.2, 0.2, 0)
				addPlank(WOOD, 0.1, 0.24, 0.5)
				addPlank(TRIM, 0.25, 0.4, 1.1)
			end
		end

		-- The mast, with a sail that gets narrower
		add(model, WOOD, Vector3.new(0.25, 4.1, 0.25), 0.6, 0.3)
		for i = 0, 2 do
			local width = 2.1 - i * 0.45
			add(model, CANVAS, Vector3.new(width, 0.75, 0.15), 0.45 - width / 2, 1.65 + i * 0.75)
		end
		add(model, PANEL, Vector3.new(2.4, 0.15, 0.25), -0.6, 1.5)
		add(model, RED, Vector3.new(0.7, 0.35, 0.1), 0.95, 3.95)
	end,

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

function PartModels.Create(name: string): Model
	local model = Instance.new("Model")
	if builders[name] then
		builders[name](model)
	else
		local def = ItemDefs[name]
		local footprint = def and def.Size
		local size = if footprint then Vector3.new(footprint.X * CELL, 2.5, footprint.Y * CELL) else Vector3.one
		add(model, LOOT, size, 0, 0)
	end
	model.WorldPivot = CFrame.identity
	return model
end

-- The same, to hold in a hand.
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
