--!strict
--[[
	Brings ships into this island's server.

	Each ship gets a berth, which is a direction from the island:
		Transit  Anchored far out at sea along that direction, on a timer
		Docking  Moved to the harbor approach, then sails in
		Docked   At the island

	A ship's "Phase" and "ArrivesAt" attributes tell clients where it's at. Its
	crew's session state is "Transit" until it has docked.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TextChatService = game:GetService("TextChatService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Util = require(Modules:WaitForChild("Util"))
local VoyageDefs = require(Modules:WaitForChild("VoyageDefs"))
local Services = ServerScriptService:WaitForChild("Services")
local DockService = require(Services:WaitForChild("DockService"))
local PlayerDataService = require(Services:WaitForChild("PlayerDataService"))
local PlayerSessionService = require(Services:WaitForChild("PlayerSessionService"))
local ShipService = require(Services:WaitForChild("ShipService"))
local VoyageService = require(Services:WaitForChild("VoyageService"))

local TRANSIT_DISTANCE = 10000 -- From the island's center
local APPROACH_DISTANCE = 500 -- How far a ship sails to its dock
local DOCK_TIME = 20
local SHIP_HEIGHT = 4.5 -- Keeps the hold above the sea, which is at 0

local TransitService = {}

local berths: { Model } = {}
local voyages: { [number]: VoyageDefs.Voyage } = {} -- By captain

-- Where a ship waits out its transit, far from the island and the others.
local function berthAt(berth: number): CFrame
	return CFrame.Angles(0, berth / Players.MaxPlayers * 2 * math.pi, 0) * CFrame.new(0, SHIP_HEIGHT, TRANSIT_DISTANCE)
end

-- Every ship has at least one player, so there's always a free berth.
local function claimBerth(): number
	local berth = 1
	while berths[berth] and berths[berth].Parent do
		berth += 1
	end
	return berth
end

-- Sails in from straight behind the dock, so the ship never turns.
local function dock(ship: Model, captainId: number): ()
	local goal = DockService:Claim(ship)
	if not goal then
		return
	end

	local move = goal * CFrame.new(0, 0, APPROACH_DISTANCE) * ship:GetPivot():Inverse()
	ship:PivotTo(move * ship:GetPivot())
	for _, player in VoyageService:GetCrew(captainId) do
		local character = player.Character
		if character then
			character:PivotTo(move * character:GetPivot())
		end
	end

	ship:SetAttribute("Phase", "Docking")
	ShipService:Sail(ship, goal, DOCK_TIME)
	ship:SetAttribute("Phase", "Docked")
	for _, player in VoyageService:GetCrew(captainId) do
		PlayerSessionService:SetState(player, "Playing")
	end
end

local function startTransit(captain: Player, voyage: VoyageDefs.Voyage): ()
	local berth = claimBerth()
	local ship = ShipService:Spawn(captain, berthAt(berth))
	berths[berth] = ship
	voyages[captain.UserId] = voyage

	local isFirst = #voyage.Visited <= 1
	local duration = if isFirst then VoyageDefs.FirstTransitTime else VoyageDefs.Rings[voyage.Ring].TransitTime
	ship:SetAttribute("Phase", "Transit")
	ship:SetAttribute("Essence", voyage.Essence)
	ship:SetAttribute("ArrivesAt", workspace:GetServerTimeNow() + duration)
	task.delay(duration, dock, ship, captain.UserId)
end

local function board(player: Player, ship: Model, captainId: number): ()
	local voyage, userId = voyages[captainId], tostring(player.UserId)
	if player.UserId ~= captainId and not voyage.Crew[userId] then
		VoyageService:SendHome({ player })
		return
	end

	-- There's none when this place is played directly in Studio
	local color = voyage.Colors[userId]
	player:SetAttribute(
		"CrewColor",
		if color then Color3.fromHex(color) else Util.pickRandomUnique(VoyageDefs.CrewColors, 1)[1]
	)

	PlayerSessionService:SetState(player, if ship:GetAttribute("Phase") == "Docked" then "Playing" else "Transit")

	local spawnLocation = ship:FindFirstChild("Spawn") :: SpawnLocation
	if player.RespawnLocation ~= spawnLocation then
		ship:AddPersistentPlayer(player)
		player.RespawnLocation = spawnLocation
		player:LoadCharacterAsync()
	end
end

-- Sends the crew home if their captain isn't here in time.
local function awaitCaptain(captainId: number): ()
	task.delay(VoyageDefs.CaptainGrace, function()
		local crew = VoyageService:GetCrew(captainId)
		if #crew > 0 and not Players:GetPlayerByUserId(captainId) then
			VoyageService:SendHome(crew)
		end
	end)
end

local function onPlayerReady(player: Player): ()
	-- Playing this place directly in Studio makes you a captain
	local isStudio = RunService:IsStudio()
	if isStudio and not player:GetAttribute("CaptainId") then
		player:SetAttribute("CaptainId", player.UserId)
	end

	local captainId = player:GetAttribute("CaptainId") :: number?
	if not captainId then
		VoyageService:SendHome({ player })
		return
	end

	local ship = ShipService:Get(captainId)
	if ship then
		board(player, ship, captainId)
	elseif player.UserId ~= captainId then
		awaitCaptain(captainId)
	else
		local voyage = PlayerDataService:Get(player, "Voyage") :: VoyageDefs.Voyage
		if voyage.Ring == 0 and not isStudio then
			VoyageService:SendHome({ player })
			return
		end

		if voyage.Ring == 0 then
			voyage = Util.deepcopy(VoyageDefs.Docked)
			voyage.Essence = VoyageDefs.StartingEssence
			PlayerDataService:Set(player, "Voyage", voyage)
		end
		startTransit(player, voyage)
		for _, member in VoyageService:GetCrew(captainId) do
			task.spawn(board, member, ShipService:Get(captainId) :: Model, captainId)
		end
	end
end

local function onPlayerLeaving(player: Player): ()
	local captainId = player:GetAttribute("CaptainId") :: number?
	if not captainId then
		return
	end

	if player:GetAttribute("Knocked") then
		VoyageService:AddEssence(player, -VoyageDefs.DeathCost) -- Leaving is giving up
	end
	player:SetAttribute("CaptainId", nil) -- So GetCrew no longer counts them
	if #VoyageService:GetCrew(captainId) == 0 then
		ShipService:Despawn(captainId)
		voyages[captainId] = nil
	elseif player.UserId == captainId then
		awaitCaptain(captainId)
	end
end

-- CharacterAutoLoads is off in this place, so nobody spawns before their ship does.
local function onPlayerAdded(player: Player): ()
	player.CharacterAdded:Connect(function(character: Model)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Once(function()
			VoyageService:AddEssence(player, -VoyageDefs.DeathCost)
			task.wait(Players.RespawnTime)
			if player.Parent then
				player:LoadCharacterAsync()
			end
		end)
	end)
end

-- The captain whose crew a player can only talk to, or nil once they're at the island.
local function getPrivateChat(userId: number): number?
	local player = Players:GetPlayerByUserId(userId)
	local captainId = player and player:GetAttribute("CaptainId") :: number?
	local ship = captainId and ShipService:Get(captainId)
	return if ship and ship:GetAttribute("Phase") ~= "Transit" then nil else captainId
end

function TransitService:Init(): ()
	PlayerDataService.PlayerDataReady:Connect(onPlayerReady)
	PlayerDataService.PlayerLeaving:Connect(onPlayerLeaving)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

function TransitService:Start(): ()
	local general = TextChatService:WaitForChild("TextChannels"):WaitForChild("RBXGeneral") :: TextChannel
	general.ShouldDeliverCallback = function(message: TextChatMessage, target: TextSource)
		local source = message.TextSource
		return not source or getPrivateChat(source.UserId) == getPrivateChat(target.UserId)
	end
end

return TransitService
