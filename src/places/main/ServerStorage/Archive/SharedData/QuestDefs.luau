--[[
    QuestDefs.luau
    Static registry of all possible quests.
    Add new quests here — the rest of the system picks them up automatically.
]]

export type QuestDef = {
	DisplayName: string,
	Description: string,
	ObjectiveType: "Playtime" | "Wins" | "Knockouts",
	RequiredAmount: number,
	SubType: "Daily" | "Weekly",
	Rewards: { [string]: number },
}

local QuestDefs: { QuestDef } = {
	-- ============== DAILY QUESTS ==============
	{
		DisplayName = "Knockout Artist",
		Description = "Get 10 knockouts",
		ObjectiveType = "Knockouts",
		RequiredAmount = 10,
		SubType = "Daily",
		Rewards = { Carrots = 150 },
	},
	{
		DisplayName = "Knockout Spree",
		Description = "Get 25 knockouts",
		ObjectiveType = "Knockouts",
		RequiredAmount = 25,
		SubType = "Daily",
		Rewards = { Carrots = 300 },
	},
	{
		DisplayName = "Winner",
		Description = "Win 3 rounds",
		ObjectiveType = "Wins",
		RequiredAmount = 3,
		SubType = "Daily",
		Rewards = { Carrots = 200 },
	},
	{
		DisplayName = "Dominant",
		Description = "Win 7 rounds",
		ObjectiveType = "Wins",
		RequiredAmount = 7,
		SubType = "Daily",
		Rewards = { Carrots = 400 },
	},
	{
		DisplayName = "Hang Out",
		Description = "Play for 5 minutes",
		ObjectiveType = "Playtime",
		RequiredAmount = 300,
		SubType = "Daily",
		Rewards = { Carrots = 100 },
	},
	{
		DisplayName = "Dedicated",
		Description = "Play for 15 minutes",
		ObjectiveType = "Playtime",
		RequiredAmount = 900,
		SubType = "Daily",
		Rewards = { Carrots = 250 },
	},

	-- ============== WEEKLY QUESTS ==============
	{
		DisplayName = "Weekly Warrior",
		Description = "Get 100 knockouts this week",
		ObjectiveType = "Knockouts",
		RequiredAmount = 100,
		SubType = "Weekly",
		Rewards = { Carrots = 1000 },
	},
	{
		DisplayName = "Weekly Destroyer",
		Description = "Get 250 knockouts this week",
		ObjectiveType = "Knockouts",
		RequiredAmount = 250,
		SubType = "Weekly",
		Rewards = { Carrots = 2000 },
	},
	{
		DisplayName = "Weekly Champion",
		Description = "Win 20 rounds this week",
		ObjectiveType = "Wins",
		RequiredAmount = 20,
		SubType = "Weekly",
		Rewards = { Carrots = 1500 },
	},
	{
		DisplayName = "Unstoppable",
		Description = "Win 50 rounds this week",
		ObjectiveType = "Wins",
		RequiredAmount = 50,
		SubType = "Weekly",
		Rewards = { Carrots = 3000},
	},
	{
		DisplayName = "Weekly Regular",
		Description = "Play for 1 hour this week",
		ObjectiveType = "Playtime",
		RequiredAmount = 3600,
		SubType = "Weekly",
		Rewards = { Carrots = 800 },
	},
	{
		DisplayName = "No-Lifer",
		Description = "Play for 3 hours this week",
		ObjectiveType = "Playtime",
		RequiredAmount = 10800,
		SubType = "Weekly",
		Rewards = { Carrots = 2500 },
	},
}

-- Build fast lookup tables (keyed by numeric index in the master list)
local BySubType: { [string]: { { Index: number, Def: QuestDef } } } = { Daily = {}, Weekly = {} }

for i, def in QuestDefs do
	table.insert(BySubType[def.SubType], { Index = i, Def = def })
end

return {
	All = QuestDefs,
	BySubType = BySubType,

	-- Config: how many quests of each subtype to assign per rotation
	DAILY_QUEST_COUNT = 3,
	WEEKLY_QUEST_COUNT = 2,
}