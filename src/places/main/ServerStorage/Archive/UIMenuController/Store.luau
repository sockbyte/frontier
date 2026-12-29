local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local module = {}

local Players = game:GetService("Players")
local Util = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Util"))
local player = Players.LocalPlayer
local playerGui = player.PlayerGui

local menuGUIs = playerGui:WaitForChild("Menus")
local storeGUI = menuGUIs:WaitForChild("StoreGUI")

local store = storeGUI:WaitForChild("Store")

local IndexGui = menuGUIs:WaitForChild("IndexGUI")

function module:Open()

end

function module:Close()

end


--Angel bundle
local angelBundleArrowViewport = store.ScrollingFrame.Bundles.Angel.Arrow.Viewport
local angelBundleBunnyViewport = store.ScrollingFrame.Bundles.Angel.Bunny.Viewport


local assetDir = ReplicatedStorage.SharedAssets

Util.setupViewportClone(angelBundleArrowViewport,assetDir.Arrows.AngelAimArrow,Vector3.new(0,math.rad(-60),0))
Util.setupViewportClone(angelBundleBunnyViewport,assetDir.Bunnies.Special.Angel,Vector3.new(0,math.rad(-30),0))

store.ScrollingFrame.Bundles.Angel.GamepassBuy.MouseButton1Click:Connect(function()
	MarketplaceService:PromptGamePassPurchase(player, 1744623890)
end)

--

store.ScrollingFrame.Gamepasses["2x Carrots"].GamepassBuy.MouseButton1Click:Connect(function()
	MarketplaceService:PromptGamePassPurchase(player, 1745692251)
end)

store.ScrollingFrame.Gamepasses.VIP.GamepassBuy.MouseButton1Click:Connect(function()
	MarketplaceService:PromptGamePassPurchase(player, 1744702423)
end)

store.ScrollingFrame.Carrots["Carrots 1"].GamepassBuy.MouseButton1Click:Connect(function()
	MarketplaceService:PromptProductPurchase(player, 3548033608)
end)

store.ScrollingFrame.Carrots["Carrots 2"].GamepassBuy.MouseButton1Click:Connect(function()
	MarketplaceService:PromptProductPurchase(player, 3548035240)
end)

store.ScrollingFrame.Carrots["Carrots 3"].GamepassBuy.MouseButton1Click:Connect(function()
	MarketplaceService:PromptProductPurchase(player, 3548034020)
end)

store.ScrollingFrame.Carrots["Carrots 4"].GamepassBuy.MouseButton1Click:Connect(function()
	MarketplaceService:PromptProductPurchase(player, 3548034890)
end)

return module
