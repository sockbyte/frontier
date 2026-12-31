--!strict
type ShipDef = {
	Model: string, -- In Assets. Its PrimaryPart is the deck, which the grid is centered on.
	Deck: { Vector2 }, -- Half of its outline, from the bow back, as studs from the middle of the deck
	Hold: { Deck: { Vector2 }, Depth: number }, -- The lower deck, and how far down it is
	Obstacles: { { Rect: Rect, Floor: number? } }, -- Masts have no floor. They're on all of them, and walls can go through.
	Floors: number, -- From the deck up
	MaxParts: number,
	CrewCap: number,
}

-- Classes are saved on players, so never rename or remove one.
return {
	Sloop = {
		Model = "Startership",
		Deck = {
			Vector2.new(0, -20.6),
			Vector2.new(4.5, -19.9),
			Vector2.new(7.2, -18.7),
			Vector2.new(9, -17.5),
			Vector2.new(9.3, -11.4),
			Vector2.new(9.4, -0.6),
			Vector2.new(9.3, 6.6),
			Vector2.new(8.8, 13.9),
			Vector2.new(8, 21.1),
			Vector2.new(6.7, 28.3),
			Vector2.new(5.7, 31.9),
			Vector2.new(4.3, 36.5),
		},
		Hold = {
			Deck = {
				Vector2.new(0.8, -22.6),
				Vector2.new(1.8, -21.4),
				Vector2.new(4.4, -17),
				Vector2.new(4.4, 20.2),
				Vector2.new(3.9, 25.4),
				Vector2.new(3.4, 30.6),
				Vector2.new(2.2, 33.7),
			},
			Depth = 6,
		},
		Obstacles = {
			{ Rect = Rect.new(-0.8, -11.7, 0.8, -10.1) }, -- Masts
			{ Rect = Rect.new(-0.8, 22, 0.8, 23.6) },
			{ Rect = Rect.new(-3.1, 12.9, 3.1, 15), Floor = 1 }, -- Wheel
			{ Rect = Rect.new(-3.9, -5.1, 3.9, 4.9), Floor = 1 }, -- Hatch
			{ Rect = Rect.new(-1.5, -4.5, 1.5, 0), Floor = 0 }, -- Ladder, and room to get on it
			{ Rect = Rect.new(-2.5, -18, 2.5, -12.6), Floor = 0 }, -- Wood pile
		},
		Floors = 2,
		MaxParts = 250,
		CrewCap = 4,
	},
} :: { [string]: ShipDef }
