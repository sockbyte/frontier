--!strict
type PartDef = {
	Size: Vector2, -- Footprint in grid squares. Pieces with no depth sit on the edges between squares.
	Cost: { [string]: number }, -- Building materials
	IsFloor: boolean?,
	IsStairs: boolean?, -- Leaves an opening in the floor above
	IsRoof: boolean?, -- Can go on top of the highest floor's walls, and nothing goes on it
	Slots: number?, -- How many stacks of Minor items it stores
}

-- What players can build. Names are saved on players and shared with ItemDefs, so
-- never rename, remove or reuse one. Costs are placeholders.
return {
	Wall = { Size = Vector2.new(1, 0), Cost = { Wood = 1 } },
	Window = { Size = Vector2.new(1, 0), Cost = { Wood = 1 } },
	Door = { Size = Vector2.new(2, 0), Cost = { Wood = 2 } },
	Floor = { Size = Vector2.new(1, 1), Cost = { Wood = 1 }, IsFloor = true },
	Roof = { Size = Vector2.new(1, 1), Cost = { Wood = 1 }, IsRoof = true },
	RoofSlope = { Size = Vector2.new(1, 1), Cost = { Wood = 1 }, IsRoof = true },
	Stairs = { Size = Vector2.new(1, 3), Cost = { Wood = 3 }, IsStairs = true },
	Chest = { Size = Vector2.new(2, 1), Cost = { Wood = 3 }, Slots = 12 },
} :: { [string]: PartDef }
