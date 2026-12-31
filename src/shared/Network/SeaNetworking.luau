--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

-- Client → Server, for testing in Studio only
local remotes = {
	Tune = Net:DefineEvent("Sea/Tune", Net.String, Net.Number), -- One of Waves.Tuning
	SetState = Net:DefineEvent("Sea/SetState", Net.String), -- One of SeaDefs.States
}

return remotes :: typeof(remotes)
