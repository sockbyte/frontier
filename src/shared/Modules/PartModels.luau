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

local THICKNESS = 0.5
local FRAME = Vector3.new(0.25, 0.5, 0.75) -- Around doors, sticking out of the partition

-- What partitions and doors look like in pictures, as that's up to who's drawing them
local EXAMPLE: { Grid.Level } = { { Height = 0, From = 0, To = 7 }, { Height = 6, From = 0, To = 7 } }

type Look = { Color: Color3, Material: Enum.Material }

local WOOD: Look = { Color = Color3.fromRGB(112, 82, 64), Material = Enum.Material.Wood }
local TRIM: Look = { Color = Color3.fromRGB(138, 80, 54), Material = Enum.Material.Wood }
local PANEL: Look = { Color = Color3.fromRGB(168, 130, 102), Material = Enum.Material.Wood }
local BIRCH: Look = { Color = Color3.fromRGB(205, 189, 145), Material = Enum.Material.Wood }
local BARK: Look = { Color = Color3.fromRGB(94, 74, 64), Material = Enum.Material.Wood }
local IRON: Look = { Color = Color3.fromRGB(116, 112, 116), Material = Enum.Material.SmoothPlastic }
local BLADE: Look = { Color = Color3.fromRGB(196, 200, 208), Material = Enum.Material.SmoothPlastic }
local STEEL: Look = { Color = Color3.fromRGB(84, 87, 92), Material = Enum.Material.SmoothPlastic }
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

-- An upright triangle with its square corner at a point, going this far across and up from it.
local function addTriangle(model: Model, x: number, y: number, across: number, up: number): ()
	if math.abs(across) < 0.01 then
		return
	end
	local block = add(model, WOOD, Vector3.new(THICKNESS, math.abs(up), math.abs(across)), 0, 0, "WedgePart")
	local rise, run = Vector3.yAxis * math.sign(up), Vector3.xAxis * -math.sign(across)
	block.CFrame = CFrame.fromMatrix(Vector3.new(x + across / 2, y + up / 2, 0), rise:Cross(run), rise, run)
end

-- A door's frame, from its near side. The top one hangs just below the deck, so it's passed through.
local function addFrame(model: Model, name: string, levels: { Grid.Level }): ()
	local width, bottom, top = PartDefs[name].Opening :: number, levels[1].Height, levels[#levels].Height
	local side = Vector3.new(FRAME.X, top - bottom, FRAME.Z)
	add(model, TRIM, side, side.X / 2, bottom)
	add(model, TRIM, side, width - side.X / 2, bottom)
	add(model, TRIM, Vector3.new(width - side.X * 2, FRAME.Y, FRAME.Z), width / 2, top - FRAME.Y).CanCollide = false
end

-- Goes along X, and is split up by its doors. Its blocks say which door they belong to.
local function addPartition(model: Model, levels: { Grid.Level }, openings: { Grid.Opening }): ()
	local sorted = table.clone(openings)
	table.sort(sorted, function(a: Grid.Opening, b: Grid.Opening)
		return a.X < b.X
	end)

	for i = 0, #sorted do
		local before, after = sorted[i], sorted[i + 1]
		local near = before and before.X + PartDefs[before.N].Opening :: number
		for j = 1, #levels - 1 do
			local low, high = levels[j], levels[j + 1]
			local height = high.Height - low.Height
			local lowFrom, highFrom = near or low.From, near or high.From
			local lowTo, highTo = after and after.X or low.To, after and after.X or high.To
			local from, to = math.max(lowFrom, highFrom), math.min(lowTo, highTo)
			if to - from > 0.01 then
				add(model, WOOD, Vector3.new(to - from, height, THICKNESS), (from + to) / 2, low.Height)
			end

			-- What's left where an end leans, which is further out either at the bottom or at the top
			for _, ends in { { from, lowFrom, highFrom }, { to, lowTo, highTo } } do
				local x, lean = ends[1], ends[2] + ends[3] - 2 * ends[1]
				if ends[3] == x then
					addTriangle(model, x, low.Height, lean, height)
				else
					addTriangle(model, x, high.Height, lean, -height)
				end
			end
		end
	end

	-- Round ends close the corners between partitions. The ones in the hull lean instead.
	local bottom, top = levels[1], levels[#levels]
	for _, ends in { { bottom.From, top.From }, { bottom.To, top.To } } do
		if ends[1] == ends[2] then
			local post = addRoll(model, WOOD, top.Height - bottom.Height - 0.02, THICKNESS, 0, 0)
			post.CFrame = CFrame.new(ends[1], bottom.Height + post.Size.X / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		end
	end

	for i, opening in openings do
		local frame = Instance.new("Model")
		addFrame(frame, opening.N, levels)
		for _, block in frame:GetChildren() :: { any } do
			block.CFrame += Vector3.xAxis * opening.X
			block:SetAttribute("Opening", i)
			block.Parent = model
		end
	end
end

local builders: { [string]: (Model, { Grid.Level }, { Grid.Opening }) -> () } = {
	Partition = addPartition,

	Chest = function(model)
		-- The panels run through it and stick out just enough to show on both sides
		add(model, TRIM, Vector3.new(5.9, 2.45, 2.9), 0, 0)
		add(model, PANEL, Vector3.new(6, 1.5, 2), 0, 0.5)
		add(model, PANEL, Vector3.new(5, 1.5, 3), 0, 0.5)
		add(model, PANEL, Vector3.new(5, 2.5, 2), 0, 0)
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

-- Partitions need a shape (see Grid.GetLevels), and so do their doors to be as high.
function PartModels.Create(name: string, levels: { Grid.Level }?, openings: { Grid.Opening }?): Model
	local model = Instance.new("Model")
	if builders[name] then
		builders[name](model, levels or EXAMPLE, openings or {})
	elseif PartDefs[name] and PartDefs[name].Opening then
		addFrame(model, name, levels or EXAMPLE)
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
	local model = PartModels.Create(part.N, part.X2 and Grid.GetLevels(ship.Class, part), part.Openings)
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
