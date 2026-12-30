--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

local remotes = {
	-- Client → Server: saves what's in each slot, or "" for an empty one
	Save = Net:DefineEvent("Hotbar/Save", (Net :: any).Array(Net.String)),
}

return remotes :: typeof(remotes)
