--!strict
--[[
	What the server knows about the sea: how rough it is for each ship, and where the shore
	is. Clients draw it themselves (see SeaController).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Replion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Replion"))
local Ships = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Ships"))
local SeaNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("SeaNetworking"))
local Outline = require(ReplicatedStorage:WaitForChild("Outline"))
local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Waves = require(ReplicatedStorage:WaitForChild("Waves"))

local LOOSE = 1.6 -- How far lines can stray from the real shore. More is more angular.
local LONGEST = 26

local SeaService = {}

-- Where the surface cuts the ground. Points are named after the edge they're on, which the two
-- faces beside it share, and lead on to each other with the land on their right.
local function cut(points: { Vector3 }, quads: { { number } }): ({ [number]: Vector2 }, { [number]: number })
	local shore: { [number]: Vector2 }, nexts: { [number]: number } = {}, {}
	local function cross(a: number, b: number): number
		local key = math.min(a, b) * 1e7 + math.max(a, b)
		local from, to = points[a], points[b]
		local point = from:Lerp(to, (SeaDefs.Level - from.Y) / (to.Y - from.Y))
		shore[key] = Vector2.new(point.X, point.Z)
		return key
	end

	for _, quad in quads do
		local a, b, c, d = quad[1], quad[2], quad[3], quad[4]
		local isShort = (points[a] - points[c]).Magnitude < (points[b] - points[d]).Magnitude
		for _, face in if isShort then { { a, b, c }, { a, c, d } } else { { a, b, d }, { b, c, d } } do
			local up: number?, down: number? = nil, nil
			for i, from in face do
				local to = face[i % 3 + 1]
				local isDry = points[from].Y > SeaDefs.Level
				if isDry ~= (points[to].Y > SeaDefs.Level) then
					if isDry then
						down = cross(from, to)
					else
						up = cross(from, to)
					end
				end
			end
			if up and down then
				nexts[up] = down
			end
		end
	end
	return shore, nexts
end

-- Joins the points up into lines, which are loops unless the ground ends there.
local function join(shore: { [number]: Vector2 }, nexts: { [number]: number }): { Outline.Line }
	local isLater: { [number]: boolean } = {}
	for _, key in nexts do
		isLater[key] = true
	end

	local lines: { Outline.Line } = {}
	local function follow(start: number)
		local line: Outline.Line = { Points = {}, IsLoop = false }
		local key: number? = start
		while key and shore[key] do
			table.insert(line.Points, shore[key])
			shore[key] = nil
			key = nexts[key]
		end
		line.IsLoop = key == start
		if #line.Points > 2 then
			table.insert(lines, line)
		end
	end
	for key in nexts do
		if not isLater[key] then
			follow(key)
		end
	end
	for key in nexts do
		if shore[key] then
			follow(key)
		end
	end
	return lines
end

-- Fewer, longer pieces with real corners. They go around the outside of the real shore.
local function straighten(line: Outline.Line): Outline.Line
	local all = table.clone(line.Points)
	if line.IsLoop then
		table.insert(all, all[1])
	end

	local points: { Vector2 }, strays: { number } = {}, {} -- How far the shore is outside of the piece after each point
	local function split(first: number, last: number)
		local from, side = all[first], all[last] - all[first]
		local isPiece = side.Magnitude > 0.01
		local furthest, middle, stray = 0, (first + last) // 2, 0
		for i = first + 1, last - 1 do
			local offset = all[i] - from
			local distance = if isPiece then side.Unit:Cross(offset) else offset.Magnitude
			stray = math.max(stray, -distance)
			if math.abs(distance) > math.max(furthest, LOOSE) then
				furthest, middle = math.abs(distance), i
			end
		end
		if last - first > 1 and (furthest > 0 or side.Magnitude > LONGEST or not isPiece) then
			split(first, middle)
			split(middle, last)
		elseif isPiece then
			table.insert(points, from)
			table.insert(strays, stray)
		end
	end
	split(1, #all)
	if not line.IsLoop then
		table.insert(points, all[#all])
		table.insert(strays, 0)
	end

	for i, out in Outline.GetOutward({ Points = points, IsLoop = line.IsLoop }) do
		points[i] += out * math.max(strays[i], strays[(i - 2) % #strays + 1])
	end
	return { Points = points, IsLoop = line.IsLoop }
end

-- Slowly gets the sea around a ship to one of SeaDefs.States. Its crew sees and feels it.
function SeaService:SetState(ship: Model, name: string): ()
	ship:SetAttribute("SeaBefore", if ship:GetAttribute("Sea") then Waves.GetState(ship) else SeaDefs.States[name])
	ship:SetAttribute("SeaChangedAt", workspace:GetServerTimeNow())
	ship:SetAttribute("Sea", name)
end

-- Finds the shoreline, which is where the ground goes through the surface, so that clients can
-- draw foam along it and the bed around it without having the ground. Takes the ground as four
-- points per face, going round so that they face up. Call it once, with at least everything near the
-- surface, and after adding all docks as the bed is deeper there. The ground has to go on down for
-- at least 5 studs below the surface, as the bed starts just inside of it.
function SeaService:SetGround(points: { Vector3 }, quads: { { number } }): ()
	local lines: { Outline.Line } = {}
	for _, line in join(cut(points, quads)) do
		table.insert(lines, straighten(line))
	end
	local docks: { CFrame } = {}
	for _, dock in CollectionService:GetTagged("Dock") do
		table.insert(docks, (dock :: BasePart).CFrame)
	end
	Replion.Server.new({ Channel = "Shore", ReplicateTo = "All", Data = { Lines = lines, Docks = docks } })
end

-- For trying out waves (see WaveMenuController). Nobody's listening outside of Studio.
function SeaService:Start(): ()
	if not RunService:IsStudio() then
		return
	end
	SeaNetworking.Tune:Connect(function(_, name: string, value: number)
		if Waves.Tuning[name] and value == value then
			local least = if name:find("Length") then 0.2 else 0 -- Waves that short would be endlessly steep
			ReplicatedStorage.Waves:SetAttribute(name, math.clamp(value, least, 5))
		end
	end)
	SeaNetworking.SetState:Connect(function(player: Player, name: string)
		local ship = Ships.Get(Ships.GetCaptainId(player))
		if ship and SeaDefs.States[name] then
			SeaService:SetState(ship, name)
		end
	end)
end

return SeaService
