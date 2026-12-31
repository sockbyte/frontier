--!strict
--[[
	What water does to the colors of things in it.

	It could be done with see-through layers over them, but each of those has to be drawn on the
	whole screen, which costs a lot more than everything else about the sea.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))

local DEFS = SeaDefs.Clear
local THICKNESS = 6 -- Over how much depth each layer starts, so that nothing changes at once
local SUN_FROM, SUN_TO = 0, 0.35 -- How high the sun is when it starts to get light in there, and when it's day
local LOWEST = math.sin(math.rad(42)) -- How far to the side the sun can seem to be, as water bends its light down

local Underwater = {}

-- What a see-through color over another looks like. Light adds up differently than colors do.
function Underwater.Blend(over: Color3, under: Color3, transparency: number): Color3
	local function mix(a: number, b: number): number
		return (a ^ 2.2 * (1 - transparency) + b ^ 2.2 * transparency) ^ (1 / 2.2)
	end
	return Color3.new(mix(over.R, under.R), mix(over.G, under.G), mix(over.B, under.B))
end

-- How something that's this deep looks through the layers above it, up to the one that's drawn.
function Underwater.Cover(color: Color3, depth: number): Color3
	for i = #DEFS.Layers - 1, 1, -1 do
		local layer = DEFS.Layers[i]
		local x = math.clamp((depth - layer.Depth) / THICKNESS, 0, 1)
		color = Underwater.Blend(layer.Color, color, 1 - (1 - layer.Transparency) * x)
	end
	return color
end

-- What's left of a color this deep, which is mostly blue.
function Underwater.Tint(color: Color3, depth: number): Color3
	local loss = DEFS.Loss * math.max(depth, 0)
	return Color3.new(color.R * math.exp(-loss.X), color.G * math.exp(-loss.Y), color.B * math.exp(-loss.Z))
end

-- How something in the water looks from above.
function Underwater.GetColor(color: Color3, depth: number): Color3
	return Underwater.Cover(Underwater.Tint(color, depth), depth)
end

-- Where the sun is from under water, and how much light there is, up to 1.
function Underwater.GetSun(): (Vector3, number)
	local sun = Lighting:GetSunDirection()
	local light = math.clamp((sun.Y - SUN_FROM) / (SUN_TO - SUN_FROM), 0, 1)
	local aside = Vector3.new(sun.X, 0, sun.Z)
	if sun.Y < 0 or aside.Magnitude > LOWEST then
		aside = aside.Unit * LOWEST
	end
	return aside + Vector3.yAxis * math.sqrt(1 - aside:Dot(aside)), light
end

return Underwater
