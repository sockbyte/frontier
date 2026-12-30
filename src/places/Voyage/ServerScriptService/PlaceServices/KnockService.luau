--!strict
--[[
	Players who run out of health are knocked down instead of killed. Anyone else can
	revive them or drag them somewhere safe, until their time's up.

	Attributes tell clients about it: "Knocked" is when the player will die, and
	"CanSelfRevive" is whether they can still get up on their own.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Util = require(Modules:WaitForChild("Util"))
local KnockNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("KnockNetworking"))
local Services = ServerScriptService:WaitForChild("Services")
local ItemService = require(Services:WaitForChild("ItemService"))
local VoyageService = require(Services:WaitForChild("VoyageService"))

local KNOCK_TIME = 120
local REVIVE_TIME = 5
local REVIVED_HEALTH = 0.3 -- Of their full health
local DRAG_LENGTH = 4
local DRAG_SLOWDOWN = 0.5

type Knock = {
	Character: Model,
	Extras: { Instance }, -- Only there while they're down
	Dragger: Player?,
	Rope: Instance?,
}

local KnockService = {}

local knocks: { [Player]: Knock } = {}

local function getHumanoid(character: Model?): Humanoid?
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function setRagdoll(character: Model, isRagdoll: boolean): ()
	(getHumanoid(character) :: Humanoid).PlatformStand = isRagdoll
	for _, joint in character:GetDescendants() :: { any } do
		if joint:IsA("AnimationConstraint") and joint.Name ~= "Root" then
			joint.Enabled = not isRagdoll
		end
	end
	local regeneration = character:FindFirstChild("Health") :: Script?
	if regeneration then
		regeneration.Enabled = not isRagdoll
	end
end

local function stopDragging(player: Player): ()
	for target, knock in knocks do
		if knock.Dragger == player and knock.Rope then
			knock.Rope:Destroy()
			knock.Rope, knock.Dragger = nil, nil
			local root = knock.Character.PrimaryPart
			if root and target.Parent then
				root:SetNetworkOwner(target)
			end
			local humanoid = getHumanoid(player.Character)
			if humanoid then
				humanoid.WalkSpeed /= DRAG_SLOWDOWN
			end
		end
	end
end

local function startDragging(player: Player, target: Player): ()
	local knock = knocks[target]
	local root, humanoid = player.Character and player.Character.PrimaryPart, getHumanoid(player.Character)
	local body = knock.Character.PrimaryPart
	if not root or not humanoid or not body then
		return
	end

	local rope = Instance.new("RopeConstraint")
	rope.Length = DRAG_LENGTH
	rope.Attachment0 = root:FindFirstChild("RootAttachment") :: Attachment
	rope.Attachment1 = body:FindFirstChild("RootAttachment") :: Attachment
	rope.Parent = body
	body:SetNetworkOwner(player) -- Or the two would fight over it
	humanoid.WalkSpeed *= DRAG_SLOWDOWN
	knock.Rope, knock.Dragger = rope, player
end

-- Works out who can still get up. If nobody in the server could help, they all die.
local function update(): ()
	local isAnyoneLeft = false
	for _, player in Players:GetPlayers() do
		local canSelfRevive = knocks[player] ~= nil and VoyageService:CanSelfRevive(player)
		player:SetAttribute("CanSelfRevive", canSelfRevive)
		isAnyoneLeft = isAnyoneLeft or canSelfRevive or not knocks[player]
	end
	if not isAnyoneLeft then
		for player in table.clone(knocks) do
			KnockService:Kill(player)
		end
	end
end

local function clear(player: Player): ()
	local knock = knocks[player]
	if not knock then
		return
	end
	if knock.Dragger then
		stopDragging(knock.Dragger)
	end
	for _, extra in knock.Extras do
		extra:Destroy()
	end
	knocks[player] = nil
	player:SetAttribute("Knocked", nil)
	update()
end

-- Ends their knock by dying, which TransitService takes it from.
function KnockService:Kill(player: Player): ()
	local humanoid = knocks[player] and getHumanoid(knocks[player].Character)
	if humanoid then
		humanoid.Health = 0
	end
end

function KnockService:Revive(player: Player): ()
	local knock = knocks[player]
	if knock then
		local humanoid = getHumanoid(knock.Character) :: Humanoid
		setRagdoll(knock.Character, false)
		humanoid.Health = humanoid.MaxHealth * REVIVED_HEALTH
		clear(player)
	end
end

local function addPrompt(knock: Knock, text: string, onTriggered: (by: Player) -> ()): ProximityPrompt
	local prompt = Util.createPrompt(knock.Character.PrimaryPart :: BasePart)
	prompt.ActionText = text -- There are two, so they need telling apart
	prompt.Triggered:Connect(function(by: Player)
		if not knocks[by] then
			onTriggered(by)
		end
	end)
	table.insert(knock.Extras, prompt)
	return prompt
end

function KnockService:Knock(player: Player): ()
	local character = player.Character
	local humanoid = getHumanoid(character)
	if knocks[player] or not character or not character.PrimaryPart or not humanoid or humanoid.Health <= 0 then
		return
	end

	stopDragging(player)
	humanoid:UnequipTools()
	ItemService:Drop(player)
	humanoid.Health = 1
	setRagdoll(character, true)

	local highlight = Util.createHighlight({
		FillTransparency = 0.7,
		FillColor = player:GetAttribute("CrewColor") :: Color3?,
		OutlineColor = player:GetAttribute("CrewColor") :: Color3?,
		Parent = character,
	})
	local knock: Knock = { Character = character, Extras = { highlight } }
	knocks[player] = knock
	player:SetAttribute("Knocked", workspace:GetServerTimeNow() + KNOCK_TIME)

	local revive = addPrompt(knock, "Revive", function()
		KnockService:Revive(player)
	end)
	revive.HoldDuration = REVIVE_TIME
	local drag = addPrompt(knock, "Drag", function(by: Player)
		local isDragging = knock.Dragger == by
		stopDragging(by)
		if not isDragging and not knock.Dragger then
			startDragging(by, player)
		end
	end)
	drag.KeyboardKeyCode, drag.GamepadKeyCode = Enum.KeyCode.G, Enum.KeyCode.ButtonY
	drag.UIOffset = Vector2.new(0, 80)

	task.delay(KNOCK_TIME, function()
		if knocks[player] == knock then
			KnockService:Kill(player)
		end
	end)
	update()
end

function KnockService:Init(): ()
	Util.onCharacter(function(player: Player, character: Model)
		(character:WaitForChild("Humanoid") :: Humanoid).Died:Once(function()
			stopDragging(player)
			clear(player)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		stopDragging(player)
		local knock = knocks[player]
		if knock and knock.Dragger then
			stopDragging(knock.Dragger)
		end
		knocks[player] = nil -- Their attribute stays, so TransitService can tell
		task.defer(update) -- Once they're gone, as someone may be alone now
	end)

	KnockNetworking.GiveUp:Connect(function(player: Player)
		KnockService:Kill(player)
	end)
	KnockNetworking.SelfRevive:Connect(function(player: Player)
		if knocks[player] and VoyageService:CanSelfRevive(player) then
			VoyageService:UseSelfRevive(player)
			KnockService:Revive(player)
		end
	end)
end

return KnockService
