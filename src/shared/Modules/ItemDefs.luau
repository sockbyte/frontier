--!strict
type ItemDef = {
	Size: Vector2, -- Footprint in grid cells
	Value: number,
}

-- Names are saved on players, so never rename or remove one. Values are placeholders.
return {
	Apple = { Size = Vector2.new(1, 1), Value = 1 },
	Crate = { Size = Vector2.new(2, 2), Value = 10 },
	Plank = { Size = Vector2.new(1, 3), Value = 5 },
} :: { [string]: ItemDef }
