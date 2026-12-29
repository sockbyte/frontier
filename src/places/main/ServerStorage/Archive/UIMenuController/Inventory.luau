--!strict

local Players = game:GetService("Players")
local Replion = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("Replion"))
local ItemData = require(game:GetService("ReplicatedStorage"):WaitForChild("SharedData"):WaitForChild("ItemData"))
local InvNetworking = require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("InvNetworking"))
local Util = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Util"))
local player = Players.LocalPlayer
local playerGui = player.PlayerGui

local menuGUIs = playerGui:WaitForChild("Menus")

local InventoryGui = menuGUIs:WaitForChild("InventoryGUI")
local viewPort = InventoryGui.Inventory.ScrollingFrame.Viewports
local selectionBox = InventoryGui.Inventory.Selection

local Inventory = {}

local function clearViewport()
	for _,v in viewPort:GetChildren() do
		if v:IsA("ImageButton") and v.Name ~= "Sample" then
			v:Destroy()
		end
	end
end


--local function setupViewport(viewportFrame, model)
--	local camera = Instance.new("Camera")
--	camera.Parent = viewportFrame
--	viewportFrame.CurrentCamera = camera

--	local modelCFrame, modelSize = model:GetBoundingBox()

--	local maxDimension = math.max(modelSize.X, modelSize.Y, modelSize.Z)
--	local fovRatio = math.tan(math.rad(camera.FieldOfView / 2))

--	local distance = (maxDimension / 2) / fovRatio * 1.2 

--	local cameraOffset = Vector3.new(0, maxDimension * 0.2, distance)
--	local cameraPosition = modelCFrame.Position + cameraOffset


--	camera.CFrame = CFrame.lookAt(cameraPosition, modelCFrame.Position)

--	return camera
--end

local curSetName : string? = nil
local curSetType : string? = nil
 


local function setEquipFrame(name : string, model : Model?, rot : Vector3?)
	if curSetName then
		for _,v in selectionBox.Item.Viewport:GetChildren() do
			v:Destroy()
		end
	end
	
	curSetName = name
	selectionBox.Item.Frame.TextLabel.Text = name
	
	if model then
		Util.setupViewportClone(selectionBox.Item.Viewport,model,rot)
	end
end

local invToItemType = {
	["BunnySkins"]= "Bunny",
	["ArrowSkins"]= "Arrow",
	["Titles"] = "Title",
}

function open(skinType : string, inventoryName : string, equipName : string, rot : Vector3?)
	clearViewport()
	
	curSetType = skinType
	
	local sample = viewPort.Sample
	sample.Visible = false
	
	Replion.Client:AwaitReplion("PlayerData", function(dataReplion)
		local skins = dataReplion:Get(inventoryName)
		local equippedSkin = dataReplion:Get(equipName) -- may be nil

		if not skins then warn("[Inventory] Did not get "..tostring(inventoryName)) return end
		--if not equippedSkin then warn("[Inventory] Did not get equipped "..tostring(equippedSkin)) return end


		for name,qnt in skins do
			local entry = sample:Clone()
			
			entry.Frame.TextLabel.Text = name
			
			--if invToItemType[inventoryName] == "Title" then
			--	entry.Frame.TextLabel.Text = qnt
				
			--	entry.MouseButton1Click:Connect(function()
			--		setEquipFrame(qnt,itemModel)
			--	end)
			--else
			--	entry.Frame.TextLabel.Text = name
				
			--	entry.MouseButton1Click:Connect(function()
			--		setEquipFrame(name,itemModel)
			--	end)
			--end
		
			local itemModel = ItemData:GetKey(name,"Model",invToItemType[inventoryName],true)

			if itemModel then
				--warn("No itemModel for "..tostring(name))
					
				--if invToItemType[inventoryName] == "Arrow" then
				--	local model = Instance.new("Model")
				--	itemModel.Parent = model
				--	itemModel = model
				--end
				
				Util.setupViewportClone(entry.Viewport,itemModel, rot)
			end
			
			
			entry.MouseButton1Click:Connect(function()
				setEquipFrame(name,itemModel,rot)
			end)
			
			if equippedSkin and equippedSkin==name then
				entry.Equipped.Visible = true	
			end


			entry.Visible = true
			entry.Name = name
			
			
	
			entry.Parent = viewPort
		end
	end)
end

function Inventory:Open()
	open("Bunny","BunnySkins","CurrentBunnySkin")
end

function Inventory:Close()
	
end


local t = {
	["Bunny"]={"BunnySkins","CurrentBunnySkin"},
	["Arrow"]={"ArrowSkins","CurrentArrowSkin"},
	["Title"]={"Titles","CurrentTitle"}
}

function Inventory:Setup()

	selectionBox.Equip.MouseButton1Click:Connect(function()
		if curSetName and curSetType then
			InvNetworking.RequestEquip:Fire(curSetName,curSetType)
			task.delay(0.3,function()
				open(curSetType,t[curSetType][1],t[curSetType][2])
			end)
		end
	end)
	
	InventoryGui.Inventory.Skins.MouseButton1Click:Connect(function()
		open("Bunny","BunnySkins","CurrentBunnySkin")
	end)
	
	InventoryGui.Inventory.Arrows.MouseButton1Click:Connect(function()
		open("Arrow","ArrowSkins","CurrentArrowSkin",Vector3.new(0,math.rad(90),0))
	end)
	
	InventoryGui.Inventory.Titles.MouseButton1Click:Connect(function()
		open("Title","Titles","CurrentTitle")
	end)
end

Inventory:Setup()

return Inventory
