--!strict
--[[
	Builds the model of a ship part, standing on the origin. Shared, so the client
	can preview it. All grey-box until there are real models.
]]

local Grid = require(script.Parent:WaitForChild("Grid"))
local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))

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
local STEEL: Look = { Color = Color3.fromRGB(84, 87, 92), Material = Enum.Material.SmoothPlastic }
local GLASS: Look = { Color = Color3.fromRGB(225, 240, 246), Material = Enum.Material.Glass, Transparency = 0.5 }
local CLOTH: Look = { Color = Color3.fromRGB(196, 58, 58), Material = Enum.Material.Fabric }
local LEATHER: Look = { Color = Color3.fromRGB(122, 72, 48), Material = Enum.Material.Leather }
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

	-- Only pictures, for the menus
	Hammer = function(model)
		add(model, PANEL, Vector3.new(0.7, 4, 0.7), 0, 0)
		add(model, STEEL, Vector3.new(3, 1.3, 1.3), 0, 3.4)
	end,

	Backpack = function(model)
		add(model, CLOTH, Vector3.new(3, 3.6, 1.6), 0, 0)
		add(model, LEATHER, Vector3.new(3.2, 1, 1.9), 0, 2.7)
		add(model, LEATHER, Vector3.new(2, 1.3, 2.3), 0, 0.4)
		add(model, LEATHER, Vector3.new(1, 0.5, 0.4), 0, 3.7)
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

return PartModels
