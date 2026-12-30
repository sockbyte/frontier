--!strict
type ItemDef = {
	Kind: "Minor" | "Major", -- Minor goes in the backpack, Major is carried by hand
	Value: number, -- Can't be sold if it's 0
	Carry: number?, -- How many fit in your hands, if more than 1
	Materials: { [string]: number }?, -- What it adds to the ship's building materials
	Size: Vector2?, -- Footprint in grid squares, if it's placed on the ship
}

-- Names are saved on players, so never rename or remove one. Values are placeholders.
return {
	Apple = { Kind = "Minor", Value = 1 },
	Rose = { Kind = "Minor", Value = 2 },
	IronOre = { Kind = "Minor", Value = 5 },
	ShortSword = { Kind = "Minor", Value = 0 },

	Log = { Kind = "Major", Value = 1, Carry = 3, Materials = { Wood = 1 } },
	Torch = { Kind = "Major", Value = 5, Size = Vector2.new(1, 1) },
	Treasure = { Kind = "Major", Value = 50, Size = Vector2.new(2, 2) },
} :: { [string]: ItemDef }
