--!strict
-- The menu for selling loot, open while standing at a market.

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

local MENU = "Market"

type Entry = { N: string, Q: number }
type Use = (any) -> any -- Fusion's own type trips up the checker
type Entries = { [string]: Entry } -- By Loot.GetKey

local SellController = {}

local player = Players.LocalPlayer
local scope = Fusion.scoped(Fusion)
local isOpen = scope:Computed(function(use: Use)
	return use(UI.Menu) == MENU
end)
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
	local value = ItemDefs[entry.N].Value * entry.Q
	return UI.Tile(tileScope, { Name = key, LayoutOrder = -value }, entry.N, function()
		sell(key)
	end, {
		UI.Tag(tileScope, { Text = value }),
		UI.Tag(tileScope, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 4),
			BackgroundColor3 = UI.Colors.Heading,
			Text = entry.Q,
		}),
	})
end

function SellController:Start(): ()
	local tiles = scope:ForPairs(entries, function(_, tileScope, key, entry)
		return key, createTile(tileScope, key, entry)
	end)
	local footer = {
		UI.Label(scope, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			TextSize = 20,
			Text = scope:Computed(function(use: Use)
				return `🌙 {use(lunari)}`
			end),
		}),
		UI.Button(
			scope,
			{
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.fromOffset(140, 44),
				Text = scope:Computed(function(use: Use)
					return `Sell {use(total)}`
				end),
			},
			function()
				sell()
			end,
			scope:Computed(function(use: Use)
				return use(total) > 0
			end)
		),
	}
	local body = UI.Scroll(scope, {}, UI.Section(scope, {}, "LOOT", tiles))
	UI.Screen(scope, MENU, {
		UI.Dock(scope, isOpen, UI.Window(scope, isOpen, UI.Tab(scope, MENU, "Treasure", true), body, footer)),
	})

	local data = (Replion.Client :: any):WaitReplion("PlayerData")
	local function update()
		if Fusion.peek(isOpen :: any) then
			refresh(data)
		else
			entries:set({}) -- So hidden icons don't turn
		end
	end
	data:OnDataChange(update)
	scope:Observer(isOpen):onChange(update)

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt.Parent and prompt.Parent:HasTag("Market") then
			UI.Menu:set(if Fusion.peek(isOpen :: any) then nil else MENU)
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		if prompt.Parent and prompt.Parent:HasTag("Market") then
			UI.CloseMenu(MENU)
		end
	end)
end

return SellController
