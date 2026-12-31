--!strict
--[[
	Fish around our ship, to try out the water you can see into. They're only something to look
	at, and everyone has their own.

	Each one keeps up with the ship for a while, circling beside it, and then falls behind and
	goes deeper until it's back. That way they look right at any speed.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ships = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Ships"))
local Course = require(ReplicatedStorage:WaitForChild("Course"))
local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Underwater = require(ReplicatedStorage:WaitForChild("Underwater"))

local IS_ON = false -- Fish are off for now, and nothing here runs until this is true

local COUNT = 6
local PERIOD = 110 -- How long it takes until one is back, in seconds
local COMPANY = 0.75 -- How much of that it's beside the ship
local BESIDE, REACH = Vector3.new(31, -16, 4), Vector3.new(8, 2, 24) -- Where it circles, from the middle of the ship
local AWAY = Vector3.new(48, -34, 85)
local PACE = 0.13 -- The same for all, so they don't swim through each other
local HEADING = 12 -- How much the ship's speed counts for where they look. More is straighter ahead.
local AHEAD = 0.2

type Fish = {
	Root: BasePart,
	Tail: Motor6D,
	Rest: CFrame,
	Colors: { [BasePart]: Color3 },
	Depth: number, -- That it's colored for
	Side: number,
	Offset: number,
}

local FishController = {}

local player = Players.LocalPlayer

local function create(index: number, parent: Instance): Fish
	local model = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Fish"):Clone() :: any
	model:ScaleTo(0.8 + index % 3 * 0.25)
	model.Parent = parent
	local tail = model.PrimaryPart:FindFirstChildOfClass("Motor6D")
	local colors: { [BasePart]: Color3 } = {}
	for _, part in model:GetChildren() do
		colors[part] = part.Color
	end
	return {
		Root = model.PrimaryPart,
		Tail = tail,
		Rest = tail.C0,
		Colors = colors,
		Depth = 0,
		Side = if index % 2 == 0 then 1 else -1,
		Offset = index / COUNT,
	}
end

-- Where it is from the ship, with Z behind that.
local function getPlace(fish: Fish, time: number): Vector3
	local along = (time / PERIOD + fish.Offset) % 1
	local x = math.clamp(math.min(along, COMPANY - along) / (1 - COMPANY) * 2, 0, 1)
	local angle = (time * PACE + fish.Offset * math.pi * 2) * fish.Side
	local beside = BESIDE + REACH * Vector3.new(math.sin(angle), math.sin(angle * 0.6), math.cos(angle))
	return AWAY:Lerp(beside, x * x * (3 - 2 * x)) * Vector3.new(fish.Side, 1, 1)
end

local function color(fish: Fish, depth: number): ()
	if depth ~= fish.Depth then
		fish.Depth = depth
		for part, original in fish.Colors do
			part.Color = Underwater.GetColor(original, depth)
		end
	end
end

local function move(fish: Fish, ship: Model): ()
	local time = workspace:GetServerTimeNow() % 100000
	local speed = Course.GetSpeed(ship)
	local place = getPlace(fish, time)
	local velocity = (getPlace(fish, time + AHEAD) - place) / AHEAD - Vector3.zAxis * speed * HEADING
	local deck = (ship.PrimaryPart :: BasePart).Position
	local frame = (ship:GetAttribute("Dock") :: CFrame).Rotation + Vector3.new(deck.X, SeaDefs.Level, deck.Z)

	color(fish, math.round(-place.Y))
	local beat = time * 4.5 + fish.Offset * 40
	local lean = CFrame.Angles(0, math.sin(beat - 1) * 0.07, math.sin(time * 0.6 + fish.Offset * 20) * 0.16)
	fish.Root.CFrame = frame * CFrame.lookAlong(place, velocity) * lean
	fish.Tail.C0 = fish.Rest * CFrame.Angles(0, math.sin(beat) * 0.4, 0)
end

function FishController:Start(): ()
	if not IS_ON then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "Fish"
	local school: { Fish } = {}
	for i = 1, COUNT do
		school[i] = create(i, folder)
	end

	RunService.PreRender:Connect(function()
		local ship = Ships.Get(Ships.GetCaptainId(player))
		local isShown = ship ~= nil and ship.PrimaryPart ~= nil and ship:GetAttribute("ArrivesAt") ~= nil
		folder.Parent = if isShown then workspace else nil
		if isShown then
			for _, fish in school do
				move(fish, ship :: Model)
			end
		end
	end)
end

return FishController
