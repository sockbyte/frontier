--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

local remotes = {
	-- Client → Server, while knocked
	GiveUp = Net:DefineEvent("Knock/GiveUp"),
	SelfRevive = Net:DefineEvent("Knock/SelfRevive"),
}

return remotes :: typeof(remotes)
