--!strict

local Players = game:GetService("Players")
local Replion = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("Replion"))
local ItemData = require(game:GetService("ReplicatedStorage"):WaitForChild("SharedData"):WaitForChild("ItemData"))
local player = Players.LocalPlayer
local playerGui = player.PlayerGui

local menuGUIs = playerGui:WaitForChild("Menus")

local InventoryGui = menuGUIs:WaitForChild("InventoryGUI")
local viewPort = InventoryGui.Inventory.ScrollingFrame.Viewports

local Inventory = {}

local function clearViewport()
	for _,v in viewPort:GetChildren() do
		if v:IsA("ImageButton") and v.Name ~= "Sample" then
			v:Destroy()
		end
	end
end


local function setupViewport(viewportFrame, model)
	local camera = Instance.new("Camera")
	camera.Parent = viewportFrame
	viewportFrame.CurrentCamera = camera

	local modelCFrame, modelSize = model:GetBoundingBox()

	local maxDimension = math.max(modelSize.X, modelSize.Y, modelSize.Z)
	local fovRatio = math.tan(math.rad(camera.FieldOfView / 2))

	local distance = (maxDimension / 2) / fovRatio * 1.2 

	local cameraOffset = Vector3.new(0, maxDimension * 0.2, distance)
	local cameraPosition = modelCFrame.Position + cameraOffset


	camera.CFrame = CFrame.lookAt(cameraPosition, modelCFrame.Position)

	return camera
end
--local function setupViewport(viewportFrame : ViewportFrame, model : Model)
--	model.Parent = viewportFrame

--	local camera = Instance.new("Camera")
--	camera.Parent = viewportFrame
--	viewportFrame.CurrentCamera = camera

--	-- 1. Get the center of the model using its Pivot point
--	local modelCFrame = model:GetPivot()

--	-- 2. TWEAK THIS: Choose exactly how far back and up the camera goes
--	-- (X = left/right, Y = up/down, Z = forward/backward)
--	local offset = Vector3.new(0, 3, 12) 

--	-- 3. Place the camera at that offset
--	local cameraPosition = modelCFrame.Position + offset

--	-- 4. Point the camera directly at the model
--	camera.CFrame = CFrame.lookAt(cameraPosition, modelCFrame.Position)

--	return camera
--end

function Inventory:Open()
	local sample = viewPort.Sample
	
	clearViewport()
	
	Replion.Client:AwaitReplion("PlayerData", function(dataReplion)
		local skins = dataReplion:Get('BunnySkins')
		
		if not skins then warn("Did not get bunny skins") return end
		
		for name,qnt in skins do
			local entry = sample:Clone()
			entry.TextLabel.Text = name
			
			local bunnyModel = ItemData:GetKey(name,"Model","Bunny")
			if bunnyModel then
				local viewModel = bunnyModel:Clone()
				viewModel.Parent = entry.Viewport
				
				setupViewport(entry.Viewport,viewModel)	
			end
			
			entry.Visible = true
			entry.Name = name
			entry.Parent = viewPort
		end
	end)
end



function Inventory:Close()
	
end

return Inventory
