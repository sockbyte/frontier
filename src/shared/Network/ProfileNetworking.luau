--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)
local Packet = require(ReplicatedStorage.Packages.Packet)

export type Packet = Packet.Packet

local remotes = {
	-- Requests (Client → Server)
	CreateSlot = Net:DefineEvent("ProfileFlowService/CreateSlot"),
	SetSlot = Net:DefineEvent("ProfileFlowService/SetSlot", Net.Number),
}

return remotes :: typeof(remotes)
