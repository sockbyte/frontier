--!strict
-- What build mode draws on the ship: the grid, the ghost of what's being placed, and
-- only the floors up to the one being built on. Nobody else sees any of it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local PartModels = require(Modules:WaitForChild("PartModels"))
local ShipDefs = require(Modules:WaitForChild("ShipDefs"))
local UI = require(Modules:WaitForChild("UI"))
local Util = require(Modules:WaitForChild("Util"))

local peek = Fusion.peek :: (any) -> any -- Its own type trips up the checker

local Preview = {}

local ship: Model
local topFloor = math.huge
local lines: WireframeHandleAdornment
local added: RBXScriptConnection
local ghost: Model? = nil

-- Off without a model, or it would color the whole workspace
local highlight =
	Util.createHighlight({ FillTransparency = 0.4, OutlineTransparency = 1, Parent = workspace, Enabled = false })

local function drawLines(class: string): WireframeHandleAdornment
	local adornment = Instance.new("WireframeHandleAdornment")
	adornment.Color3 = Color3.new()
	adornment.Transparency = 0.6
	adornment.SizeRelativeOffset = Vector3.yAxis -- The deck's surface

	local squares = ShipDefs[class].Grid
	local half = squares * Grid.CellSize / 2
	for i = 0, squares.X do
		local x = i * Grid.CellSize - half.X
		adornment:AddLine(Vector3.new(x, 0, -half.Y), Vector3.new(x, 0, half.Y))
	end
	for i = 0, squares.Y do
		local z = i * Grid.CellSize - half.Y
		adornment:AddLine(Vector3.new(-half.X, 0, z), Vector3.new(half.X, 0, z))
	end
	return adornment
end

local function updateFloors(): ()
	for _, model in ship:GetChildren() do
		local floor = Grid.GetFloor(model.Name)
		if floor then
			for _, block in model:GetChildren() do
				if block:IsA("BasePart") then
					block.LocalTransparencyModifier = if floor > topFloor then 1 else 0
				end
			end
		end
	end
end

local function clearGhost(): ()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
end

function Preview.Start(model: Model, class: string): ()
	ship = model
	lines = drawLines(class)
	lines.Adornee = ship.PrimaryPart :: BasePart
	lines.Parent = ship.PrimaryPart
	added = ship.DescendantAdded:Connect(updateFloors)
end

function Preview.Stop(): ()
	added:Disconnect()
	lines:Destroy()
	Preview.Highlight(nil, false)
	topFloor = math.huge
	updateFloors()
end

function Preview.SetFloor(floor: number): ()
	topFloor = floor
	lines.CFrame = CFrame.new(0, (floor - 1) * Grid.FloorHeight + 0.05, 0)
	updateFloors()
end

-- The models of the parts that aren't hidden.
function Preview.GetVisible(): { Instance }
	local visible = {}
	for _, model in ship:GetChildren() do
		local floor = Grid.GetFloor(model.Name)
		if floor and floor <= topFloor then
			table.insert(visible, model)
		end
	end
	return visible
end

-- Colors a model by whether it can be used, or nothing if it's nil.
function Preview.Highlight(model: Model?, isAllowed: boolean): ()
	if model ~= ghost then
		clearGhost()
	end
	highlight.Adornee = model
	highlight.Enabled = model ~= nil
	highlight.FillColor = peek(if isAllowed then UI.Colors.Good else UI.Colors.Bad)
end

function Preview.ShowGhost(data: Grid.Ship, part: Grid.Part, isAllowed: boolean): ()
	if not ghost or ghost.Name ~= part.N then
		clearGhost()
		local model = PartModels.Create(part.N)
		model.Name = part.N
		for _, block in model:GetChildren() :: { any } do
			block.CanCollide = false
			block.Transparency = 0 -- Highlights can skip see-through parts
		end
		model.Parent = workspace
		ghost = model
	end

	local deck = ship.PrimaryPart :: BasePart
	local model = ghost :: Model
	model:PivotTo(deck.CFrame * CFrame.new(0, deck.Size.Y / 2, 0) * Grid.GetOffset(data, part))
	Preview.Highlight(model, isAllowed)
end

return Preview
