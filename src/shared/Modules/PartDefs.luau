--!strict
type PartDef = {
	Name: string,
	Size: Vector2, -- Footprint in grid squares. Pieces with no depth sit on the edges between squares.
	Cost: { [string]: number }, -- Building materials
	IsFloor: boolean?,
	IsStairs: boolean?, -- Leaves an opening in the floor above
	IsRoof: boolean?, -- Can go on top of the highest floor's walls, and nothing goes on it
	IsColumn: boolean?, -- Holds up tiles and roofs above it
	Slots: number?, -- How many stacks of Minor items it stores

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
addSection("Wood", "Building", {
	{ Name = "Wall", Size = Vector2.new(1, 0), Cost = { Wood = 1 } },
	{ Name = "Door", Size = Vector2.new(2, 0), Cost = { Wood = 2 } },
	{ Name = "Floor", Size = Vector2.new(1, 1), Cost = { Wood = 1 }, IsFloor = true },
	{ Name = "Stairs", Size = Vector2.new(1, 3), Cost = { Wood = 3 }, IsStairs = true },
})
addSection("Wood", "Roofs", {
	{ Name = "Roof", Size = Vector2.new(1, 1), Cost = { Wood = 1 }, IsRoof = true },
	{ Name = "RoofSlope", Size = Vector2.new(1, 1), Cost = { Wood = 1 }, IsRoof = true },
})
addSection("Wood", "Furniture", {
	{ Name = "Chest", Size = Vector2.new(2, 1), Cost = { Wood = 3 }, Slots = 12 },
})
addSection("Structure", "Windows", {
	{ Name = "Window", Size = Vector2.new(1, 0), Cost = { Wood = 1 } },
	{ Name = "ReinforcedWindow", Size = Vector2.new(1, 0), Cost = { Wood = 2 } },
	{ Name = "SteelWindow", Size = Vector2.new(1, 0), Cost = { Wood = 3 } },
	{ Name = "EdgelessGlass", Size = Vector2.new(1, 0), Cost = { Wood = 3 } },
	{ Name = "EdgelessGlassSlope", Size = Vector2.new(1, 0), Cost = { Wood = 2 } },
	{ Name = "SmallEdgelessGlass", Size = Vector2.new(1, 0), Cost = { Wood = 2 } },
	{ Name = "LargeEdgelessGlass", Size = Vector2.new(2, 0), Cost = { Wood = 5 } },
})
addSection("Structure", "Structure", {
	{ Name = "Truss", Size = Vector2.new(1, 1), Cost = { Wood = 2 }, IsColumn = true },
	{ Name = "SteelBeam", Size = Vector2.new(2, 0), Cost = { Wood = 3 } },
	{ Name = "LargeSteelBeam", Size = Vector2.new(4, 0), Cost = { Wood = 5 } },
})

return PartDefs
