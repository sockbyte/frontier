local ReplicatedStorage = game:GetService("ReplicatedStorage")
--[[
    QuestService.luau
    Server-side quest management: rotation, progress tracking, auto-rewarding.
]]

local Players = game:GetService("Players")
local ServerEvents = require(game:GetService("ServerScriptService"):WaitForChild("Modules"):WaitForChild("ServerEvents"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))

local QuestDefs = require(ReplicatedStorage.SharedData.QuestDefs)
local PlayerDataService = require(script.Parent.PlayerDataService)

--[[
    EXPECTED PlayerDataService API:
        PlayerDataService:Get(player, key) -> value
        PlayerDataService:Set(player, key, value)
        PlayerDataService:SetNested(player, path, value)
        PlayerDataService:GetData(player) -> profile table (mutable reference)
    
    EXPECTED SCHEMA (add this to your profile template):
        QuestData = {
            DailyIndex = 0,
            WeeklyIndex = 0,
            Quests = {},  -- { [number] = { DefIndex: number, Progress: number, Completed: boolean } }
        }
]]

-- ═══════════════════════════════════════════════════════════════
-- Types
-- ═══════════════════════════════════════════════════════════════

export type QuestState = {
	DefIndex: number,
	Progress: number,
	Completed: boolean,
}

export type QuestData = {
	DailyIndex: number,
	WeeklyIndex: number,
	Quests: { QuestState },
}

-- ═══════════════════════════════════════════════════════════════
-- Constants
-- ═══════════════════════════════════════════════════════════════

local SECONDS_PER_DAY = 86400
local SECONDS_PER_WEEK = 604800
local ROTATION_EPOCH = 1700000000
local PLAYTIME_TICK_INTERVAL = 5

-- ═══════════════════════════════════════════════════════════════
-- Module
-- ═══════════════════════════════════════════════════════════════

local QuestService = {}
QuestService.__index = QuestService

local _playtimeTrackers: { [Player]: boolean } = {}

-- ═══════════════════════════════════════════════════════════════
-- Helpers
-- ═══════════════════════════════════════════════════════════════

function QuestService:_GetQuestData(player: Player): QuestData?
	return PlayerDataService:Get(player, "QuestData")
end

function QuestService:_SaveQuestData(player: Player, questData: QuestData)
	PlayerDataService:Set(player, "QuestData", questData)
end

function QuestService:_SaveQuests(player: Player, quests: { QuestState })
	PlayerDataService:SetNested(player, { "QuestData", "Quests" }, quests)
end

function QuestService:_SaveDailyIndex(player: Player, index: number)
	PlayerDataService:SetNested(player, { "QuestData", "DailyIndex" }, index)
end

function QuestService:_SaveWeeklyIndex(player: Player, index: number)
	PlayerDataService:SetNested(player, { "QuestData", "WeeklyIndex" }, index)
end

-- ═══════════════════════════════════════════════════════════════
-- Rotation Logic
-- ═══════════════════════════════════════════════════════════════

function QuestService:GetDailyIndex(): number
	return math.floor((os.time() - ROTATION_EPOCH) / SECONDS_PER_DAY)
end

function QuestService:GetWeeklyIndex(): number
	return math.floor((os.time() - ROTATION_EPOCH) / SECONDS_PER_WEEK)
end

function QuestService:PickQuestsForRotation(subType: "Daily" | "Weekly", rotationIndex: number): { number }
	local pool = QuestDefs.BySubType[subType]
	local count = if subType == "Daily" then QuestDefs.DAILY_QUEST_COUNT else QuestDefs.WEEKLY_QUEST_COUNT

	local indices = {}
	for i = 1, #pool do
		indices[i] = i
	end

	local seed = rotationIndex * 31 + (if subType == "Daily" then 7 else 13)
	local function seededRandom(min: number, max: number): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return min + (seed % (max - min + 1))
	end

	for i = #indices, 2, -1 do
		local j = seededRandom(1, i)
		indices[i], indices[j] = indices[j], indices[i]
	end

	local picked = {}
	for i = 1, math.min(count, #indices) do
		table.insert(picked, pool[indices[i]].Index)
	end

	return picked
end

-- ═══════════════════════════════════════════════════════════════
-- Player Initialization & Rotation Check
-- ═══════════════════════════════════════════════════════════════

function QuestService:EnsureQuestData(player: Player): QuestData
	local questData = self:_GetQuestData(player)

	if not questData then
		questData = {
			DailyIndex = 0,
			WeeklyIndex = 0,
			Quests = {},
		}
		self:_SaveQuestData(player, questData)
	end

	return questData
end

function QuestService:OnPlayerReady(player: Player)
	local questData = self:EnsureQuestData(player)
	if not questData then
		warn("[QuestService] No data for", player.Name)
		return
	end

	local currentDaily = self:GetDailyIndex()
	local currentWeekly = self:GetWeeklyIndex()

	local needsDailyReset = questData.DailyIndex ~= currentDaily
	local needsWeeklyReset = questData.WeeklyIndex ~= currentWeekly

	if needsDailyReset then
		questData = self:_AssignQuests(questData, "Daily", currentDaily)
		questData.DailyIndex = currentDaily
	end

	if needsWeeklyReset then
		questData = self:_AssignQuests(questData, "Weekly", currentWeekly)
		questData.WeeklyIndex = currentWeekly
	end

	if needsDailyReset or needsWeeklyReset then
		self:_SaveQuestData(player, questData)
	end

	self:_StartPlaytimeTracker(player)
end

function QuestService:_AssignQuests(questData: QuestData, subType: "Daily" | "Weekly", rotationIndex: number): QuestData
	-- Remove old quests of this subtype
	for i = #questData.Quests, 1, -1 do
		local state = questData.Quests[i]
		local def = QuestDefs.All[state.DefIndex]
		if def and def.SubType == subType then
			table.remove(questData.Quests, i)
		end
	end

	-- Pick and assign new ones
	local picked = self:PickQuestsForRotation(subType, rotationIndex)
	for _, defIndex in picked do
		table.insert(questData.Quests, {
			DefIndex = defIndex,
			Progress = 0,
			Completed = false,
		})
	end

	return questData
end

-- ═══════════════════════════════════════════════════════════════
-- Objective Tracking
-- ═══════════════════════════════════════════════════════════════

function QuestService:_IncrementObjective(player: Player, objectiveType: string, amount: number)
	local questData = self:EnsureQuestData(player)
	if not questData then
		return
	end

	local anyChanged = false

	for _, state in questData.Quests do
		if state.Completed then
			continue
		end

		local def = QuestDefs.All[state.DefIndex]
		if not def or def.ObjectiveType ~= objectiveType then
			continue
		end

		state.Progress = math.min(state.Progress + amount, def.RequiredAmount)

		if state.Progress >= def.RequiredAmount then
			state.Completed = true
			self:_AwardRewards(player, def)
			print(`[QuestService] {player.Name} completed quest: {def.DisplayName}`)
		end

		anyChanged = true
	end

	if anyChanged then
		self:_SaveQuests(player, questData.Quests)
	end
end

-- ═══════════════════════════════════════════════════════════════
-- Auto-Reward on Completion
-- ═══════════════════════════════════════════════════════════════

function QuestService:_AwardRewards(player: Player, def: QuestDefs.QuestDef)
	local data = PlayerDataService:GetData(player)
	if not data then
		return
	end

	for rewardType, rewardAmount in def.Rewards do
		print(`[QuestService] Granting {player.Name}: {rewardAmount}x {rewardType}`)
		if data[rewardType] ~= nil then
			--PlayerDataService:Update(player, rewardType, function(old)
			--	return old + rewardAmount
			--end)
			
			EconomyService:UseRewardTable(player, {rewardAmount, rewardType})
		end
	end
end

-- ═══════════════════════════════════════════════════════════════
-- Playtime Tracking
-- ═══════════════════════════════════════════════════════════════

function QuestService:_StartPlaytimeTracker(player: Player)
	if _playtimeTrackers[player] then
		return
	end

	_playtimeTrackers[player] = true

	task.spawn(function()
		while _playtimeTrackers[player] and player.Parent do
			task.wait(PLAYTIME_TICK_INTERVAL)
			if not _playtimeTrackers[player] then
				break
			end
			self:_IncrementObjective(player, "Playtime", PLAYTIME_TICK_INTERVAL)
		end
	end)
end

function QuestService:_StopPlaytimeTracker(player: Player)
	_playtimeTrackers[player] = nil
end

-- ═══════════════════════════════════════════════════════════════
-- Query Helpers
-- ═══════════════════════════════════════════════════════════════

function QuestService:GetActiveQuests(player: Player): { Daily: { any }, Weekly: { any } }
	local questData = self:EnsureQuestData(player)
	if not questData then
		return { Daily = {}, Weekly = {} }
	end

	local result = { Daily = {}, Weekly = {} }
	for _, state in questData.Quests do
		local def = QuestDefs.All[state.DefIndex]
		if def then
			table.insert(result[def.SubType], {
				Def = def,
				State = state,
			})
		end
	end

	return result
end

function QuestService:GetDailyTimeRemaining(): number
	local elapsed = (os.time() - ROTATION_EPOCH) % SECONDS_PER_DAY
	return SECONDS_PER_DAY - elapsed
end

function QuestService:GetWeeklyTimeRemaining(): number
	local elapsed = (os.time() - ROTATION_EPOCH) % SECONDS_PER_WEEK
	return SECONDS_PER_WEEK - elapsed
end

-- ═══════════════════════════════════════════════════════════════
-- Lifecycle
-- ═══════════════════════════════════════════════════════════════

function QuestService:Init()
	Players.PlayerRemoving:Connect(function(player)
		self:_StopPlaytimeTracker(player)
	end)

	-- Mid-session rotation check
	task.spawn(function()
		while true do
			task.wait(60)
			local currentDaily = self:GetDailyIndex()
			local currentWeekly = self:GetWeeklyIndex()

			for _, player in Players:GetPlayers() do
				local questData = self:EnsureQuestData(player)
				if questData then
					local changed = false
					if questData.DailyIndex ~= currentDaily then
						questData = self:_AssignQuests(questData, "Daily", currentDaily)
						questData.DailyIndex = currentDaily
						changed = true
					end
					if questData.WeeklyIndex ~= currentWeekly then
						questData = self:_AssignQuests(questData, "Weekly", currentWeekly)
						questData.WeeklyIndex = currentWeekly
						changed = true
					end
					if changed then
						self:_SaveQuestData(player, questData)
					end
				end
			end
		end
	end)

	ServerEvents.Win:Connect(function(player: Player)
		self:_IncrementObjective(player, "Wins", 1)
	end)

	ServerEvents.KnockoutIncrease:Connect(function(player: Player)
		self:_IncrementObjective(player, "Knockouts", 1)
	end)

	PlayerDataService.PlayerDataReady:Connect(function(player: Player, data)
		self:OnPlayerReady(player)
	end)

	print("[QuestService] Initialized")
end

return QuestService