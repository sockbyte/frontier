--!strict
-- Lets players change the ship they're standing on: the captain and their builders
-- all of it, and the rest of the crew only to put down the loot they carry.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Carry = require(Modules:WaitForChild("Carry"))
local Grid = require(Modules:WaitForChild("Grid"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local Ships = require(Modules:WaitForChild("Ships"))
local BuildNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("BuildNetworking"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local ShipService = require(script.Parent:WaitForChild("ShipService"))

local BuildService = {}

-- Returns the captain of the ship the player is on and its data.
local function getShip(player: Player): (Player?, Grid.Ship?)
	local captainId = Ships.GetAboard(player)
	local captain = captainId and Players:GetPlayerByUserId(captainId)
	if not captain then
		return nil, nil
	end
	return captain, PlayerDataService:Get(captain, "Ship")
end

local function place(player: Player, name: string, x: number, y: number, f: number, r: number): boolean
	local captain, ship = getShip(player)
	if not captain or not ship then
		return false
	end

	local canBuild = Ships.CanBuild(player, captain.UserId, ship)
	local part: Grid.Part = { N = name, X = x, Y = y, F = f, R = r % 4 }
	if PartDefs[name] then
		return canBuild and ShipService:PlacePart(captain, part, true)
	end

	local isCrew = player:GetAttribute("CaptainId") == captain.UserId
	if (canBuild or isCrew) and Carry.Get(player) == name and ShipService:PlacePart(captain, part) then
		CarryService:Take(player)
		return true
	end
	return false
end

local function draw(
	player: Player,
	name: string,
	x: number,
	y: number,
	x2: number,
	y2: number,
	f: number,
	h: number,
	r: number
): boolean
	local captain, ship = getShip(player)
	return captain ~= nil
		and ship ~= nil
		and Ships.CanBuild(player, captain.UserId, ship)
		and PartDefs[name] ~= nil
		and PartDefs[name].Drawn ~= nil
		and ShipService:PlacePart(captain, Grid.Draw(name, Vector2.new(x, y), Vector2.new(x2, y2), f, h, r), true)
end

-- Returns the captain and the part, if the player may build there.
local function getPart(player: Player, key: string): (Player?, Grid.Part?)
	local captain, ship = getShip(player)
	if captain and ship and Ships.CanBuild(player, captain.UserId, ship) then
		return captain, Grid.FindPart(ship, key)
	end
	return nil, nil
end

local function move(player: Player, key: string, x: number, y: number, f: number, r: number): boolean
	local captain, part = getPart(player, key)
	return captain ~= nil
		and part ~= nil
		and ItemDefs[part.N] ~= nil
		and ShipService:MovePart(captain, key, x, y, f, r % 4)
end

-- Items stay on the ship, or taking one off would dodge splitting its sale.
local function remove(player: Player, key: string): boolean
	local captain, part = getPart(player, key)
	return captain ~= nil and part ~= nil and PartDefs[part.N] ~= nil and ShipService:RemovePart(captain, key) ~= nil
end

local function addOpening(player: Player, key: string, name: string, x: number, y: number): boolean
	local captain, wall = getPart(player, key)
	return captain ~= nil and wall ~= nil and ShipService:AddOpening(captain, key, { N = name, X = x, Y = y })
end

local function removeOpening(player: Player, key: string, x: number, y: number): boolean
	local captain, wall = getPart(player, key)
	return captain ~= nil and wall ~= nil and ShipService:RemoveOpening(captain, key, x, y)
end

local function setBuilder(captain: Player, userId: number, canBuild: boolean): boolean
	local isHere = Players:GetPlayerByUserId(userId) ~= nil
	if userId == captain.UserId or (canBuild and not isHere) or not ShipService:Get(captain.UserId) then
		return false
	end
	ShipService:SetBuilder(captain, userId, canBuild)
	return true
end

function BuildService:Init(): ()
	BuildNetworking.Place:Connect(place)
	BuildNetworking.Draw:Connect(draw)
	BuildNetworking.Move:Connect(move)
	BuildNetworking.Remove:Connect(remove)
	BuildNetworking.AddOpening:Connect(addOpening)
	BuildNetworking.RemoveOpening:Connect(removeOpening)
	BuildNetworking.SetBuilder:Connect(setBuilder)
end

return BuildService
