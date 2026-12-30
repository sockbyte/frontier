--!strict
-- Who sailed: UserId -> the save slot they sailed with
export type Crew = { [string]: number }

export type Voyage = {
	Ring: number, -- 0 = docked at the Citadel
	Island: string, -- GUID of the island's reserved server
	Essence: number, -- Shared by the crew
	Visited: { string }, -- Includes the current island
	Crew: Crew, -- Captain included
	Colors: { [string]: string }, -- UserId -> hex, from CrewColors
	SelfRevived: { string }, -- UserIds that have used it up
	Owned: { [string]: number }, -- How much of the crew's loot was already on the ship, so it isn't part of the haul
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
	Docked = {
		Ring = 0,
		Island = "",
		Essence = 0,
		Visited = {},
		Crew = {},
		Colors = {},
		SelfRevived = {},
		Owned = {},
	} :: Voyage,

	StartingEssence = 100,
	DeathCost = 25,
	SalvageFee = 0.3, -- Of the haul, if Essence runs out
	FirstTransitTime = 15,
	CaptainGrace = 180,

	-- Everyone gets a different one for the voyage, so there have to be enough for a full crew
	CrewColors = {
		Color3.fromRGB(255, 122, 51), -- Orange
		Color3.fromRGB(226, 160, 34), -- Gold
		Color3.fromRGB(224, 72, 72), -- Red
		Color3.fromRGB(76, 160, 72), -- Green
		Color3.fromRGB(20, 160, 160), -- Teal
		Color3.fromRGB(56, 128, 240), -- Blue
		Color3.fromRGB(142, 96, 232), -- Purple
		Color3.fromRGB(232, 88, 146), -- Pink
	},

	Rings = {
		{ TransitTime = 30, JumpCost = 20 },
		{ TransitTime = 45, JumpCost = 30 },
		{ TransitTime = 60, JumpCost = 40 },
	} :: { Ring },
}
