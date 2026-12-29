local Players = game:GetService("Players")
local Iris = require(game:GetService("ReplicatedStorage").Packages.Iris)
local ProfileNetworking = require(game:GetService("ReplicatedStorage").Network.ProfileNetworking)
local SessionNetworking = require(game:GetService("ReplicatedStorage").Network.SessionNetworking)
local player = Players.LocalPlayer

local numState = Iris.State(0)
local isWindowOpen = Iris.State(true)
local doTutorial = Iris.State(false)

Iris:Connect(function()
	if isWindowOpen:get() then
		Iris.Window({ "Menu" })

		if Iris.Button({ "Create slot" }).clicked() then
			ProfileNetworking.CreateSlot:FireServer()
		end

		Iris.Text({ "Select slot:" })

		Iris.InputNum({ "" }, { number = numState })

		if Iris.Button({ "Load" }).clicked() then
			ProfileNetworking.SetSlot:FireServer(numState.value)
		end

		Iris.End()
	end
end)

SessionNetworking.NewState.OnClientEvent:Connect(function(newState: string)
	if newState == "Loading" then
		isWindowOpen:set(true)
	else
		--disconnect con
		isWindowOpen:set(false)
	end
end)
