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

	-- The lengths don't fit in each other, so it never repeats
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
