--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local RoundTypeBase = require(script.Parent.RoundTypeBase)

local Teams = setmetatable({}, { __index = RoundTypeBase })
Teams.__index = Teams

local GameState = ReplicatedStorage.GameStatus

type RoundContext = RoundTypeBase.RoundContext
type PlayerRoundData = RoundTypeBase.PlayerRoundData

type TeamsRoundType = typeof(setmetatable({} :: {
	redTeam: { Player },
	blueTeam: { Player },
	teamAssignments: { [Player]: string },
	highlights: { [Player]: Highlight },
	readyToEnd: boolean,
}, Teams))

-- Collision group names
local RED_GROUP = "RedTeam"
local BLUE_GROUP = "BlueTeam"
local DEFAULT_GROUP = "Default"

local function ensureCollisionGroups()
	-- Create collision groups if they don't already exist
	pcall(function()
		PhysicsService:RegisterCollisionGroup(RED_GROUP)
	end)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(BLUE_GROUP)
	end)

	-- Red team members don't collide with each other
	PhysicsService:CollisionGroupSetCollidable(RED_GROUP, RED_GROUP, false)
	-- Blue team members don't collide with each other
	PhysicsService:CollisionGroupSetCollidable(BLUE_GROUP, BLUE_GROUP, false)
	-- Red and Blue DO collide with each other
	PhysicsService:CollisionGroupSetCollidable(RED_GROUP, BLUE_GROUP, true)
	-- Both teams collide with the default group (map geometry, etc.)
	PhysicsService:CollisionGroupSetCollidable(RED_GROUP, DEFAULT_GROUP, true)
	PhysicsService:CollisionGroupSetCollidable(BLUE_GROUP, DEFAULT_GROUP, true)
end

local function setModelCollisionGroup(model: Model, groupName: string)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = groupName
		end
	end
end

local function addHighlight(model: Model, color: Color3): Highlight
	-- Remove any existing highlight first
	local existing = model:FindFirstChildOfClass("Highlight")
	if existing then
		existing:Destroy()
	end

	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.FillTransparency = 0.9
	highlight.OutlineColor = color
	highlight.OutlineTransparency = 0
	highlight.Parent = model
	return highlight
end

function Teams.new()
	local self = setmetatable(RoundTypeBase.new({
		name = "Teams",
		mapName = "Teams", -- Uses random map; set a specific map name if desired
	}), Teams) :: any

	self.redTeam = {}
	self.blueTeam = {}
	self.teamAssignments = {}
	self.highlights = {}
	self.readyToEnd = false

	return self
end

function Teams:onRoundStart(context: RoundContext)
	self.context = context
	self.readyToEnd = false
	self.redTeam = {}
	self.blueTeam = {}
	self.teamAssignments = {}
	self.highlights = {}

	-- Set up collision groups
	ensureCollisionGroups()

	-- Gather all players and shuffle them for random team assignment
	local players: { Player } = {}
	for player, _ in context.bunnies do
		table.insert(players, player)
	end

	-- Fisher-Yates shuffle
	for i = #players, 2, -1 do
		local j = math.random(1, i)
		players[i], players[j] = players[j], players[i]
	end

	-- Split into two teams as evenly as possible
	local half = math.ceil(#players / 2)
	for i, player in players do
		local bunnyData = context.bunnies[player]
		if i <= half then
			table.insert(self.redTeam, player)
			self.teamAssignments[player] = "Red"
			setModelCollisionGroup(bunnyData.BunnyModel, RED_GROUP)
			self.highlights[player] = addHighlight(bunnyData.BunnyModel, Color3.fromRGB(255, 50, 50))
		else
			table.insert(self.blueTeam, player)
			self.teamAssignments[player] = "Blue"
			setModelCollisionGroup(bunnyData.BunnyModel, BLUE_GROUP)
			self.highlights[player] = addHighlight(bunnyData.BunnyModel, Color3.fromRGB(50, 100, 255))
		end
	end

	-- Announce teams
	--local redNames = {}
	--for _, p in self.redTeam do
	--	table.insert(redNames, p.Name)
	--end
	--local blueNames = {}
	--for _, p in self.blueTeam do
	--	table.insert(blueNames, p.Name)
	--end

	--GameState.Value = "Teams Mode! Red: " .. #redNames, ", ") .. " | Blue: " .. table.concat(blueNames, ", ")

	GameState.Value = "Teams Mode!"
	task.wait(3)
end

function Teams:onPostLaunch()
	local context = self.context :: RoundContext

	if context.turnNumber >= 8 then
		self.readyToEnd = true
	end
end

function Teams:onTurnEnd()
	local context = self.context :: RoundContext

	if context.turnNumber == 7 then
		GameState.Value = "Next round is the final round!"
		task.wait(2)
	end
end

function Teams:onPlayerRemoved(player: Player)
	-- Clean up highlight
	if self.highlights[player] then
		self.highlights[player]:Destroy()
		self.highlights[player] = nil
	end

	-- Remove from team roster
	local team = self.teamAssignments[player]
	if team == "Red" then
		local idx = table.find(self.redTeam, player)
		if idx then
			table.remove(self.redTeam, idx)
		end
	elseif team == "Blue" then
		local idx = table.find(self.blueTeam, player)
		if idx then
			table.remove(self.blueTeam, idx)
		end
	end
	self.teamAssignments[player] = nil
end

function Teams:_countAliveOnTeam(teamColor: string): number
	local context = self.context :: RoundContext
	local playersLeft = game.Teams.Playing:GetPlayers()
	local count = 0

	for _, player in playersLeft do
		if self.teamAssignments[player] == teamColor then
			-- Also verify their bunny still exists in the round
			if context.bunnies[player] then
				count += 1
			end
		end
	end

	return count
end

function Teams:checkWinCondition(): (string, Player?)
	-- If we've hit the turn limit, it's a draw
	if self.readyToEnd then
		local redAlive = self:_countAliveOnTeam("Red")
		local blueAlive = self:_countAliveOnTeam("Blue")

		if redAlive > blueAlive then
			GameState.Value = "Red Team wins by having more bunnies!"
			task.wait(2)
			-- No single "winner" player in team mode
			return "winners", nil
		elseif blueAlive > redAlive then
			GameState.Value = "Blue Team wins by having more bunnies!"
			task.wait(2)
			return "winners", nil
		else
			GameState.Value = "It's a tie!"
			task.wait(2)
			return "none", nil
		end
	end

	-- Check if an entire team has been eliminated
	local redAlive = self:_countAliveOnTeam("Red")
	local blueAlive = self:_countAliveOnTeam("Blue")

	if redAlive == 0 and blueAlive == 0 then
		GameState.Value = "Both teams eliminated - it's a draw!"
		task.wait(2)
		return "none", nil
	elseif redAlive == 0 then
		GameState.Value = "Blue Team wins!"
		task.wait(2)
		return "none", nil
	elseif blueAlive == 0 then
		GameState.Value = "Red Team wins!"
		task.wait(2)
		return "none", nil
	end

	return "continue", nil
end

function Teams:onRoundEnd()
	-- Clean up highlights
	for player, highlight in self.highlights do
		if highlight and highlight.Parent then
			highlight:Destroy()
		end
	end
	self.highlights = {}

	-- Reset collision groups on all bunny parts back to default
	local context = self.context :: RoundContext
	if context then
		for _, bunnyData in context.bunnies do
			if bunnyData.BunnyModel then
				setModelCollisionGroup(bunnyData.BunnyModel, DEFAULT_GROUP)
			end
		end
	end

	-- Clear team data
	self.redTeam = {}
	self.blueTeam = {}
	self.teamAssignments = {}
end

return Teams