local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Signal"))

local Net = require(ReplicatedStorage.Packages.Net)
local Packet = require(ReplicatedStorage.Packages.Packet)

export type Packet = Packet.Packet

local remotes = {
	CastVote = Packet("Voting/CastVote", Packet.NumberS8):: Packet.Packet<number>,
	VoteUpdate = Packet("Voting/VoteUpdate", Packet.Any):: Packet.Packet<{[number]:number}>,
	StartVoting = Packet("Voting/Start",Packet.Any) :: Packet.Packet<{string}>,
	EndVoting = Packet("Voting/End") :: Packet.Packet<>,
	
	MapSel = Packet("Voting/SelectMap",Packet.String,Packet.Any) :: Packet.Packet<string,any>,
}
return remotes :: typeof(remotes)

