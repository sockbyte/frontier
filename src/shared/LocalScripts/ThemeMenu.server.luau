-- Test window for trying out light mode, until there are settings.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Iris = require(ReplicatedStorage.Packages.Iris)
local Replion = require(ReplicatedStorage.Packages.Replion)
local UI = require(ReplicatedStorage.Modules.UI)

local isDark = Iris.State(true)
isDark:onChange(function(value)
	UI.IsDark:set(value)
end)

local position, size = Iris.State(Vector2.zero), Iris.State(Vector2.new(420, 80))

Iris:Connect(function()
	Iris.PushId("Theme") -- Widgets are known by their line, which other windows' can share
	Iris.Window({ "Theme" }, { position = position, size = size })
	Iris.Checkbox({ "Dark mode" }, { isChecked = isDark })
	Iris.End()
	Iris.PopId()
end)

Replion.Client:AwaitReplion("PlayerData", function()
	position:set(Vector2.new(workspace.CurrentCamera.ViewportSize.X - 440, 290)) -- Below the voyage window
end)
