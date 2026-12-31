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
local UI = require(Modules:WaitForChild("UI"))
local Util = require(Modules:WaitForChild("Util"))
local BuildNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("BuildNetworking"))
local BuildMenu = require(script:WaitForChild("BuildMenu"))
local Preview = require(script:WaitForChild("Preview"))

local REACH = 500
local MARGIN = 3 -- How far past the ship's sides the pointer still counts
local CLICK_TIME = 0.25 -- Holding the right button longer turns the camera

local peek = Fusion.peek :: (any) -> any -- Its own type trips up the checker

local BuildController = {}

local player = Players.LocalPlayer
local scope = Fusion.scoped(Fusion)
local state: BuildMenu.State = {
	Ship = scope:Value(nil :: Grid.Ship?),
	CanBuild = scope:Value(false),
	IsBuilding = scope:Value(false),
	IsCatalogOpen = scope:Value(true),
	Selected = scope:Value(nil :: string?),
	Floor = scope:Value(1),
	Height = scope:Value(1),
	Cost = scope:Value(nil :: number?),
	Crew = scope:Value({} :: { number }),
}

-- State of why they can't enter build mode right now, or nil if they can
BuildController.Problem = scope:Value("" :: string?)

local captainId: number? = nil -- Whose ship they're on
local pointer = Vector2.zero -- In the viewport
local rotation = 0
local lastPart: string? = nil -- The last one they selected
local moving: string? = nil -- The key of the item being moved
local drawingFrom: Vector2? = nil -- The corner a wall or floor starts at
local act: (() -> ())? = nil -- What a click does right now

local function send(request: any, ...: any): ()
	request:Fire(...):catch(function() end) -- Nothing changes if it's refused
end

-- The ship they could change right now.
local function getAboard(): number?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local aboard = Ships.GetAboard(player)
	return if humanoid and humanoid.Health > 0 then aboard else nil
end

-- The item in their hands, if it can be placed.
local function getHeld(): string?
	local held = Carry.Get(player)
	return if held and ItemDefs[held].Size then held else nil
end

local function setFloor(floor: number): ()
	drawingFrom = nil
	if (floor == 0) ~= (peek(state.Floor) == 0) then
		state.Height:set(1) -- Other heights fit in the hold
	end
	state.Floor:set(floor)
	Preview.ShowGrid(Ships.Get(captainId :: number) :: Model, (peek(state.Ship) :: Grid.Ship).Class, floor)
end

-- The floor the player is on.
local function getFloor(ship: Model, class: string): number
	local deck, character = ship.PrimaryPart :: BasePart, player.Character :: Model
	local height = deck.CFrame:PointToObjectSpace(character:GetPivot().Position).Y - deck.Size.Y / 2
	return math.clamp(math.floor(height / Grid.FloorHeight) + 1, 0, ShipDefs[class].Floors)
end

local function stop(): ()
	UI.CloseMenu("Build")
	state.IsBuilding:set(false)
	Preview.Stop()
end

function BuildController:Toggle(): ()
	if peek(state.IsBuilding) then
		stop()
		return
	elseif peek(BuildController.Problem) then
		return
	end

	local character = player.Character :: Model
	(character:FindFirstChildOfClass("Humanoid") :: Humanoid):UnequipTools() -- Or clicking would swing them

	moving, act, rotation = nil, nil, 0
	state.Selected:set(nil)
	UI.Menu:set("Build")
	state.IsBuilding:set(true)
	setFloor(getFloor(Ships.Get(captainId :: number) :: Model, (peek(state.Ship) :: Grid.Ship).Class))
end

local function selectPart(name: string): ()
	moving, drawingFrom = nil, nil
	if PartDefs[name] and name ~= lastPart then
		lastPart = name
		state.Height:set(1)
	end
	state.Selected:set(if peek(state.Selected) == name then nil else name)
end

local function toggleCatalog(): ()
	state.IsCatalogOpen:set(not peek(state.IsCatalogOpen))
end

-- Goes back to the part they were placing.
local function toggleRemove(): ()
	if peek(state.CanBuild) then
		selectPart(peek(state.Selected) == BuildMenu.Remove and lastPart or BuildMenu.Remove)
	end
end

local function rotate(): ()
	rotation = (rotation + 1) % 4
end

local function nextHeight(): ()
	local selected = peek(state.Selected)
	local heights = PartDefs[selected or ""]
		and Grid.GetHeights((peek(state.Ship) :: Grid.Ship).Class, selected, peek(state.Floor))
	if heights then
		state.Height:set(peek(state.Height) % #heights + 1)
	end
end

-- Goes one past the highest floor, for its roof, and then down to the hold.
local function nextFloor(): ()
	setFloor((peek(state.Floor) + 1) % (ShipDefs[(peek(state.Ship) :: Grid.Ship).Class].Floors + 2))
end

-- Where the center of the deck's surface is.
local function getSurface(ship: Model): CFrame
	local deck = ship.PrimaryPart :: BasePart
	return deck.CFrame * CFrame.new(0, deck.Size.Y / 2, 0)
end

-- Where the pointer meets the current floor, relative to the center of the deck's surface.
local function getPoint(ray: Ray, ship: Model, class: string): Vector3?
	local surface = getSurface(ship) * CFrame.new(0, Grid.GetFloorOffset(class, peek(state.Floor)), 0)
	local origin, direction = surface:PointToObjectSpace(ray.Origin), surface:VectorToObjectSpace(ray.Direction)
	local distance = -origin.Y / direction.Y
	local point = origin + direction * distance
	local half = (ship.PrimaryPart :: BasePart).Size / 2 + Vector3.one * MARGIN
	return if distance > 0 and math.abs(point.X) <= half.X and math.abs(point.Z) <= half.Z then point else nil
end

-- What's under the pointer, and where.
local function getHovered(ray: Ray, ship: Model, data: Grid.Ship): (Grid.Part?, RaycastResult?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = Preview.GetVisible(ship)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * REACH, params)
	return hit and Grid.FindPart(data, (hit.Instance.Parent :: Instance).Name), hit
end

-- These show what clicking would do, and return it if it's allowed.

local function aimThing(ship: Model, data: Grid.Ship, ray: Ray, name: string): (() -> ())?
	local moved = if moving then Grid.FindPart(data, moving) else nil
	local point = getPoint(ray, ship, data.Class)
	if not point then
		Preview.Clear()
		return nil
	end

	local part = Grid.Snap(name, point, peek(state.Floor), rotation)
	local isAllowed = Grid.CanPlace(if moved then Grid.Without(data, moved) else data, part)
		and (PartDefs[name] == nil or Grid.CanAfford(data, Grid.GetCost(part)))
	Preview.ShowPart(ship, data, part, isAllowed)
	return if isAllowed
		then function()
			if moving then
				send(BuildNetworking.Move, moving, part.X, part.Y, part.F, part.R)
				moving = nil
			else
				send(BuildNetworking.Place, name, part.X, part.Y, part.F, part.R)
			end
		end
		else nil
end

-- Walls go on from where the last one ended, until they click there again.
local function aimDrawing(ship: Model, data: Grid.Ship, ray: Ray, name: string): (() -> ())?
	local point = getPoint(ray, ship, data.Class)
	if not point then
		Preview.Clear()
		return nil
	end

	local def, floor, from = PartDefs[name], peek(state.Floor), drawingFrom
	local corner = Grid.SnapCorner(data, point, floor)
	if not from or from == corner then
		Preview.ShowCorner(ship, data.Class, corner, floor)
		return function()
			drawingFrom = if from then nil else corner
		end
	end

	local heights = Grid.GetHeights(data.Class, name, floor)
	local height = if heights then heights[peek(state.Height)] else 0
	local part = Grid.Draw(name, from, corner, floor, height, rotation)
	local isAllowed = Grid.CanPlace(data, part) and Grid.CanAfford(data, Grid.GetCost(part))
	Preview.ShowPart(ship, data, part, isAllowed)
	state.Cost:set(Grid.GetCost(part).Wood)
	return if isAllowed
		then function()
			send(BuildNetworking.Draw, name, from.X, from.Y, corner.X, corner.Y, floor, height, rotation)
			drawingFrom = if def.Drawn == "Line" then corner else nil
		end
		else nil
end

local function aimOpening(ship: Model, data: Grid.Ship, ray: Ray, name: string): (() -> ())?
	local wall, hit = getHovered(ray, ship, data)
	local def = wall and PartDefs[wall.N]
	if not wall or not hit or not def or def.Drawn ~= "Line" then
		Preview.Clear()
		return nil
	end

	local offset = getSurface(ship) * Grid.GetOffset(data, wall)
	local opening = Grid.SnapOpening(name, wall, offset:PointToObjectSpace(hit.Position))
	local isAllowed = Grid.CanOpen(wall, opening) and Grid.CanAfford(data, PartDefs[name].Cost)
	Preview.ShowOpening(ship, data, wall, opening, isAllowed)
	return if isAllowed
		then function()
			send(BuildNetworking.AddOpening, Grid.GetKey(wall), name, opening.X, opening.Y)
		end
		else nil
end

local function aimRemove(ship: Model, data: Grid.Ship, ray: Ray): (() -> ())?
	local part, hit = getHovered(ray, ship, data)
	if part and hit then
		local key, index = Grid.GetKey(part), hit.Instance:GetAttribute("Opening") :: number?
		local opening = index and part.Openings and part.Openings[index]
		if opening then
			Preview.ShowOpening(ship, data, part, opening, false)
			return function()
				send(BuildNetworking.RemoveOpening, key, opening.X, opening.Y)
			end
		elseif PartDefs[part.N] and Grid.CanRemove(data, part) then
			Preview.Highlight(ship:FindFirstChild(key) :: Model, false)
			return function()
				send(BuildNetworking.Remove, key)
			end
		end
	end
	Preview.Clear()
	return nil
end

local function aimMove(ship: Model, data: Grid.Ship, ray: Ray): (() -> ())?
	local part = getHovered(ray, ship, data)
	if part and ItemDefs[part.N] then
		local key = Grid.GetKey(part)
		Preview.Highlight(ship:FindFirstChild(key) :: Model, true)
		return function()
			moving, rotation = key, part.R
		end
	end
	Preview.Clear()
	return nil
end

local function aim(ship: Model, data: Grid.Ship): (() -> ())?
	local held, selected = getHeld(), peek(state.Selected)
	local moved = if moving and not held then Grid.FindPart(data, moving) else nil
	if not moved then
		moving = nil
	end
	state.Cost:set(nil)

	local ray = workspace.CurrentCamera:ViewportPointToRay(pointer.X, pointer.Y)
	local name = held or (moved and moved.N) or selected
	if not name then
		return aimMove(ship, data, ray)
	elseif name == BuildMenu.Remove then
		return aimRemove(ship, data, ray)
	end

	local def = PartDefs[name]
	local aimAt: (Model, Grid.Ship, Ray, string) -> (() -> ())? = if def and def.Drawn
		then aimDrawing
		elseif def and def.Opening then aimOpening
		else aimThing
	return aimAt(ship, data, ray, name)
end

local function update(): ()
	local aboard = getAboard()
	local replion = aboard and (Replion.Client :: any):GetReplion(`Ship{aboard}`)
	local data = replion and replion:Get("Ship") :: Grid.Ship?
	if peek(state.IsBuilding) and (aboard ~= captainId or peek(UI.Menu) ~= "Build") then
		stop()
	end
	captainId = aboard

	if data ~= peek(state.Ship) then
		state.Ship:set(data)
	end
	local canBuild = aboard ~= nil and data ~= nil and Ships.CanBuild(player, aboard, data)
	local isCrew = data ~= nil and player:GetAttribute("CaptainId") == aboard
	state.CanBuild:set(canBuild)
	BuildController.Problem:set(
		if not aboard
			then "You're not on your ship"
			elseif canBuild or (isCrew and getHeld() ~= nil) then nil
			else "You can't build on this ship"
	)

	if peek(state.IsBuilding) and peek(BuildController.Problem) then
		stop()
	end
	local ship = aboard and Ships.Get(aboard)
	if ship and data and peek(state.IsBuilding) then
		Preview.ShowFloors(ship, peek(state.Floor))
		act = aim(ship, data)
	else
		act = nil
		Preview.ShowFloors(ship, if ship and data and getFloor(ship, data.Class) == 0 then 0 else math.huge)
	end
end

local function click(): ()
	update() -- A tap points somewhere new
	if act then
		act()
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

function BuildController:Start(): ()
	local actions = {
		Select = selectPart,
		ToggleCatalog = toggleCatalog,
		ToggleRemove = toggleRemove,
		Rotate = rotate,
		NextHeight = nextHeight,
		NextFloor = nextFloor,
		SetBuilder = function(userId: number, canBuild: boolean)
			send(BuildNetworking.SetBuilder, userId, canBuild)
		end,
	}
	BuildMenu.Create(scope, state, actions)

	local context = Instance.new("InputContext")
	context.Name = "Build"
	for name, key in BuildMenu.Keys do
		Util.createAction(context, name, { key }).Pressed:Connect(function()
			if peek(state.IsBuilding) then
				(actions :: any)[name]()
			end
		end)
	end

	local point = Util.createAction(context, "Point", { Enum.KeyCode.MousePosition, Enum.KeyCode.TouchPosition })
	point.Type = Enum.InputActionType.ViewportPosition
	point.StateChanged:Connect(function(position: Vector2)
		pointer = position
	end)
	context.Parent = ReplicatedStorage

	-- Input actions can't tell clicks on menus from clicks in the world
	local pressed = 0
	UserInputService.InputBegan:Connect(function(input: InputObject, isProcessed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not isProcessed then
			click()
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			pressed = os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and os.clock() - pressed < CLICK_TIME then
			drawingFrom = nil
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
