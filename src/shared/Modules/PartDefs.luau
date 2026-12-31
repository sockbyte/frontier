--!strict
type PartDef = {
	Name: string,
	Cost: { [string]: number }, -- Building materials
	Slots: number?, -- How many stacks of Minor items it stores
	Floor: number?, -- If it can only be built on one: 1 is the deck and 0 the hold

	-- How it's placed, which is one of these. All in studs.
	Size: Vector2?, -- Put down, with this footprint
	Length: number?, -- Drawn from one corner of the grid to another, this far for the cost
	Opening: number?, -- Cut into a partition, this wide

	-- Where the build menu shows it, set by addSection
	Tab: string?,
	Section: string?,
	Order: number?,
}

local PartDefs: { [string]: PartDef } = {}

local count = 0
local function addSection(tab: string, section: string, parts: { PartDef }): ()
	for _, def in parts do
		count += 1
		def.Tab, def.Section, def.Order = tab, section, count
		PartDefs[def.Name] = def
	end
end

-- What players can build, in the build menu's order. Names are saved on players and
-- shared with ItemDefs, so never rename, remove or reuse one. Costs are placeholders.
addSection("Wood", "Partitions", {
	{ Name = "Partition", Cost = { Wood = 1 }, Length = 4.5, Floor = 0 },
	{ Name = "Door", Cost = { Wood = 1 }, Opening = 4, Floor = 0 },
})
addSection("Wood", "Furniture", {
	{ Name = "Chest", Cost = { Wood = 3 }, Size = Vector2.new(6, 3), Slots = 12 },
})

return PartDefs
