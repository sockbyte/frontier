--!strict
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

local remotes = {
	NewState = Net:DefineEvent("Session/NewState", Net.String),
}

function remotes:StateCallback(state: string, callback: () -> ())
	local connection: { Disconnect: (any) -> () }? = nil

	if not RunService:IsServer() then
		connection = remotes.NewState:Connect(function(newState: string)
			if newState == state and connection then
				connection:Disconnect()
				callback()
			end
		end)
	end
end

return remotes :: typeof(remotes)
