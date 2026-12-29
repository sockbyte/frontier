--!strict
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)
local Packet = require(ReplicatedStorage.Packages.Packet)

export type Packet = Packet.Packet

local remotes = {
	NewState = Packet("Session/NewState", Packet.String),
}

function remotes:StateCallback(state: string, callback: () -> ())
	local connection: { Disconnect: (any) -> () }? = nil

	if not RunService:IsServer() then
		connection = remotes.NewState.OnClientEvent:Connect(function(newState: string)
			if newState == state and connection then
				connection:Disconnect()
				callback()
			end
		end)
	end
end

return remotes :: typeof(remotes)
