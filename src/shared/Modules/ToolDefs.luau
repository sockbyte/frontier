--!strict
type ToolDef = {
	Kind: string, -- What it works on (see ResourceDefs)
	Damage: number,
	Cooldown: number,
}

-- Numbers are placeholders.
return {
	Axe = { Kind = "Axe", Damage = 1, Cooldown = 0.6 },
	Pickaxe = { Kind = "Pickaxe", Damage = 1, Cooldown = 0.6 },
} :: { [string]: ToolDef }
