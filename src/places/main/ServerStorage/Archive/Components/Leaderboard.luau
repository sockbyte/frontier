--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))
local LeaderboardService = require(ServerScriptService.Services:WaitForChild("LeaderboardService"))

local COLORS = {
	[1] = Color3.fromRGB(221, 190, 68),
	[2] = Color3.fromRGB(160, 160, 160),
	[3] = Color3.fromRGB(166, 135, 120),
	[4] = Color3.fromRGB(100, 100, 100),
}

local REFRESH_INTERVAL = 60

local LeaderboardBoardComponent = Component.new({
	Tag = "Leaderboard",
	Extensions = {},
})

local VALID_STATS = {
	Wins = true,
	Knockouts = true,
	Carrots = true,
}

local function getStat(instance: Instance): string
	local stat = instance:GetAttribute("LeaderboardStat")
	if typeof(stat) == "string" and VALID_STATS[stat] then
		return stat
	end
	return "Wins"
end

local function getColorForRank(rank: number): Color3
	return COLORS[math.min(rank, 4)]
end

local function safeGetName(userId: number): string
	if userId <= 0 then
		return "Unknown"
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	if ok and name then
		return name
	end
	return "Unknown"
end

local function updateBoard(boxes: Instance, topData: { [number]: { key: string, value: number } })
	local frames: { Frame } = {}

	for _, child in ipairs(boxes:GetChildren()) do
		if child:IsA("Frame") then
			table.insert(frames, child)
		end
	end

	table.sort(frames, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)

	for rank, frame in ipairs(frames) do
		local entry = topData[rank]
		frame.BackgroundColor3 = getColorForRank(rank)

		local nameLabel = frame:FindFirstChild("Name") :: TextLabel?
		local scoreLabel = frame:FindFirstChild("Total") :: TextLabel?
		local rankLabel = frame:FindFirstChild("Rank") :: TextLabel?

		if rankLabel then
			rankLabel.Text = tostring(rank)
		end

		if entry then
			local userId = tonumber(entry.key or "")
			local displayName = (userId and safeGetName(userId)) or "Unknown"

			if nameLabel then nameLabel.Text = displayName end
			if scoreLabel then scoreLabel.Text = tostring(entry.value or 0) end
		else
			if nameLabel then nameLabel.Text = "---" end
			if scoreLabel then scoreLabel.Text = "---" end
		end
	end
end

function LeaderboardBoardComponent:Construct()
	local boardInstance = self.Instance :: Model

	local part = boardInstance:FindFirstChild("Board") :: BasePart
	assert(part, "[LeaderboardBoardComponent] Missing 'Board' part on " .. boardInstance.Name)

	local surfaceGui = part:FindFirstChildWhichIsA("SurfaceGui") :: SurfaceGui
	assert(surfaceGui, "[LeaderboardBoardComponent] Missing SurfaceGui on Board part")

	local scrollingFrame = surfaceGui:FindFirstChild("ScrollingFrame") :: ScrollingFrame
	assert(scrollingFrame, "[LeaderboardBoardComponent] Missing ScrollingFrame")

	local boxes = scrollingFrame:FindFirstChild("Boxes") :: Instance
	assert(boxes, "[LeaderboardBoardComponent] Missing Boxes frame")

	local count = 1
	for _, frame in ipairs(boxes:GetChildren()) do
		if frame:IsA("Frame") then
			frame.LayoutOrder = count
			count += 1
		end
	end

	self._boxes = boxes
	self._stat = getStat(boardInstance)
end

function LeaderboardBoardComponent:Start()
	local function refresh()
		local topData = LeaderboardService:GetTop50(self._stat)
		local ok, err = pcall(updateBoard, self._boxes, topData or {})
		if not ok then
			warn("[LeaderboardBoardComponent] Failed to update board:", err)
		end
	end

	refresh()

	task.spawn(function()
		while true do
			task.wait(REFRESH_INTERVAL)
			refresh()
		end
	end)
end

return LeaderboardBoardComponent