--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

--Consider changing to script

-- Types
export type State = "Loading" | "Transit" | "Playing" | "Leaving"

local SessionNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("SessionNetworking"))
--local CharacterService = require(script.Parent:WaitForChild("CharacterService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local PlayerSessionService = {}

local States: { [string]: State } = {
	Loading = "Loading",
	Transit = "Transit",
	Playing = "Playing",
	Leaving = "Leaving",
}

local playerStates: { [Player]: State } = {}

--[[
	Transitions the player to a new session state and tells their client.
]]
function PlayerSessionService:SetState(player: Player, newState: State): ()
	local oldState: State? = playerStates[player]
	if oldState == newState then
		return
	end

	playerStates[player] = newState

	-- Log state change for debugging
	print(string.format("[Session] %s changed state: %s -> %s", player.Name, tostring(oldState), newState))

	SessionNetworking.NewState:FireClient(player, newState)
end

--[[
	Returns the current state of a player.
]]
function PlayerSessionService:GetState(player: Player): State
	return playerStates[player] or States.Loading
end

function PlayerSessionService:Init(): ()
	-- Handle slot selection
	PlayerDataService.SlotSet:Connect(function(player: Player, _slotData: PlayerDataService.SlotData)
		self:SetState(player, States.Playing)
		PlayerDataService:BeginReplication(player)
		--CharacterService:Spawn(player)
	end)

	local function onPlayerAdded(player: Player)
		self:SetState(player, States.Loading)
	end

	local function onPlayerRemoving(player: Player)
		self:SetState(player, States.Leaving)
		playerStates[player] = nil
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return PlayerSessionService
