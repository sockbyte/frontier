--!strict
-- Who sailed: UserId -> the save slot they sailed with
export type Crew = { [string]: number }

export type Voyage = {
	Ring: number, -- 0 = docked at the Citadel
	Island: string, -- GUID of the island's reserved server
	Essence: number, -- Shared by the crew
	Visited: { string }, -- Includes the current island
	Crew: Crew, -- Captain included
}

-- Sent as TeleportData. It passes through the client, so nothing valuable goes in here.
export type Ticket = {
	CaptainId: number?,
	Slots: { [string]: number }, -- UserId -> save slot
}

type Ring = {
	TransitTime: number,
	JumpCost: number,
}

-- All numbers are placeholders.
return {
	Docked = { Ring = 0, Island = "", Essence = 0, Visited = {}, Crew = {} } :: Voyage,

	StartingEssence = 100,
	FirstTransitTime = 15,
	CaptainGrace = 180,

	Rings = {
		{ TransitTime = 30, JumpCost = 20 },
		{ TransitTime = 45, JumpCost = 30 },
		{ TransitTime = 60, JumpCost = 40 },
	} :: { Ring },
}
