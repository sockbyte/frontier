--!strict
--[[
	Owns the voyage saved on a captain, and every teleport between places.

	Leaving:  check the move -> save the new voyage -> teleport the crew
	Arriving: read the ticket -> select the player's slot -> set their "CaptainId" attribute
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local PlaceIds = require(Modules:WaitForChild("PlaceIds"))
local ShipDefs = require(Modules:WaitForChild("ShipDefs"))
local Util = require(Modules:WaitForChild("Util"))
local VoyageDefs = require(Modules:WaitForChild("VoyageDefs"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local ShipService = require(script.Parent:WaitForChild("ShipService"))

type Voyage = VoyageDefs.Voyage

local TELEPORT_RETRY_DELAY = 5

local VoyageService = {}

local departing: { [Player]: boolean } = {}

-- Teleports to a captain's island, or to the Citadel if there isn't one.
local function teleport(players: { Player }, captainId: number?, island: string?): boolean
	local ticket: VoyageDefs.Ticket = { CaptainId = captainId, Slots = {} }
	for _, player in players do
		ticket.Slots[tostring(player.UserId)] = PlayerDataService:GetSlotNumber(player)
	end

	local options = Instance.new("TeleportOptions")
	options:SetTeleportData(ticket :: any)
	if island then
		(options :: any).ReservedServerId = island -- Newer than luau-lsp's pinned types
	end

	local ok, err = pcall(function()
		TeleportService:TeleportAsync(if island then PlaceIds.Voyage else PlaceIds.main, players, options)
	end)
	if not ok then
		warn(`[Voyage] Teleport failed: {err}`)
	end
	return ok
end

-- Saves the voyage before teleporting, as the captain's profile closes when they leave.
local function depart(captain: Player, crew: { Player }, voyage: Voyage): (boolean, string?)
	if departing[captain] then
		return false, "Already departing"
	end
	departing[captain] = true

	local old = PlayerDataService:Get(captain, "Voyage") :: Voyage
	PlayerDataService:Set(captain, "Voyage", voyage)

	local onVoyage = voyage.Ring ~= 0
	if teleport(crew, if onVoyage then captain.UserId else nil, if onVoyage then voyage.Island else nil) then
		return true, nil
	end

	departing[captain] = nil
	if captain.Parent then
		PlayerDataService:Set(captain, "Voyage", old)
	end
	return false, "Teleport failed"
end

-- The captain of a player's crew and their voyage, if the captain's in this server.
local function getVoyage(player: Player): (Player?, Voyage?)
	local captainId = player:GetAttribute("CaptainId") :: number?
	local captain = if captainId == player.UserId then player else captainId and Players:GetPlayerByUserId(captainId)
	return captain, captain and PlayerDataService:Get(captain, "Voyage") :: Voyage?
end

-- Returns the captain's voyage moved on to another island, or nil if they can't go there.
local function withIsland(voyage: Voyage, ring: number, island: string?): Voyage?
	local target = island or HttpService:GenerateGUID(false)
	if not VoyageDefs.Rings[ring] or table.find(voyage.Visited, target) then
		return nil
	end

	local new = Util.deepcopy(voyage)
	new.Ring = ring
	new.Island = target
	table.insert(new.Visited, target)
	return new
end

-- The members of a captain's crew who are in this server.
function VoyageService:GetCrew(captainId: number): { Player }
	local crew = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("CaptainId") == captainId then
			table.insert(crew, player)
		end
	end
	return crew
end

-- Starts a voyage from the Citadel. Leave out `island` to discover a new one.
function VoyageService:Launch(captain: Player, crew: { Player }, ring: number, island: string?): (boolean, string?)
	local voyage = PlayerDataService:Get(captain, "Voyage") :: Voyage?
	local ship = PlayerDataService:Get(captain, "Ship")
	if not voyage or not ship then
		return false, "Data not loaded"
	end
	if voyage.Ring ~= 0 or captain:GetAttribute("CaptainId") then
		return false, "Already on a voyage"
	end
	if #crew > ShipDefs[ship.Class].CrewCap then
		return false, "Crew too large"
	end

	local new = withIsland(VoyageDefs.Docked, ring, island)
	if not new then
		return false, "Invalid destination"
	end
	new.Essence = VoyageDefs.StartingEssence
	local colors = Util.pickRandomUnique(VoyageDefs.CrewColors, #crew)
	for i, player in crew do
		new.Crew[tostring(player.UserId)] = PlayerDataService:GetSlotNumber(player)
		new.Colors[tostring(player.UserId)] = colors[i]:ToHex()
	end
	new.Owned = ShipService:CountLoot(captain, new.Crew)

	return depart(captain, crew, new)
end

-- Spends Essence to sail on to another island. Leave out `island` to discover a new one.
function VoyageService:Jump(captain: Player, ring: number, island: string?): (boolean, string?)
	if captain:GetAttribute("CaptainId") ~= captain.UserId then
		return false, "Not on a voyage" -- Their ship is docked at the Citadel too
	end
	if captain:GetAttribute("Knocked") then
		return false, "Knocked"
	end

	local ship = ShipService:Get(captain.UserId)
	if not ship or ship:GetAttribute("Phase") ~= "Docked" then
		return false, "Ship not docked"
	end

	local voyage = PlayerDataService:Get(captain, "Voyage") :: Voyage?
	if not voyage or voyage.Ring == 0 then
		return false, "Not on a voyage"
	end

	local new = withIsland(voyage, ring, island)
	if not new then
		return false, "Invalid destination"
	end
	new.Essence -= VoyageDefs.Rings[ring].JumpCost
	if new.Essence < 0 then
		return false, "Not enough Essence"
	end

	return depart(captain, VoyageService:GetCrew(captain.UserId), new)
end

-- Ends the voyage and brings the crew home. The haul is already saved on the ship.
function VoyageService:Return(captain: Player): (boolean, string?)
	local voyage = PlayerDataService:Get(captain, "Voyage") :: Voyage?
	if not voyage or voyage.Ring == 0 then
		return false, "Not on a voyage"
	end

	if captain:GetAttribute("Knocked") then
		return false, "Knocked" -- Or they'd avoid the cost of dying
	end

	local docked = Util.deepcopy(VoyageDefs.Docked)
	if captain:GetAttribute("CaptainId") then
		return depart(captain, VoyageService:GetCrew(captain.UserId), docked)
	end

	-- Already at the Citadel, ending a voyage they left earlier
	if departing[captain] then
		return false, "Already departing"
	end
	PlayerDataService:Set(captain, "Voyage", docked)
	return true, nil
end

-- Ends the voyage of a crew that ran out of Essence, with a fee on what they found.
local function forceReturn(captain: Player, voyage: Voyage): ()
	departing[captain] = true
	if voyage.Ring ~= 0 then
		ShipService:TakeSalvage(captain, voyage)
		PlayerDataService:Set(captain, "Voyage", Util.deepcopy(VoyageDefs.Docked))
	end

	local crew = VoyageService:GetCrew(captain.UserId)
	while #crew > 0 and not teleport(crew) do
		task.wait(TELEPORT_RETRY_DELAY)
		crew = VoyageService:GetCrew(captain.UserId)
	end
end

-- Adds to the Essence of a player's crew, or takes some if it's negative. Running out ends the voyage.
function VoyageService:AddEssence(player: Player, amount: number): ()
	local captain, voyage = getVoyage(player)
	if not captain or not voyage or departing[captain] then
		return
	end

	local new = table.clone(voyage)
	new.Essence = math.max(0, voyage.Essence + amount)
	PlayerDataService:Set(captain, "Voyage", new)
	local ship = ShipService:Get(captain.UserId)
	if ship then
		ship:SetAttribute("Essence", new.Essence)
	end
	if amount < 0 and new.Essence == 0 then
		task.spawn(forceReturn, captain, new)
	end
end

-- Once per voyage, for whoever's alone on it right now.
function VoyageService:CanSelfRevive(player: Player): boolean
	local captain, voyage = getVoyage(player)
	return captain ~= nil
		and voyage ~= nil
		and #VoyageService:GetCrew(captain.UserId) == 1
		and not table.find(voyage.SelfRevived, tostring(player.UserId))
end

function VoyageService:UseSelfRevive(player: Player): ()
	local captain, voyage = getVoyage(player)
	if captain and voyage then
		local new = Util.deepcopy(voyage)
		table.insert(new.SelfRevived, tostring(player.UserId))
		PlayerDataService:Set(captain, "Voyage", new)
	end
end

-- Sends a captain who left mid-voyage back to their island.
function VoyageService:Resume(captain: Player): (boolean, string?)
	local voyage = PlayerDataService:Get(captain, "Voyage") :: Voyage?
	if not voyage or voyage.Ring == 0 or captain:GetAttribute("CaptainId") then
		return false, "No voyage to resume"
	end

	return depart(captain, { captain }, voyage)
end

-- Sends players to the Citadel without changing anyone's voyage.
function VoyageService:SendHome(players: { Player }): ()
	teleport(players)
end

function VoyageService:Init(): ()
	PlayerDataService.ProfileLoaded:Connect(function(player: Player)
		local joinData = player:GetJoinData()
		local ticket = (joinData :: any).TeleportData :: VoyageDefs.Ticket?

		-- Other games can also send TeleportData
		if ticket and joinData.SourceGameId == game.GameId then
			player:SetAttribute("CaptainId", ticket.CaptainId)
			PlayerDataService:SetPlayerSlot(player, ticket.Slots[tostring(player.UserId)])
		end
	end)

	TeleportService.TeleportInitFailed:Connect(function(player, result, message, placeId, options)
		warn(`[Voyage] Teleport failed for {player.Name}: {result.Name} {message}`)
		task.wait(TELEPORT_RETRY_DELAY)
		if player:IsDescendantOf(Players) then
			pcall(function()
				TeleportService:TeleportAsync(placeId, { player }, options :: any)
			end)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		departing[player] = nil
	end)
end

return VoyageService
