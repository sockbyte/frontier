--!strict
-- Shakes a resource when it's hit, and tips it over if it's one that falls.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ResourceDefs = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ResourceDefs"))
local ResourceNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("ResourceNetworking"))

local SHAKE_TIME = 0.35
local SHAKE_ANGLE = math.rad(4)
local FALL_TIME = 1 -- Matches ResourceService

local ResourceController = {}

local resting: { [Model]: CFrame } = {}
local stopLast: { [Model]: () -> () } = {}

local function animate(model: Model, direction: Vector3, falls: boolean): ()
	if stopLast[model] then
		stopLast[model]()
	end
	model:PivotTo(resting[model] or model:GetPivot())
	resting[model] = model:GetPivot()

	local bounds, size = model:GetBoundingBox()
	local base = CFrame.new(bounds.Position - Vector3.yAxis * size.Y / 2)
	local offset = base:ToObjectSpace(resting[model])
	local axis = (Vector3.yAxis :: Vector3):Cross(direction)
	local duration = if falls then FALL_TIME else SHAKE_TIME
	local started = os.clock()

	local connection: RBXScriptConnection
	local function stop()
		connection:Disconnect()
		stopLast[model] = nil
	end
	stopLast[model] = stop

	connection = RunService.RenderStepped:Connect(function()
		local t = math.min((os.clock() - started) / duration, 1)
		local angle = if falls then t ^ 3 * math.pi / 2 else math.sin(t * math.pi * 3) * (1 - t) * SHAKE_ANGLE
		model:PivotTo(base * CFrame.fromAxisAngle(axis, angle) * offset)
		if t == 1 then
			stop()
			resting[model] = nil
		end
	end)
end

function ResourceController:Start(): ()
	ResourceNetworking.Hit:Connect(function(model: Model?, direction: Vector3, finished: boolean)
		if model then
			local def = ResourceDefs[model:GetAttribute("Type") :: string]
			animate(model, direction, finished and def.Falls == true)
		end
	end)
end

return ResourceController
