local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Signal"))

local Net = require(ReplicatedStorage.Packages.Net)
local Packet = require(ReplicatedStorage.Packages.Packet)

export type Packet = Packet.Packet

local remotes = {
	ChangeSetting = Packet("Settings/ChangeSetting",Packet.String,Packet.Any):: Packet.Packet<string,any>,
	
	AFKToggle = Packet("Settings/Packet",Packet.Boolean8) :: Packet.Packet<boolean>
}
return remotes :: typeof(remotes)
