--!strict
-- What build mode draws on the ship: the grid, the ghost of what's being placed, and
-- only the floors up to the one being built on. Nobody else sees any of it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local PartModels = require(Modules:WaitForChild("PartModels"))
local UI = require(Modules:WaitForChild("UI"))
local Util = require(Modules:WaitForChild("Util"))

local peek = Fusion.peek :: (any) -> any -- Its own type trips up the checker

local Preview = {}

local ship: Model? = nil -- The one with hidden floors
local topFloor = math.huge
local added: RBXScriptConnection? = nil
local lines: WireframeHandleAdornment? = nil
local ghost: Model? = nil
local ghostKey = ""

-- Off without a model, or it would color the whole workspace
local highlight =
	Util.createHighlight({ FillTransparency = 0.4, OutlineTransparency = 1, Parent = workspace, Enabled = false })

local function getSurface(model: Model): CFrame
	return CFrame.new(0, (model.PrimaryPart :: BasePart).Size.Y / 2, 0)
end

-- Every stud across and along, up to the sides of the floor.
local function drawLines(class: string, floor: number): WireframeHandleAdornment
	local adornment = Instance.new("WireframeHandleAdornment")
	adornment.Color3 = Color3.new()
	adornment.Transparency = 0.75

	local first, last = Grid.GetRows(class, floor)
	local columns: { [number]: { From: number, To: number } } = {}
	for y = first, last do
		local halfWidth = Grid.GetHalfWidth(class, floor, y)
		adornment:AddLine(Vector3.new(-halfWidth, 0, y), Vector3.new(halfWidth, 0, y))
		for x = -math.floor(halfWidth), math.floor(halfWidth) do
			local column = columns[x]
			if column then
				column.To = y
			else
				columns[x] = { From = y, To = y }
			end
		end
	end
	for x, column in columns do
		adornment:AddLine(Vector3.new(x, 0, column.From), Vector3.new(x, 0, column.To))
	end
	return adornment
end

-- The hull's own blocks that cover the hold are tagged.
local function isHidden(child: Instance): boolean
	local floor = Grid.GetFloor(child.Name)
	return if floor then floor > topFloor else topFloor < 1 and child:HasTag("Upper")
end

local function updateFloors(): ()
	for _, child in if ship then (ship :: Model):GetChildren() else {} do
		local modifier = if isHidden(child) then 1 else 0
		for _, block in if child:IsA("BasePart") then { child } else child:GetChildren() :: { any } do
			if block:IsA("BasePart") then
				block.LocalTransparencyModifier = modifier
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

-- Hides everything above a floor, or nothing if it's infinite. Only one ship at a time.
function Preview.ShowFloors(model: Model?, floor: number): ()
	if model == ship and floor == topFloor then
		return
	elseif model ~= ship then
		topFloor = math.huge
		updateFloors()
		if added then
			added:Disconnect()
		end
		ship = model
		added = if model then model.DescendantAdded:Connect(updateFloors) else nil
	end
	topFloor = floor
	updateFloors()
end

-- Only until it's shown for another floor.
function Preview.ShowGrid(model: Model, class: string, floor: number): ()
	Preview.Stop()
	local new = drawLines(class, floor)
	new.CFrame = getSurface(model) + Vector3.yAxis * (Grid.GetFloorOffset(class, floor) + 0.05)
	new.Adornee = model.PrimaryPart :: BasePart
	new.Parent = model.PrimaryPart
	lines = new
end

function Preview.Stop(): ()
	if lines then
		lines:Destroy()
		lines = nil
	end
	Preview.Clear()
end

-- The models of the parts that aren't hidden.
function Preview.GetVisible(model: Model): { Instance }
	local visible = {}
	for _, child in model:GetChildren() do
		if Grid.GetFloor(child.Name) and not isHidden(child) then
			table.insert(visible, child)
		end
	end
	return visible
end

-- Colors a model by whether it can be used, instead of whatever was shown.
function Preview.Highlight(model: Model?, isAllowed: boolean): ()
	if model ~= ghost then
		clearGhost()
	end
	highlight.Adornee = model
	highlight.Enabled = model ~= nil
	highlight.FillColor = peek(if isAllowed then UI.Colors.Good else UI.Colors.Bad)
end

function Preview.Clear(): ()
	Preview.Highlight(nil, false)
end

-- Shows what `create` makes, which is only called again when the key changes.
local function showGhost(model: Model, key: string, create: () -> Model, offset: CFrame, isAllowed: boolean): ()
	if not ghost or ghostKey ~= key then
		clearGhost()
		local new = create()
		for _, block in new:GetChildren() :: { any } do
			block.CanCollide = false
			block.Transparency = 0 -- Highlights can skip see-through parts
		end
		new.Parent = workspace
		ghost, ghostKey = new, key
	end
	(ghost :: Model):PivotTo((model.PrimaryPart :: BasePart).CFrame * getSurface(model) * offset)
	Preview.Highlight(ghost, isAllowed)
end

-- Marks a corner of the grid, where drawing would start.
function Preview.ShowCorner(model: Model, class: string, corner: Vector2, floor: number): ()
	showGhost(model, "Corner", function()
		local new, ball = Instance.new("Model"), Instance.new("Part")
		ball.Shape = Enum.PartType.Ball
		ball.Size = Vector3.one * 0.6
		ball.Anchored = true
		ball.Parent = new
		return new
	end, CFrame.new(corner.X, Grid.GetFloorOffset(class, floor), corner.Y), true)
end

function Preview.ShowPart(model: Model, data: Grid.Ship, part: Grid.Part, isAllowed: boolean): ()
	local size = Grid.GetSize(part)
	showGhost(model, `{part.N} {size}`, function()
		return PartModels.Create(part.N, size)
	end, Grid.GetOffset(data, part), isAllowed)
end

function Preview.ShowOpening(
	model: Model,
	data: Grid.Ship,
	wall: Grid.Part,
	opening: Grid.Opening,
	isAllowed: boolean
): ()
	local offset = Grid.GetOpeningOffset((Grid.GetSize(wall) :: Vector3).X, opening)
	showGhost(model, opening.N, function()
		return PartModels.Create(opening.N)
	end, Grid.GetOffset(data, wall) * offset, isAllowed)
end

return Preview
