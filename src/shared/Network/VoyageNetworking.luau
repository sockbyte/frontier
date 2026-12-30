--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

local remotes = {
	-- Requests (Client → Server), rejected with the reason if refused
	Launch = Net:DefineRequest("Voyage/Launch", { Net.Integer :: any }),
	Jump = Net:DefineRequest("Voyage/Jump", { Net.Integer :: any }),
	Return = Net:DefineRequest("Voyage/Return"),
	Resume = Net:DefineRequest("Voyage/Resume"),

	DebugAddCargo = Net:DefineEvent("Voyage/DebugAddCargo", Net.String), -- Studio only
}

return remotes :: typeof(remotes)
