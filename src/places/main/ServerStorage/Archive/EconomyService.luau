--!strict
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ServerEvents = require(game:GetService("ServerScriptService"):WaitForChild("Modules"):WaitForChild("ServerEvents"))
local ItemData = require(game:GetService("ReplicatedStorage"):WaitForChild("SharedData"):WaitForChild("ItemData"))
local Util = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Util"))
local EconomyNetworking = require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("EconomyNetworking"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local EconomyService = {}

local PrizeWheelTable : {RewardTable} = {
	[1] = {50,"Carrots"},
	[2] = {"Random","Egg"},
	[3] = {75,"Carrots"},
	[4] = {500,"Carrots"},
	[5] = {150,"Carrots"},
	[6] = {1000,"Carrots"},
	[7] = {100,"Carrots"},
	[8] = {300,"Carrots"},
}

local PrizeWheelProbabilities = {
	[1] = 24,
	[2] = 3,
	[3] = 23,
	[4] = 5,
	[5] = 14,
	[6] = 2,
	[7] = 20,
	[8] = 9,
}

type RewardTable = {number | string}

local rand = Random.new()


function EconomyService:AwardCarrots(player : Player, carrots : number)
	if player then
		local ownedGamepasses = PlayerDataService:Get(player,"PurchasedGamepassIds")
		
		if ownedGamepasses then
			if table.find(ownedGamepasses,1744702423) then
				--VIP
				carrots = carrots * 1.5         
			end

			if table.find(ownedGamepasses,1745692251) then
				--2X carrots
				carrots = carrots * 2                 
			end
		end
		
		PlayerDataService:Update(player,"Carrots",function(oldcarrots : number)
			return oldcarrots + carrots
		end)
	end
end

--on further reflection i actually hate this function but i should've thought about it before i started using it
function EconomyService:UseRewardTable(player : Player, rewardTable : RewardTable)
	if rewardTable[2] == "Carrots" and typeof(rewardTable[1])=="number" then
		
		EconomyService:AwardCarrots(player,rewardTable[1])
	elseif rewardTable[2] == "Spins" and typeof(rewardTable[1])=="number" then
		
		PlayerDataService:Update(player,"Spins",function(oldspins : number)
			return oldspins + rewardTable[1]
		end)
	elseif rewardTable[2] == "Bunny" and typeof(rewardTable[1])=="string" then

		warn("[Economyservice] attempted to award bunny ")

	elseif rewardTable[2] == "Egg" and typeof(rewardTable[1])=="string" then
		--print("award egg")
		
		local got = nil
		local egg = nil
		
		
		if rewardTable[1]=="Random" then
			
			local randomTable = ItemData:GetAllNamesFromDirectory("Egg")
			
			egg = randomTable[math.random(1,#randomTable)]

		else
			egg = rewardTable[1]
			
		end
		
		local data = ItemData:Get(egg, "Egg")
		local got = Util.weightedRandom(data.ItemList)
		
		local refund = 0

		local playerInventory = PlayerDataService:Get(player,"BunnySkins")

		if got then
			if playerInventory and playerInventory[got] then
				refund = data.Price
			end
			
			PlayerDataService:Update(player,"Carrots",function(oldcarrots)
				return (oldcarrots+refund) 
			end)


			EconomyService:AddBunnySkin(player, got)
	
			EconomyNetworking.UnboxEgg:FireClient(player,egg,got)
		else
			warn("PlayerEcoService - Didn't get skin")
		end
		
	end
end 

local eggs = {
	[3554029191] = "Candy",

	[3554029053] = "Colorful",
	
	[3554028968] = "Neon",
	
	[3554021371] = "Metallic",
	
	[3554029270] = "Pastel" ,
}



local function processReceipt(player : Player, productId : number)
	if player and eggs[productId] then
		EconomyService:UseRewardTable(player, {eggs[productId],"Egg"})
	end
end
	
PlayerDataService.ProductPurchased:Connect(processReceipt)


function EconomyService:RequestPrizeWheel(player : Player): (boolean, number | string)
	local spins = PlayerDataService:Get(player,"Spins")
	
	if spins and spins > 0 then
		--OK
		PlayerDataService:Set(player,"Spins",spins-1)
		
		--local index = rand:NextInteger(1,#PrizeWheelTable)
		
		local index = Util.weightedRandom(PrizeWheelProbabilities)
		local reward = table.clone(PrizeWheelTable[index])
		
		task.delay(3,function()
			if player.Parent == Players then
				self:UseRewardTable(player,reward)
			end			
		end)

		
		return true, index
	else
		return false, "No spins left"
	end
end

--Maybe replace this in favour of generic, oh well, for now it'll work
function EconomyService:AddBunnySkin(player : Player, skinName : string)
	if ItemData:DoesItemExist(skinName,"Bunny") then
		local gotBunnySkins = PlayerDataService:Get(player, "BunnySkins")

		if gotBunnySkins then
			if gotBunnySkins[skinName] then
				PlayerDataService:SetNested(player, {"BunnySkins", skinName}, gotBunnySkins[skinName]+1)
			else
				PlayerDataService:SetNested(player, {"BunnySkins", skinName}, 1)
			end
		end
	end
end

function EconomyService:RequestUnbox(player : Player, itemName : string): (boolean, string)
	if ItemData:DoesItemExist(itemName, "Egg") then
		local data = ItemData:Get(itemName, "Egg")
		
		if data and data.ItemList and data.Price then
			local carrots = PlayerDataService:Get(player,"Carrots")
			
			if carrots and carrots >= data.Price then
				--Finally we can give the item
				
				local got = Util.weightedRandom(data.ItemList)
				
				--if not got then
					
				--	warn(" weightedRandom returned :", tostring(got))
				--	warn("Item Name Requested:", itemName)
				--	warn("Contents of the ItemList at runtime:")
				--	for k, v in pairs(data.ItemList) do
				--		print("Key:", k, "(Type: " .. type(k) .. ") | Value:", v)
				--	end
				--end
				
				local refund = 0
				
				local playerInventory = PlayerDataService:Get(player,"BunnySkins")

				if got then
					if playerInventory and playerInventory[got] then
						refund = data.Price/2
					end

					PlayerDataService:Update(player,"Carrots",function(oldcarrots)
						return (oldcarrots+refund) - data.Price
					end)

					EconomyService:AddBunnySkin(player, got)

					return true, got
				else
					warn("[Economyservice] Internal error line 191")
					
					return false, "Internal error, not got"
				end
			else
				return false, "Doesn't have enough carrots"
			end
		else
			return false, "Item data not obtained/malformed"
		end
	else
		return false,"Item does not exist"
	end
end

function EconomyService:Start(): ()
	ServerEvents.Win:Connect(function(player: Player)
		EconomyService:AwardCarrots(player, 100)

		PlayerDataService:Update(player,"Wins", function(oldWins)

			return oldWins+1
		end)
	end)
	
	ServerEvents.KnockoutIncrease:Connect(function(player : Player)
		EconomyService:AwardCarrots(player, 15)


		PlayerDataService:Update(player,"Knockouts", function(oldWins)
			return oldWins+1
		end)
	end)
	
	--local function test(player : Player)
	--	task.wait(2)
	--	print("firing mystery egg reward test")
	--	self:UseRewardTable(player,{"Random","Egg"})
	--end
	
	--Players.PlayerAdded:Connect(function(player)
	--	test(player)
	--end)
	
	--for _,v in Players:GetPlayers() do
	--	test(v)
	--end
end

return EconomyService
