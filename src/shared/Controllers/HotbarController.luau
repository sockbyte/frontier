--!strict
--[[
	The slots at the bottom of the screen, instead of Roblox's: tools and items, then
	the inventory and build mode. Slots can be dragged onto each other, and items off
	them. Empty ones only show while the inventory's open, to put things in.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Packages = ReplicatedStorage:WaitForChild("Packages")
local Fusion = require(Packages:WaitForChild("Fusion"))
local Replion = require(Packages:WaitForChild("Replion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local Hotbar = require(Modules:WaitForChild("Hotbar"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local PartModels = require(Modules:WaitForChild("PartModels"))
local Stacks = require(Modules:WaitForChild("Stacks"))
local UI = require(Modules:WaitForChild("UI"))
local Util = require(Modules:WaitForChild("Util"))
local BackpackController = require(script.Parent:WaitForChild("BackpackController"))
local BuildController = require(script.Parent:WaitForChild("BuildController"))

local Children = Fusion.Children
local peek = Fusion.peek :: (any) -> any -- Its own type trips up the checker

local TOOL_SLOTS = Stacks.HotbarSlots
local SLOT_SIZE = UI.HotbarHeight
local MESSAGE_TIME = 2
local KEYS: { { Enum.KeyCode } } = {
	{ Enum.KeyCode.One },
	{ Enum.KeyCode.Two },
	{ Enum.KeyCode.Three },
	{ Enum.KeyCode.Four },
	{ Enum.KeyCode.Five },
	{ Enum.KeyCode.Six },
	{ Enum.KeyCode.Seven },
	{ Enum.KeyCode.Eight, Enum.KeyCode.I },
	{ Enum.KeyCode.Nine, Enum.KeyCode.B },
}

type Scope = Fusion.Scope<typeof(Fusion)>
type Use = (any) -> any

local HotbarController = {}

local player = Players.LocalPlayer
local scope: Scope = Fusion.scoped(Fusion)
local held = scope:Value(nil :: Tool?)
local inventory = scope:Value({} :: { Grid.Stack })
local ship = scope:Value(nil :: Grid.Ship?)
local isWarning = scope:Value(false) -- Whether it says why they can't build
local warned = 0

local function refresh(): ()
	local tools: { [string]: Tool } = {}
	local names: { string } = {} -- In order
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } :: { any } do
		for _, child in container:GetChildren() do
			if child:IsA("Tool") then
				tools[child.Name] = child
				table.insert(names, child.Name)
			end
		end
	end
	Hotbar.Tools:set(tools)
	held:set(player.Character and player.Character:FindFirstChildOfClass("Tool"))

	for _, name in names do
		if not ItemDefs[name] then
			Hotbar.Add(name)
		end
	end
end

local function watch(container: Instance): ()
	container.ChildAdded:Connect(refresh)
	container.ChildRemoved:Connect(refresh)
	refresh()
end

local function useTool(index: number): ()
	local tool = peek(Hotbar.Tools)[peek(Hotbar.Slots)[index]]
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not tool or not humanoid then
		return
	end
	if tool == peek(held) then
		humanoid:UnequipTools()
	else
		UI.CloseMenu("Build") -- Or clicking would do both
		humanoid:EquipTool(tool)
	end
end

local function toggleBuild(): ()
	BuildController:Toggle()
	if peek(BuildController.Problem) then
		warned += 1
		local id = warned
		isWarning:set(true)
		task.delay(MESSAGE_TIME, function()
			if id == warned then
				isWarning:set(false)
			end
		end)
	end
end

local function press(index: number): ()
	if player:GetAttribute("Knocked") then
		return
	end
	if index <= TOOL_SLOTS then
		useTool(index)
	elseif index == TOOL_SLOTS + 1 then
		BackpackController:Toggle()
	else
		toggleBuild()
	end
end

-- `isShown` and `selected` can be state.
local function createSlot(
	index: number,
	key: string,
	isShown: any,
	selected: any,
	onClick: (() -> ())?,
	children: any
): TextButton
	return UI.Button(scope, {
		LayoutOrder = index,
		BackgroundColor3 = UI.Colors.Slot,
		Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE),
		Visible = isShown,
		[Children] = {
			UI.Label(scope, { Position = UDim2.fromOffset(5, 3), ZIndex = 2, TextSize = 14, Text = key }),
			scope:New("Frame")({
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, 3),
				ZIndex = 2,
				BackgroundColor3 = UI.Colors.Accent,
				BorderSizePixel = 0,
				Visible = selected,
			}),
			children,
		} :: any,
	}, onClick)
end

local function createToolSlot(index: number): TextButton
	-- On its own, so the icon is only rebuilt when the tool changes
	local name = scope:Computed(function(use: Use): string?
		local current = use(Hotbar.Slots)[index]
		return if use(Hotbar.Tools)[current] then current else nil
	end)
	local isHeld = scope:Computed(function(use: Use)
		local tool = use(held)
		return tool ~= nil and tool.Name == use(name)
	end)
	local count = scope:Computed(function(use: Use)
		local sum = 0
		for _, stack in use(inventory) do
			sum += if stack.N == use(name) then stack.Q else 0
		end
		return sum
	end)
	local isShown = scope:Computed(function(use: Use)
		return use(name) ~= nil or use(UI.Menu) == "Inventory"
	end)
	return createSlot(index, tostring(index), isShown, isHeld, nil, {
		scope:Computed(function(use: Use, scope: Scope): any
			local current = use(name)
			return current and UI.Icon(scope, current)
		end),
		UI.Label(scope, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -5, 1, -3),
			ZIndex = 2,
			TextSize = 14,
			Text = count,
			Visible = scope:Computed(function(use: Use)
				return use(count) > 1
			end),
		}),
		UI.Zone(scope, index),
		UI.Drag(scope, name, function()
			useTool(index)
		end, function(dragged: string, zone: any)
			if typeof(zone) == "number" then
				Hotbar.Place(dragged, zone)
			elseif ItemDefs[dragged] then
				Hotbar.Remove(dragged)
			end
		end),
	})
end

-- The player's own ship. Its data also changes with what's stored on it, so only a
-- different layout makes a new one.
local function createShipPicture(): any
	local layout = scope:Computed(function(use: Use): string?
		local data = use(ship)
		if not data then
			return nil
		end
		local parts = {}
		for i, part in data.Parts do
			parts[i] = `{Grid.GetKey(part)},{#(part.Openings or {})}`
		end
		return table.concat(parts, " ")
	end)
	return scope:Computed(function(use: Use): Model?
		return if use(layout) then PartModels.CreateShip(peek(ship)) else nil
	end)
end

-- Greyed out while there's a `problem`. It and `picture` can be state.
local function createMenuSlot(index: number, menu: string, picture: any, key: string, problem: any?): TextButton
	local isOpen = scope:Computed(function(use: Use)
		return use(UI.Menu) == menu
	end)
	return createSlot(index, key, true, isOpen, function()
		press(index)
	end, {
		scope:Computed(function(use: Use, scope: Scope): any
			local current = use(picture)
			local icon = current and UI.Icon(scope, current)
			if icon then
				icon.Position = UDim2.new(0.5, 3, 0.5, 3) -- Clear of the letter
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				if typeof(current) == "Instance" then
					icon.Size = UDim2.fromScale(1.4, 1.4) -- Ships are long, so they leave a lot of room
				end
			end
			return icon
		end),
		scope:New("Frame")({
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
			BackgroundColor3 = UI.Colors.Slot,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			Visible = scope:Computed(function(use: Use)
				return use(problem) ~= nil
			end),
		}),
	})
end

function HotbarController:Start(): ()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

	local context = Instance.new("InputContext")
	context.Name = "Hotbar"
	context.Priority = Enum.ContextActionPriority.High.Value -- Or I would also zoom the camera
	context.Sink = true
	for i, keys in KEYS do
		Util.createAction(context, `Slot{i}`, keys).Pressed:Connect(function()
			press(i)
		end)
	end

	local buttons: { Instance } = {}
	for i = 1, TOOL_SLOTS do
		buttons[i] = createToolSlot(i)
	end
	table.insert(buttons, createMenuSlot(TOOL_SLOTS + 1, "Inventory", "Backpack", "I"))
	local build = createMenuSlot(TOOL_SLOTS + 2, "Build", createShipPicture(), "B", BuildController.Problem)
	table.insert(buttons, build)

	UI.Tag(scope, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 4, 0, -10),
		BackgroundColor3 = UI.Colors.Bad,
		Text = scope:Computed(function(use: Use): string
			return use(BuildController.Problem) or ""
		end),
		Visible = scope:Computed(function(use: Use)
			return use(isWarning) and use(BuildController.Problem) ~= nil
		end),
		Parent = build,
	});

	-- Not until they've picked a save
	(Replion.Client :: any):AwaitReplion("PlayerData", function(data: Replion.ClientReplion)
		Hotbar.Slots:set(data:Get("Hotbar"))
		inventory:set(data:Get("Inventory"))
		data:OnChange("Inventory", function(new: { Grid.Stack })
			inventory:set(new)
		end)
		ship:set(data:Get("Ship"))
		data:OnChange("Ship", function(new: Grid.Ship)
			ship:set(new)
		end)
		player.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Backpack") then
				watch(child)
			end
		end)
		player.CharacterAdded:Connect(watch)
		for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } :: { any } do
			watch(container)
		end

		context.Parent = ReplicatedStorage
		UI.Screen(scope, "Hotbar", {
			scope:New("Frame")({
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -12),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
				[Children] = { UI.List(scope, Enum.FillDirection.Horizontal, UI.Gap), buttons } :: any,
			}),
		})
	end)
end

return HotbarController
