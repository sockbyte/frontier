-- Test window for trying out waves. The server changes them, so they're the same for everyone and
-- ships rock on what you see.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Iris: any = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Iris"))
local Replion: any = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Replion"))
local SeaNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("SeaNetworking"))
local Waves = require(ReplicatedStorage:WaitForChild("Waves"))

local SEND_TIME = 0.1 -- At least this long in between
local SLIDERS = {
	{ Name = "Roughness", Label = "Roughness", Least = 0, Most = 4 },
	{ Name = "Speed", Label = "Speed", Least = 0, Most = 3 },
	{ Name = "SwellHeight", Label = "Swell height", Least = 0, Most = 4 },
	{ Name = "SwellLength", Label = "Swell length", Least = 0.4, Most = 3 },
	{ Name = "ChopHeight", Label = "Chop height", Least = 0, Most = 4 },
	{ Name = "ChopLength", Label = "Chop length", Least = 0.4, Most = 3 },
}
local STATES = { "Calm", "Harbor", "Storm" }

local WaveMenuController = {}

local position, size = Iris.State(Vector2.zero), Iris.State(Vector2.new(420, 200))
local values, sent = {}, {}
local lastSent = 0

local function send(): ()
	if os.clock() - lastSent < SEND_TIME then
		return
	end
	for _, slider in SLIDERS do
		local value = values[slider.Name].value
		if value ~= sent[slider.Name] then
			sent[slider.Name], lastSent = value, os.clock()
			SeaNetworking.Tune:FireServer(slider.Name, value)
		end
	end
end

local function draw(): ()
	Iris.PushId("Waves")
	Iris.Window({ "Waves" }, { position = position, size = size })
	for _, slider in SLIDERS do
		Iris.PushId(slider.Name) -- Widgets are known by their line
		Iris.SliderNum({ slider.Label, 0.05, slider.Least, slider.Most, "%.2fx" }, { number = values[slider.Name] })
		Iris.PopId()
	end
	Iris.SameLine()
	for _, name in STATES do
		Iris.PushId(name)
		if Iris.Button({ name }).clicked() then
			SeaNetworking.SetState:FireServer(name)
		end
		Iris.PopId()
	end
	if Iris.Button({ "Reset" }).clicked() then
		for _, state in values do
			state:set(1)
		end
	end
	Iris.End()
	Iris.End()
	Iris.PopId()
	send()
end

function WaveMenuController:Start(): ()
	if not RunService:IsStudio() then
		return
	end
	for name, value in Waves.Tuning do
		values[name], sent[name] = Iris.State(value), value
	end
	Replion.Client:AwaitReplion("PlayerData", function()
		position:set(Vector2.new(workspace.CurrentCamera.ViewportSize.X - 440, 380)) -- Below the theme window
		Iris:Connect(draw)
	end)
end

return WaveMenuController
