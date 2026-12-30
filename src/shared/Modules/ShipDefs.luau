--!strict
type ShipDef = {
	Model: string, -- In Assets. Its PrimaryPart is the deck, which the grid is centered on.
	Deck: { string }, -- Its squares from the bow back. "#" is free, "o" blocked, "|" blocked on every floor.
	Floors: number, -- Deck included
	MaxParts: number,
	CrewCap: number,
}

-- Classes are saved on players, so never rename or remove one.
return {
	Sloop = {
		Model = "Startership",
		Deck = {
			".....",
			".....",
			".....",
			".....",
			".###.",
			"#####",
			"##|##", -- Mast
			"#####",
			"#####",
			"#####",
			"#####",
			"#####",
			"#####",
			"#ooo#", -- Wheel
			".###.",
			".#|#.", -- Mast
			".###.",
			".###.",
			".###.",
		},
		Floors = 2,
		MaxParts = 250,
		CrewCap = 4,
	},
} :: { [string]: ShipDef }
