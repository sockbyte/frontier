--!strict
-- The look every menu shares, and the pieces they're built from.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local PartModels = require(script.Parent:WaitForChild("PartModels"))
local Util = require(script.Parent:WaitForChild("Util"))

local Children, OnEvent = Fusion.Children, Fusion.OnEvent

type Scope = Fusion.Scope<typeof(Fusion)>
type Props = { [any]: any }

local UI = {}

UI.Colors = {
	Panel = Color3.fromRGB(24, 25, 29),
	Button = Color3.fromRGB(42, 44, 51),
	Selected = Color3.fromRGB(86, 92, 108),
	Text = Color3.fromRGB(236, 236, 240),
	Good = Color3.fromRGB(104, 201, 128),
	Bad = Color3.fromRGB(224, 92, 92),
}

UI.Font = Font.fromEnum(Enum.Font.GothamMedium)

function UI.Corner(scope: Scope, radius: number): Instance
	return scope:New("UICorner")({ CornerRadius = UDim.new(0, radius) })
end

-- Creates an instance from defaults that `props` can override.
local function new(scope: Scope, class: string, defaults: Props, props: Props): any
	for key, value in props do
		defaults[key] = value
	end
	return (scope :: any):New(class)(defaults)
end

function UI.Screen(scope: Scope, name: string, children: any): ScreenGui
	return scope:New("ScreenGui")({
		Name = name,
		ResetOnSpawn = false,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		[Children] = children,
	}) :: ScreenGui
end

-- A rounded box that fits what's in it. Add a layout to `children`.
function UI.Panel(scope: Scope, props: Props, children: any): Frame
	return new(scope, "Frame", {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = 0.1,
		[Children] = {
			UI.Corner(scope, 10),
			scope:New("UIPadding")({
				PaddingTop = UDim.new(0, 8),
				PaddingBottom = UDim.new(0, 8),
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
			}),
			children,
		},
	}, props)
end

-- `selected` can be state, and `children` goes on top of the button.
function UI.Button(scope: Scope, props: Props, onClick: () -> (), selected: any?, children: any?): TextButton
	return new(scope, "TextButton", {
		Size = UDim2.fromOffset(56, 56),
		BackgroundColor3 = scope:Computed(function(use)
			return if use(selected) then UI.Colors.Selected else UI.Colors.Button
		end),
		Text = "",
		TextColor3 = UI.Colors.Text,
		TextSize = 16,
		FontFace = UI.Font,
		[OnEvent("Activated") :: any] = onClick,
		[Children] = { UI.Corner(scope, 8), children },
	}, props)
end

function UI.Label(scope: Scope, props: Props): TextLabel
	return new(scope, "TextLabel", {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		TextColor3 = UI.Colors.Text,
		TextSize = 16,
		FontFace = UI.Font,
	}, props)
end

-- A picture of an item or ship part, filling its parent.
function UI.Icon(scope: Scope, name: string): ViewportFrame
	local icon = scope:New("ViewportFrame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 170, 170),
	}) :: ViewportFrame
	Util.setupViewportWith(icon, PartModels.Create(name), Vector3.new(0.4, 0.6, 0))
	return icon
end

return UI
