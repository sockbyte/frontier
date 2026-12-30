--!strict
type ShipDef = {
	Grid: Vector2, -- Cells across and along the deck
	CrewCap: number,
}

-- Classes are saved on players, so never rename or remove one.
return {
	Sloop = { Grid = Vector2.new(6, 10), CrewCap = 4 },
} :: { [string]: ShipDef }
