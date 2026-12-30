--!strict
type ResourceDef = {
	Tool: string?, -- Kind of tool it takes (see ToolDefs). Leave out if it's picked up by hand.
	Health: number?, -- Damage it takes, if it needs a tool
	Falls: boolean?, -- Tips over when it runs out, like a tree
	Essence: number, -- For the crew that gathers it
	Drops: { [string]: number }, -- Items from ItemDefs, and how many
}

-- Anything players gather from an island. Numbers are placeholders.
-- To place one, tag any model "Resource" and set its "Type" attribute to one of these names.
return {
	Oak = { Tool = "Axe", Health = 4, Falls = true, Essence = 2, Drops = { Log = 3 } },
	IronRock = { Tool = "Pickaxe", Health = 5, Essence = 3, Drops = { IronOre = 3 } },
	Rose = { Essence = 1, Drops = { Rose = 1 } },
	Treasure = { Essence = 10, Drops = { Treasure = 1 } },
} :: { [string]: ResourceDef }
