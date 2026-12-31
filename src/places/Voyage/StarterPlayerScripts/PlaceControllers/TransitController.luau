--!strict
-- Keeps a crossing private: nobody sees the ships of other crews that are still in transit.
-- The island hasn't loaded by then (see TransitService), and they see its backdrop instead.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Ships"))
local Course = require(ReplicatedStorage:WaitForChild("Course"))

local HIDE_RATE = 4

local TransitController = {}

local player = Players.LocalPlayer

local function setHidden(model: Instance, isHidden: boolean): ()
	for _, part in model:GetDescendants() :: { any } do
		if part:IsA("BasePart") or part:IsA("Decal") then
			part.LocalTransparencyModifier = if isHidden then 1 else 0
		end
	end
end

-- Hides ships and whoever sails them, and keeps at it as parts are added.
local function hideShips(): ()
	local hidden: { [Instance]: boolean } = {}
	while true do
		local ships, captainId = workspace:FindFirstChild("Ships"), Ships.GetCaptainId(player)
		for _, ship in if ships then ships:GetChildren() else {} :: { any } do
			local isHidden = Course.IsHidden(ship, captainId)
			local models: { Instance } = { ship }
			for _, other in Players:GetPlayers() do
				if other.Character and tostring(Ships.GetCaptainId(other)) == ship.Name and other ~= player then
					table.insert(models, other.Character)
				end
			end
			for _, model in models do
				if isHidden or hidden[model] then
					setHidden(model, isHidden)
					hidden[model] = isHidden or nil
				end
			end
		end
		task.wait(1 / HIDE_RATE)
	end
end

function TransitController:Start(): ()
	hideShips()
end

return TransitController
