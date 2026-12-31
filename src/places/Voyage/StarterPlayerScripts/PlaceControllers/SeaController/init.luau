--!strict
--[[
	Draws the sea around the camera, as the crew of our ship sees it: how rough it is there,
	and moving past while the ship is in transit (see Course).

	Every layer of water is a few big squares. The one around the camera is a mesh with waves
	and with holes for ships, so that holds are dry. While the camera is in the water, there's
	only the surface from below (see Window), as nothing else of it can be seen.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Replion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Replion"))
local Ships = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Ships"))
local Course = require(ReplicatedStorage:WaitForChild("Course"))
local Outline = require(ReplicatedStorage:WaitForChild("Outline"))
local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Water = require(ReplicatedStorage:WaitForChild("Water"))
local Waves = require(ReplicatedStorage:WaitForChild("Waves"))
local Clear = require(script:WaitForChild("Clear"))
local Foam = require(script:WaitForChild("Foam"))
local Haze = require(script:WaitForChild("Haze"))
local Hull = require(script:WaitForChild("Hull"))
local Meshes = require(script:WaitForChild("Meshes"))
local Motes = require(script:WaitForChild("Motes"))
local Shallows = require(script:WaitForChild("Shallows"))
local Surface = require(script:WaitForChild("Surface"))
local Window = require(script:WaitForChild("Window"))

local SQUARE = 2048 -- The biggest that parts can be
local SHIP_REACH = 250 -- How close the camera has to be for a ship to open the sea up
local MAX_SHIPS = 5 -- That it opens up for at once. More would need more of Surface's pieces.
local FOAM_REACH = 170 -- And for foam to move
local RATE = 20 -- How often the water moves. What it moves past does every frame.
local TURN = math.cos(math.rad(12)) -- How far the camera can turn until then, as what isn't seen isn't drawn
local SHORE_DEPTH = 4.5 -- How far foam goes into the land
local SHORE_POINTS = 12 -- How much of the shore is one piece of foam
local WATERLINE = 0.1 -- How far through the surface the camera has to go, so that it doesn't flicker
local UNDER_STEP = 16 -- How far the camera goes in the water before everything in it follows

type Ship = { Model: Model, Deck: BasePart, Distance: number }

local SeaController = {}

local player = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "Sea"

local squares: { BasePart } = {}
local offsets: { Vector3 } = {}
local heights: { number } = {} -- Of the middles of the ones that are meshes for something else
local hullFoams: { [Model]: Hull.HullFoam } = {}
local shore: { Foam.Foam } = {}
local clears: { MeshPart } = {} -- The water you can see into
local bed: BasePart? = nil
local covers: { BasePart } = {} -- What isn't there from below
local belows: { BasePart } = {} -- And what only is from there
local isUnder = false -- Whether the camera is in the water
local isWindowDue = true -- Whether that moves in this frame, which is every other one
local wasTick = false -- In the last frame
local lastMiddle = Vector3.zero
local isLoading = false
local isFlat = true -- Without meshes the sea stays like this, which is also closed and has no foam

local function addSquare(def: SeaDefs.Layer, name: string, size: Vector3, offset: Vector3): ()
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = def.Color
	part.Transparency = def.Transparency
	Meshes.SetUp(part)
	part.Parent = folder
	table.insert(squares, part)
	table.insert(offsets, offset)
end

local function createSquares(): ()
	for _, def in SeaDefs.Layers do
		for x = -1, 1 do
			for z = -1, 1 do
				addSquare(
					def,
					if x == 0 and z == 0 then "Middle" else "Square",
					Vector3.new(if x == 0 then Surface.Size else SQUARE, 0.1, if z == 0 then Surface.Size else SQUARE),
					Vector3.new(x, 0, z) * (Surface.Size + SQUARE) / 2 - Vector3.yAxis * def.Depth
				)
			end
		end
	end
	local deep = SeaDefs.Clear.Layers[#SeaDefs.Clear.Layers] -- See Underwater for the others
	addSquare(deep, "Deep", Vector3.new(SQUARE, 0.1, SQUARE), Vector3.yAxis * -deep.Depth)
end

-- Swaps the squares around the camera for ones with waves.
local function createSurface(): ()
	local still, loose, bottom = Clear.Load(Surface.Size) -- First, as the surface needs it
	local sheets, solid = Surface.Load()
	for i, square in squares do
		if square.Name == "Middle" then
			local part = Meshes.CreatePart(if square.Transparency > 0 then sheets else solid)
			part.Color = Color3.new(1, 1, 1) -- They have their own
			part.Transparency = square.Transparency
			part.CFrame = square.CFrame
			part.Parent = folder
			square:Destroy()
			squares[i] = part
			table.insert(covers, part)
		end
	end
	local window, gloom = Window.Load(Surface.Size), Haze.Load()
	for _, new in
		{
			{ Part = window, Height = Window.Height },
			{ Part = still, Height = Clear.Height },
			{ Part = loose, Height = Clear.Height },
			{ Part = Motes.Load(Surface.Size), Height = Motes.Height },
		}
	do
		table.insert(squares, new.Part)
		table.insert(offsets, Vector3.zero)
		heights[#squares] = new.Height
		new.Part.Parent = folder
	end
	gloom.Parent, bottom.Parent = folder, folder
	table.insert(covers, still)
	table.insert(covers, loose)
	clears, bed, belows = { still, loose }, bottom, { window, gloom }
	for _, part in belows do
		part.LocalTransparencyModifier = 1
	end
end

-- One at a time, as clients only have room for a few meshes that can still grow.
local function loadFoam(ship: Model): ()
	isLoading = true
	local foam = Hull.CreateFoam(ship:GetAttribute("Class") :: string)
	isLoading = false
	if ship.Parent then
		hullFoams[ship] = foam
	else
		Foam.Destroy(foam) -- It left in the meantime
	end
end

-- The ships whose surroundings are drawn, from the closest on.
local function findShips(camera: Vector3): { Ship }
	local ships: { Ship } = {}
	local models = workspace:FindFirstChild("Ships")
	for _, model in if models then models:GetChildren() else {} :: { any } do
		local deck = model.PrimaryPart
		if deck and model:GetAttribute("Sea") and not Course.IsHidden(model, Ships.GetCaptainId(player)) then
			local distance = (deck.Position - camera).Magnitude
			if distance < SHIP_REACH then
				table.insert(ships, { Model = model, Deck = deck, Distance = distance })
			end
		end
	end
	table.sort(ships, function(a: Ship, b: Ship)
		return a.Distance < b.Distance
	end)
	return table.move(ships, 1, MAX_SHIPS, 1, {})
end

-- `spread` is how far the layers are apart, for how high waves are.
local function moveSquares(middle: Vector3, spread: number): ()
	local cframes: { CFrame } = {}
	for i, offset in offsets do
		cframes[i] = CFrame.new(middle.X + offset.X, SeaDefs.Level + offset.Y * spread, middle.Z + offset.Z)
	end
	for i, height in heights do
		cframes[i] += Vector3.yAxis * height
	end
	if cframes[1] ~= squares[1].CFrame then
		workspace:BulkMoveTo(squares, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function updateHullFoam(ships: { Ship }, drift: Vector3, isTick: boolean): ()
	local isNear: { [Model]: boolean } = {}
	for _, ship in ships do
		local foam = hullFoams[ship.Model]
		if foam then
			isNear[ship.Model] = true
			foam.Part.Parent = folder
			Hull.PlaceFoam(foam, ship.Deck.CFrame, ship.Model:GetAttribute("Dock") :: CFrame)
			if isTick then
				local travel = -Course.GetDistance(ship.Model) - Course.GetDrift(ship.Model).Magnitude
				Hull.MoveFoam(foam, ship.Deck, drift, Course.GetSpeed(ship.Model), travel)
			end
		elseif not isLoading and not isFlat then
			task.spawn(loadFoam, ship.Model)
		end
	end
	for model, foam in hullFoams do
		if not model.Parent then
			hullFoams[model] = nil
			Foam.Destroy(foam)
		elseif not isNear[model] then
			foam.Part.Parent = nil
		end
	end
end

-- During transit the shore isn't there yet.
local function updateShoreFoam(camera: CFrame, isShown: boolean): ()
	for _, foam in shore do
		foam.Part.Parent = if isShown then folder else nil
		local offset = foam.Part.Position - camera.Position
		if offset.Magnitude < FOAM_REACH and offset:Dot(camera.LookVector) > -60 then -- It's long
			Foam.Move(foam, Vector3.zero, 0, 0)
		end
	end
end

local function setUnder(isIn: boolean): ()
	if isIn == isUnder then
		return
	end
	isUnder, isWindowDue = isIn, true
	for _, part in covers do
		part.LocalTransparencyModifier = if isIn then 1 else 0
	end
	for _, part in belows do
		part.LocalTransparencyModifier = if isIn then 0 else 1
	end
	if not isIn then
		Haze.Hide()
	end
end

-- Moves what's around the camera while it's in the water, `depth` below the surface.
local function updateUnder(camera: CFrame, depth: number, state: Vector2, drift: Vector3): Vector3
	local eye = camera.Position + drift - Vector3.yAxis * SeaDefs.Level
	local middle = Vector3.new(math.round(eye.X / UNDER_STEP), 0, math.round(eye.Z / UNDER_STEP)) * UNDER_STEP
	moveSquares(middle - drift, Waves.GetSpread(state))
	local haze, light = Haze.Show(camera, depth)
	if bed and (isWindowDue or middle ~= lastMiddle) then
		Window.Move(eye, camera.LookVector, middle, state, haze, light)
	end
	isWindowDue = not isWindowDue
	return middle
end

local function update(isTick: boolean): ()
	local own = Ships.Get(Ships.GetCaptainId(player))
	if not own or not own:GetAttribute("Sea") then
		setUnder(false)
		return
	end

	local camera, drift = workspace.CurrentCamera.CFrame, Course.GetDrift(own)
	local depth = (if isFlat then SeaDefs.Level else Water.GetHeight(own, camera.Position)) - camera.Y
	local wasUnder = isUnder
	setUnder(depth > (if isUnder then -WATERLINE else WATERLINE) and not Water.IsDry(camera.Position))
	isTick = isTick or wasUnder and not isUnder -- The surface hasn't moved in the meantime

	local ships = findShips(camera.Position)
	local holes: { Surface.Hole } = {}
	for _, ship in if isUnder then {} else ships do
		Hull.AddHoles(holes, ship.Model:GetAttribute("Class") :: string, ship.Deck, drift)
	end

	local state, middle = Waves.GetState(own), nil :: any
	if isUnder then
		middle = updateUnder(camera, depth, state, drift)
	else
		local spread = Waves.GetSpread(state)
		middle = Surface.GetMiddle(camera.Position + drift)
		moveSquares(middle - drift, spread)
		Surface.Update(camera.Position + drift, camera.LookVector, state, holes, spread, isTick)
	end
	if bed then
		if not isUnder then -- Waves can still be higher than it close by
			local isLow = camera.Y < SeaDefs.Level + Surface.GetHeight(camera.X + drift.X, camera.Z + drift.Z)
			for _, part in clears do
				part.DoubleSided = isLow
			end
		end
		local place = Clear.MoveBed(camera.Position + drift) - drift
		bed.Position = Vector3.new(place.X, SeaDefs.Level, place.Z)
		Shallows.Move(drift)
	end
	if bed and (wasTick or middle ~= lastMiddle) then -- Not on the tick itself, so that there's less to do at once
		local eye = camera.Position + drift - Vector3.yAxis * SeaDefs.Level
		Motes.Move(eye, middle, isUnder)
	end
	wasTick, lastMiddle = isTick, middle
	updateHullFoam(if isUnder then {} else ships, drift, isTick)
	if isTick then
		updateShoreFoam(camera, Course.IsMet(own) and not isUnder)
	end
end

-- Foam along the shore, in pieces so that only what's near has to move.
local function createShore(lines: { Outline.Line }): ()
	for _, line in lines do
		local points, outward = table.clone(line.Points), Outline.GetOutward(line)
		if line.IsLoop then
			table.insert(points, points[1])
			table.insert(outward, outward[1])
		end
		for first = 1, #points - 1, SHORE_POINTS do
			local last = math.min(first + SHORE_POINTS, #points)
			local piece = { Points = table.move(points, first, last, 1, {}), IsLoop = false }
			local foam = Foam.Create(piece, table.move(outward, first, last, 1, {}), SHORE_DEPTH)
			foam.Part.Position = Vector3.new(foam.Middle.X, SeaDefs.Level, foam.Middle.Y)
			Foam.Move(foam, Vector3.zero, 0, 0)
			table.insert(shore, foam)
		end
	end
end

function SeaController:Start(): ()
	createSquares()
	folder.Parent = workspace
	task.spawn(function()
		local isMade, problem = pcall(createSurface)
		if not isMade then
			warn(
				`[Sea] The sea is flat and gets into holds, as its waves couldn't be made: {problem}. Published games need "Allow Mesh / Image APIs" on in Game Settings, Security.`
			)
			return
		end
		isFlat = false
		(Replion.Client :: any):AwaitReplion("Shore", function(replion: Replion.ClientReplion)
			local lines = replion:Get("Lines") :: { Outline.Line }
			createShore(lines)
			Shallows.Create(lines, replion:Get("Docks") :: { CFrame }, folder)
			Surface.Recolor()
		end)
	end)

	local lastTick, lastLook = 0, Vector3.zero
	RunService.PreRender:Connect(function()
		local look = workspace.CurrentCamera.CFrame.LookVector
		local isTick = os.clock() - lastTick > 1 / RATE or look:Dot(lastLook) < TURN
		if isTick then
			lastTick, lastLook = os.clock(), look
		end
		update(isTick)
	end)
end

return SeaController
