--!strict
-- Finds the ships in this server. Their models are in workspace.Ships, named after
-- their captain's UserId, with the deck as PrimaryPart.

local Grid = require(script.Parent:WaitForChild("Grid"))

local HEADROOM = 40 -- How far above the deck still counts as aboard
local DEPTH = 5.5 -- And below it, for the hold

local Ships = {}

function Ships.Get(captainId: number): Model?
	local ships = workspace:FindFirstChild("Ships")
	return ships and ships:FindFirstChild(tostring(captainId)) :: Model?
end

-- The captain of the player's crew, who's themselves unless they joined someone's voyage.
function Ships.GetCaptainId(player: Player): number
	return (player:GetAttribute("CaptainId") or player.UserId) :: number
end

-- Returns the UserId of the captain whose ship the player is standing on. In the water beside it doesn't count.
function Ships.GetAboard(player: Player): number?
	local ships, character = workspace:FindFirstChild("Ships"), player.Character
	if not ships or not character or player:GetAttribute("Swimming") then
		return nil
	end

	local position = character:GetPivot().Position
	for _, ship in ships:GetChildren() :: { any } do
		local deck = ship.PrimaryPart :: BasePart?
		if deck then
			local offset, half = deck.CFrame:PointToObjectSpace(position), deck.Size / 2
			local above = offset.Y - half.Y
			if
				math.abs(offset.X) <= half.X
				and math.abs(offset.Z) <= half.Z
				and above > -DEPTH
				and above < HEADROOM
			then
				return tonumber(ship.Name)
			end
		end
	end
	return nil
end

-- Whether the player may build on a captain's ship.
function Ships.CanBuild(player: Player, captainId: number, ship: Grid.Ship): boolean
	return player.UserId == captainId or table.find(ship.Builders, player.UserId) ~= nil
end

return Ships
