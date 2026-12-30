--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local PartModels = require(Modules:WaitForChild("PartModels"))
local ShipDefs = require(Modules:WaitForChild("ShipDefs"))
local Util = require(Modules:WaitForChild("Util"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local DECK_HEIGHT = 4
local DECK_MARGIN = Vector2.new(8, 24) -- Walking space around the grid

local ShipService = {}

-- Ship models, named after their captain's UserId
local ships = Instance.new("Folder")
ships.Name = "Ships"
ships.Parent = workspace

local function attach(ship: Model, model: PVInstance, offset: CFrame): ()
	local deck = ship.PrimaryPart :: BasePart
	model:PivotTo(deck.CFrame * CFrame.new(0, DECK_HEIGHT / 2, 0) * offset)
	for _, block in if model:IsA("BasePart") then { model } else model:GetChildren() :: any do
		Util.weld(block, deck) -- Kept in the block, so it goes when the block does
		block.Massless = true
		block.Anchored = false
	end
	model.Parent = ship
end

local function addPart(ship: Model, data: Grid.Ship, part: Grid.Part): ()
	local model = PartModels.Create(part.N)
	model.Name = Grid.GetKey(part)
	attach(ship, model, Grid.GetOffset(data, part))
end

-- Grey-box hull until there are real ship models. The bow points along -Z.
local function buildHull(class: string): Model
	local size = ShipDefs[class].Grid * Grid.CellSize + DECK_MARGIN

	local deck = Instance.new("Part")
	deck.Name = "Deck"
	deck.Size = Vector3.new(size.X, DECK_HEIGHT, size.Y)
	deck.Color = Color3.fromRGB(105, 80, 58)
	deck.Anchored = true

	local ship = Instance.new("Model")
	deck.Parent = ship
	ship.PrimaryPart = deck

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "Spawn"
	spawnLocation.Size = Vector3.new(6, 0.2, 6)
	attach(ship, spawnLocation, CFrame.new(0, spawnLocation.Size.Y / 2, size.Y / 2 - 5))

	return ship
end

function ShipService:Get(captainId: number): Model?
	return ships:FindFirstChild(tostring(captainId)) :: Model?
end

function ShipService:Spawn(captain: Player, cframe: CFrame): Model
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship

	local ship = buildHull(data.Class)
	ship.Name = tostring(captain.UserId)
	ship.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	for _, part in data.Parts do
		addPart(ship, data, part)
	end
	ship:PivotTo(cframe)
	ship.Parent = ships

	return ship
end

function ShipService:Despawn(captainId: number): ()
	local ship = ShipService:Get(captainId)
	if ship then
		ship:Destroy()
	end
end

--[[
	Sails a ship to a point, yielding until it gets there. The ship is moved by
	physics rather than by CFrame, so that it carries whoever is on deck.
]]
function ShipService:Sail(ship: Model, goal: CFrame, duration: number): ()
	local deck = ship.PrimaryPart :: BasePart

	local attachment = Instance.new("Attachment")
	attachment.Parent = deck

	local position = Instance.new("AlignPosition")
	position.Mode = Enum.PositionAlignmentMode.OneAttachment
	position.Attachment0 = attachment
	position.RigidityEnabled = true
	position.Position = deck.Position
	position.Parent = attachment

	local orientation = Instance.new("AlignOrientation")
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.Attachment0 = attachment
	orientation.RigidityEnabled = true
	orientation.CFrame = goal.Rotation
	orientation.Parent = attachment

	deck.Anchored = false
	deck:SetNetworkOwner(nil)

	local tween = TweenService:Create(
		position,
		TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ Position = goal.Position }
	)
	tween:Play()
	tween.Completed:Wait()

	deck.Anchored = true
	attachment:Destroy()
end

function ShipService:PlacePart(captain: Player, part: Grid.Part): boolean
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	if not data or not Grid.CanPlace(data, part) then
		return false
	end

	local new = Util.deepcopy(data)
	table.insert(new.Parts, part)
	PlayerDataService:Set(captain, "Ship", new)

	local ship = ShipService:Get(captain.UserId)
	if ship then
		addPart(ship, data, part)
	end
	return true
end

-- Removes the part with this key (see Grid.GetKey) and returns it.
function ShipService:RemovePart(captain: Player, key: string): Grid.Part?
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	if not data then
		return nil
	end

	for i, part in data.Parts do
		if Grid.GetKey(part) == key then
			if not Grid.CanRemove(data, part) then
				return nil
			end

			local new = Util.deepcopy(data)
			table.remove(new.Parts, i)
			PlayerDataService:Set(captain, "Ship", new)

			local ship = ShipService:Get(captain.UserId)
			local model = ship and ship:FindFirstChild(key)
			if model then
				model:Destroy()
			end
			return part
		end
	end
	return nil
end

return ShipService
