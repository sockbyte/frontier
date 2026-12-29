--!strict
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local LeaderboardService = {}

LeaderboardService.Leaderstats = {
	Wins = DataStoreService:GetOrderedDataStore("Leaderboard2", "Wins"),
	Knockouts = DataStoreService:GetOrderedDataStore("Leaderboard2", "Knockouts"),
	Carrots = DataStoreService:GetOrderedDataStore("Leaderboard2", "Carrots"),
}

LeaderboardService.CachedTop50 = {}

function LeaderboardService:GetTop50(stat: string)
	if not LeaderboardService.CachedTop50[stat] then
		self:RefreshCache()
	end
	return LeaderboardService.CachedTop50[stat] or {}
end

function LeaderboardService:UpdateLeaderStatStoresForPlayer(player: Player)
	if player.UserId <= 0 then
		return -- don't write studio fake users
	end
	
	for key, store in pairs(LeaderboardService.Leaderstats) do
		local data = PlayerDataService:Get(player, key)
		local n = tonumber(data) or 0
		n = math.floor(n) -- OrderedDataStore requires integer

		local ok, err = pcall(function()
			store:SetAsync(tostring(player.UserId), n)
		end)
		if not ok then
			warn(("[LeaderboardService] SetAsync failed for %s stat %s: %s"):format(player.Name, key, tostring(err)))
		end
	end
end

function LeaderboardService:RefreshCache()
	for key, store in pairs(LeaderboardService.Leaderstats) do
		local ok, pagesOrErr = pcall(function()
			return store:GetSortedAsync(false, 50)
		end)

		if ok and pagesOrErr then
			local page = pagesOrErr:GetCurrentPage()
			LeaderboardService.CachedTop50[key] = page or {}
		else
			warn(("[LeaderboardService] GetSortedAsync failed for %s: %s"):format(key, tostring(pagesOrErr)))
			LeaderboardService.CachedTop50[key] = {}
		end
	end
end

function LeaderboardService:UpdateLeaderboards()
	for _, player in ipairs(Players:GetPlayers()) do
		if PlayerDataService:IsPlayerDataLoaded(player) then
			self:UpdateLeaderStatStoresForPlayer(player)
		end
	end

	self:RefreshCache()
end

function LeaderboardService:Start()
	print("[LeaderboardService] Started")
	while true do
		self:UpdateLeaderboards()
		task.wait(60)
	end
end

return LeaderboardService