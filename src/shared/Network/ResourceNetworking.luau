--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

local remotes = {
	-- Server → Client: the resource (nil if streamed out), which way it was hit, and if that finished it
	Hit = Net:DefineEvent("Resource/Hit", Net.Any, Net.Vector3, Net.Boolean),
}

return remotes :: typeof(remotes)
