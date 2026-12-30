--!strict
--[[
	The inventory, which makes room below it for the chest a player has open. Clicking
	a stack moves it to the other one, or to the hotbar if there's no chest, and it can
	be dragged to any of them. Both show replicated data, so they're always up to date.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Packages = ReplicatedStorage:WaitForChild("Packages")
local Fusion = require(Packages:WaitForChild("Fusion"))
local Replion = require(Packages:WaitForChild("Replion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local Hotbar = require(Modules:WaitForChild("Hotbar"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local Ships = require(Modules:WaitForChild("Ships"))
local Stacks = require(Modules:WaitForChild("Stacks"))
local UI = require(Modules:WaitForChild("UI"))
local ChestNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("ChestNetworking"))

local OnEvent = Fusion.OnEvent
local peek = Fusion.peek :: (any) -> any -- Its own type trips up the checker

type Scope = Fusion.Scope<typeof(Fusion)>
type Use = (any) -> any

local MENU = "Inventory"
local REACH = 10 -- How far you can walk from an open chest

local BackpackController = {}

local player = Players.LocalPlayer
local scope: Scope = Fusion.scoped(Fusion)
local openChest = scope:Value(nil :: BasePart?) -- The block with its prompt
local focused = scope:Value(nil :: { Slot: string, Item: string }?) -- The stack in the footer
local isOpen = scope:Computed(function(use: Use)
	return use(UI.Menu) == MENU
end)

local function close(): ()
	UI.CloseMenu(MENU)
end

local function canReach(block: BasePart): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return character ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and block:IsDescendantOf(workspace)
		and (block.Position - character:GetPivot().Position).Magnitude <= REACH
end

-- Moves a stack into or out of the open chest, or all of them without an index.
local function move(isStoring: boolean, index: number?): ()
	ChestNetworking.Move:FireServer(peek(openChest).Parent.Name, isStoring, index)
end

-- `stacks` is state. `onDrop` gets the zone a stack was dragged to (see UI.Drag).
local function createStacks(
	scope: Scope,
	title: string,
	slots: number,
	stacks: any,
	onClick: (index: number, name: string) -> (),
	onDrop: (index: number, name: string, zone: any) -> ()
): Frame
	local tiles = {}
	for i = 1, slots do
		local slot = title .. i
		-- On its own, so the icon is only rebuilt when the item changes
		local name = scope:Computed(function(use: Use): string?
			local stack: Grid.Stack? = use(stacks)[i]
			return if use(isOpen) and stack then stack.N else nil
		end)
		local function focus()
			focused:set({ Slot = slot, Item = peek(name) })
		end
		scope:Observer(name):onChange(function()
			local current = peek(focused)
			if current and current.Slot == slot then
				focus()
			end
		end)

		tiles[i] = UI.Tile(
			scope,
			{ LayoutOrder = i, Modal = true, [OnEvent("MouseEnter") :: any] = focus }, -- Modal frees the mouse in first person
			name,
			nil,
			{
				UI.Drag(scope, name, function(clicked: string)
					focus()
					onClick(i, clicked)
				end, function(dragged: string, zone: any)
					onDrop(i, dragged, zone)
				end),
				UI.Outline(
					scope,
					scope:Computed(function(use: Use)
						local current = use(focused)
						return current ~= nil and current.Slot == slot
					end)
				),
				UI.Tag(scope, {
					Text = scope:Computed(function(use: Use): string
						local stack: Grid.Stack? = use(stacks)[i]
						return if stack then tostring(stack.Q) else ""
					end),
				}),
			}
		)
	end

	local heading = scope:Computed(function(use: Use)
		return `{title:upper()}  {#use(stacks)}/{slots}`
	end)
	return UI.Section(scope, {}, heading, tiles)
end

-- The open chest, in the lower half. Lasts as long as `scope`, until it's closed.
local function createChest(scope: Scope, block: BasePart): { Instance }
	local key = (block.Parent :: Instance).Name
	local replion: Replion.ClientReplion = (Replion.Client :: any):GetReplion(`Ship{Ships.GetCaptainId(player)}`)
	local function getPart(): Grid.Part?
		return Grid.FindPart(replion:Get("Ship") :: Grid.Ship, key)
	end

	local part = getPart() :: Grid.Part
	local items = scope:Value(part.Items or {})
	local changed = replion:OnChange("Ship", function()
		local new = getPart()
		items:set(new and new.Items or {})
	end)
	local stepped = RunService.Heartbeat:Connect(function()
		if not canReach(block) then
			close()
		end
	end)
	table.insert(scope, function()
		changed:Disconnect()
		stepped:Disconnect()
	end)

	return {
		scope:New("Frame")({
			Position = UDim2.new(0, 0, 0.5, -1),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = UI.Colors.Footer,
			BorderSizePixel = 0,
		}),
		UI.Scroll(scope, { Position = UDim2.new(0, 0, 0.5, 1), Size = UDim2.new(1, 0, 0.5, -1) }, {
			UI.Zone(scope, "Chest"),
			createStacks(scope, part.N, PartDefs[part.N].Slots :: number, items, function(index)
				move(false, index)
			end, function(index, name, zone)
				if zone == "Backpack" then
					move(false, index)
				elseif typeof(zone) == "number" then
					move(false, index)
					Hotbar.Place(name, zone)
				end
			end),
		}),
	}
end

-- Buttons to move everything into the chest, or out of it.
local function createTools(): Frame
	local function moveAll(order: number, text: string, isStoring: boolean): TextButton
		return UI.Tool(scope, { LayoutOrder = order, Text = text, TextSize = 24 }, function()
			move(isStoring)
		end)
	end
	return UI.Bar(scope, {
		LayoutOrder = 2,
		Visible = scope:Computed(function(use: Use)
			return use(openChest) ~= nil
		end),
	}, Enum.FillDirection.Vertical, { moveAll(1, "↓", true), moveAll(2, "↑", false) })
end

local function createMenu(data: Replion.ClientReplion): ()
	local backpack = scope:Value(data:Get("Inventory") :: { Grid.Stack })
	data:OnChange("Inventory", function(new: { Grid.Stack })
		backpack:set(new)
	end)

	local body = {
		UI.Scroll(scope, {
			Size = scope:Computed(function(use: Use)
				return if use(openChest) then UDim2.new(1, 0, 0.5, -1) else UDim2.fromScale(1, 1)
			end),
		}, {
			UI.Zone(scope, "Backpack"),
			createStacks(scope, "Backpack", Stacks.BackpackSlots, backpack, function(index, name)
				if peek(openChest) then
					move(true, index)
				else
					Hotbar.Add(name)
				end
			end, function(index, name, zone)
				if zone == "Chest" then
					move(true, index)
				elseif typeof(zone) == "number" then
					Hotbar.Place(name, zone)
				end
			end),
		}),
		scope:Computed(function(use: Use, scope: Scope): any
			local block = use(openChest)
			return block and createChest(scope, block)
		end),
	}
	local item = scope:Computed(function(use: Use): string?
		local current = use(focused)
		return current and current.Item
	end)
	local details = UI.Details(scope, item, function(scope: Scope, name: string): any
		local def = ItemDefs[name]
		return if def and def.Value > 0 then UI.Label(scope, { Text = `🌙 {def.Value}` }) else nil
	end)

	UI.Screen(scope, MENU, {
		UI.Dock(scope, isOpen, {
			UI.Window(scope, isOpen, UI.Tab(scope, MENU, "Backpack", true), body, details),
			createTools(),
		}),
	})
end

local function closeOnDeath(character: Model): ()
	(character:WaitForChild("Humanoid") :: Humanoid).Died:Once(close)
end

function BackpackController:Toggle(): ()
	if peek(isOpen) then
		close()
	else
		UI.Menu:set(MENU)
	end
end

function BackpackController:Start(): ()
	scope:Observer(isOpen):onChange(function()
		if not peek(isOpen) then
			openChest:set(nil)
			focused:set(nil)
		end
	end);
	(Replion.Client :: any):AwaitReplion("PlayerData", createMenu)

	player.CharacterAdded:Connect(closeOnDeath)
	if player.Character then
		task.spawn(closeOnDeath, player.Character)
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local ship = Ships.Get(Ships.GetCaptainId(player))
		if prompt:HasTag("ChestPrompt") and ship and prompt:IsDescendantOf(ship) then
			openChest:set(prompt.Parent :: BasePart)
			UI.Menu:set(MENU)
		end
	end)
end

return BackpackController
