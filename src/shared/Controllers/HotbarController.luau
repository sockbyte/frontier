--!strict
--[[
	The bar at the bottom of the screen, instead of Roblox's: tools and items, then
	the inventory and build mode. Slots can be dragged onto each other, and items off it.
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
local Stacks = require(Modules:WaitForChild("Stacks"))
local UI = require(Modules:WaitForChild("UI"))
local Util = require(Modules:WaitForChild("Util"))
local BackpackController = require(script.Parent:WaitForChild("BackpackController"))
local BuildController = require(script.Parent:WaitForChild("BuildController"))

local Children = Fusion.Children
local peek = Fusion.peek :: (any) -> any -- Its own type trips up the checker

local TOOL_SLOTS = Stacks.HotbarSlots
local SLOT_SIZE = UI.HotbarHeight - 8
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

local function keyLabel(scope: Scope, key: string, side: number, selected: any): TextLabel
	return UI.Label(scope, {
		AnchorPoint = Vector2.new(side, 0),
		Position = UDim2.new(side, if side == 0 then 4 else -4, 0, 2),
		ZIndex = 2,
		TextColor3 = scope:Computed(function(use: Use)
			return use(if use(selected) then UI.Colors.Light else UI.Colors.Heading)
		end),
		TextSize = 12,
		Text = key,
	})
end

-- Below the slot's labels.
local function slotIcon(scope: Scope, picture: string): ViewportFrame
	local icon = UI.Icon(scope, picture)
	scope:Hydrate(icon)({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -1),
		Size = UDim2.fromOffset(SLOT_SIZE - 10, SLOT_SIZE - 10),
	})
	return icon
end

local function createSlot(index: number, selected: any, onClick: (() -> ())?, children: any): TextButton
	local props = { LayoutOrder = index, Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE) }
	return UI.Button(
		scope,
		props,
		onClick,
		selected,
		{ keyLabel(scope, tostring(index), 0, selected), children } :: any
	)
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
	return createSlot(index, isHeld, nil, {
		scope:Computed(function(use: Use, scope: Scope): any
			local current = use(name)
			return current and slotIcon(scope, current)
		end),
		UI.Tag(scope, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -2, 1, -2),
			TextSize = 11,
			Text = count,
			Visible = scope:Computed(function(use: Use)
				return use(count) > 1
			end),
			[Children] = { UI.Corner(scope), UI.Padding(scope, 4, 1) },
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

-- Greyed out while there's a `problem`, which is state.
local function createMenuSlot(index: number, menu: string, picture: string, key: string, problem: any?): TextButton
	local isOpen = scope:Computed(function(use: Use)
		return use(UI.Menu) == menu
	end)
	local icon = slotIcon(scope, picture)
	scope:Hydrate(icon)({
		ImageTransparency = scope:Computed(function(use: Use)
			return if use(problem) then 0.75 else 0
		end),
	})
	return createSlot(index, isOpen, function()
		press(index)
	end, { icon, keyLabel(scope, key, 1, isOpen) })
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
	local build = createMenuSlot(TOOL_SLOTS + 2, "Build", "Hammer", "B", BuildController.Problem)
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
			UI.Bar(scope, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -12),
			}, Enum.FillDirection.Horizontal, buttons),
		})
	end)
end

return HotbarController
