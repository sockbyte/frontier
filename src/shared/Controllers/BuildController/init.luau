--!strict
--[[
	Build mode, for the ship the player is standing on. The client only previews:
	it asks the server for every change, and the ship's data follows if it agrees.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Packages = ReplicatedStorage:WaitForChild("Packages")
local Fusion = require(Packages:WaitForChild("Fusion"))
local Replion = require(Packages:WaitForChild("Replion"))

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Carry = require(Modules:WaitForChild("Carry"))
local Grid = require(Modules:WaitForChild("Grid"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local PartDefs = require(Modules:WaitForChild("PartDefs"))
local ShipDefs = require(Modules:WaitForChild("ShipDefs"))
local Ships = require(Modules:WaitForChild("Ships"))
local BuildNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("BuildNetworking"))
local BuildMenu = require(script:WaitForChild("BuildMenu"))
local Preview = require(script:WaitForChild("Preview"))

local REACH = 500

local peek = Fusion.peek :: (any) -> any -- Its own type trips up the checker

local BuildController = {}

local player = Players.LocalPlayer
local scope = Fusion.scoped(Fusion)
local state: BuildMenu.State = {
	Ship = scope:Value(nil :: Grid.Ship?),
	CanEnter = scope:Value(false),
	CanBuild = scope:Value(false),
	IsBuilding = scope:Value(false),
	Selected = scope:Value(nil :: string?),
	Floor = scope:Value(1),
	Crew = scope:Value({} :: { number }),
}

local captainId: number? = nil -- Whose ship they're on
local pointer = Vector2.zero -- In the viewport
local rotation = 0
local moving: string? = nil -- The key of the item being moved
local target: Grid.Part? = nil -- The ghost, or the part under the pointer without one
local isAllowed = false -- Whether clicking the target would do something

local function send(request: any, ...: any): ()
	request:Fire(...):catch(function() end) -- Nothing changes if it's refused
end

-- The ship they could change right now.
local function getAboard(): number?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local aboard = Ships.GetAboard(player)
	if not aboard or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return if (Ships.Get(aboard) :: Model):GetAttribute("Phase") == "Docking" then nil else aboard
end

-- The item in their hands, if it can be placed.
local function getHeld(): string?
	local held = Carry.Get(player)
	return if held and ItemDefs[held].Size then held else nil
end

local function setFloor(floor: number): ()
	state.Floor:set(floor)
	Preview.SetFloor(floor)
end

local function stop(): ()
	state.IsBuilding:set(false)
	Preview.Stop()
end

local function toggle(): ()
	if peek(state.IsBuilding) then
		stop()
		return
	elseif not peek(state.CanEnter) then
		return
	end

	local ship, data = Ships.Get(captainId :: number) :: Model, peek(state.Ship) :: Grid.Ship
	local character = player.Character :: Model
	local deck = ship.PrimaryPart :: BasePart
	local height = deck.CFrame:PointToObjectSpace(character:GetPivot().Position).Y - deck.Size.Y / 2
	(character:FindFirstChildOfClass("Humanoid") :: Humanoid):UnequipTools() -- Or clicking would swing them

	moving, target, rotation = nil, nil, 0
	state.Selected:set(nil)
	state.IsBuilding:set(true)
	Preview.Start(ship, data.Class)
	setFloor(math.clamp(math.floor(height / Grid.FloorHeight) + 1, 1, ShipDefs[data.Class].Floors))
end

local function select(name: string): ()
	moving = nil
	state.Selected:set(if peek(state.Selected) == name then nil else name)
end

local function rotate(): ()
	rotation = (rotation + 1) % 4
end

-- Goes one past the highest floor, for its roof.
local function nextFloor(): ()
	if peek(state.IsBuilding) then
		setFloor(peek(state.Floor) % (ShipDefs[(peek(state.Ship) :: Grid.Ship).Class].Floors + 1) + 1)
	end
end

-- Where the pointer meets the current floor, relative to the center of the deck's surface.
local function getPoint(ray: Ray, deck: BasePart): Vector3?
	local height = (peek(state.Floor) - 1) * Grid.FloorHeight
	local surface = deck.CFrame * CFrame.new(0, deck.Size.Y / 2 + height, 0)
	local origin, direction = surface:PointToObjectSpace(ray.Origin), surface:VectorToObjectSpace(ray.Direction)
	local distance = -origin.Y / direction.Y
	local point, half = origin + direction * distance, deck.Size / 2
	return if distance > 0 and math.abs(point.X) <= half.X and math.abs(point.Z) <= half.Z then point else nil
end

local function getHovered(ray: Ray): Model?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = Preview.GetVisible()
	local hit = workspace:Raycast(ray.Origin, ray.Direction * REACH, params)
	return hit and hit.Instance.Parent :: Model
end

local function updateTarget(ship: Model, data: Grid.Ship): ()
	local held, selected = getHeld(), peek(state.Selected)
	local moved = if moving and not held then Grid.FindPart(data, moving) else nil
	if not moved then
		moving = nil
	end

	local ray = workspace.CurrentCamera:ViewportPointToRay(pointer.X, pointer.Y)
	local isRemoving = selected == BuildMenu.Remove
	local name = held or (moved and moved.N) or (if isRemoving then nil else selected)
	if name then
		local point = getPoint(ray, ship.PrimaryPart :: BasePart)
		if point then
			local part = Grid.Snap(data, name, point, peek(state.Floor), rotation)
			target = part
			isAllowed = Grid.CanPlace(if moved then Grid.Without(data, moved) else data, part)
				and Grid.CanAfford(data, name)
			Preview.ShowGhost(data, part, isAllowed)
			return
		end
		target = nil
	else
		local model = getHovered(ray)
		local part = model and Grid.FindPart(data, model.Name)
		if part and (if isRemoving then PartDefs[part.N] and Grid.CanRemove(data, part) else ItemDefs[part.N]) then
			target, isAllowed = part, true
			Preview.Highlight(model, not isRemoving)
			return
		end
		target = nil
	end
	Preview.Highlight(nil, false)
end

local function update(): ()
	local aboard = getAboard()
	local replion = aboard and (Replion.Client :: any):GetReplion(`Ship{aboard}`)
	local data = replion and replion:Get("Ship") :: Grid.Ship?
	if peek(state.IsBuilding) and aboard ~= captainId then
		stop()
	end
	captainId = aboard

	if data ~= peek(state.Ship) then
		state.Ship:set(data)
	end
	local canBuild = aboard ~= nil and data ~= nil and Ships.CanBuild(player, aboard, data)
	local isCrew = data ~= nil and player:GetAttribute("CaptainId") == aboard
	state.CanBuild:set(canBuild)
	state.CanEnter:set(canBuild or (isCrew and getHeld() ~= nil))

	if peek(state.IsBuilding) then
		if peek(state.CanEnter) then
			updateTarget(Ships.Get(aboard :: number) :: Model, data :: Grid.Ship)
		else
			stop()
		end
	end
end

local function click(): ()
	update() -- A tap points somewhere new
	local part = target
	if not peek(state.IsBuilding) or not part or not isAllowed then
		return
	end

	if moving then
		send(BuildNetworking.Move, moving, part.X, part.Y, part.F, part.R)
		moving = nil
	elseif getHeld() or PartDefs[peek(state.Selected) or ""] then
		send(BuildNetworking.Place, part.N, part.X, part.Y, part.F, part.R)
	elseif peek(state.Selected) == BuildMenu.Remove then
		send(BuildNetworking.Remove, Grid.GetKey(part))
	else
		moving, rotation = Grid.GetKey(part), part.R
	end
end

-- Everyone else who's aboard, in the captain's crew or can already build. Only the captain can change who does.
local function updateCrew(): ()
	local crew: { number } = {}
	local ship = peek(state.Ship) :: Grid.Ship?
	if captainId == player.UserId and ship then
		crew = table.clone(ship.Builders)
		for _, other in Players:GetPlayers() do
			local isCrew = other:GetAttribute("CaptainId") == captainId or Ships.GetAboard(other) == captainId
			if other ~= player and isCrew and not table.find(crew, other.UserId) then
				table.insert(crew, other.UserId)
			end
		end
	end
	state.Crew:set(crew)
end

local function createAction(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	return action
end

function BuildController:Start(): ()
	BuildMenu.Create(scope, state, {
		Toggle = toggle,
		Select = select,
		Rotate = rotate,
		NextFloor = nextFloor,
		SetBuilder = function(userId: number, canBuild: boolean)
			send(BuildNetworking.SetBuilder, userId, canBuild)
		end,
	})

	local context = Instance.new("InputContext")
	context.Name = "Build"
	createAction(context, "Toggle", { Enum.KeyCode.B }).Pressed:Connect(toggle)
	createAction(context, "Rotate", { Enum.KeyCode.R }).Pressed:Connect(rotate)
	createAction(context, "NextFloor", { Enum.KeyCode.F }).Pressed:Connect(nextFloor)

	local point = createAction(context, "Point", { Enum.KeyCode.MousePosition, Enum.KeyCode.TouchPosition })
	point.Type = Enum.InputActionType.ViewportPosition
	point.StateChanged:Connect(function(position: Vector2)
		pointer = position
	end)
	context.Parent = ReplicatedStorage

	-- Input actions can't tell clicks on menus from clicks in the world
	UserInputService.InputBegan:Connect(function(input: InputObject, isProcessed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not isProcessed then
			click()
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(position: Vector2, isProcessed: boolean)
		if not isProcessed then
			pointer = position + GuiService:GetGuiInset()
			click()
		end
	end)

	RunService.RenderStepped:Connect(update)
	while true do
		updateCrew()
		task.wait(0.5)
	end
end

return BuildController
