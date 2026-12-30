--!strict
-- Shows everyone's color for the voyage: your own in the menus, and each player's on
-- their name in chat. The server sets it as their "CrewColor" attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local UI = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("UI"))

local CrewColorController = {}

local player = Players.LocalPlayer

local function getColor(from: Player?): Color3?
	return from and from:GetAttribute("CrewColor") :: Color3?
end

local function updateAccent(): ()
	local color = getColor(player)
	if color then
		UI.Colors.Accent:set(color)
	end
end

function CrewColorController:Start(): ()
	player:GetAttributeChangedSignal("CrewColor"):Connect(updateAccent)
	updateAccent()

	local window = TextChatService:WaitForChild("ChatWindowConfiguration") :: ChatWindowConfiguration
	TextChatService.OnChatWindowAdded = function(message: TextChatMessage): ChatWindowMessageProperties?
		local source = message.TextSource
		local color = getColor(source and Players:GetPlayerByUserId(source.UserId))
		if not color then
			return nil
		end

		local properties, prefix = window:DeriveNewMessageProperties(), window:DeriveNewMessageProperties()
		prefix.TextColor3 = color
		properties.PrefixTextProperties = prefix
		return properties
	end
end

return CrewColorController
