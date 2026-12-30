--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

local remotes = {
	-- Client → Server: the chest's key (see Grid.GetKey), whether it's into the chest, and which stack or nil for all.
	-- The result shows up in the replicated data.
	Move = Net:DefineEvent("Chest/Move", Net.String, Net.Boolean, Net.Optional(Net.Integer :: any)),
}

return remotes :: typeof(remotes)
