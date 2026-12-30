--!strict
-- Sells loot at any part tagged "Market", and splits the money between whoever found it.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Grid = require(Modules:WaitForChild("Grid"))
local ItemDefs = require(Modules:WaitForChild("ItemDefs"))
local Loot = require(Modules:WaitForChild("Loot"))
local Util = require(Modules:WaitForChild("Util"))
local VoyageDefs = require(Modules:WaitForChild("VoyageDefs"))
local MarketNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("MarketNetworking"))
local Services = ServerScriptService:WaitForChild("Services")
local InventoryService = require(Services:WaitForChild("InventoryService"))
local PlayerDataService = require(Services:WaitForChild("PlayerDataService"))
local ShipService = require(Services:WaitForChild("ShipService"))

local REACH = 16 -- Further than the prompt's, to allow for lag

local SellService = {}

local function isAtMarket(player: Player): boolean
	local character = player.Character
	if character then
		for _, market in CollectionService:GetTagged("Market") do
			if ((market :: BasePart).Position - character:GetPivot().Position).Magnitude <= REACH then
				return true
			end
		end
	end
	return false
end

-- Pays the crew equal shares, and the seller what's left. Paying anyone in another
-- server yields, so each has their own thread.
local function split(seller: Player, crew: VoyageDefs.Crew?, value: number): ()
	local rest = value
	if crew then
		local size = 0
		for _ in crew do
			size += 1
		end

		local share = value // size
		if share > 0 then
			for userId, slot in crew do
				rest -= share
				task.spawn(PlayerDataService.Pay, PlayerDataService, tonumber(userId) :: number, slot, share)
			end
		end
	end
	PlayerDataService:Pay(seller.UserId, PlayerDataService:GetSlotNumber(seller), rest)
end

-- Sells the items with this key (see Loot.GetKey), or everything without one.
function SellService:Sell(player: Player, key: string?): (boolean, string?)
	if PlayerDataService:GetSlotNumber(player) == 0 then
		return false, "Data not loaded"
	end
	if not isAtMarket(player) then
		return false, "Not at the market"
	end

	local sold: { Grid.Stack } = {}
	InventoryService:TakeLoot(player, sold, key)
	local ship = ShipService:Get(player.UserId)
	if ship and ship:GetAttribute("Phase") == "Docked" then
		ShipService:TakeLoot(player, sold, key)
	end
	if #sold == 0 then
		return false, "Nothing to sell"
	end

	local values: { [string]: number } = {}
	local crews: { [string]: VoyageDefs.Crew? } = {}
	for _, stack in sold do
		local crewKey = Loot.GetCrewKey(stack.Crew)
		values[crewKey] = (values[crewKey] or 0) + ItemDefs[stack.N].Value * stack.Q
		crews[crewKey] = stack.Crew
	end
	for crewKey, value in values do
		split(player, crews[crewKey], value)
	end
	return true, nil
end

function SellService:Start(): ()
	CollectionService:GetInstanceAddedSignal("Market"):Connect(Util.createPrompt :: any)
	for _, market in CollectionService:GetTagged("Market") do
		Util.createPrompt(market)
	end

	MarketNetworking.Sell:Connect(function(player: Player, key: string?)
		return SellService:Sell(player, key)
	end)
end

return SellService
