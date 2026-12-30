--!strict
--[[
	Builds the model of a ship part, standing on the origin. Shared, so the client
	can preview it. All grey-box until there are real models.
]]

local Grid = require(script.Parent:WaitForChild("Grid"))
local ItemDefs = require(script.Parent:WaitForChild("ItemDefs"))
local PartDefs = require(script.Parent:WaitForChild("PartDefs"))

local CELL = Grid.CellSize
local WALL = Grid.FloorHeight
local THICKNESS = 0.5
local ROOF = 2

local WOOD = Color3.fromRGB(163, 122, 78)
local BARK = Color3.fromRGB(74, 62, 66)
local LOOT = Color3.fromRGB(214, 170, 72)

local PartModels = {}

local function add(model: Model, size: Vector3, x: number, y: number, class: ("Part" | "WedgePart")?): BasePart
	local block = Instance.new(class or "Part" :: any) :: BasePart
	block.Size = size
	block.CFrame = CFrame.new(x, y + size.Y / 2, 0)
	block.Color = WOOD
	block.Anchored = true
	block.Parent = model
	return block
end

local builders: { [string]: (Model) -> () } = {
	Wall = function(model)
		add(model, Vector3.new(CELL, WALL, THICKNESS), 0, 0)
	end,

	Window = function(model)
		add(model, Vector3.new(CELL, 3, THICKNESS), 0, 0)
		add(model, Vector3.new(CELL, WALL - 6, THICKNESS), 0, 6)
		local glass = add(model, Vector3.new(CELL, 3, 0.2), 0, 3)
		glass.Color = Color3.fromRGB(170, 210, 225)
		glass.Transparency = 0.6
	end,

	Door = function(model)
		add(model, Vector3.new(0.5, WALL, THICKNESS), 0.25 - CELL, 0)
		add(model, Vector3.new(0.5, WALL, THICKNESS), CELL - 0.25, 0)
		add(model, Vector3.new(CELL * 2 - 1, WALL - 7, THICKNESS), 0, 7)
	end,

	Floor = function(model)
		-- Hangs below its floor, and just under the tops of the walls there so they don't flicker
		add(model, Vector3.new(CELL, 0.5, CELL), 0, -0.52)
	end,

	Log = function(model)
		add(model, Vector3.new(4.5, 1.2, 1.2), 0, 0).Color = BARK
		add(model, Vector3.new(4.6, 0.8, 0.8), 0, 0.2)
	end,

	Roof = function(model)
		add(model, Vector3.new(CELL, ROOF, CELL), 0, 0)
	end,

	RoofSlope = function(model)
		add(model, Vector3.new(CELL, ROOF, CELL), 0, 0, "WedgePart")
	end,

	Stairs = function(model)
		add(model, Vector3.new(CELL, Grid.FloorHeight, CELL * 3), 0, 0, "WedgePart")
	end,
}

function PartModels.Create(name: string): Model
	local model = Instance.new("Model")
	if builders[name] then
		builders[name](model)
	else
		local def = PartDefs[name] or ItemDefs[name] :: any
		local size = if def and def.Size then Vector3.new(def.Size.X * CELL, 2.5, def.Size.Y * CELL) else Vector3.one
		local block = add(model, size, 0, 0)
		block.Color = if ItemDefs[name] then LOOT else WOOD
	end
	model.WorldPivot = CFrame.identity
	return model
end

return PartModels
