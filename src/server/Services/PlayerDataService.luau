--!strict

local Players = game:GetService("Players")
local Replion = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("Replion"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Util = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Util"))
local Grid = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Grid"))
local Stacks = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Stacks"))
local VoyageDefs = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("VoyageDefs"))
local ProfileNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("ProfileNetworking"))
local Signal = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("Signal"))

local ProfileStore = require(game.ServerStorage.Packages.ProfileStore)

local SAVE_RETRY_TIME = 10

local PlayerDataService = {}

--[[

Purpose:
Responsibilities:
- Load/save player profiles from DataStore
- Manage slot data (get, set, delete)
- Emit signals when data lifecycle events occur (ProfileLoaded, ProfileSaving)

Player joins (onPlayerAdded())
	|Adds profile to Profiles[Player]
	|Sets CurrentlySelectedSlot = 0
			
	ProfileLoaded:Fire()

	Now enables call:

	PlayerDataService:SetPlayerSlotAndBeginReplication()
		|Sets CurrentlySelectedSlot
		|Adds replion to Replions[Player]
			
		PlayerDataReady:Fire()

		Now enables call:
			PlayerDataService:Set()
			PlayerDataService:Get()
			PlayerDataService:Update()

]]

export type Contents = {
	Lunari: number?,
	Items: { Grid.Stack }?,
	Chest: string?, -- The key of the ship's chest they go in, or nil for the backpack
}

export type Letter = {
	Id: number,
	From: string, -- The sender's UserId and slot
	To: number, -- UserId
	Slot: number,
	Contents: Contents,
}

-- See MailService
export type Mail = {
	Sent: number, -- The last letter's Id
	Outbox: { Letter }, -- Not known to have been sent yet
	Received: { [string]: number }, -- Sender -> the last Id from them
}

export type SlotData = {
	Race: string,
	Lunari: number,
	Inventory: { Grid.Stack },
	Hotbar: { string }, -- What's in each slot, or "" (see HotbarService)
	Ship: Grid.Ship,
	Voyage: VoyageDefs.Voyage, -- Only used while this player is the captain
	Mail: Mail,
}

type Slot = {
	--should not change in prod as not reconciled
	CreatedAt: number,
	LastAccessed: number,
	SlotData: SlotData,
}

type Profile_Template = {
	CurrentlySelectedSlot: number,
	Slots: { Slot },
	Saves: number, -- Times PlayerDataService:Save was called
}

local SLOT_DATA_TEMPLATE: SlotData = {
	Race = "Unset",
	Lunari = 0,
	Inventory = {
		{ N = "ShortSword", Q = 1 },
		{ N = "Apple", Q = 2 },
	},
	Hotbar = table.create(Stacks.HotbarSlots, ""),
	Ship = { Class = "Sloop", Materials = {}, Builders = {}, Parts = {} },
	Voyage = VoyageDefs.Docked,
	Mail = { Sent = 0, Outbox = {}, Received = {} },
}

local PROFILE_TEMPLATE: Profile_Template = {
	CurrentlySelectedSlot = 0, -- 0 is a rogue value, otherwise it would be Slots[CurrentlySelectedSlot]
	Slots = {},
	Saves = 0,
}

-- ProfileStore's types only accept JSON-shaped tables, which our record types
-- aren't to the checker, so the template is cast and the store typed explicitly.
local PlayerStore: ProfileStore.ProfileStore<Profile_Template> =
	ProfileStore.New("PlayerStore", PROFILE_TEMPLATE :: any)

type Profile = ProfileStore.Profile<Profile_Template>

local Profiles: { [Player]: Profile } = {}
local Replions: { [Player]: Replion.ServerReplion } = {}

PlayerDataService.ProfileLoaded = Signal.new()
PlayerDataService.SlotSet = Signal.new()
PlayerDataService.PlayerDataReady = Signal.new()
PlayerDataService.PlayerLeaving = Signal.new() -- The last chance to change a leaving player's data

-- PROFILES

local function getProfileData(player: Player): Profile_Template?
	if not player or not player:IsA("Player") then
		warn("No player provided: " .. debug.traceback())
		return nil
	end

	local profile = Profiles[player]
	if profile then
		return profile.Data
	else
		warn("Did not find profile for player: " .. tostring(player.Name))
		warn(debug.traceback())
		return nil
	end
end

--Deprecated since we don't need the full profile type
--local function getProfile(player : Player) : Profile?
--	if not player or not player:IsA("Player") then
--		warn("No player provided: "..debug.traceback())
--		return nil
--	end

--	if Profiles[player] then
--		return Profiles[player]
--	else
--		warn("Did not find profile for player: "..tostring(player.Name))
--		warn(debug.traceback())
--		return nil
--	end
--end

--function PlayerDataService:Get<K>(player : Player, key : K & keyof<SlotData>): index<SlotData, K>?
local function updateProfile<K>(player: Player, key: K & keyof<Profile_Template>, value: index<Profile_Template, K>): ()
	local profileData = getProfileData(player)

	if not profileData then
		warn("Failed data write")
		warn(debug.traceback())
		return
	end

	if (profileData :: any)[key] ~= nil then
		(profileData :: any)[key] = value
	else
		warn("Critical: Attempted to add new key" .. tostring(key) .. " to profileData \n" .. debug.traceback())
	end
end

-- SLOTS

local function createSlot(): Slot
	return {
		CreatedAt = os.time(),
		LastAccessed = os.time(),
		SlotData = Util.deepcopy(SLOT_DATA_TEMPLATE) :: SlotData,
	}
end

local function getSlotData(player: Player): SlotData?
	local profileData = getProfileData(player)

	if profileData then
		--local profileData = profile.Data :: Profile_Template

		local selectedSlot = profileData.CurrentlySelectedSlot

		if typeof(selectedSlot) == "number" and profileData.Slots then
			local slot = profileData.Slots[selectedSlot]

			if slot then
				return slot.SlotData
			else
				warn("Critical: Player's selected slot does not exist")

				return nil
			end
		else
			warn("Attempted to access slot data, but player's slot was unset. \n" .. debug.traceback())

			return nil
		end
	else
		return nil
	end
end

local function updateSlotDataWithTable<K>(
	player: Player,
	key: K & keyof<SlotData>,
	value: { [any]: any } & index<SlotData, K>
): ()
	local slotData = getSlotData(player)
	local replion = Replions[player]
	if not slotData or not replion then
		warn("Failed data write.")
		return
	end

	if (slotData :: any)[key] ~= nil then
		if typeof(value) == "table" then
			(slotData :: any)[key] = value
			replion:Update(key, value)
		else
			warn("Critical: called updateslotdata with non-table value \n" .. debug.traceback())
		end
	else
		warn("Critical: Attempted to add new key to slotData \n" .. debug.traceback())
	end
end

local function updateSlotData<K>(player: Player, key: K & keyof<SlotData>, value: index<SlotData, K>): ()
	local slotData = getSlotData(player)
	local replion = Replions[player]
	if not slotData or not replion then
		warn("Failed data write.")
		return
	end

	if (slotData :: any)[key] ~= nil then
		(slotData :: any)[key] = value
		replion:Set(key, value)
	else
		warn("Critical: Attempted to add new key to slotData \n" .. debug.traceback())
	end
end

local function arrayInsertSlot<K>(
	player: Player,
	key: K & keyof<SlotData>,
	value: {} & index<SlotData, K>,
	pos: number?
): ()
	local slotData = getSlotData(player)
	local replion = Replions[player]

	if not slotData or not replion then
		warn("Failed data write.")
		return
	end

	if typeof((slotData :: any)[key]) == "table" then
		if pos then
			--Adding the pos parameter switches pos and value, thanks table.insert!
			table.insert((slotData :: any)[key], pos, value)
		else
			table.insert((slotData :: any)[key], value)
		end

		replion:Insert(key, value)
	else
		warn("Critical: Misuse of arrayInsertSlot \n" .. debug.traceback())
	end
end

local function arrayRemoveSlot<K>(player: Player, key: K & keyof<SlotData>, pos: number): ()
	local slotData = getSlotData(player)
	local replion = Replions[player]

	if not slotData or not replion then
		warn("Failed data write.")
		return
	end

	if typeof((slotData :: any)[key]) == "table" and pos then
		table.remove((slotData :: any)[key], pos)
		replion:Remove(key, pos)
	else
		warn("Critical: Misuse of arrayInsertSlot \n" .. debug.traceback())
	end
end

-- REPLICATION

local function createReplion(player: Player, data: SlotData): ()
	local replion = Replion.Server.new({
		Channel = "PlayerData",
		ReplicateTo = player,

		Data = Util.deepcopy(data),
	})

	Replions[player] = replion
end

-- Fills in whatever was added to the template since `data` was saved.
local function reconcile(data: { [string]: any }, template: any): ()
	for k, v in template do
		if data[k] == nil then
			-- Copy tables, so slots never share (and mutate) the template's.
			data[k] = if type(v) == "table" then Util.deepcopy(v) else v
		end
	end
end

-- What parts of test ships cost before walls and floors were drawn. Remove before release.
local OLD_COSTS: { [string]: number } = {
	Wall = 1,
	Door = 2,
	Floor = 1,
	Roof = 1,
	RoofSlope = 1,
	Window = 1,
	ReinforcedWindow = 2,
	SteelWindow = 3,
	EdgelessGlass = 3,
	EdgelessGlassSlope = 2,
	SmallEdgelessGlass = 2,
	LargeEdgelessGlass = 5,
	SteelBeam = 3,
	LargeSteelBeam = 5,
}

local function refundOldParts(ship: Grid.Ship): ()
	for i = #ship.Parts, 1, -1 do
		local part = ship.Parts[i]
		if OLD_COSTS[part.N] and not part.X2 then
			ship.Materials.Wood = (ship.Materials.Wood or 0) + OLD_COSTS[part.N]
			table.remove(ship.Parts, i)
		end
	end
end

local function onPlayerAdded(player: Player)
	local profile = PlayerStore:StartSessionAsync(`{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile ~= nil then
		profile:AddUserId(player.UserId) -- GDPR compliance
		profile:Reconcile() -- Shallow reconcile

		--Reconcile slot data
		for _, slot: Slot in profile.Data.Slots do
			local slotData = slot.SlotData :: { [string]: any }

			-- Resets test ships and voyages saved in an older format. Remove before release.
			if slotData.Ship and not slotData.Ship.Materials then
				slotData.Ship = nil
			end
			if slotData.Voyage and slotData.Voyage.Crew[1] then
				slotData.Voyage = nil
			end

			reconcile(slotData, SLOT_DATA_TEMPLATE)
			reconcile(slotData.Voyage, VoyageDefs.Docked)
			refundOldParts(slotData.Ship)
			Grid.Refit(slotData.Ship)
		end

		profile.OnSessionEnd:Connect(function()
			Profiles[player] = nil
			player:Kick(`Profile session end - Please rejoin`)
		end)

		if player.Parent == Players then
			--Profile loaded
			Profiles[player] = profile

			--createReplion(player, profile.Data)

			local profileData = profile.Data :: Profile_Template
			profileData.CurrentlySelectedSlot = 0

			if #profileData.Slots == 0 then
				table.insert(profileData.Slots, createSlot())
			end

			PlayerDataService.ProfileLoaded:Fire(player, profile)

			print(`Profile loaded for {player.DisplayName}`)
		else
			-- The player has left before the profile session started
			profile:EndSession()
		end
	else
		player:Kick(`Profile load fail - Please rejoin`)
	end
end

for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerAdded:Connect(onPlayerAdded)

Players.PlayerRemoving:Connect(function(player)
	local profile = Profiles[player]
	local replion = Replions[player]
	PlayerDataService.PlayerLeaving:Fire(player)
	if profile ~= nil then
		profile:EndSession()
		Profiles[player] = nil
	end
	if replion ~= nil then
		replion:Destroy()
		Replions[player] = nil
	end
end)

-- PUBLIC --

--DEBUG! shouldn't be publically callable
function PlayerDataService:CreateSlot(player: Player): (boolean, string?)
	local profileData = getProfileData(player)

	if not profileData then
		return false, "Profile not loaded"
	end

	table.insert(profileData.Slots, createSlot())
	return true, nil
end

function PlayerDataService:SetPlayerSlot(player: Player, slotNumber: number): (boolean, string?)
	local profileData = getProfileData(player)

	if not profileData then
		return false, "Profile not loaded"
	end

	if profileData.CurrentlySelectedSlot ~= 0 then
		return false, "Player already has slot set"
	end

	local slot = profileData.Slots[slotNumber] :: Slot?

	if not slot then
		return false, "Slot does not exist"
	end

	-- Update access time
	slot.LastAccessed = os.time()

	updateProfile(player, "CurrentlySelectedSlot", slotNumber)

	PlayerDataService.SlotSet:Fire(player, slot.SlotData)

	return true, nil
end

-- Summarises every slot, for players to choose from.
function PlayerDataService:GetSlots(player: Player): { ProfileNetworking.SlotInfo }
	local profileData = getProfileData(player)
	local slots = {}
	for i, slot in if profileData then profileData.Slots else {} do
		local data = slot.SlotData
		slots[i] = {
			LastAccessed = slot.LastAccessed,
			Lunari = data.Lunari,
			Ship = data.Ship.Class,
			Parts = #data.Ship.Parts,
			Ring = data.Voyage.Ring,
		}
	end
	return slots
end

-- Returns 0 if the player hasn't selected a slot.
function PlayerDataService:GetSlotNumber(player: Player): number
	local profileData = getProfileData(player)
	return if profileData then profileData.CurrentlySelectedSlot else 0
end

function PlayerDataService:BeginReplication(player: Player): (boolean, string?)
	local profileData = getProfileData(player)

	if not profileData then
		return false, "Profile not loaded"
	end

	if not profileData.CurrentlySelectedSlot or profileData.CurrentlySelectedSlot == 0 then
		return false, "Player did not have slot set"
	end

	local slot = profileData.Slots[profileData.CurrentlySelectedSlot] :: Slot?

	if not slot then
		return false, "Slot does not exist"
	end

	createReplion(player, slot.SlotData)

	PlayerDataService.PlayerDataReady:Fire(player, slot.SlotData)

	return true, nil
end

function PlayerDataService:Get<K>(player: Player, key: K & keyof<SlotData>): index<SlotData, K>?
	local slotData = getSlotData(player)
	if not slotData then
		return nil
	end

	local value = (slotData :: any)[key]

	if value ~= nil then
		return value :: index<SlotData, K>
	else
		warn(string.format("Data not found for key: %s", key))
		return nil
	end
end

function PlayerDataService:Set<K>(player: Player, key: K & keyof<SlotData>, value: index<SlotData, K>): ()
	updateSlotData(player, key, value)
end

-- Saves a player's data as it is now, yielding until it has. Returns false if it couldn't.
function PlayerDataService:Save(player: Player): boolean
	local profile = Profiles[player]
	if not profile then
		return false
	end

	profile.Data.Saves += 1
	local saves = profile.Data.Saves
	profile:Save()

	local waited = 0
	while ((profile.LastSavedData :: any).Saves or 0) < saves do -- Older data doesn't have it
		waited += task.wait()
		if waited > SAVE_RETRY_TIME then
			if not profile:IsActive() then
				return false
			end
			waited = 0
			profile:Save()
		end
	end
	return true
end

-- Sends a message to a player's profile, wherever they are. Yields, and returns false if it couldn't.
function PlayerDataService:SendMessage(userId: number, message: any): boolean
	return PlayerStore:MessageAsync(`{userId}`, message)
end

-- Runs for every message to a player, including any from while they were away. They come
-- again next session if it returns false.
function PlayerDataService:OnMessage(player: Player, callback: (message: any) -> boolean): ()
	Profiles[player]:MessageHandler(function(message: any, processed: () -> ())
		if callback(message) then
			processed()
		end
	end)
end

function PlayerDataService:ArrayInsert<K>(
	player: Player,
	key: K & keyof<SlotData>,
	value: index<SlotData, K>,
	pos: number?
): ()
	arrayInsertSlot(player, key, value, pos)
end

function PlayerDataService:ArrayRemoveFromPos<K>(player: Player, key: K & keyof<SlotData>, pos: number): ()
	arrayRemoveSlot(player, key, pos)
end

-- Technically not good module design but whatever, don't we all love convinience
function PlayerDataService:ArrayRemoveByField<K>(player: Player, key: K & keyof<SlotData>, field: string, value: any): ()
	local slotData = getSlotData(player)
	if not slotData then
		return
	end

	local tbl = (slotData :: any)[key]

	local found: number? = nil

	if tbl and typeof(tbl) == "table" then
		for i, v in tbl do
			if typeof(v) == "table" and v[field] == value then
				found = i
				break
			end
		end

		if found then
			arrayRemoveSlot(player, key, found)
		else
			warn("ArrayRemoveByField didn't return anything")
		end
	else
		warn("ArrayRemoveByField wasn't called on a table key. \n" .. debug.traceback())
	end
end

function PlayerDataService:Update<K>(player: Player, key: K & keyof<SlotData>, callback: (any) -> any): ()
	local profile = getSlotData(player)

	local old = self:Get(player, key)

	if old ~= nil then
		--Protect against mutating the table
		local valueToPass = old

		if typeof(valueToPass) == "table" then
			print("sending copy!")
			valueToPass = Util.deepcopy(old)
		end

		local new = callback(valueToPass)

		if new then
			if typeof(new) == "table" then
				updateSlotDataWithTable(player, key, new)
			else
				self:Set(player, key, new)
			end
		else
			error("No callback")
		end
	else
		warn("Get returned nil!" .. tostring(debug.traceback()))
	end
end

return PlayerDataService
