--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Packages.Net)

-- What the slot picker shows
export type SlotInfo = {
	LastAccessed: number,
	Lunari: number,
	Ship: string,
	Parts: number,
	Ring: number,
}

local remotes = {
	-- Requests (Client → Server)
	CreateSlot = Net:DefineEvent("ProfileFlowService/CreateSlot"),
	SetSlot = Net:DefineEvent("ProfileFlowService/SetSlot", Net.Number),

	-- Server → Client, once the profile loads and whenever a slot is created
	Slots = Net:DefineEvent("ProfileFlowService/Slots", Net.Table),
}

return remotes :: typeof(remotes)
