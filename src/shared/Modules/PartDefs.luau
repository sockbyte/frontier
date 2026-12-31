--!strict
type PartDef = {
	Name: string,
	Cost: { [string]: number }, -- Building materials
	Area: number?, -- How many square studs the cost covers, for what's drawn
	Slots: number?, -- How many stacks of Minor items it stores

	-- How it's placed, which is one of these. All in studs.
	Size: Vector2?, -- Put down, with this footprint
	Drawn: ("Line" | "Area")?, -- From one corner of the grid to another
	Opening: Vector2?, -- Cut into a wall, this wide and high

	Heights: { number }?, -- For what's drawn, starting with the usual one. Floors with a height are slopes.
	IsTriangle: boolean?, -- Half of what's drawn. Walls rise from where they start, floors are cut from corner to corner.
	IsColumn: boolean?, -- Holds up floors, like a wall
	IsStairs: boolean?, -- Leaves an opening in the floor above
	IsDoor: boolean?, -- Always at the bottom of its wall

	-- Where the build menu shows it, set by addSection
	Tab: string?,
	Section: string?,
	Order: number?,
}

local PartDefs: { [string]: PartDef } = {}

local count = 0
local function addSection(tab: string, section: string, parts: { PartDef }): ()
	for _, def in parts do
		count += 1
		def.Tab, def.Section, def.Order = tab, section, count
		PartDefs[def.Name] = def
	end
end

-- What players can build, in the build menu's order. Names are saved on players and
-- shared with ItemDefs, so never rename, remove or reuse one. Costs are placeholders.
addSection("Wood", "Walls", {
	{ Name = "Wall", Cost = { Wood = 1 }, Area = 27, Drawn = "Line", Heights = { 9, 6, 3 } },
	{ Name = "Wedge", Cost = { Wood = 1 }, Area = 27, Drawn = "Line", Heights = { 9, 6, 3 }, IsTriangle = true },
	{ Name = "Door", Cost = { Wood = 1 }, Opening = Vector2.new(4, 6), IsDoor = true },
})
addSection("Wood", "Windows", {
	{ Name = "SmallWindow", Cost = { Wood = 1 }, Opening = Vector2.new(2, 2) },
	{ Name = "WideWindow", Cost = { Wood = 1 }, Opening = Vector2.new(4, 2) },
	{ Name = "TallWindow", Cost = { Wood = 1 }, Opening = Vector2.new(2, 4) },
	{ Name = "LargeWindow", Cost = { Wood = 2 }, Opening = Vector2.new(4, 4) },
})
addSection("Wood", "Floors", {
	{ Name = "Floor", Cost = { Wood = 1 }, Area = 9, Drawn = "Area", Heights = { 0, 3, 6, 9 } },
	{ Name = "TriangleFloor", Cost = { Wood = 1 }, Area = 9, Drawn = "Area", IsTriangle = true },
	{ Name = "Stairs", Cost = { Wood = 3 }, Size = Vector2.new(3, 9), IsStairs = true },
})
addSection("Wood", "Furniture", {
	{ Name = "Chest", Cost = { Wood = 3 }, Size = Vector2.new(6, 3), Slots = 12 },
})
addSection("Structure", "Structure", {
	{ Name = "Truss", Cost = { Wood = 2 }, Size = Vector2.new(2, 2), IsColumn = true },
})

return PartDefs
