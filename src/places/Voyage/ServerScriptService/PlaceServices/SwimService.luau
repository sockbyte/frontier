--!strict
--[[
	What the server does about players in the water: their "Swimming" attribute tells everyone,
	they put their tools away, and nobody gets left behind at sea. Their own game does the
	swimming (see SwimController).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Ships"))
local Swim = require(ReplicatedStorage:WaitForChild("Swim"))

local RATE = 10
local LEFT_BEHIND = 110 -- How far a ship under way gets before they're put back on it

local SwimService = {}

local function update(player: Player): ()
	local character, ship = player.Character, Ships.Get(Ships.GetCaptainId(player))
	local root = character and character.PrimaryPart
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not character
		or not root
		or not humanoid
		or not ship
		or not ship:GetAttribute("Sea")
		or not ship.PrimaryPart
	then
		player:SetAttribute("Swimming", nil)
		return
	end

	local isIn = humanoid.Health > 0 and Swim.IsIn(ship, root, player:GetAttribute("Swimming") == true)
	player:SetAttribute("Swimming", isIn or nil)
	if isIn then
		humanoid:UnequipTools()
		local distance = (root.Position - ship.PrimaryPart.Position).Magnitude
		if ship:GetAttribute("Phase") ~= "Docked" and distance > LEFT_BEHIND then
			local place = ship:FindFirstChild("Spawn") :: BasePart
			character:PivotTo(place.CFrame * CFrame.new(0, humanoid.HipHeight + root.Size.Y, 0))
			root.AssemblyLinearVelocity = ship.PrimaryPart.AssemblyLinearVelocity
		end
	end
end

function SwimService:Start(): ()
	while true do
		for _, player in Players:GetPlayers() do
			update(player)
		end
		task.wait(1 / RATE)
	end
end

return SwimService
