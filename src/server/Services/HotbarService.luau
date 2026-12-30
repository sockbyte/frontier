--!strict
-- Gives everyone a tool for each kind of item in their backpack, so they can be held,
-- and saves what's on their hotbar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Replion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Replion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local PartModels = require(Modules:WaitForChild("PartModels"))
local Stacks = require(Modules:WaitForChild("Stacks"))
local ToolDefs = require(Modules:WaitForChild("ToolDefs"))
local Util = require(Modules:WaitForChild("Util"))
local HotbarNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("HotbarNetworking"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local Server = Replion.Server :: any

local HotbarService = {}

local function refresh(player: Player): ()
	local data = Server:GetReplionFor(player, "PlayerData")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then
		return
	end

	local missing: { [string]: boolean? } = {}
	for _, stack in data:Get("Inventory") :: { Grid.Stack } do
		missing[stack.N] = ItemDefs[stack.N] ~= nil
	end
	for _, container in { backpack, player.Character } :: { any } do
		for _, tool in container:GetChildren() do
			if tool:IsA("Tool") and ItemDefs[tool.Name] then
				if missing[tool.Name] then
					missing[tool.Name] = nil
				else
					tool:Destroy()
				end
			end
		end
	end
	for name, isMissing in missing do
		if isMissing then
			PartModels.CreateTool(name).Parent = backpack
		end
	end
end

function HotbarService:Init(): ()
	Util.onCharacter(function(player: Player)
		player:WaitForChild("Backpack")
		refresh(player)
	end)
	PlayerDataService.PlayerDataReady:Connect(function(player: Player)
		Server:GetReplionFor(player, "PlayerData"):OnChange("Inventory", function()
			refresh(player)
		end)
		refresh(player)
	end)

	HotbarNetworking.Save:Connect(function(player: Player, slots: { string })
		if #slots ~= Stacks.HotbarSlots or not Server:GetReplionFor(player, "PlayerData") then
			return
		end
		for _, name in slots do
			if name ~= "" and not ItemDefs[name] and not ToolDefs[name] then
				return
			end
		end
		PlayerDataService:Set(player, "Hotbar", slots)
	end)
end

return HotbarService
