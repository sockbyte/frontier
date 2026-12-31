--!strict
--[[
	Shows the island ahead while we're in transit. It fades in once it's made, and comes closer
	with the sea. When the sea is where it really is, so is the backdrop: the real island loads
	in its place, and it fades out again.

	Things this far away aren't drawn at most graphics levels. So while it's far, it's drawn
	smaller and as much closer to the camera, which looks the same.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ships = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Ships"))
local Backdrop = require(ReplicatedStorage:WaitForChild("Backdrop"))
local Course = require(ReplicatedStorage:WaitForChild("Course"))
local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))

local FADE_TIME = 6
local LOAD_TIME = 10 -- How long the real island gets at most
local REACH = 750 -- How far away its shore is drawn at most, in studs

local BackdropController = {}

local player = Players.LocalPlayer

local function awaitShip(): Model
	while true do
		local ship = Ships.Get(Ships.GetCaptainId(player))
		if ship and ship:GetAttribute("ArrivesAt") then
			return ship
		end
		task.wait()
	end
end

function BackdropController:Start(): ()
	local model, ship = Backdrop.Create(), awaitShip()
	if not model or Course.IsMet(ship) then
		return
	end
	local parts, fullScale = model:QueryDescendants("BasePart") :: { any }, model:GetScale()
	local dock = ship:GetAttribute("Dock") :: CFrame

	local isLoaded = false
	task.spawn(function()
		while not Course.IsMet(ship) do
			task.wait()
		end
		player:RequestStreamAroundAsync(dock.Position, LOAD_TIME)
		isLoaded = true
	end)

	local shown = 0
	model.Parent = workspace
	repeat
		local eye, drift = workspace.CurrentCamera.CFrame.Position, Course.GetDrift(ship)
		local scale = math.min(REACH / (dock.Position - drift - eye).Magnitude, 1)
		model:ScaleTo(fullScale * scale)
		model:PivotTo(CFrame.new(eye:Lerp(Vector3.yAxis * SeaDefs.Level - drift, scale)))
		for _, part in parts do
			part.Transparency = 1 - shown
		end
		local step = RunService.PreRender:Wait() / FADE_TIME
		shown = math.clamp(shown + (if isLoaded then -step else step), 0, 1)
	until isLoaded and shown == 0
	model:Destroy()
end

return BackdropController
