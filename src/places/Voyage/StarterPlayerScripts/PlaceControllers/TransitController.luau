--!strict
--[[
	Draws the sea around the camera. While our ship is in transit it's really
	anchored, so foam streams past to make it look like it's sailing.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FOAM_COUNT = 60
local FOAM_SPEED = 40
local FOAM_AREA = Vector2.new(400, 800)

local TransitController = {}

local player = Players.LocalPlayer

local function createPart(size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function getShip(): Model?
	local ships = workspace:FindFirstChild("Ships")
	return ships and ships:FindFirstChild(tostring(player:GetAttribute("CaptainId"))) :: Model?
end

function TransitController:Start(): ()
	local sea = createPart(Vector3.new(2048, 1, 2048), Color3.fromRGB(38, 92, 122))
	sea.Name = "Sea"
	sea.Parent = workspace

	local foamFolder = Instance.new("Folder")
	foamFolder.Name = "Foam"

	local foam: { BasePart } = {}
	local offsets: { Vector2 } = {}
	for i = 1, FOAM_COUNT do
		foam[i] = createPart(Vector3.new(0.6, 0.1, math.random(6, 16)), Color3.new(1, 1, 1))
		foam[i].Transparency = 0.5
		foam[i].Parent = foamFolder
		offsets[i] = Vector2.new(math.random() - 0.5, math.random()) * FOAM_AREA
	end

	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera.CFrame.Position
		sea.CFrame = CFrame.new(camera.X, -sea.Size.Y / 2, camera.Z)

		local ship = getShip()
		if not ship or ship:GetAttribute("Phase") ~= "Transit" then
			foamFolder.Parent = nil
			return
		end
		foamFolder.Parent = workspace

		local pivot = ship:GetPivot()
		local origin = pivot - Vector3.yAxis * pivot.Y
		local cframes: { CFrame } = {}
		for i, offset in offsets do
			local z = (offset.Y + os.clock() * FOAM_SPEED) % FOAM_AREA.Y - FOAM_AREA.Y / 2
			cframes[i] = origin * CFrame.new(offset.X, 0, z)
		end
		workspace:BulkMoveTo(foam, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return TransitController
