local MarketplaceService = game:GetService("MarketplaceService")
local module = {}

local Players = game:GetService("Players")
local ItemData = require(game:GetService("ReplicatedStorage"):WaitForChild("SharedData"):WaitForChild("ItemData"))
local Util = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Util"))
local EconomyNetworking = require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("EconomyNetworking"))
local Unboxing = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Unboxing"))
local player = Players.LocalPlayer
local playerGui = player.PlayerGui

local menuGUIs = playerGui:WaitForChild("Menus")
local storeGUI = menuGUIs:WaitForChild("StoreGUI")

local store = storeGUI:WaitForChild("Store")

local SkinShopGUI = menuGUIs:WaitForChild("SkinShopGUI")

local startedUnbox = false

function module:Open()
	
end

function module:Close()

end

local sample = menuGUIs.SkinShopGUI.SkinsShop.ScrollingFrame.Sample
sample.Visible = false

local items = ItemData:GetAllFromDirectory("Egg")

local entries = {}
for id, data in pairs(items) do
	table.insert(entries, {
		Id = id,
		Name = data.Name,
		Price = data.Price,
		Data = data, -- optional original reference
	})
end

-- Sort low -> high by Price
table.sort(entries, function(a, b)
	return a.Price < b.Price
end)

--for _, entry in ipairs(entries) do
--	print(entry.Id, entry.Name, entry.Price)
--end

for _,entryData in entries do
	local name = entryData.Name
	local eggData = entryData.Data
	
	local eggFrame = sample:Clone()
	eggFrame.Egg.Type.TextLabel.Text = name
	Util.setupViewportClone(eggFrame.Egg.Viewport,eggData.Model,Vector3.new(0,0,0))
	eggFrame.Visible = true
	eggFrame.CarrotsBuy.TextLabel.Text = eggData["Price"]
	eggFrame.RobuxBuy.TextLabel.Text = tostring(eggData["RobuxPrice"]) or "-"
	eggFrame.Name = name
	eggFrame.Parent = menuGUIs.SkinShopGUI.SkinsShop.ScrollingFrame
	
	local sample = eggFrame.ScrollingFrame.Sample
	sample.Visible = false
	
	local totalP = 0
	
	for _,p in eggData.ItemList do
		totalP +=p
	end
	
	for name,p in eggData.ItemList do
		local item = sample:Clone()
		item.Odds.Text = tostring(math.round((p/totalP) * 100)).."%"
		item.Name = name
		item:FindFirstChild("NameFrame").TextLabel.Text = name
		
		local viewModel = ItemData:GetKey(name,"Model","Bunny")
		
		if not viewModel then
			continue
		end
		
		
		Util.setupViewportClone(item.Viewport,viewModel)
		
		item.Visible = true
		item.Parent = eggFrame.ScrollingFrame	
	end
	
	eggFrame.RobuxBuy.MouseButton1Click:Connect(function()
		MarketplaceService:PromptProductPurchase(player,eggData.ProductId)
	end)
	
	eggFrame.CarrotsBuy.MouseButton1Click:Connect(function()
		if startedUnbox then return  
		
		elseif not Unboxing:isUnboxing() then
			EconomyNetworking.RequestEggBuy:Fire(name):andThen(function(skinName)
				startedUnbox = true

				SkinShopGUI.Enabled = false
				Unboxing:hatchEgg(name,skinName)

				startedUnbox = false
			end):catch(function(err)
				warn(err)
			end)
		end
	end)
	
end

EconomyNetworking.UnboxEgg.OnClientEvent:Connect(function(name,skinName)
	startedUnbox = true
	
	SkinShopGUI.Enabled = false
		
	Unboxing:hatchEgg(name,skinName)

	startedUnbox = false
end)

return module
