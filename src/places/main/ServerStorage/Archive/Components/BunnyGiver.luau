--!strict
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerDataService = require(game:GetService("ServerScriptService"):WaitForChild("Services"):WaitForChild("PlayerDataService"))
local ItemData = require(ReplicatedStorage:WaitForChild("SharedData"):WaitForChild("ItemData"))
local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))

local SharedAssets = ReplicatedStorage.SharedAssets

local BunnyGiver = Component.new({
	Tag        = "BunnyGiver",
	Extensions = {  },
})

local tagged : {[Instance]:boolean} = {}

local function randomFloat(min : number, max : number): number
	return min + math.random() * (max - min)
end

function BunnyGiver.Construct(self)
	
	local BunnyGiver = self.Instance :: Model
	
	assert(BunnyGiver,"Model")
	
	local proxPrompt = Instance.new("ProximityPrompt")
	proxPrompt.ActionText = "Congrats! Claim your reward!"
	proxPrompt.HoldDuration = 0.5
	proxPrompt.RequiresLineOfSight = false
	proxPrompt.Parent = BunnyGiver.PrimaryPart or BunnyGiver:FindFirstChildWhichIsA("BasePart")
	
	local bunnyToGive = BunnyGiver.Name 
	
	if ItemData:DoesItemExist(bunnyToGive,"Bunny") then
		proxPrompt.Triggered:Connect(function(player)
			local bunnySkins = PlayerDataService:Get(player,"BunnySkins")
			if bunnySkins and not bunnySkins[bunnyToGive] then
				PlayerDataService:SetNested(player,{"BunnySkins",bunnyToGive},1)
			end
			
			local model = workspace.Lobby.Map.Obby:FindFirstChild("1")
			if player.Character then
				player.Character:MoveTo(model:GetPivot().Position + Vector3.new(0, player.Character:GetExtentsSize().Y / 2, 0))
			end
			
		end)
	else
		warn("[BunnyGiver] Invalid giver bunny name: "..tostring(bunnyToGive))
	end
	
end


return BunnyGiver
