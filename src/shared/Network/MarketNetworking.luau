--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

local remotes = {
	-- Request (Client → Server): sells the items with this key (see Loot.GetKey), or everything that isn't placed without one
	Sell = Net:DefineRequest("Market/Sell", { Net.Optional(Net.String :: any) :: any }),
}

return remotes :: typeof(remotes)
