--!strict
--[[
	Moves items between the world and players. Minor items go to the backpack and
	Major ones to the hands. Hands hold either an item or a tool, so equipping a
	tool drops what they hold.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local PartModels = require(Modules:WaitForChild("PartModels"))
local Util = require(Modules:WaitForChild("Util"))
local CarryService = require(script.Parent:WaitForChild("CarryService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))

local LOOSE_TIME = 300 -- Before an item nobody picks up disappears

local ItemService = {}

local items = Instance.new("Folder")
items.Name = "Items"
items.Parent = workspace

-- Returns false if the player has no room for it.
function ItemService:Give(player: Player, name: string): boolean
	local service = if ItemDefs[name].Kind == "Major" then CarryService else InventoryService
	return service:Add(player, name)
end

-- Puts an item in the world for anyone to pick up.
function ItemService:Spawn(name: string, cframe: CFrame): Model
	local model = PartModels.Create(name)
	model.Name = name
	model:PivotTo(cframe)

	local blocks = model:GetChildren() :: { any }
	for i, block in blocks do
		if i > 1 then
			Util.weld(block, blocks[1])
		end
		block.Anchored = false
	end

	Util.createItemPrompt(blocks[1], name).Triggered:Connect(function(player: Player)
		if model.Parent and ItemService:Give(player, name) then
			model:Destroy()
		end
	end)

	model.Parent = items
	Debris:AddItem(model, LOOSE_TIME)
	return model
end

-- Drops whatever a player has in their hands.
function ItemService:Drop(player: Player): ()
	local name, count = CarryService:Take(player)
	local character = player.Character
	if name and character then
		local size = PartModels.Create(name):GetExtentsSize()
		for i = 1, count do
			ItemService:Spawn(name, character:GetPivot() * CFrame.new(0, (i - 1) * size.Y - 1, -1.5 - size.Z / 2))
		end
	end
end

function ItemService:Init(): ()
	Util.onCharacter(function(player: Player, character: Model)
		character.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Tool") then
				ItemService:Drop(player)
			end
		end)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Once(function()
			ItemService:Drop(player)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		ItemService:Drop(player)
	end)
end

return ItemService
