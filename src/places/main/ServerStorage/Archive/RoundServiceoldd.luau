--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Players = game:GetService("Players")

local BunnySpawner = require(game:GetService("ServerScriptService").Modules.BunnySpawner)
local Janitor = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("Janitor"))
local GameNetworking = require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("GameNetworking"))
local BunnyNetworking = require(game:GetService("ReplicatedStorage"):WaitForChild("Network"):WaitForChild("BunnyNetworking"))

local RoundService = {}

local MIN_START_PLAYERS = 1
local MIN_POWER = 100
local MAX_POWER = 700		

local roundActive = false

type PlayerRoundData = {
	BunnyModel : Model,
	SetOrientation : Vector3?,
	SetPower : number?
}

local janitor = Janitor.new()

local mapList = ReplicatedStorage.SharedAssets.Maps:GetChildren()

local function randomPositionOnSurface(model, part)
	local modelRoot = model.PrimaryPart
	assert(modelRoot, "Model must have a PrimaryPart set")

	local partSize = part.Size
	local partCFrame = part.CFrame

	local randomX = math.random() * partSize.X - partSize.X / 2
	local randomZ = math.random() * partSize.Z - partSize.Z / 2

	local yOffset = partSize.Y / 2 + modelRoot.Size.Y / 2

	local localPosition = Vector3.new(randomX, yOffset, randomZ)
	local worldCFrame = partCFrame * CFrame.new(localPosition)

	model:SetPrimaryPartCFrame(worldCFrame)
end

function RoundService:StartGame()
	if roundActive then
		warn("Game was already active")
		return
	end	
	
	print("Game Starting")

	roundActive = true
	
	local players = Players:GetPlayers()
	
	--Check is here rn but I might move it later
	print(#players)
	if #players < MIN_START_PLAYERS then
		warn("Not met min players")
		return 
	end
	
	task.wait(1)
	
	--Map
	local map = mapList[math.random(1,#mapList)]:Clone()

	map.Parent = workspace.Game.Map
	
	local spawnPlate = map:FindFirstChild("SpawnPlate")
	
	--Bunny Setup
	local bunnyTable : {[Player] : PlayerRoundData} = {}
	
	for _,player in players do
		player.Team = game.Teams.Playing
		
		local bunnyObject = BunnySpawner.New(player)	
		
		bunnyTable[player] = {
			BunnyModel = bunnyObject.Model
		}		
		
		local destroyCon = bunnyObject.Model.PrimaryPart.Destroying:Connect(function()
			print("DESTROYING")
			print(roundActive)
			print(player)
			print(bunnyTable)
			if roundActive
				and player
				and bunnyTable[player]
			then
				bunnyTable[player] = nil
				player.Team = nil
				print("Fired")
			end
		end)
		
		randomPositionOnSurface(bunnyObject.Model,spawnPlate)
		
		bunnyObject.Model.Parent = workspace.Game.RoundAssets
		
		bunnyObject:Activate()
			
		janitor:Add(destroyCon,"Disconnect")
	end
	
	task.wait(2)

	--Game loop
	
	while #game.Teams.Playing:GetPlayers() > 0 do
		print("Begin")
		--Movement phase
		GameNetworking.RoundBegin:Fire()
		
		--Listen for data
		local dataConnect = BunnyNetworking.SendBunnyPowerAndRotatation.OnServerEvent:Connect(function(player: Player, power : number, orientation: Vector3)  
			local playerData = bunnyTable[player]

			if playerData then
				playerData.SetPower = power
				playerData.SetOrientation = orientation
			end
		end)

		task.wait(5)
		print("End")
		GameNetworking.RoundEnd:Fire()
		
		--Allow delay for clients to recieve and send, 1000ms should be more than enough
		task.wait(1)
		
		--Rotation and fling phase
		for player : Player,playerRoundData : PlayerRoundData in bunnyTable do
			--needs defaults
			local rootPart = playerRoundData.BunnyModel.PrimaryPart
			if not rootPart then warn("No root part was found!?") return end
			
			local setPower = playerRoundData.SetPower
			if not setPower then setPower = 1 end
				
			local setOrientation = playerRoundData.SetOrientation
			if not setOrientation then setOrientation = Vector3.new() end --default should be the lookvector tbhj
			
			rootPart.Anchored = true
			rootPart.CFrame = rootPart.CFrame
			
			local newCFrame = CFrame.new(rootPart.Position, rootPart.Position + setOrientation)
			
			local rotTween = TweenService:Create(rootPart,TweenInfo.new(1),{CFrame = newCFrame})
			
			rotTween:Play()
			rotTween.Completed:Once(function()
				task.wait(1)
				rootPart.Anchored = false
				
				local upvector = rootPart.CFrame.UpVector * (1500 + setPower*150)
				local fwdvector = rootPart.CFrame.LookVector * (MIN_POWER + (MAX_POWER/10)*setPower)
				
				rootPart:ApplyImpulse(upvector + fwdvector)
			end)
		end
		
		--Movement phase
		wait(10)
	end
	
	--END
	
	print("Game Ended")
	roundActive = false
	janitor:Cleanup()
	
	local playersLeft = game.Teams.Playing:GetPlayers()
	
	if #playersLeft >= 2  then
		print("Draw...")
	elseif #playersLeft == 1 then
		print(tostring(playersLeft[1]).." wins!")
	else
		print("No winners...")
	end
end

function RoundService.Start()
	print("started")
end

return RoundService