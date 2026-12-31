--!strict
-- What water does to everything you see while the camera is in it. It's fog instead of an Atmosphere,
-- as that has its own color on low graphics settings. That's the same all over though, so there's
-- also a see-through dome around the camera, which makes it darker towards the bottom.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Underwater = require(ReplicatedStorage:WaitForChild("Underwater"))
local Meshes = require(script.Parent:WaitForChild("Meshes"))

local DEFS = SeaDefs.Under
local NIGHT, DEEP = 0.5, 0.35 -- How much light is left then and there
local NEAR = 0.2 -- How much haze there already is over what's right in front of you
local SKYLIGHT = 0.2 -- How much comes from all around, so that hulls are dark from below
local GLOOM_FROM, GLOOM_TO = 0.3, -0.75 -- Between which directions it gets darker, from 1 for up to -1 for down
local RADIUS = 2 -- Of the dome
local BEHIND = Vector3.zAxis * 300 -- And how far behind the camera its middle is, so that it's drawn over everything
local RINGS, SIDES = 12, 24
local CHANGED = { "FogColor", "FogStart", "FogEnd", "Ambient", "OutdoorAmbient", "EnvironmentDiffuseScale" }

local black = Color3.new()

local Haze = {}

local dome: MeshPart? = nil
local undo: (() -> ())? = nil -- Puts everything back the way it was

local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "Underwater"
tint.TintColor = DEFS.Tint
tint.Saturation = -0.08
tint.Contrast = -0.04

-- Makes the dome. Yields.
function Haze.Load(): MeshPart
	local positions: { Vector3 }, tones: { Color3 }, alphas: { number } = {}, {}, {}
	local triangles: { { number } } = {}
	for ring = 0, RINGS do
		local along = ring / RINGS
		local angle = math.lerp(math.asin(GLOOM_FROM), -math.pi / 2, along)
		local dark = math.clamp((GLOOM_FROM - math.sin(angle)) / (GLOOM_FROM - GLOOM_TO), 0, 1)
		for i = 1, SIDES do
			local turn = i / SIDES * 2 * math.pi
			local out = math.cos(angle)
			local at = Vector3.new(math.sin(turn) * out, math.sin(angle), math.cos(turn) * out) * RADIUS
			table.insert(positions, at - BEHIND)
			table.insert(tones, DEFS.Gloom)
			table.insert(alphas, dark * dark * (3 - 2 * dark) * DEFS.Gloominess)
			if ring < RINGS then
				local a, b = ring * SIDES + i, ring * SIDES + i % SIDES + 1
				table.insert(triangles, { a, b, a + SIDES })
				table.insert(triangles, { b, b + SIDES, a + SIDES })
			end
		end
	end
	local part, mesh, vertices, shades = Meshes.CreateSoft(#positions, (BEHIND.Z + RADIUS) * 2, triangles)
	mesh:BatchSetValues(vertices, positions)
	mesh:BatchSetValues(shades, tones)
	mesh:BatchSetValues(shades, alphas)
	part.Name = "Gloom"
	part.Material = Enum.Material.Neon -- So that light doesn't change it
	dome = part
	return part
end

local function start(): ()
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") -- They'd shine through the surface
	local before: { [string]: any } = {}
	for _, name in CHANGED do
		before[name] = (Lighting :: any)[name]
	end
	if atmosphere then
		atmosphere.Parent = nil
	end
	if rays then
		rays.Parent = nil
	end
	Lighting.FogStart, Lighting.FogEnd = -DEFS.Reach * NEAR / (1 - NEAR), DEFS.Reach
	Lighting.EnvironmentDiffuseScale = SKYLIGHT
	tint.Parent = Lighting
	undo = function()
		tint.Parent = nil
		for name, value in before do
			(Lighting :: any)[name] = value
		end
		if atmosphere then
			atmosphere.Parent = Lighting
		end
		if rays then
			rays.Parent = Lighting
		end
	end
end

function Haze.Hide(): ()
	if undo then
		undo()
		undo = nil
	end
end

-- `depth` is how far the camera is below the surface. Returns its color and how much light there is, up to 1.
function Haze.Show(camera: CFrame, depth: number): (Color3, number)
	if not undo then
		start()
	end
	if dome then
		local _, turn = camera:ToOrientation()
		dome.CFrame = CFrame.new(camera.Position) * CFrame.fromOrientation(0, turn, 0) * CFrame.new(BEHIND)
	end
	local look = camera.LookVector
	local _, day = Underwater.GetSun()
	local light = math.lerp(NIGHT, 1, day) * math.lerp(1, DEEP, math.clamp(depth / DEFS.Dark, 0, 1))
	local color = DEFS.Ahead:Lerp(if look.Y > 0 then DEFS.Above else DEFS.Below, math.abs(look.Y))
	Lighting.FogColor = black:Lerp(color, light)
	Lighting.Ambient = black:Lerp(DEFS.Shade, light)
	Lighting.OutdoorAmbient = Lighting.Ambient
	return Lighting.FogColor, light
end

return Haze
