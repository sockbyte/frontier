--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Replion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Replion"))

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Carry = require(Modules:WaitForChild("Carry"))
local Grid = require(Modules:WaitForChild("Grid"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local Loot = require(Modules:WaitForChild("Loot"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local PartModels = require(Modules:WaitForChild("PartModels"))
local Ships = require(Modules:WaitForChild("Ships"))
local Stacks = require(Modules:WaitForChild("Stacks"))
local Util = require(Modules:WaitForChild("Util"))
local VoyageDefs = require(Modules:WaitForChild("VoyageDefs"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local PILE_SIZE = 12 -- The most items that show on the hold

local ShipService = {}

-- Ship models, named after their captain's UserId
local ships = Instance.new("Folder")
ships.Name = "Ships"
ships.Parent = workspace

-- Spawned ships' data, for everyone to see. Channels are "Ship" and the captain's UserId.
local replions: { [number]: Replion.ServerReplion } = {}

local function save(captain: Player, data: Grid.Ship): ()
	PlayerDataService:Set(captain, "Ship", data)
	local replion = replions[captain.UserId]
	if replion then
		replion:Set("Ship", data)
	end
end

-- Adds materials to a copy of a ship's data, or takes them if `times` is negative.
local function addMaterials(data: Grid.Ship, materials: { [string]: number }, times: number): ()
	for name, amount in materials do
		data.Materials[name] = (data.Materials[name] or 0) + amount * times
	end
end

local function attach(ship: Model, model: PVInstance, offset: CFrame): ()
	local deck = ship.PrimaryPart :: BasePart
	Util.attach(deck, model, deck.CFrame * CFrame.new(0, deck.Size.Y / 2, 0) * offset)
	model.Parent = ship
end

local function addPart(ship: Model, data: Grid.Ship, part: Grid.Part): ()
	local model = PartModels.CreatePart(data, part)
	model.Name = Grid.GetKey(part)
	attach(ship, model, model:GetPivot())

	local def = PartDefs[part.N]
	if def and def.Slots then
		Util.createPrompt(model:FindFirstChildWhichIsA("BasePart") :: BasePart):AddTag("ChestPrompt")
	end
end

-- Piles the ship's wood on the hold as logs, four to a layer. Other materials don't show yet.
local function showMaterials(ship: Model, materials: { [string]: number }): ()
	local old = ship:FindFirstChild("Pile")
	if old then
		old:Destroy()
	end

	local pile = Instance.new("Model")
	pile.Name = "Pile"
	pile.Parent = ship
	local hold = ship:FindFirstChild("Hold") :: BasePart
	for i = 0, math.min(materials.Wood or 0, PILE_SIZE) - 1 do
		local model = PartModels.Create("Log")
		local offset = CFrame.new(0, hold.Size.Y / 2 + math.floor(i / 4) * 1.2, (i % 4 - 1.5) * 1.25)
		Util.attach(ship.PrimaryPart :: BasePart, model, hold.CFrame * offset)
		model.Parent = pile
	end
end

-- A hull that moves as one. Its model says where its Spawn and Hold are.
local function buildHull(class: string): Model
	local ship = PartModels.CreateHull(class)
	local deck = ship.PrimaryPart :: BasePart
	for _, block in ship:GetChildren() :: { any } do
		if block ~= deck then
			Util.attach(deck, block, block:GetPivot())
		end
	end
	return ship
end

-- Puts the materials a player carries on a ship.
local function storeHeld(player: Player, captainId: number): ()
	local captain = Players:GetPlayerByUserId(captainId) -- They may have rejoined since it spawned
	local held, count = Carry.Get(player)
	local materials = held and ItemDefs[held].Materials
	if captain and materials and ShipService:AddMaterials(captain, materials, count) then
		CarryService:Take(player)
	end
end

function ShipService:Get(captainId: number): Model?
	return Ships.Get(captainId)
end

function ShipService:Spawn(captain: Player, cframe: CFrame): Model
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship

	local ship = buildHull(data.Class)
	ship.Name = tostring(captain.UserId)
	ship.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	for _, part in data.Parts do
		addPart(ship, data, part)
	end
	showMaterials(ship, data.Materials)

	-- Without anything to put on it, it opens a menu instead (see BackpackController)
	local captainId = captain.UserId
	local prompt = Util.createPrompt(ship:FindFirstChild("Hold") :: BasePart)
	prompt:AddTag("ChestPrompt")
	prompt.Triggered:Connect(function(player: Player)
		storeHeld(player, captainId)
	end)

	ship:PivotTo(cframe)
	ship.Parent = ships
	replions[captainId] = Replion.Server.new({
		Channel = `Ship{captainId}`,
		ReplicateTo = "All",
		Data = { Ship = data },
	})

	return ship
end

function ShipService:Despawn(captainId: number): ()
	local ship = ShipService:Get(captainId)
	if ship then
		ship:Destroy()
		replions[captainId]:Destroy()
		replions[captainId] = nil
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
	-- Building resets the owner, and a player getting the ship would throw everyone off
	local keepingOwner = RunService.Heartbeat:Connect(function()
		if deck:IsDescendantOf(workspace) and deck:GetNetworkOwnershipAuto() then
			deck:SetNetworkOwner(nil)
		end
	end)

	local tween = TweenService:Create(
		position,
		TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ Position = goal.Position }
	)
	tween:Play()
	tween.Completed:Wait()

	keepingOwner:Disconnect()
	deck.Anchored = true
	attachment:Destroy()
end

function ShipService:AddMaterials(captain: Player, materials: { [string]: number }, times: number): boolean
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	if not data then
		return false
	end

	local new = Util.deepcopy(data)
	addMaterials(new, materials, times)
	save(captain, new)

	local ship = ShipService:Get(captain.UserId)
	if ship then
		showMaterials(ship, new.Materials)
	end
	return true
end

-- Who shares the sale of loot found now. It's all the captain's if they aren't on a voyage.
function ShipService:GetLootCrew(captain: Player): VoyageDefs.Crew?
	local voyage = PlayerDataService:Get(captain, "Voyage") :: VoyageDefs.Voyage?
	return if voyage and voyage.Ring ~= 0 then voyage.Crew else nil
end

-- Only takes the part's cost from the ship if `isPaid`.
function ShipService:PlacePart(captain: Player, part: Grid.Part, isPaid: boolean?): boolean
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	if not data or not Grid.CanPlace(data, part) or (isPaid and not Grid.CanAfford(data, Grid.GetCost(part))) then
		return false
	end

	if ItemDefs[part.N] then
		part.Crew = ShipService:GetLootCrew(captain)
	end

	local new = Util.deepcopy(data)
	table.insert(new.Parts, part)
	if isPaid then
		addMaterials(new, Grid.GetCost(part), -1)
	end
	save(captain, new)

	local ship = ShipService:Get(captain.UserId)
	if ship then
		addPart(ship, data, part)
		showMaterials(ship, new.Materials)
	end
	return true
end

-- Moves the part with this key somewhere else on the ship, as it is.
function ShipService:MovePart(captain: Player, key: string, x: number, y: number, f: number, r: number): boolean
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	local part = data and Grid.FindPart(data, key)
	if not data or not part then
		return false
	end

	local new, moved = Grid.Without(data, part), table.clone(part)
	moved.X, moved.Y, moved.F, moved.R = x, y, f, r
	if not Grid.CanPlace(new, moved) then
		return false
	end
	table.insert(new.Parts, moved)
	save(captain, new)

	local ship = ShipService:Get(captain.UserId)
	if ship then
		(ship:FindFirstChild(key) :: Instance):Destroy()
		addPart(ship, data, moved)
	end
	return true
end

-- Removes the part with this key (see Grid.GetKey), refunds its cost and returns it.
function ShipService:RemovePart(captain: Player, key: string): Grid.Part?
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	local part = data and Grid.FindPart(data, key)
	if not data or not part or not Grid.CanRemove(data, part) then
		return nil
	end

	local new = Util.deepcopy(data)
	table.remove(new.Parts, table.find(data.Parts, part))
	if PartDefs[part.N] then
		addMaterials(new, Grid.GetCost(part), 1)
	end
	save(captain, new)

	local ship = ShipService:Get(captain.UserId)
	if ship then
		(ship:FindFirstChild(key) :: Instance):Destroy()
		showMaterials(ship, new.Materials)
	end
	return part
end

-- Changes a wall's doors and windows, and takes or refunds the difference.
local function setOpenings(captain: Player, data: Grid.Ship, wall: Grid.Part, openings: { Grid.Opening }): ()
	local new, changed = Util.deepcopy(data), table.clone(wall)
	changed.Openings = openings
	new.Parts[table.find(data.Parts, wall) :: number] = changed
	addMaterials(new, Grid.GetCost(wall), 1)
	addMaterials(new, Grid.GetCost(changed), -1)
	save(captain, new)

	local ship = ShipService:Get(captain.UserId)
	if ship then
		(ship:FindFirstChild(Grid.GetKey(wall)) :: Instance):Destroy()
		addPart(ship, new, changed)
		showMaterials(ship, new.Materials)
	end
end

-- Cuts a door or window into the wall with this key.
function ShipService:AddOpening(captain: Player, key: string, opening: Grid.Opening): boolean
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	local wall = data and Grid.FindPart(data, key)
	if
		not data
		or not wall
		or not Grid.CanOpen(wall, opening)
		or not Grid.CanAfford(data, PartDefs[opening.N].Cost)
	then
		return false
	end

	local openings = table.clone(wall.Openings or {})
	table.insert(openings, opening)
	setOpenings(captain, data, wall, openings)
	return true
end

-- Fills up the door or window here.
function ShipService:RemoveOpening(captain: Player, key: string, x: number, y: number): boolean
	local data = PlayerDataService:Get(captain, "Ship") :: Grid.Ship?
	local wall = data and Grid.FindPart(data, key)
	local index = wall and Grid.FindOpening(wall, x, y)
	if not data or not wall or not index then
		return false
	end

	local openings = table.clone(wall.Openings :: { Grid.Opening })
	table.remove(openings, index)
	setOpenings(captain, data, wall, openings)
	return true
end

-- Lets a player build on the captain's ship, or stops them.
function ShipService:SetBuilder(captain: Player, userId: number, canBuild: boolean): ()
	local new = Util.deepcopy(PlayerDataService:Get(captain, "Ship") :: Grid.Ship)
	local index = table.find(new.Builders, userId)
	if canBuild and not index then
		table.insert(new.Builders, userId)
	elseif index and not canBuild then
		table.remove(new.Builders, index)
	end
	save(captain, new)
end

-- Changes what's in a chest.
function ShipService:SetItems(captain: Player, key: string, items: { Grid.Stack }): ()
	local new = Util.deepcopy(PlayerDataService:Get(captain, "Ship") :: Grid.Ship)
	local part = Grid.FindPart(new, key) :: Grid.Part
	part.Items = items
	save(captain, new)
end

-- Puts everything in a chest, even if it's full. Returns false if there's no chest with this key.
function ShipService:AddItems(captain: Player, key: string, stacks: { Grid.Stack }): boolean
	local part = Grid.FindPart(PlayerDataService:Get(captain, "Ship") :: Grid.Ship, key)
	if not part or not PartDefs[part.N] or not PartDefs[part.N].Slots then
		return false
	end

	local items = Util.deepcopy(part.Items or {})
	for _, stack in stacks do
		Stacks.Add(items, stack, math.huge)
	end
	ShipService:SetItems(captain, key, items)
	return true
end

-- Removes something placed from a copy of a ship's data, and its model.
local function takePlaced(captain: Player, data: Grid.Ship, index: number): ()
	local part = table.remove(data.Parts, index) :: Grid.Part
	local ship = ShipService:Get(captain.UserId)
	local model = ship and ship:FindFirstChild(Grid.GetKey(part))
	if model then
		model:Destroy()
	end
end

-- Counts a crew's loot on the ship, by name.
function ShipService:CountLoot(captain: Player, crew: VoyageDefs.Crew): { [string]: number }
	local counts: { [string]: number } = {}
	local function count(name: string, quantity: number, owners: VoyageDefs.Crew?)
		if Loot.Matches(name, owners, Loot.GetKey(name, crew)) then
			counts[name] = (counts[name] or 0) + quantity
		end
	end
	for _, part in (PlayerDataService:Get(captain, "Ship") :: Grid.Ship).Parts do
		count(part.N, 1, part.Crew)
		for _, stack in part.Items or {} do
			count(stack.N, stack.Q, stack.Crew)
		end
	end
	return counts
end

-- Takes the salvage fee from what a voyage's crew brought aboard, newest first.
function ShipService:TakeSalvage(captain: Player, voyage: VoyageDefs.Voyage): ()
	local fees = ShipService:CountLoot(captain, voyage.Crew)
	for name, count in fees do
		local haul = math.max(0, count - (voyage.Owned[name] or 0))
		fees[name] = math.floor(haul * VoyageDefs.SalvageFee + math.random()) -- So one item is a fair gamble
	end

	local new = Util.deepcopy(PlayerDataService:Get(captain, "Ship") :: Grid.Ship)
	local function take(name: string, quantity: number, owners: VoyageDefs.Crew?): number
		if not Loot.Matches(name, owners, Loot.GetKey(name, voyage.Crew)) then
			return 0
		end
		local taken = math.min(fees[name], quantity)
		fees[name] -= taken
		return taken
	end
	for i = #new.Parts, 1, -1 do
		local part = new.Parts[i]
		local items = part.Items or {}
		for j = #items, 1, -1 do
			Stacks.Take(items, j, take(items[j].N, items[j].Q, items[j].Crew))
		end
		if take(part.N, 1, part.Crew) > 0 then
			takePlaced(captain, new, i)
		end
	end
	save(captain, new)
end

-- Moves what's sold from the chests into `sold` (see Loot.Matches). Items placed on the
-- grid have to be sold by key, as they may be there as decoration.
function ShipService:TakeLoot(captain: Player, sold: { Grid.Stack }, key: string?): ()
	local new = Util.deepcopy(PlayerDataService:Get(captain, "Ship") :: Grid.Ship)
	local before = #sold
	for i = #new.Parts, 1, -1 do
		local part = new.Parts[i]
		if key and Loot.Matches(part.N, part.Crew, key) then
			table.insert(sold, { N = part.N, Q = 1, Crew = part.Crew })
			takePlaced(captain, new, i)
		elseif part.Items then
			Loot.Take(part.Items, sold, key)
		end
	end
	if #sold > before then
		save(captain, new)
	end
end

-- Materials go to the hold by themselves when their carrier comes aboard their crew's ship.
-- They can still be taken back out there.
function ShipService:Start(): ()
	local aboard: { [Player]: number? } = {}
	Players.PlayerRemoving:Connect(function(player: Player)
		aboard[player] = nil
	end)
	while true do
		for _, player in Players:GetPlayers() do
			local captainId = Ships.GetAboard(player)
			if captainId ~= aboard[player] then
				aboard[player] = captainId
				if captainId and captainId == Ships.GetCaptainId(player) then
					storeHeld(player, captainId)
				end
			end
		end
		task.wait(0.25)
	end
end

return ShipService
