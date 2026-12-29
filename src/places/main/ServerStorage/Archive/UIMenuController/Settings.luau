local MarketplaceService = game:GetService("MarketplaceService")
local module = {}

local Players = game:GetService("Players")
local SettingsNetworking = require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("SettingsNetworking"))
local player = Players.LocalPlayer
local playerGui = player.PlayerGui

local menuGUIs = playerGui:WaitForChild("Menus")
local settingsGUI = menuGUIs:WaitForChild("SettingsGUI")
local settingsFrame = settingsGUI:WaitForChild("Settings")

-- Default state for each setting (true = enabled)
local settingsState = {
	Music = true,
	-- Add more settings here as needed, e.g.:
	-- SFX = true,
	-- Notifications = false,
}

local connections = {}

local function updateToggleVisuals(settingFrame, isEnabled)
	local frame = settingFrame:WaitForChild("Frame")
	local enabledButton = frame:WaitForChild("Enabled")
	local disabledButton = frame:WaitForChild("Disabled")

	enabledButton.Visible = isEnabled
	disabledButton.Visible = not isEnabled
end


local function onSettingChanged(settingName, isEnabled)
	if settingName == "Music" then
		SettingsNetworking.ChangeSetting:Fire("PlayBGM",isEnabled)
	end

end

-- Wires up the toggle buttons for a single setting frame
local function setupSettingToggle(settingName)
	local settingFrame = settingsFrame:WaitForChild(settingName)
	local frame = settingFrame:WaitForChild("Frame")
	local enabledButton = frame:WaitForChild("Enabled")
	local disabledButton = frame:WaitForChild("Disabled")

	-- Set initial visuals
	updateToggleVisuals(settingFrame, settingsState[settingName])

	-- Clicking "Enabled" means the setting is currently ON -> turn it OFF
	local conn1 = enabledButton.MouseButton1Click:Connect(function()
		settingsState[settingName] = false
		updateToggleVisuals(settingFrame, false)
		onSettingChanged(settingName, false)
	end)

	-- Clicking "Disabled" means the setting is currently OFF -> turn it ON
	local conn2 = disabledButton.MouseButton1Click:Connect(function()
		settingsState[settingName] = true
		updateToggleVisuals(settingFrame, true)
		onSettingChanged(settingName, true)
	end)

	table.insert(connections, conn1)
	table.insert(connections, conn2)
end

function module:Open()
	-- Wire up toggles for every registered setting
	for settingName, _ in pairs(settingsState) do
		setupSettingToggle(settingName)
	end

	settingsGUI.Enabled = true
end

function module:Close()
	settingsGUI.Enabled = false

	-- Disconnect all button listeners to avoid duplicates on re-open
	for _, conn in ipairs(connections) do
		conn:Disconnect()
	end
	table.clear(connections)
end

-- Public getter so other scripts can check a setting's state
function module:IsEnabled(settingName)
	return settingsState[settingName] or false
end

return module