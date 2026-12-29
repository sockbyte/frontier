local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Signal"))

local Net = require(ReplicatedStorage.Packages.Net)
local Packet = require(ReplicatedStorage.Packages.Packet)

export type Packet = Packet.Packet

local remotes = {
	BindBunny = Packet("Bunny/Bind", Packet.Instance):: Packet.Packet<Instance>,
	
	SendBunnyPowerAndRotatation = Packet("Bunny/SendBunnyPowerAndRotatation", Packet.NumberU32,Packet.Vector3F32) :: Packet.Packet<number,Vector3>
	--DebugBunnyLeap = Packet("Bunny/DebugBunnyLeap", Packet.Vector3F32) :: Packet.Packet<Vector3>

}
return remotes :: typeof(remotes)
