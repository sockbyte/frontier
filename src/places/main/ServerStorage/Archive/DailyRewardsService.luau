--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))

local DailyRewardsConfig = require(ReplicatedStorage:WaitForChild("SharedData"):WaitForChild("DailyRewards"))
local PlayerDataService = require(game.ServerScriptService.Services:WaitForChild("PlayerDataService")) -- adjust path

local Remotes = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("DailyRewardsNetworking"))

local DailyRewardsService = {}

----------------------------------------------
-- Helper: Calculate reward state for a player
----------------------------------------------
local function getRewardState(player: Player): (number, boolean, boolean, number)
	local dailyData = PlayerDataService:Get(player, "DailyRewards")
	if not dailyData then
		return 1, false, false, 0
	end

	local now = os.time()
	local elapsed = now - dailyData.LastClaimTime
	local canClaim = elapsed >= DailyRewardsConfig.CooldownSeconds or dailyData.CurrentDay == 0

	local streakBroken = elapsed > DailyRewardsConfig.StreakExpirySeconds and dailyData.CurrentDay > 0

	local nextDay = dailyData.CurrentDay + 1
	if nextDay > DailyRewardsConfig.MaxStreak or streakBroken then
		nextDay = 1
	end

	local secondsUntilClaim = if canClaim then 0 else (DailyRewardsConfig.CooldownSeconds - elapsed)

	return nextDay, canClaim, streakBroken, secondsUntilClaim
end

----------------------------------------------
-- Helper: Grant the reward
----------------------------------------------
local function grantReward(player: Player, reward: { Type: string, Amount: number | string })
	EconomyService:UseRewardTable(player, {reward.Amount, reward.Type})
end

----------------------------------------------
-- OnServerInvoke: Client requests status
-- Client calls :Fire() which yields → we return the status values
----------------------------------------------
Remotes.GetDailyRewardStatus.OnServerInvoke = function(player: Player)
	if not PlayerDataService:IsPlayerDataLoaded(player) then
		return 1, false, false, 0
	end

	return getRewardState(player)
end

----------------------------------------------
-- OnServerInvoke: Client requests to claim
----------------------------------------------
Remotes.ClaimDailyReward.OnServerInvoke = function(player: Player)
	if not PlayerDataService:IsPlayerDataLoaded(player) then
		return false, 0, "Data not loaded yet."
	end

	local dailyData = PlayerDataService:Get(player, "DailyRewards")
	if not dailyData then
		return false, 0, "Data not found."
	end

	local now = os.time()
	local elapsed = now - dailyData.LastClaimTime

	-- Enforce cooldown
	if elapsed < DailyRewardsConfig.CooldownSeconds and dailyData.CurrentDay > 0 then
		return false, 0, "You already claimed today's reward!"
	end

	-- Determine which day
	local nextDay = dailyData.CurrentDay + 1
	local streakBroken = elapsed > DailyRewardsConfig.StreakExpirySeconds and dailyData.CurrentDay > 0
	if nextDay > DailyRewardsConfig.MaxStreak or streakBroken then
		nextDay = 1
	end

	local reward = DailyRewardsConfig.Rewards[nextDay]
	if not reward then
		return false, 0, "Reward configuration error."
	end

	-- Grant the reward
	grantReward(player, reward)

	-- Save updated daily rewards data
	PlayerDataService:SetNested(player, { "DailyRewards", "CurrentDay" }, nextDay)
	PlayerDataService:SetNested(player, { "DailyRewards", "LastClaimTime" }, now)

	return true, nextDay, string.format("Day %d: %s!", nextDay, reward.Description)
end

local SECONDS_IN_A_DAY = 24 * 60 * 60

PlayerDataService.PlayerDataReady:Connect(function(player: Player, data)
	local dailyData = data.DailyRewards
	if not dailyData then return end

	local now = os.time()
	local elapsed = now - dailyData.LastClaimTime

	-- If this is a brand new player (never claimed) or it's been 24h+ since last claim,
	-- we consider it a "new day". But LastClaimTime tracks reward claims, not spins.
	-- So we use a separate key to avoid giving spins every rejoin.

	-- We'll piggyback off os.date to check if today's date differs from last spin date.
	local todayKey = os.date("!%Y-%m-%d", now)

	-- Store last spin date in DailyRewards.LastSpinDate (we'll add it)
	local lastSpinDate = (dailyData :: any).LastSpinDate or ""

	if todayKey ~= lastSpinDate then
		PlayerDataService:Update(player, "Spins", function(old: number)
			return old + 1
		end)
		PlayerDataService:SetNested(player, { "DailyRewards", "LastSpinDate" }, todayKey)
		--print(string.format("🎰 Gave %s their free daily spin!", player.DisplayName))
	end
end)

return DailyRewardsService