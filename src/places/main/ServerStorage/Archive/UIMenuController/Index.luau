local module = {}

local Players = game:GetService("Players")
local ItemData = require(game:GetService("ReplicatedStorage"):WaitForChild("SharedData"):WaitForChild("ItemData"))
local Util = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Util"))
local Replion = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("Replion"))
local player = Players.LocalPlayer
local playerGui = player.PlayerGui

local menuGUIs = playerGui:WaitForChild("Menus")

local IndexGui = menuGUIs:WaitForChild("IndexGUI")
local IndexFrame = IndexGui.Index
local viewPortHolder = IndexFrame.ScrollingFrame.Viewports

local function clearViewport()
	for _,v in viewPortHolder:GetChildren() do
		if v:IsA("ImageButton") and v.Name ~= "Sample" then
			v:Destroy()
		end
	end
end

function module:Open()
	--TODO: grey out undiscovered models

	Replion.Client:AwaitReplion("PlayerData", function(dataReplion)
		local playerSkins = dataReplion:Get("BunnySkins")
		
		local sample = viewPortHolder.Sample
		sample.Visible = false

		local skins = ItemData:GetAllFromDirectory("Bunny")

		for name,skinData in skins do
			local entry = sample:Clone()
			entry.Frame.TextLabel.Text = name

			local bunnyModel = skinData.Model

			if not bunnyModel then
				warn("No bunnyModel for "..tostring(name))

				continue
			end
			
			if not playerSkins[name] then
				entry.Locked.Visible = true
			else
				entry.Locked.Visible = false
			end

			Util.setupViewportClone(entry.Viewport,bunnyModel,Vector3.new(0,math.rad(-30),0))

			--entry.MouseButton1Click:Connect(function()
			--	setEquipFrame(name,bunnyModel)
			--end)

			entry.Visible = true
			entry.Name = name
			entry.Parent = viewPortHolder
		end
	end)
end

function module:Close()
	clearViewport()
end

return module
