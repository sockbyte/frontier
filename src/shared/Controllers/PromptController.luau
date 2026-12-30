--!strict
--[[
	Only shows the prompts that would do something right now. A prompt with an
	"Item" attribute gives that item, and one without takes building materials.
	Chests only open for the ship's own crew.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Carry = require(Modules:WaitForChild("Carry"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local Ships = require(Modules:WaitForChild("Ships"))

local PromptController = {}

local player = Players.LocalPlayer

local function isUseful(item: string?): boolean
	if item then
		return ItemDefs[item].Kind == "Minor" or Carry.HasRoom(player, item)
	end
	local held = Carry.Get(player)
	return held ~= nil and ItemDefs[held].Materials ~= nil
end

local function update(prompt: Instance): ()
	(prompt :: ProximityPrompt).Enabled = isUseful(prompt:GetAttribute("Item") :: string?)
end

local function updateChest(prompt: Instance): ()
	(prompt :: ProximityPrompt).Enabled = prompt:FindFirstAncestor(tostring(Ships.GetCaptainId(player))) ~= nil
end

local function updateChests(): ()
	for _, prompt in CollectionService:GetTagged("ChestPrompt") do
		updateChest(prompt)
	end
end

function PromptController:Start(): ()
	local function updateAll()
		for _, prompt in CollectionService:GetTagged("ItemPrompt") do
			update(prompt)
		end
	end

	CollectionService:GetInstanceAddedSignal("ItemPrompt"):Connect(update)
	player:GetAttributeChangedSignal("Carrying"):Connect(updateAll)
	player:GetAttributeChangedSignal("CarryCount"):Connect(updateAll)
	updateAll()

	CollectionService:GetInstanceAddedSignal("ChestPrompt"):Connect(updateChest)
	player:GetAttributeChangedSignal("CaptainId"):Connect(updateChests)
	updateChests()
end

return PromptController
