local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Signal"))

local Net = require(ReplicatedStorage.Packages.Net)
local Packet = require(ReplicatedStorage.Packages.Packet)

export type Packet = Packet.Packet

local remotes = {
	RequestWheelSpin = Net: DefineRequest("Economy/RequestWheelSpin", { }, Net.Number),
	
	RequestEggBuy = Net:DefineRequest("Economy/RequestEggBuy", {Net.String} , Net.String),
	
	RequestGroupCheck = Packet("Economy/RequestGroupCheck"),
	RequestPlaytimeCheck = Packet("Economy/RequestPlaytimeCheck"),
	
	UnboxEgg =  Packet("Economy/UnboxEgg", Packet.String, Packet.String),
}
return remotes :: typeof(remotes)
