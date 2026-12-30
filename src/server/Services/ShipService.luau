--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local ShipDefs = require(Modules:WaitForChild("ShipDefs"))
local Util = require(Modules:WaitForChild("Util"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local DECK_HEIGHT = 4
local DECK_MARGIN = Vector2.new(8, 24) -- Walking space around the grid

type ItemList = "Cargo" | "Decor"

local ShipService = {}

-- Ship models, named after their captain's UserId
local ships = Instance.new("Folder")
ships.Name = "Ships"
ships.Parent = workspace

local function attach(ship: Model, part: BasePart, offset: CFrame): ()
	local deck = ship.PrimaryPart :: BasePart
	part.CFrame = deck.CFrame * CFrame.new(0, (DECK_HEIGHT + part.Size.Y) / 2, 0) * offset
	part.Massless = true
	Util.weld(deck, part)
	part.Parent = ship
end

local function addItem(ship: Model, data: Grid.Ship, item: Grid.Item): ()
	local size = ItemDefs[item.N].Size * Grid.CellSize
	local part = Instance.new("Part")
	part.Name = `{item.X},{item.Y}`
	part.Size = Vector3.new(size.X, Grid.CellSize, size.Y)
	part.Color = Color3.fromRGB(163, 122, 78)
	attach(ship, part, Grid.GetOffset(data, item))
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
	attach(ship, spawnLocation, CFrame.new(0, 0, size.Y / 2 - 5))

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
	for _, items in { data.Cargo, data.Decor } do
		for _, item in items do
			addItem(ship, data, item)
		end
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

function ShipService:PlaceItem(captain: Player, list: ItemList, item: Grid.Item): boolean
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	if not data or not Grid.CanPlace(data, item) then
		return false
	end

	local new = Util.deepcopy(data)
	table.insert(if list == "Cargo" then new.Cargo else new.Decor, item)
	PlayerDataService:Set(captain, "Ship", new)

	local ship = ShipService:Get(captain.UserId)
	if ship then
		addItem(ship, data, item)
	end
	return true
end

-- Removes the item whose corner is at (x, y) and returns it.
function ShipService:RemoveItem(captain: Player, list: ItemList, x: number, y: number): Grid.Item?
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	if not data then
		return nil
	end

	local new = Util.deepcopy(data)
	local items = if list == "Cargo" then new.Cargo else new.Decor
	for i, item in items do
		if item.X == x and item.Y == y then
			table.remove(items, i)
			PlayerDataService:Set(captain, "Ship", new)

			local ship = ShipService:Get(captain.UserId)
			local part = ship and ship:FindFirstChild(`{x},{y}`)
			if part then
				part:Destroy()
			end
			return item
		end
	end
	return nil
end

return ShipService
