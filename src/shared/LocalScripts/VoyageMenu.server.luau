-- Test window for voyages, until there's real UI.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Iris = require(ReplicatedStorage.Packages.Iris)
local Replion = require(ReplicatedStorage.Packages.Replion)
local VoyageNetworking = require(ReplicatedStorage.Network.VoyageNetworking)
local player = Players.LocalPlayer

local ringState = Iris.State(1)
local data = nil

local function ringButton(label: string, event)
	Iris.InputNum({ "Ring" }, { number = ringState })
	if Iris.Button({ label }).clicked() then
		event:FireServer(ringState.value)
	end
end

local function button(label: string, event, ...)
	if Iris.Button({ label }).clicked() then
		event:FireServer(...)
	end
end

Iris:Connect(function()
	if not data then
		return
	end

	local voyage = data:Get("Voyage")
	local captainId = player:GetAttribute("CaptainId")
	local ships = workspace:FindFirstChild("Ships")
	local ship = ships and ships:FindFirstChild(tostring(captainId))

	Iris.Window({ "Voyage" })
	Iris.Text({ `Ring {voyage.Ring}, Essence {voyage.Essence}, cargo {#data:Get("Ship").Cargo}` })

	if ship then
		local arrivesIn = (ship:GetAttribute("ArrivesAt") or 0) - workspace:GetServerTimeNow()
		Iris.Text({ `{ship:GetAttribute("Phase")}, transit ends in {math.max(0, math.ceil(arrivesIn))}s` })
	end

	if voyage.Ring == 0 and not captainId then
		ringButton("Launch", VoyageNetworking.Launch)
	elseif voyage.Ring ~= 0 and captainId == player.UserId then
		ringButton("Jump", VoyageNetworking.Jump)
		button("Return to Citadel", VoyageNetworking.Return)
	elseif voyage.Ring ~= 0 then
		button("Resume voyage", VoyageNetworking.Resume)
		button("End voyage", VoyageNetworking.Return)
	end

	if RunService:IsStudio() then
		button("Add crate", VoyageNetworking.DebugAddCargo, "Crate")
	end
	Iris.End()
end)

Replion.Client:AwaitReplion("PlayerData", function(replion)
	data = replion
end)
