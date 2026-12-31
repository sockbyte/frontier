--!strict
-- A flat island with something of everything, for testing. Delete this once there's real terrain.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Backdrop = require(ReplicatedStorage:WaitForChild("Backdrop"))
local SeaService = require(script.Parent:WaitForChild("SeaService"))

local RADIUS = 270
local SIDES = 48
local SAMPLE_RADIUS = 870 -- Of the island in the backdrop sample, which is a lot bigger than this one
local HEIGHT = 4 -- Level with the decks
local DOCK_HEIGHT = 2
local DOCK_DISTANCE = 308

local BARK = Color3.fromRGB(62, 54, 64)
local LEAVES = {
	Color3.fromRGB(196, 104, 66),
	Color3.fromRGB(214, 134, 72),
	Color3.fromRGB(226, 164, 88),
	Color3.fromRGB(172, 84, 62),
}

local PlaceholderIsland = {}

local random = Random.new(1)

local function createPart(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function createOak(model: Model, position: Vector3): ()
	local height = random:NextNumber(16, 22)
	local lean = CFrame.new(position) * CFrame.Angles(random:NextNumber(-0.1, 0.1), 0, random:NextNumber(-0.1, 0.1))
	createPart(model, Vector3.new(2, height, 2), lean * CFrame.new(0, height / 2 - 1, 0), BARK)
	for _ = 1, 9 do
		local offset =
			Vector3.new(random:NextNumber(-5, 5), height + random:NextNumber(-4, 3), random:NextNumber(-5, 5))
		local size = Vector3.new(random:NextNumber(4, 7), random:NextNumber(3, 5), random:NextNumber(4, 7))
		local turn = CFrame.Angles(random:NextNumber(-0.4, 0.4), random:NextNumber(0, 6), random:NextNumber(-0.4, 0.4))
		createPart(model, size, lean * CFrame.new(offset) * turn, LEAVES[random:NextInteger(1, #LEAVES)])
	end
end

local function createIronRock(model: Model, position: Vector3): ()
	local turn = CFrame.Angles(0, random:NextNumber(0, 6), 0)
	createPart(model, Vector3.new(5, 4, 4), CFrame.new(position + Vector3.yAxis) * turn, Color3.fromRGB(98, 100, 112))
	createPart(
		model,
		Vector3.new(2, 2, 4.4),
		CFrame.new(position + Vector3.yAxis * 1.5) * turn,
		Color3.fromRGB(190, 132, 104)
	)
end

local function createRose(model: Model, position: Vector3): ()
	createPart(
		model,
		Vector3.new(0.2, 1.6, 0.2),
		CFrame.new(position + Vector3.yAxis * 0.8),
		Color3.fromRGB(70, 104, 70)
	)
	createPart(model, Vector3.one * 0.8, CFrame.new(position + Vector3.yAxis * 1.8), Color3.fromRGB(196, 62, 74))
end

local function createTreasure(model: Model, position: Vector3): ()
	createPart(model, Vector3.new(4, 2.5, 3), CFrame.new(position + Vector3.yAxis * 1.25), Color3.fromRGB(214, 170, 72))
end

local RESOURCES: { [string]: { Count: number, Create: (Model, Vector3) -> () } } = {
	Oak = { Count = 50, Create = createOak },
	IronRock = { Count = 15, Create = createIronRock },
	Rose = { Count = 40, Create = createRose },
	Treasure = { Count = 8, Create = createTreasure },
}

-- Its side, which is all of it that the sea touches.
local function addShore(): ()
	local points: { Vector3 }, quads: { { number } } = {}, {}
	for i = 0, SIDES - 1 do
		local angle = i / SIDES * 2 * math.pi
		local side = Vector3.new(math.cos(angle), 0, math.sin(angle)) * RADIUS
		table.insert(points, side + Vector3.yAxis * HEIGHT)
		table.insert(points, side * 1.001 - Vector3.yAxis * HEIGHT)
		local a, b = i * 2 + 1, (i + 1) % SIDES * 2 + 1
		table.insert(quads, { a, b, b + 1, a + 1 })
	end
	SeaService:SetGround(points, quads)
end

function PlaceholderIsland:Start(): ()
	local island = Instance.new("Model")
	island.Name = "PlaceholderIsland"

	local ground = createPart(
		island,
		Vector3.new(HEIGHT * 2, RADIUS * 2, RADIUS * 2),
		CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(92, 116, 92)
	)
	ground.Shape = Enum.PartType.Cylinder

	for i = 1, Players.MaxPlayers do
		local turn = CFrame.Angles(0, i / Players.MaxPlayers * 2 * math.pi, 0)
		local dock = createPart(island, Vector3.one, turn * CFrame.new(0, DOCK_HEIGHT, DOCK_DISTANCE), BARK)
		dock.Transparency = 1
		dock.CanCollide = false
		dock.CanQuery = false
		dock:AddTag("Dock")
	end

	for name, resource in RESOURCES do
		for _ = 1, resource.Count do
			local angle, distance = random:NextNumber(0, math.pi * 2), random:NextNumber(40, RADIUS - 30)
			local model = Instance.new("Model")
			model.Name = name
			resource.Create(model, Vector3.new(math.cos(angle) * distance, HEIGHT, math.sin(angle) * distance))
			model:SetAttribute("Type", name)
			model:AddTag("Resource")
			model.Parent = island
		end
	end
	island.Parent = workspace
	addShore()

	local sample = ServerStorage:WaitForChild("BackdropSamples"):WaitForChild("2037") :: StringValue
	Backdrop.SetSample(sample, RADIUS / SAMPLE_RADIUS)
end

return PlaceholderIsland
