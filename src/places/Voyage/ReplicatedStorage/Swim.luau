--!strict
-- When someone's in the water, which both their own game and the server work out.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Water = require(ReplicatedStorage:WaitForChild("Water"))

local FLOAT = 0.8 -- How far the middle of a body is below the surface, for one of the usual size
local ENTER = 1.5 -- How far down it has to be before they start. This far apart, waves in the shallows don't make it flicker.
local LEAVE = -1.2 -- And before they stop, if they can't stand there

local Swim = {}

-- Avatars come in different sizes, and everything here goes with it.
local function getScale(root: BasePart): number
	return root.Size.Y / 2
end

-- How high the middle of a floating body should be.
function Swim.GetGoal(ship: Model, root: BasePart): number
	return Water.GetHeight(ship, root.Position) - FLOAT * getScale(root)
end

-- `wasIn` is whether they were before. `ship` is their own, as the sea is only like this for its crew.
function Swim.IsIn(ship: Model, root: BasePart, wasIn: boolean): boolean
	local depth = Water.GetHeight(ship, root.Position) - root.Position.Y
	return depth > (if wasIn then LEAVE else ENTER) * getScale(root) and not Water.IsDry(root.Position)
end

return Swim
