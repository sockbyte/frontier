-- Test window for trying out the menus' colors, until they're settled.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Iris = require(ReplicatedStorage.Packages.Iris)
local Replion = require(ReplicatedStorage.Packages.Replion)
local UI = require(ReplicatedStorage.Modules.UI)

local ACCENTS = {
	{ "Orange", Color3.fromRGB(255, 122, 51) },
	{ "Gold", Color3.fromRGB(226, 160, 34) },
	{ "Red", Color3.fromRGB(224, 72, 72) },
	{ "Pink", Color3.fromRGB(232, 88, 146) },
	{ "Purple", Color3.fromRGB(142, 96, 232) },
	{ "Blue", Color3.fromRGB(56, 128, 240) },
	{ "Teal", Color3.fromRGB(20, 160, 160) },
	{ "Green", Color3.fromRGB(76, 160, 72) },
}

local isDark = Iris.State(false)
local accent = Iris.State(ACCENTS[1][2])
isDark:onChange(function(value)
	UI.IsDark:set(value)
end)
accent:onChange(function(value)
	UI.Colors.Accent:set(value)
end)

local position, size = Iris.State(Vector2.zero), Iris.State(Vector2.new(420, 130))

Iris:Connect(function()
	Iris.PushId("Theme") -- Widgets are known by their line, which other windows' can share
	Iris.Window({ "Theme" }, { position = position, size = size })
	Iris.Checkbox({ "Dark mode" }, { isChecked = isDark })
	Iris.InputColor3({ "Accent" }, { color = accent })
	Iris.SameLine()
	for _, preset in ACCENTS do
		Iris.PushId(preset[1])
		if Iris.SmallButton({ preset[1] }).clicked() then
			accent:set(preset[2])
		end
	end
	Iris.End()
	Iris.End()
	Iris.PopId()
end)

Replion.Client:AwaitReplion("PlayerData", function()
	position:set(Vector2.new(workspace.CurrentCamera.ViewportSize.X - 440, 290)) -- Below the voyage window
end)
