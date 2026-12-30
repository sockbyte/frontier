--!strict
--[[
	The backpack, and the chest a player has open beside it. Clicking a stack moves
	it to the other one. Both show replicated data, so they're always up to date.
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
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local Ships = require(Modules:WaitForChild("Ships"))
local Stacks = require(Modules:WaitForChild("Stacks"))
local UI = require(Modules:WaitForChild("UI"))
local ChestNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("ChestNetworking"))

local Children, OnEvent, peek = Fusion.Children, Fusion.OnEvent, Fusion.peek

type Scope = Fusion.Scope<typeof(Fusion)>

local COLUMNS = 6
local SLOT_SIZE = 56
local GAP = 6
local REACH = 10 -- How far you can walk from an open chest

local BackpackController = {}

local player = Players.LocalPlayer
local scope: Scope = Fusion.scoped(Fusion)
local isOpen = scope:Value(false)
local openChest = scope:Value(nil :: BasePart?) -- The block with its prompt

local function close(): ()
	isOpen:set(false)
	openChest:set(nil)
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

-- `stacks` is state.
local function createGrid(
	scope: Scope,
	order: number,
	slots: number,
	stacks: any,
	onClick: (index: number) -> ()
): Frame
	local buttons = {}
	for i = 1, slots do
		-- On its own, so the icon is only rebuilt when the item changes
		local name = scope:Computed(function(use): string?
			local stack: Grid.Stack? = use(stacks)[i]
			return stack and stack.N
		end)
		buttons[i] = UI.Button(
			scope,
			{ LayoutOrder = i, Modal = true }, -- Modal frees the mouse in first person
			function()
				onClick(i)
			end,
			nil,
			{
				scope:Computed(function(use, scope: Scope): any
					local item = use(name)
					return item and UI.Icon(scope, item)
				end),
				UI.Label(scope, {
					AnchorPoint = Vector2.new(1, 1),
					Position = UDim2.new(1, -5, 1, -3),
					ZIndex = 2,
					Text = scope:Computed(function(use): string
						local stack: Grid.Stack? = use(stacks)[i]
						return if stack then tostring(stack.Q) else ""
					end),
				}),
			}
		)
	end

	local rows = math.ceil(slots / COLUMNS)
	return UI.Panel(
		scope,
		{ LayoutOrder = order },
		scope:New("Frame")({
			Size = UDim2.fromOffset(COLUMNS * (SLOT_SIZE + GAP) - GAP, rows * (SLOT_SIZE + GAP) - GAP),
			BackgroundTransparency = 1,
			[Children] = {
				scope:New("UIGridLayout")({
					CellSize = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE),
					CellPadding = UDim2.fromOffset(GAP, GAP),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				buttons,
			},
		})
	)
end

-- The open chest and the button to fill it. Lasts as long as `scope`, until it's closed.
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
		UI.Button(scope, { LayoutOrder = 2, Text = "→", TextSize = 24 }, function()
			ChestNetworking.Move:FireServer(key, true)
		end),
		createGrid(scope, 3, PartDefs[part.N].Slots :: number, items, function(index)
			ChestNetworking.Move:FireServer(key, false, index)
		end),
	}
end

local function createMenu(data: Replion.ClientReplion): ()
	local backpack = scope:Value(data:Get("Inventory") :: { Grid.Stack })
	data:OnChange("Inventory", function(new: { Grid.Stack })
		backpack:set(new)
	end)

	local function toggle()
		if peek(isOpen :: any) then
			close()
		else
			isOpen:set(true)
		end
	end

	scope:New("InputContext")({
		Name = "Backpack",
		Parent = ReplicatedStorage,
		[Children] = scope:New("InputAction")({
			[OnEvent("Pressed") :: any] = toggle,
			[Children] = scope:New("InputBinding")({ KeyCode = Enum.KeyCode.G }),
		}),
	})

	UI.Screen(scope, "Backpack", {
		UI.Button(
			scope,
			{ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 34), Text = "🎒", TextSize = 28 },
			toggle,
			isOpen
		),
		scope:New("Frame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = isOpen,
			[Children] = {
				scope:New("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, GAP),
					Wraps = true, -- Puts the chest below the backpack on phones
				}),
				createGrid(scope, 1, Stacks.BackpackSlots, backpack, function(index)
					local block = peek(openChest)
					if block then
						ChestNetworking.Move:FireServer((block.Parent :: Instance).Name, true, index)
					end
				end),
				scope:Computed(function(use, scope: Scope): any
					local block = use(openChest)
					return block and createChest(scope, block)
				end),
			},
		}),
	})
end

local function closeOnDeath(character: Model): ()
	(character:WaitForChild("Humanoid") :: Humanoid).Died:Once(close)
end

function BackpackController:Start(): ()
	(Replion.Client :: any):AwaitReplion("PlayerData", createMenu)

	player.CharacterAdded:Connect(closeOnDeath)
	if player.Character then
		task.spawn(closeOnDeath, player.Character)
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		local ship = Ships.Get(Ships.GetCaptainId(player))
		if prompt:HasTag("ChestPrompt") and ship and prompt:IsDescendantOf(ship) then
			openChest:set(prompt.Parent :: BasePart)
			isOpen:set(true)
		end
	end)
end

return BackpackController
