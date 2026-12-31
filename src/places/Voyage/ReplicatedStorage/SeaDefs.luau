--!strict
-- How the sea looks and how rough it can be. It's a solid layer with see-through sheets over
-- it, so that everything in it gets deeper in color in steps. Waves do too: they're in the
-- solid layer, and their crests come out through the sheets.

local COLOR = Color3.fromRGB(74, 122, 128) -- What all of its tones come from

local hue, saturation, value = COLOR:ToHSV()
saturation = math.min(0.64, saturation * 0.95 + 0.17) -- Sunlight and see-through sheets both wash it out
value = math.min(value, 0.56)

local function getTone(turn: number, strength: number, brightness: number): Color3
	return Color3.fromHSV((hue + turn) % 1, saturation * strength, math.min(value * brightness, 0.97))
end

export type Layer = { Depth: number, Color: Color3, Transparency: number }
export type Wave = { Length: number, Height: number }

return {
	Level = 0,
	FoamColor = Color3.fromHSV(hue, 0.07, 0.97),

	-- From the top down. Only the last one is solid, and `Depth` is where it is without waves.
	-- None of the others can be as deep as that, or they'd flicker where there are none.
	Layers = {
		{ Depth = 0, Color = getTone(0, 1, 1), Transparency = 0.6 },
		{ Depth = 0.8, Color = getTone(0, 1, 1), Transparency = 0.55 },
		{ Depth = 1.6, Color = getTone(0, 1, 1), Transparency = 0.55 },
		{ Depth = 2.5, Color = getTone(0, 1, 1), Transparency = 0.55 },
		{ Depth = 2, Color = getTone(-0.01, 0.72, 1.5), Transparency = 0 },
	},

	-- Close to the camera you can see into it, past more layers down to an uneven bed
	Clear = {
		From = 12, -- How far from the camera it starts to get solid, in studs
		Reach = 60, -- And where it is
		Clearest = { 0.64, 0.7, 0.76, 0.82, 0.87 }, -- How see-through it gets, by how many sheets show
		Mirror = 3, -- Lower hides more of what's in it when you don't look straight down. Real water has 5.
		Loss = Vector3.new(0.05, 0.016, 0.007), -- How fast what's in it loses red, green and blue with depth
		Layers = { -- They go to dark blue for the same reason. Only the last one is really there (see Underwater).
			{ Depth = 12, Color = getTone(0.01, 1.05, 0.7), Transparency = 0.8 },
			{ Depth = 24, Color = getTone(0.025, 1.15, 0.52), Transparency = 0.68 },
			{ Depth = 38, Color = getTone(0.04, 1.25, 0.38), Transparency = 0.6 },
			{ Depth = 54, Color = getTone(0.055, 1.35, 0.27), Transparency = 0.5 },
		},
		Bed = { Depth = 55, Height = 32, Color = getTone(0.05, 1.2, 0.5) }, -- It goes about half of that up and down
	},
	-- Around islands, where the bed comes up and the first two layers' colors change with it
	Shallows = {
		Sheets = getTone(-0.03, 0.78, 1.45),
		Solid = getTone(-0.04, 0.5, 2),
		Clearest = 0.93, -- Instead of the deep water's
		Sand = Color3.fromRGB(245, 214, 150),
		Rock = Color3.fromRGB(112, 98, 86),
		Rocks = 0.028, -- How many there are for each square of the bed
		Shore = 2, -- How deep it is where the land starts, which has to go down further than twice that
		Dock = 10, -- And at docks, which hulls and waves have to fit in
		Reach = 95, -- How far out it stays about like that
		Drop = 80, -- And over how far it gets deep from there
		Fade = 48, -- From which depth on it doesn't change the color anymore
	},
	Motes = { -- What floats in there, which gets bigger from the top to the bottom
		Count = 130,
		Strength = 0.55, -- How solid they are
		Color = getTone(-0.01, 0.5, 1.6),
		Top = { Depth = 6.5, Size = 0.13 }, -- Below any hull
		Bottom = { Depth = 34, Size = 0.45 },
	},
	Shafts = { -- Of sunlight in there
		Count = 28,
		Strength = 0.9, -- When seen from the side
		Color = getTone(-0.02, 0.4, 2),
		Width = 1.9,
		Depth = 34,
	},

	-- The lengths don't fit in each other, so it never repeats. There can be up to three of each.
	Swell = { { Length = 176, Height = 1.3 }, { Length = 127, Height = 0.8 } } :: { Wave }, -- Rocks ships
	Chop = {
		{ Length = 74, Height = 1.7 },
		{ Length = 53, Height = 1.7 },
		{ Length = 41, Height = 1.3 },
	} :: { Wave },

	-- How many times as high as in calm the swell and the chop are. SeaService sets which one a ship is in.
	States = {
		Calm = Vector2.new(1, 1),
		Harbor = Vector2.new(0.4, 0.5),
	} :: { [string]: Vector2 },
}
