local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Signal"))

local Net = require(ReplicatedStorage.Packages.Net)
local Packet = require(ReplicatedStorage.Packages.Packet)

export type Packet = Packet.Packet

local remotes = {
	TurnBegin = Packet("Game/TurnBegin"):: Packet.Packet<>,
	TurnEnd = Packet("Game/TurnEnd"):: Packet.Packet<>,
	
	RoundBegin = Packet("Game/RoundBegin"):: Packet.Packet<>,
	RoundEnd = Packet("Game/RoundEnd"):: Packet.Packet<>,
	
	PlayerEliminatedX = Packet("Game/PlayerEliminatedX",Packet.String,Packet.String) :: Packet.Packet<string,string>,
	
	IsRoundOn = Net:DefineRequest("Game/IsRoundOn")
}
return remotes :: typeof(remotes)
