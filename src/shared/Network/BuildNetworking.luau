--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

-- Requests (Client → Server) about the ship the player is standing on. Placements
-- are a corner, floor and rotation (see Grid.Part), and keys are from Grid.GetKey.
local remotes = {
	Place = Net:DefineRequest(
		"Build/Place",
		{ Net.String, Net.Integer, Net.Integer, Net.Integer, Net.Integer } :: { any }
	),
	-- Two corners, floor, height and rotation (see Grid.Draw)
	Draw = Net:DefineRequest(
		"Build/Draw",
		{
			Net.String,
			Net.Integer,
			Net.Integer,
			Net.Integer,
			Net.Integer,
			Net.Integer,
			Net.Integer,
			Net.Integer,
		} :: { any }
	),
	Move = Net:DefineRequest(
		"Build/Move",
		{ Net.String, Net.Integer, Net.Integer, Net.Integer, Net.Integer } :: { any }
	),
	Remove = Net:DefineRequest("Build/Remove", { Net.String :: any }),

	-- Doors and windows, by their wall's key and place in it (see Grid.Opening)
	AddOpening = Net:DefineRequest("Build/AddOpening", { Net.String, Net.String, Net.Integer, Net.Integer } :: { any }),
	RemoveOpening = Net:DefineRequest("Build/RemoveOpening", { Net.String, Net.Integer, Net.Integer } :: { any }),

	-- The captain lets a player build (by UserId), or stops them
	SetBuilder = Net:DefineRequest("Build/SetBuilder", { Net.Integer, Net.Boolean } :: { any }),
}

return remotes :: typeof(remotes)
