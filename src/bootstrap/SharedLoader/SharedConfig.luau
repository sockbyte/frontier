--!strict
--[[
	Which published shared module each place loads. Read by the SharedLoader in
	every place and by `lune run publish-shared`, so keep it a plain table.

	Changing this file only takes effect in a place once that place is
	republished from Studio, so set it up once and leave it alone.
]]

return {
	-- Model asset IDs of the published shared module, one per channel.
	-- Create them with: lune run publish-shared create <channel> --group <id> (or --user <id>)
	Assets = {
		stable = 135788487315211,
		beta = 98756475821721,
	},

	-- Places that load the beta channel. Every other place loads stable.
	-- (Duplicated from src/shared/Modules/PlaceIds.luau, which lives inside the
	-- shared module and so can't be read before it's loaded.)
	BetaPlaces = {
		[93801053180686] = true, -- Dev_Place
	},
}
