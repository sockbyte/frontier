local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Signal"))

local Net = require(ReplicatedStorage.Packages.Net)
local Packet = require(ReplicatedStorage.Packages.Packet)

export type Packet = Packet.Packet

local remotes = {
	RequestEquip = Packet("Inventory/RequestEquip",Packet.String,Packet.String):: Packet.Packet<string,string>,
}
return remotes :: typeof(remotes)
