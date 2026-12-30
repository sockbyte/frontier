--!strict
type ShipDef = {
	Grid: Vector2, -- Squares across and along each floor
	Floors: number, -- Deck included
	MaxParts: number,
	CrewCap: number,
}

-- Classes are saved on players, so never rename or remove one.
return {
	Sloop = { Grid = Vector2.new(6, 10), Floors = 2, MaxParts = 250, CrewCap = 4 },
} :: { [string]: ShipDef }
