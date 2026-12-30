--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

local remotes = {
	-- Requests (Client → Server)
	Launch = Net:DefineEvent("Voyage/Launch", Net.Integer),
	Jump = Net:DefineEvent("Voyage/Jump", Net.Integer),
	Return = Net:DefineEvent("Voyage/Return"),
	Resume = Net:DefineEvent("Voyage/Resume"),

	DebugAddCargo = Net:DefineEvent("Voyage/DebugAddCargo", Net.String), -- Studio only
}

return remotes :: typeof(remotes)
