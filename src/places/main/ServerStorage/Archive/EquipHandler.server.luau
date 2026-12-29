local PlayerDataService = require(game:GetService("ServerScriptService").Services.PlayerDataService)

local ItemData = require(game:GetService("ReplicatedStorage").SharedData.ItemData)
local InvNetworking = require(game:GetService("ReplicatedStorage").Network.InvNetworking)

local itemTypeToInv = {
	Bunny = "BunnySkins",
	Arrow = "ArrowSkins",
	Title = "Titles",
}

local itemTypeToEquip = {
	Bunny = "CurrentBunnySkin",
	Arrow = "CurrentArrowSkin",
	Title = "CurrentTitle",
}

InvNetworking.RequestEquip.OnServerEvent:Connect(function(player : Player, curSetName : string, curSetType : string)
	if typeof(curSetName)=="string" and typeof(curSetType)=="string" and itemTypeToInv[curSetType] then

		if ItemData:DoesItemExist(curSetName,curSetType) then
			local playerInventoryName = itemTypeToInv[curSetType]
			local playerItemEquipName = itemTypeToEquip[curSetType]


			if playerInventoryName and playerItemEquipName then
				local dataTable = PlayerDataService:Get(player,playerInventoryName)

				
				if dataTable and dataTable[curSetName] then
					--Player has item
					PlayerDataService:Set(player,playerItemEquipName,curSetName)
					
					if curSetType == "Title" then
						player:SetAttribute("CurrentTitle", curSetName)
					end
					--print(PlayerDataService:Get(player,"CurrentBunnySkin"))
				end
			end
		end
	end
end)