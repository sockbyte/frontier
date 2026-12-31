-- Everything about the backdrop island that's meant to be changed. Switches are true or false.
return {
	STEP = 40, -- studs between two points of the ground. Smaller is finer: half of it is four times the triangles

	-- What it's made of
	ROCKS = true, -- the big rock shapes that stand on the land, such as arches and needles
	TREES = true,
	TOWNS = true, -- buildings and town walls
	STRUCTURES = true, -- the huge story structures
	FAR_ISLANDS = true, -- the small islands out on the horizon

	-- Trees
	--   Tris    a leafy top with flat sides on a thin trunk, 7 to 13 triangles (43 for the few great ones)
	--   Cubes   three cubes, 28 triangles
	--   Planes  two flat rectangles turned towards FACE, 4 triangles. Only for a ship that stays on one side
	TREE_STYLE = "Tris",
	FACE = Vector3.new(0, 0, 3000), -- where the ship is, seen from the middle of the island. Only for Planes
	MOST_TREES = 3000, -- with more than this, the smallest go and the rest get a bit wider

	-- The least size something needs to be worth drawing, in studs
	SMALLEST_ROCK = 20,
	SMALLEST_PIECE = 40, -- square studs of one side of a story structure's piece
	MOST_PIECES = 110, -- for one structure

	-- Building it, on each player's machine
	BUDGET = 0.004, -- seconds a frame it may use
	MATERIAL = Enum.Material.Plaster, -- what the real land is made of
	FADE = 0, -- 0 to 1, how much it's washed out towards the colour of the distance. Atmosphere does this too
}