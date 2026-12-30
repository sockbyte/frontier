--!strict
-- Shows the crew's Essence, which is on their ship's "Essence" attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Ships = require(Modules:WaitForChild("Ships"))
local UI = require(Modules:WaitForChild("UI"))

type Use = (any) -> any -- Fusion's own type trips up the checker

local EssenceController = {}

local player = Players.LocalPlayer

function EssenceController:Start(): ()
	local scope = Fusion.scoped(Fusion)
	local essence = scope:Value(nil :: number?)
	UI.Screen(scope, "Essence", {
		UI.Bar(
			scope,
			{
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Visible = scope:Computed(function(use: Use)
					return use(essence) ~= nil
				end),
			},
			Enum.FillDirection.Horizontal,
			{
				UI.Label(scope, {
					TextSize = 18,
					Text = scope:Computed(function(use: Use)
						return `✨ {use(essence)}`
					end),
					[Fusion.Children] = UI.Padding(scope, 8, 4),
				}),
			}
		),
	})

	RunService.Heartbeat:Connect(function()
		local ship = Ships.Get(Ships.GetCaptainId(player))
		essence:set(ship and ship:GetAttribute("Essence") :: number?)
	end)
end

return EssenceController
