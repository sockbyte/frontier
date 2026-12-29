local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local EconomyService = require(game:GetService("ServerScriptService").Services.EconomyService)
local Janitor = require(ReplicatedStorage.Packages.Janitor)
local Util = require(ReplicatedStorage.Modules.Util)

local plates = CollectionService:GetTagged("CarrotSpawnPlate")
local carrotSFX = SoundService.SFX.Collect:GetChildren()

local curCarrots = 0
local maxCarrots = 50
local spawnRate = 1.5 --one every X seconds

local carrotPickup = ReplicatedStorage.SharedAssets.GameAssets.CarrotPickup

local rand = Random.new()

local function carrotPickedUp(player : Player)
	EconomyService:AwardCarrots(player,3)
	Util.playPartSound(player.Character:FindFirstChildWhichIsA("BasePart"),carrotSFX[rand:NextInteger(1,#carrotSFX)])
end

local function createCarrot()
	local newPickup = carrotPickup:Clone()
	local spawnPlate = plates[rand:NextInteger(1,#plates)] :: BasePart

	local halfX = spawnPlate.Size.X / 2
	local halfZ = spawnPlate.Size.Z / 2

	local randomX = rand:NextNumber(-halfX, halfX)
	local randomZ = rand:NextNumber(-halfZ, halfZ)

	local spawnCFrame = spawnPlate.CFrame * CFrame.new(randomX, (spawnPlate.Size.Y / 2) + 1, randomZ)

	newPickup.Position = spawnCFrame.Position
	
	local deletionThread = task.delay(60,function()
		if newPickup then
			newPickup:Destroy()
			curCarrots-=1
		end
	end)

	newPickup.Touched:Connect(function(part : BasePart)
		if part.Parent:FindFirstChildWhichIsA("Humanoid")  then
			local plyr = Players:GetPlayerFromCharacter(part.Parent)

			if plyr then
				if deletionThread then
					task.cancel(deletionThread)
				end
				
				newPickup:Destroy()
				
				curCarrots-=1
				carrotPickedUp(plyr)
			end
		end
	end)
	
	newPickup.Parent = workspace
end

while true do

	if curCarrots ~= maxCarrots+1 then
		curCarrots +=1 

		createCarrot()
	end

	task.wait(spawnRate)
end