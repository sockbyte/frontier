--!strict
--[[
	Gives things to other players' save slots, wherever they are. Players are saved
	separately, so this makes sure nothing is lost or given twice if a server crashes.

	Sending:   take it from the sender -> save them with the letter in their outbox -> send it -> clear it from the outbox
	Receiving: wait for the slot to be played -> skip it if it's already come -> give it

	A letter still in an outbox when the sender loads is sent again. They're sent in
	order, so the last Id a slot got from a sender covers every one before it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local Stacks = require(Modules:WaitForChild("Stacks"))
local Util = require(Modules:WaitForChild("Util"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local ShipService = require(script.Parent:WaitForChild("ShipService"))

type Letter = PlayerDataService.Letter

local MailService = {}

local queues: { [Player]: { Letter } } = {} -- Still to send
local arriving: { [string]: Letter } = {} -- To players who are here, by sender and Id

local function getAddress(player: Player): string
	return `{player.UserId}:{PlayerDataService:GetSlotNumber(player)}`
end

local function getMail(player: Player): PlayerDataService.Mail
	return Util.deepcopy(PlayerDataService:Get(player, "Mail") :: PlayerDataService.Mail)
end

-- Items for a chest that's gone end up in the backpack. They always fit: any past the
-- last slot show up once there's room.
local function give(player: Player, contents: PlayerDataService.Contents): ()
	if contents.Lunari then
		PlayerDataService:Set(player, "Lunari", PlayerDataService:Get(player, "Lunari") :: number + contents.Lunari)
	end
	if contents.Items and not (contents.Chest and ShipService:AddItems(player, contents.Chest, contents.Items)) then
		local new = Util.deepcopy(PlayerDataService:Get(player, "Inventory") :: { Grid.Stack })
		for _, stack in contents.Items do
			Stacks.Add(new, stack, math.huge)
		end
		PlayerDataService:Set(player, "Inventory", new)
	end
end

local function sendAll(sender: Player, queue: { Letter }): ()
	while #queue > 0 do
		local count = #queue -- Any added while it saves have to wait for the next one
		if not PlayerDataService:Save(sender) then
			return
		end
		for _ = 1, count do
			if not PlayerDataService:SendMessage(queue[1].To, queue[1]) then
				return
			end
			table.remove(queue, 1)
			if queues[sender] == queue then
				local mail = getMail(sender)
				table.remove(mail.Outbox, 1)
				PlayerDataService:Set(sender, "Mail", mail)
			end
		end
	end
	queues[sender] = nil
end

local function send(sender: Player, letter: Letter): ()
	if Players:GetPlayerByUserId(letter.To) then
		arriving[`{letter.From} {letter.Id}`] = letter
	end
	local queue = queues[sender]
	if queue then
		table.insert(queue, letter)
	else
		queues[sender] = { letter }
		task.spawn(sendAll, sender, queues[sender])
	end
end

-- Returns whether it's been dealt with.
local function receive(player: Player, letter: Letter): boolean
	if letter.Slot ~= PlayerDataService:GetSlotNumber(player) then
		return false
	end

	arriving[`{letter.From} {letter.Id}`] = nil
	local mail = getMail(player)
	if letter.Id > (mail.Received[letter.From] or 0) then
		mail.Received[letter.From] = letter.Id
		PlayerDataService:Set(player, "Mail", mail)
		give(player, letter.Contents)
	end
	return true
end

-- Gives something to a player's save slot. Take it from the sender first, without
-- yielding in between, so both are in the same save.
function MailService:Send(sender: Player, userId: number, slot: number, contents: PlayerDataService.Contents): ()
	if userId == sender.UserId and slot == PlayerDataService:GetSlotNumber(sender) then
		give(sender, contents)
		return
	end

	local mail = getMail(sender)
	mail.Sent += 1
	local letter: Letter = { Id = mail.Sent, From = getAddress(sender), To = userId, Slot = slot, Contents = contents }
	table.insert(mail.Outbox, letter)
	PlayerDataService:Set(sender, "Mail", mail)
	send(sender, letter)
end

-- Items on their way to a player's backpack, or to one of their chests.
function MailService:GetArriving(player: Player, chest: string?): { Grid.Stack }
	local stacks = {}
	for _, letter in arriving do
		local contents = letter.Contents
		local isTheirs = letter.To == player.UserId and letter.Slot == PlayerDataService:GetSlotNumber(player)
		if isTheirs and contents.Items and contents.Chest == chest then
			table.move(contents.Items, 1, #contents.Items, #stacks + 1, stacks)
		end
	end
	return stacks
end

function MailService:Init(): ()
	PlayerDataService.PlayerDataReady:Connect(function(player: Player)
		for _, letter in getMail(player).Outbox do
			send(player, letter)
		end
		PlayerDataService:OnMessage(player, function(letter: Letter)
			return receive(player, letter)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		queues[player] = nil
		for key, letter in arriving do
			if letter.To == player.UserId then
				arriving[key] = nil
			end
		end
	end)
end

return MailService
