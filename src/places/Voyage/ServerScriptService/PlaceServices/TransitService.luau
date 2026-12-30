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

local VoyageDefs = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("VoyageDefs"))
local Services = ServerScriptService:WaitForChild("Services")
local PlayerDataService = require(Services:WaitForChild("PlayerDataService"))
local PlayerSessionService = require(Services:WaitForChild("PlayerSessionService"))
local ShipService = require(Services:WaitForChild("ShipService"))
local VoyageService = require(Services:WaitForChild("VoyageService"))

-- Distances from the island's center
local TRANSIT_DISTANCE = 10000
local HARBOR_DISTANCE = 800
local DOCK_DISTANCE = 300

local DOCK_TIME = 20
local SHIP_HEIGHT = 1 -- The sea is at 0

local TransitService = {}

local berths: { Model } = {}
local crewIds: { [number]: { number } } = {}

-- The position at some distance out from the island, facing it.
local function berthAt(berth: number, distance: number): CFrame
	return CFrame.Angles(0, berth / Players.MaxPlayers * 2 * math.pi, 0) * CFrame.new(0, SHIP_HEIGHT, distance)
end

-- Every ship has at least one player, so there's always a free berth.
local function claimBerth(): number
	local berth = 1
	while berths[berth] and berths[berth].Parent do
		berth += 1
	end
	return berth
end

local function dock(ship: Model, captainId: number, berth: number): ()
	if not ship.Parent then
		return
	end

	local move = berthAt(berth, HARBOR_DISTANCE) * ship:GetPivot():Inverse()
	ship:PivotTo(move * ship:GetPivot())
	for _, player in VoyageService:GetCrew(captainId) do
		local character = player.Character
		if character then
			character:PivotTo(move * character:GetPivot())
		end
	end

	ship:SetAttribute("Phase", "Docking")
	ShipService:Sail(ship, berthAt(berth, DOCK_DISTANCE), DOCK_TIME)
	ship:SetAttribute("Phase", "Docked")
	for _, player in VoyageService:GetCrew(captainId) do
		PlayerSessionService:SetState(player, "Playing")
	end
end

local function startTransit(captain: Player, voyage: VoyageDefs.Voyage): ()
	local berth = claimBerth()
	local ship = ShipService:Spawn(captain, berthAt(berth, TRANSIT_DISTANCE))
	berths[berth] = ship
	crewIds[captain.UserId] = voyage.Crew

	local isFirst = #voyage.Visited <= 1
	local duration = if isFirst then VoyageDefs.FirstTransitTime else VoyageDefs.Rings[voyage.Ring].TransitTime
	ship:SetAttribute("Phase", "Transit")
	ship:SetAttribute("ArrivesAt", workspace:GetServerTimeNow() + duration)
	task.delay(duration, dock, ship, captain.UserId, berth)
end

local function board(player: Player, ship: Model, captainId: number): ()
	if player.UserId ~= captainId and not table.find(crewIds[captainId], player.UserId) then
		VoyageService:SendHome({ player })
		return
	end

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

		startTransit(player, voyage)
		for _, member in VoyageService:GetCrew(captainId) do
			task.spawn(board, member, ShipService:Get(captainId) :: Model, captainId)
		end
	end
end

local function onPlayerRemoving(player: Player): ()
	local captainId = player:GetAttribute("CaptainId") :: number?
	if not captainId then
		return
	end

	player:SetAttribute("CaptainId", nil) -- So GetCrew no longer counts them
	if #VoyageService:GetCrew(captainId) == 0 then
		ShipService:Despawn(captainId)
		crewIds[captainId] = nil
	elseif player.UserId == captainId then
		awaitCaptain(captainId)
	end
end

-- CharacterAutoLoads is off in this place, so nobody spawns before their ship does.
local function onPlayerAdded(player: Player): ()
	player.CharacterAdded:Connect(function(character: Model)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Once(function()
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

-- Stands in for the island until terrain generation exists.
local function buildPlaceholderIsland(): ()
	local diameter = (DOCK_DISTANCE - 30) * 2
	local island = Instance.new("Part")
	island.Name = "PlaceholderIsland"
	island.Shape = Enum.PartType.Cylinder
	island.Size = Vector3.new(6, diameter, diameter)
	island.CFrame = CFrame.Angles(0, 0, math.pi / 2)
	island.Color = Color3.fromRGB(106, 142, 86)
	island.Anchored = true
	island.Parent = workspace
end

function TransitService:Init(): ()
	PlayerDataService.PlayerDataReady:Connect(onPlayerReady)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

function TransitService:Start(): ()
	buildPlaceholderIsland()

	local general = TextChatService:WaitForChild("TextChannels"):WaitForChild("RBXGeneral") :: TextChannel
	general.ShouldDeliverCallback = function(message: TextChatMessage, target: TextSource)
		local source = message.TextSource
		return not source or getPrivateChat(source.UserId) == getPrivateChat(target.UserId)
	end
end

return TransitService
