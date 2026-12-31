--!strict
-- A pier with a market stall, far from the map, for testing. Not used once the map has parts tagged "Dock".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local ORIGIN = CFrame.new(0, 0, 3000)
local WIDTH = 16
local TOP = 6.5 -- Level with the decks
local DOCK_HEIGHT = 4.5
local DOCK_SPACING = 100 -- Ships lie alongside, one behind the other
local DOCK_DISTANCE = WIDTH / 2 + 11.5 -- Leaves a small gap to the side of a Sloop

local PlaceholderPier = {}

local function createPart(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = ORIGIN * cframe
	part.Color = color
	part.Anchored = true
	part.Parent = parent
	return part
end

function PlaceholderPier:Start(): ()
	if #CollectionService:GetTagged("Dock") > 0 then
		return
	end

	local pier = Instance.new("Model")
	pier.Name = "PlaceholderPier"

	local length = math.ceil(Players.MaxPlayers / 2) * DOCK_SPACING
	local wood = Color3.fromRGB(105, 80, 58)
	createPart(pier, Vector3.new(WIDTH, 4, length), CFrame.new(0, TOP - 2, length / 2), wood)

	for i = 0, Players.MaxPlayers - 1 do
		local side = if i % 2 == 0 then 1 else -1
		local position = CFrame.new(side * DOCK_DISTANCE, DOCK_HEIGHT, (i // 2 + 0.57) * DOCK_SPACING)
		local dock = createPart(pier, Vector3.one, position, wood)
		dock.Transparency = 1
		dock.CanCollide = false
		dock.CanQuery = false
		dock:AddTag("Dock")
	end

	if #CollectionService:GetTagged("Market") == 0 then
		local red = Color3.fromRGB(150, 62, 58)
		local counter = createPart(pier, Vector3.new(8, 3, 2), CFrame.new(0, TOP + 1.5, 5), wood)
		counter:AddTag("Market")
		createPart(pier, Vector3.new(0.5, 9, 0.5), CFrame.new(-4, TOP + 4.5, 3), wood)
		createPart(pier, Vector3.new(0.5, 9, 0.5), CFrame.new(4, TOP + 4.5, 3), wood)
		createPart(pier, Vector3.new(10, 0.5, 6), CFrame.new(0, TOP + 9, 5), red)
	end

	pier.Parent = workspace
end

return PlaceholderPier
