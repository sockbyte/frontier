--!strict
-- Where there's water, for whoever and whatever gets into it. It's the same as what SeaController draws.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShipDefs = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ShipDefs"))
local Course = require(ReplicatedStorage:WaitForChild("Course"))
local SeaDefs = require(ReplicatedStorage:WaitForChild("SeaDefs"))
local Waves = require(ReplicatedStorage:WaitForChild("Waves"))

local HEADROOM = 40 -- How far above a deck waves don't count

local Water = {}

-- How high it is at a point, for the crew of a ship.
function Water.GetHeight(ship: Model, at: Vector3): number
	local place = at + Course.GetDrift(ship)
	return SeaDefs.Level + Waves.GetTops({ place.X }, { place.Z }, Waves.GetState(ship))[1]
end

-- How far a hull goes to either side, this far from the middle of the deck.
local function getWidth(outline: { Vector2 }, z: number): number
	for i = 2, #outline do
		local from, to = outline[i - 1], outline[i]
		if z >= from.Y and z <= to.Y then
			return math.lerp(from.X, to.X, (z - from.Y) / (to.Y - from.Y))
		end
	end
	return 0
end

-- Whether a point is in a ship or above its deck, where there's none however low it is.
function Water.IsDry(at: Vector3): boolean
	local ships = workspace:FindFirstChild("Ships")
	for _, ship in if ships then ships:GetChildren() else {} :: { any } do
		local deck = ship.PrimaryPart :: BasePart?
		local def = ShipDefs[ship:GetAttribute("Class")]
		if not deck or not def then
			continue
		end
		local place = deck.CFrame:PointToObjectSpace(at)
		local depth = deck.Size.Y / 2 - place.Y
		if depth < -HEADROOM or depth > def.Hull[#def.Hull].Depth then
			continue
		end
		local below = 2
		while below < #def.Hull and def.Hull[below].Depth < depth do
			below += 1
		end
		local top, bottom = def.Hull[below - 1], def.Hull[below]
		local x = math.clamp((depth - top.Depth) / (bottom.Depth - top.Depth), 0, 1)
		local width = math.lerp(getWidth(top.Outline, place.Z), getWidth(bottom.Outline, place.Z), x)
		if math.abs(place.X) < width then
			return true
		end
	end
	return false
end

return Water
