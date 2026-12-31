--!strict
--[[
	The way ships go, which everyone works out for themselves from the ship's attributes:
		Dock       Where it's going. Ships come from straight behind it, so they never turn.
		ArrivesAt  When it gets to the harbor approach

	A ship in transit is really already there, just too far out for the island to load. The sea
	moves past it instead, so that crews are safe on deck however long it takes. Shortly before
	the approach the ship gets going as the sea stops, which doesn't show, and it only slows down
	as it nears its dock.
]]

local EARLY = 10 -- When it gets going, in seconds before the approach. No transit can be shorter.
local START = 14 -- How long that takes
local BRAKE_AT = 30 -- After it got going
local BRAKE = 16

local Course = {}

Course.Speed = 40
Course.Time = BRAKE_AT + BRAKE - EARLY -- From the start of the approach to the dock
Course.MeetTime = START - EARLY -- From there until the sea is where it really is (see GetDrift)

-- How far something gets by speeding up to 1 in so long, and going on like that.
local function speedUp(time: number, duration: number): number
	local x = math.max(time / duration, 0)
	return duration * (if x < 1 then x ^ 3 - x ^ 4 / 2 else x - 0.5)
end

Course.Length = Course.Speed * (speedUp(BRAKE_AT + BRAKE, START) - speedUp(BRAKE, BRAKE))

-- Since it got going.
local function getTime(ship: Model): number
	return workspace:GetServerTimeNow() - (ship:GetAttribute("ArrivesAt") :: number) + EARLY
end

-- How far a ship really is from its dock.
function Course.GetDistance(ship: Model): number
	local time = getTime(ship)
	return Course.Length - Course.Speed * (speedUp(time, START) - speedUp(time - BRAKE_AT, BRAKE))
end

-- How far the sea is from where it really is, for those on this ship. The island ahead is as far
-- off, so that has to be the backdrop until there's none left.
function Course.GetDrift(ship: Model): Vector3
	local time = getTime(ship)
	return (ship:GetAttribute("Dock") :: CFrame).ZVector * Course.Speed * (START / 2 - time + speedUp(time, START))
end

-- How fast the sea moves past, for those on this ship.
function Course.GetFlow(ship: Model): Vector3
	local x = math.clamp(getTime(ship) / START, 0, 1)
	return (ship:GetAttribute("Dock") :: CFrame).ZVector * Course.Speed * (1 - x * x * (3 - 2 * x))
end

function Course.IsMet(ship: Model): boolean
	return getTime(ship) >= START
end

-- How fast a ship goes through the water, up to 1.
function Course.GetSpeed(ship: Model): number
	local x = math.clamp((getTime(ship) - BRAKE_AT) / BRAKE, 0, 1)
	return 1 - x * x * (3 - 2 * x)
end

-- Whether a ship can't be seen, as only its crew does while it's in transit.
function Course.IsHidden(ship: Model, captainId: number): boolean
	return ship:GetAttribute("Phase") == "Transit" and ship.Name ~= tostring(captainId)
end

return Course
