--!strict
-- The panel for selling loot, open while standing at a market.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Packages = ReplicatedStorage:WaitForChild("Packages")
local Fusion = require(Packages:WaitForChild("Fusion"))
local Replion = require(Packages:WaitForChild("Replion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local Loot = require(Modules:WaitForChild("Loot"))
local Ships = require(Modules:WaitForChild("Ships"))
local UI = require(Modules:WaitForChild("UI"))
local MarketNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("MarketNetworking"))

local TILE = 64
local GAP = 6
local COLUMNS = 4
local ROWS = 3
local WIDTH = COLUMNS * (TILE + GAP)

type Entry = { N: string, Q: number }
type Entries = { [string]: Entry } -- By Loot.GetKey

local SellController = {}

local player = Players.LocalPlayer
local scope = Fusion.scoped(Fusion)
local isOpen = scope:Value(false)
local lunari = scope:Value(0)
local total = scope:Value(0)
local entries = scope:Value({} :: Entries)

local function refresh(data: any): ()
	local stacks: { Grid.Stack } = table.clone(data:Get("Inventory") :: { Grid.Stack })
	local placed: { Grid.Stack } = {} -- Not part of selling everything
	local ship = Ships.Get(player.UserId)
	if ship and ship:GetAttribute("Phase") == "Docked" then
		for _, part in data:Get("Ship").Parts :: { Grid.Part } do
			table.insert(placed, { N = part.N, Q = 1, Crew = part.Crew })
			for _, stack in part.Items or {} :: { Grid.Stack } do
				table.insert(stacks, stack)
			end
		end
	end

	local new: Entries = {}
	local sum = 0
	local function add(stack: Grid.Stack): number
		local key = Loot.GetKey(stack.N, stack.Crew)
		if not key then
			return 0
		end
		new[key] = new[key] or { N = stack.N, Q = 0 }
		new[key].Q += stack.Q
		return ItemDefs[stack.N].Value * stack.Q
	end
	for _, stack in stacks do
		sum += add(stack)
	end
	for _, stack in placed do
		add(stack)
	end
	entries:set(new)
	total:set(sum)
	lunari:set(data:Get("Lunari"))
end

local function sell(key: string?): ()
	MarketNetworking.Sell:Fire(key):catch(warn)
end

local function createTile(tileScope: typeof(scope), key: string, entry: Entry): Instance
	local function onClick()
		sell(key)
	end
	return UI.Button(tileScope, { Name = key }, onClick, false, {
		UI.Icon(tileScope, entry.N),
		UI.Label(tileScope, { Position = UDim2.fromOffset(5, 3), Text = entry.Q, TextSize = 13 }),
		UI.Label(tileScope, {
			AnchorPoint = Vector2.one,
			Position = UDim2.new(1, -5, 1, -3),
			Text = ItemDefs[entry.N].Value * entry.Q,
			TextColor3 = UI.Colors.Good,
			TextSize = 13,
		}),
	})
end

function SellController:Start(): ()
	local list = scope:New("ScrollingFrame")({
		LayoutOrder = 2,
		Size = UDim2.fromOffset(WIDTH, ROWS * (TILE + GAP)),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		[Fusion.Children] = {
			scope:New("UIGridLayout")({
				CellSize = UDim2.fromOffset(TILE, TILE),
				CellPadding = UDim2.fromOffset(GAP, GAP),
				SortOrder = Enum.SortOrder.Name,
			}),
			scope:ForPairs(entries, function(_, tileScope, key, entry)
				return key, createTile(tileScope, key, entry)
			end),
		},
	})

	UI.Screen(scope, "Market", {
		UI.Panel(scope, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			Visible = isOpen,
		}, {
			scope:New("UIListLayout")({ Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
			UI.Label(scope, { LayoutOrder = 1, Text = lunari }),
			list,
			UI.Button(scope, {
				LayoutOrder = 3,
				Size = UDim2.fromOffset(WIDTH, 40),
				Text = total,
				TextColor3 = UI.Colors.Good,
			}, function()
				sell()
			end),
		}),
	})

	local data = (Replion.Client :: any):WaitReplion("PlayerData")
	data:OnDataChange(function()
		refresh(data)
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt.Parent and prompt.Parent:HasTag("Market") then
			refresh(data)
			isOpen:set(not Fusion.peek(isOpen :: any))
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if prompt.Parent and prompt.Parent:HasTag("Market") then
			isOpen:set(false)
		end
	end)
end

return SellController
