local module = {}
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Replion = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("Replion"))
local QuestDefs = require(game:GetService("ReplicatedStorage"):WaitForChild("SharedData"):WaitForChild("QuestDefs"))

local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local menuGUIs = playerGui:WaitForChild("Menus")
local questGUI = menuGUIs:WaitForChild("QuestGUI")

local SECONDS_PER_DAY = 86400
local SECONDS_PER_WEEK = 604800
local ROTATION_EPOCH = 1700000000

local _timerConnection: RBXScriptConnection? = nil
local _tabConnections: { RBXScriptConnection } = {}
local _activeTab: "Daily" | "Weekly" = "Daily"

-- ─── Time Helpers ────────────────────────────────────────────────────────────

local function getDailyTimeRemaining(): number
	local elapsed = (os.time() - ROTATION_EPOCH) % SECONDS_PER_DAY
	return SECONDS_PER_DAY - elapsed
end

local function getWeeklyTimeRemaining(): number
	local elapsed = (os.time() - ROTATION_EPOCH) % SECONDS_PER_WEEK
	return SECONDS_PER_WEEK - elapsed
end

local function formatTime(seconds: number): string
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	return string.format("%02d:%02d:%02d", h, m, s)
end

-- ─── Quest Population ─────────────────────────────────────────────────────────

local function populateQuests(quests: {}, subType: "Daily" | "Weekly", parentFrame: Frame)
	local i = 1
	for _, qData in quests.Quests do
		local def = QuestDefs.All[qData["DefIndex"]]
		if def["SubType"] == subType then
			local questFrame = parentFrame:FindFirstChild("Quest " .. tostring(i)) :: typeof(questGUI.Quest["Quest 1"])?
			if questFrame then
				questFrame.Complete.Visible = qData["Completed"]
				questFrame.Incomplete.Visible = not qData["Completed"]

				local _, amt = next(def.Rewards)
				questFrame.Reward.TextLabel.Text = tostring(amt)
				questFrame.Progress.Bar.Size = UDim2.new(qData["Progress"] / def["RequiredAmount"], 0, 1, 0)

				if def["ObjectiveType"] == "Playtime" then
					questFrame.Progress.TextLabel.Text = tostring(math.round(qData["Progress"] / 60))
						.. "/" .. tostring(math.round(def["RequiredAmount"] / 60))
				else
					questFrame.Progress.TextLabel.Text = tostring(qData["Progress"])
						.. "/" .. tostring(def["RequiredAmount"])
				end

				questFrame.TextLabel.Text = def.Description
				i += 1
			end
		end
	end
end

-- ─── Timer ────────────────────────────────────────────────────────────────────

local function startTimer()
	local timer = questGUI.Quest.Timer

	if _timerConnection then
		_timerConnection:Disconnect()
		_timerConnection = nil
	end

	-- Set immediately to avoid a stale frame
	timer.Text = formatTime(
		_activeTab == "Daily" and getDailyTimeRemaining() or getWeeklyTimeRemaining()
	)

	local accumulated = 0
	_timerConnection = RunService.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated >= 1 then
			accumulated -= 1
			timer.Text = formatTime(
				_activeTab == "Daily" and getDailyTimeRemaining() or getWeeklyTimeRemaining()
			)
		end
	end)
end

-- ─── Tab Switching ────────────────────────────────────────────────────────────

local SELECTED_COLOR   = Color3.fromRGB(255, 255, 255) -- adjust to match your UI
local UNSELECTED_COLOR = Color3.fromRGB(180, 180, 180)

local function setTab(tab: "Daily" | "Weekly")
	_activeTab = tab

	local isDailyActive = tab == "Daily"
	questGUI.Quest.Daily.Visible  = isDailyActive
	questGUI.Quest.Weekly.Visible = not isDailyActive

	-- Visual feedback on the buttons
	questGUI.Quest.DailyButton.ImageColor3  = isDailyActive and SELECTED_COLOR or UNSELECTED_COLOR
	questGUI.Quest.WeeklyButton.ImageColor3 = not isDailyActive and SELECTED_COLOR or UNSELECTED_COLOR

	startTimer()
end

local function connectTabs()
	-- Clear previous tab listeners so Open() can safely be called multiple times
	for _, c in _tabConnections do
		c:Disconnect()
	end
	table.clear(_tabConnections)

	table.insert(_tabConnections,
		questGUI.Quest.DailyButton.MouseButton1Click:Connect(function()
			setTab("Daily")
		end)
	)

	table.insert(_tabConnections,
		questGUI.Quest.WeeklyButton.MouseButton1Click:Connect(function()
			setTab("Weekly")
		end)
	)
end

-- ─── Public API ───────────────────────────────────────────────────────────────

function module:Open()
	connectTabs()

	Replion.Client:AwaitReplion("PlayerData", function(dataReplion)
		local quests = dataReplion:Get("QuestData")
		populateQuests(quests, "Daily",  questGUI.Quest.Daily)
		populateQuests(quests, "Weekly", questGUI.Quest.Weekly)
	end)

	-- Always open on the Daily tab
	setTab("Daily")
end

function module:Close()
	if _timerConnection then
		_timerConnection:Disconnect()
		_timerConnection = nil
	end

	for _, c in _tabConnections do
		c:Disconnect()
	end
	table.clear(_tabConnections)
end

return module