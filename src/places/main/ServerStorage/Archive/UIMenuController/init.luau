local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Replion = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("Replion"))

local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local menuGUIs = playerGui:WaitForChild("Menus")

local mainGui = playerGui.MainGui

local mainFrame = mainGui.Main
local pickMapFrame = mainGui.PickMap
local secondaryFrame = mainGui.Secondary

local skinShopGui = menuGUIs.SkinShopGUI

local buttons = {
	mainFrame.Index,
	mainFrame.Inventory,
	mainFrame.Quest,
	mainFrame.Store,
	secondaryFrame.Settings,
}

local nameToModule : {[string]:ModuleScript} = {}

local blur = Lighting:FindFirstChild("UIBlur") or Instance.new("BlurEffect", Lighting)
blur.Name = "UIBlur"
blur.Size = 0
blur.Enabled = false

local currentGui = nil

local function setGui(gui, menuName : string)
	if currentGui and currentGui ~= gui then
		currentGui.Enabled = false

		local nme = currentGui.Name:gsub("GUI", "")
		if nameToModule[nme] then
			nameToModule[nme]:Close()
		end	
	end

	currentGui = gui
	gui.Enabled = not gui.Enabled

	blur.Enabled = gui.Enabled
	blur.Size = gui:GetAttribute("Blur") or 0

	if gui.Enabled then
		--Show menu
		if nameToModule[menuName] then
			nameToModule[menuName]:Open()
		end
	else
		--Close menu
		if nameToModule[menuName] then
			nameToModule[menuName]:Close()
		end
	end

	local frame = gui:FindFirstChild(gui.Name:gsub("GUI", ""))
	if frame then
		local size = frame:GetAttribute("Size") or frame.Size
		frame.Size = UDim2.new(0, 0, 0, 0)
		frame:TweenSize(size, Enum.EasingDirection.Out, Enum.EasingStyle.Back, 0.25)
	end
end

for _,v in script:GetChildren() do
	if v:IsA("ModuleScript") then
		nameToModule[v.Name]= require(v)
	end
end

for _, button in pairs(buttons) do
	local gui = menuGUIs:FindFirstChild(button.Name.."GUI", true)
	if not gui then
		continue
	end

	button.MouseButton1Click:Connect(function()
		setGui(gui,button.Name)
	end)

	local closeButton = gui:FindFirstChild("Exit", true)
	if closeButton then
		closeButton.MouseButton1Click:Connect(function()
			setGui(gui,button.Name)
		end)
	end
end

--TODO: skinstore
workspace.Lobby.Map.All.Main.Shop.Storeman.ProximityPrompt.Triggered:Connect(function()
	setGui(skinShopGui, "SkinStore")
end)

skinShopGui.SkinsShop.Exit.MouseButton1Click:Connect(function()
	skinShopGui.Enabled = false
end)

local UIMenuController = {}

function UIMenuController.OpenStore()
	setGui(menuGUIs.StoreGUI,"Store")
end

return UIMenuController