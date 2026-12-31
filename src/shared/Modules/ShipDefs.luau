--!strict
-- Outlines are half of one, from the bow back, as studs from the middle of the deck
type Hull = { Depth: number, Outline: { Vector2 } }

type ShipDef = {
	Model: string, -- In Assets. Its PrimaryPart is the deck, which the grid is centered on.
	Deck: { Vector2 }, -- Its outline
	Hold: {
		Deck: { Vector2 }, -- The lower deck, as far out as it can be seen
		Depth: number, -- How far down it is
		-- What partitions are cut to, from just inside the deck above to just inside the one
		-- below. Goes through the middle of the hull's planks, so no gap shows on either side.
		Sides: { Hull },
	},
	Hull: { Hull }, -- Its outside, from the deck down past the waterline (the third one)
	Obstacles: { { Rect: Rect, Floor: number? } }, -- Masts have no floor. They're on both, and partitions can go through.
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
			Sides = {
				{
					Depth = 0.25,
					Outline = {
						Vector2.new(0, -28.2),
						Vector2.new(4.7, -26),
						Vector2.new(6.6, -23.6),
						Vector2.new(8.75, -17.8),
						Vector2.new(9.35, -8),
						Vector2.new(9.35, 0),
						Vector2.new(8.9, 9),
						Vector2.new(8, 20),
						Vector2.new(6.8, 28.5),
						Vector2.new(5.7, 32),
						Vector2.new(4.9, 34.3),
					},
				},
				{
					Depth = 3,
					Outline = {
						Vector2.new(0, -26.4),
						Vector2.new(3, -24.8),
						Vector2.new(5, -21.9),
						Vector2.new(6.65, -17.8),
						Vector2.new(7.3, -8),
						Vector2.new(7.35, 0),
						Vector2.new(7.1, 9),
						Vector2.new(6.5, 20),
						Vector2.new(5.6, 28.5),
						Vector2.new(4.7, 32),
						Vector2.new(3.5, 34.3),
					},
				},
				{
					Depth = 6.15,
					Outline = {
						Vector2.new(0, -24.8),
						Vector2.new(2.2, -23.6),
						Vector2.new(3.9, -21),
						Vector2.new(5.2, -17.8),
						Vector2.new(5.3, -14),
						Vector2.new(5.2, 0),
						Vector2.new(5.2, 9),
						Vector2.new(5.1, 20),
						Vector2.new(4.5, 28.5),
						Vector2.new(3.6, 32),
						Vector2.new(2.4, 34.1),
					},
				},
			},
		},
		Hull = {
			{
				Depth = 0,
				Outline = {
					Vector2.new(0, -33.3),
					Vector2.new(5.5, -28),
					Vector2.new(7.6, -24),
					Vector2.new(8.9, -20),
					Vector2.new(9.9, -14),
					Vector2.new(10.1, -4),
					Vector2.new(9.7, 8),
					Vector2.new(8.8, 20),
					Vector2.new(7.3, 30),
					Vector2.new(6.9, 32.4),
					Vector2.new(6.3, 34),
					Vector2.new(4.4, 37.1),
					Vector2.new(2.9, 39.3),
				},
			},
			{
				Depth = 2,
				Outline = {
					Vector2.new(0, -31.9),
					Vector2.new(3.8, -28),
					Vector2.new(5.7, -24),
					Vector2.new(7.2, -20),
					Vector2.new(8.2, -14),
					Vector2.new(8.8, -4),
					Vector2.new(8.4, 8),
					Vector2.new(7.6, 20),
					Vector2.new(6.4, 30),
					Vector2.new(6, 32.4),
					Vector2.new(4.8, 34),
					Vector2.new(3.8, 35.5),
					Vector2.new(2.4, 37.1),
				},
			},
			{
				Depth = 4,
				Outline = {
					Vector2.new(0, -30.5),
					Vector2.new(2.6, -28),
					Vector2.new(4.8, -24),
					Vector2.new(6.6, -20),
					Vector2.new(7.6, -14),
					Vector2.new(8.1, -4),
					Vector2.new(7.7, 8),
					Vector2.new(7.2, 20),
					Vector2.new(6.3, 30),
					Vector2.new(6, 32.4),
					Vector2.new(4.4, 34),
					Vector2.new(3.3, 35),
					Vector2.new(2, 35.9),
				},
			},
			{
				Depth = 6.5,
				Outline = {
					Vector2.new(0, -28.5),
					Vector2.new(1.5, -27),
					Vector2.new(3.6, -24),
					Vector2.new(5.4, -20),
					Vector2.new(6.2, -14),
					Vector2.new(6.5, -4),
					Vector2.new(6.3, 8),
					Vector2.new(5.9, 20),
					Vector2.new(5.1, 30),
					Vector2.new(4.8, 32.4),
					Vector2.new(3.7, 34),
					Vector2.new(2.7, 34.5),
					Vector2.new(1.9, 34.8),
				},
			},
		},
		Obstacles = {
			{ Rect = Rect.new(-0.8, -11.7, 0.8, -10.1) }, -- Masts
			{ Rect = Rect.new(-0.8, 22, 0.8, 23.6) },
			{ Rect = Rect.new(-3.1, 12.9, 3.1, 15), Floor = 1 }, -- Wheel
			{ Rect = Rect.new(-3.9, -5.1, 3.9, 4.9), Floor = 1 }, -- Hatch
			{ Rect = Rect.new(-1.5, -4.5, 1.5, 0), Floor = 0 }, -- Ladder, and room to get on it
			{ Rect = Rect.new(-2.5, -18, 2.5, -12.6), Floor = 0 }, -- Wood pile
		},
		MaxParts = 250,
		CrewCap = 4,
	},
} :: { [string]: ShipDef }
