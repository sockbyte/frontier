--!strict
--[[
	Brings ships into this island's server.

	Each ship gets its dock right away, and goes through these phases (see Course for how):
		Transit  Out at sea, on a timer. Only its crew can see it, and the island isn't loaded for them.
		Docking  Sails in
		Docked   At the island

	A ship's "Phase" attribute tells clients which it's in. Its crew's session state is
	"Transit" until it has docked.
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
local Course = require(ReplicatedStorage:WaitForChild("Course"))
local Waves = require(ReplicatedStorage:WaitForChild("Waves"))
local SailService = require(script.Parent:WaitForChild("SailService"))
local SeaService = require(script.Parent:WaitForChild("SeaService"))

local FOCUS_DISTANCE = 300 -- Behind the ship. Together with the approach, that's beyond the streaming radius.

local TransitService = {}

local voyages: { [number]: VoyageDefs.Voyage } = {} -- By captain

-- Players' games load what's around their focus instead of what's around them.
local function createFocus(position: Vector3): Part
	local focus = Instance.new("Part")
	focus.Name = "Focus"
	focus.Anchored = true
	focus.CanCollide = false
	focus.CanQuery = false
	focus.CanTouch = false
	focus.Transparency = 1
	focus.Position = position
	return focus
end

local nowhere = createFocus(Vector3.yAxis * 10000)

-- Keeps the island from loading for a crew, or lets it.
local function setIslandLoaded(captainId: number, isLoaded: boolean): ()
	local ship = ShipService:Get(captainId)
	local focus = ship and ship:FindFirstChild("Focus") :: BasePart?
	for _, player in VoyageService:GetCrew(captainId) do
		player.ReplicationFocus = if isLoaded then nil else focus
	end
end

-- Yields until the ship has docked.
local function sail(ship: Model, captainId: number, duration: number): ()
	task.wait(duration)
	ship:SetAttribute("Phase", "Docking")

	task.wait(Course.MeetTime)
	setIslandLoaded(captainId, true)

	task.wait(Course.Time - Course.MeetTime - Waves.ChangeTime)
	SeaService:SetState(ship, "Harbor") -- Only now, so that there are still waves in the shallows

	task.wait(Waves.ChangeTime)
	ship:SetAttribute("Phase", "Docked")
	if ShipService:Get(captainId) == ship then
		for _, player in VoyageService:GetCrew(captainId) do
			PlayerSessionService:SetState(player, "Playing")
		end
	end
end

-- Yields until there's a dock for the ship. Returns nil if its captain leaves before that.
local function startTransit(captain: Player, voyage: VoyageDefs.Voyage): Model?
	local dock = DockService:Claim(captain)
	if not dock then
		return nil
	end
	local ship = ShipService:Spawn(captain, dock * CFrame.new(0, 0, Course.Length))
	DockService:Pass(captain, ship)
	voyages[captain.UserId] = voyage

	local focus = createFocus(dock.Position + dock.ZVector * (Course.Length + FOCUS_DISTANCE))
	focus.Parent = ship

	local isFirst = #voyage.Visited <= 1
	local duration = if isFirst then VoyageDefs.FirstTransitTime else VoyageDefs.Rings[voyage.Ring].TransitTime
	ship:SetAttribute("Phase", "Transit")
	ship:SetAttribute("Essence", voyage.Essence)
	ship:SetAttribute("Dock", dock)
	ship:SetAttribute("ArrivesAt", workspace:GetServerTimeNow() + duration)
	SeaService:SetState(ship, "Calm")
	SailService:Launch(ship)
	task.spawn(sail, ship, captain.UserId, duration)
	return ship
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

	setIslandLoaded(captainId, Course.IsMet(ship))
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
		local newShip = startTransit(player, voyage)
		for _, member in if newShip then VoyageService:GetCrew(captainId) else {} do
			task.spawn(board, member, newShip :: Model, captainId)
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
	player.ReplicationFocus = nowhere -- So the island doesn't load before the ship has either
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
	nowhere.Parent = workspace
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
