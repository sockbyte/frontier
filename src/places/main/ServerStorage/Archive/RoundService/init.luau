--!strict
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local VotingNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("VotingNetworking"))
local ServerEvents = require(ServerScriptService:WaitForChild("Modules"):WaitForChild("ServerEvents"))
local ItemData = require(ReplicatedStorage:WaitForChild("SharedData"):WaitForChild("ItemData"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local GameSettings = require(ServerScriptService:WaitForChild("GameSettings"))

local BunnySpawner = require(ServerScriptService.Modules.BunnySpawner)
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))
local GameNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("GameNetworking"))
local BunnyNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("BunnyNetworking"))
local RoundTypeManager = require(script.RoundTypeManager)
local RoundTypeBase = require(ServerScriptService:WaitForChild("RoundTypes"):WaitForChild("RoundTypeBase"))

local SharedAssets = ReplicatedStorage.SharedAssets
local GameAssets = ReplicatedStorage.SharedAssets.GameAssets

local RoundService = {}

local GameState = ReplicatedStorage.GameStatus
local TurnNumber = ReplicatedStorage.TurnNumber

-- Configuration

local GAMECONFIG = GameSettings


--local SPAWN_PLATE_PROPERTIES = PhysicalProperties.new(0.7,0.06,0,100,2)

local JUMP_POWER_BASE = 700
local MAX_JUMP_POWER = 800

local MIN_POWER = 250
local MAX_POWER = 800


local NETWORK_BUFFER_TIME = 1
local ROTATION_TWEEN_TIME = 1
local POST_ROTATION_DELAY = 1

--local DEFAULT_AIM_PHASE_DURATION = 5 
--local DEFAULT_PHYSICS_SETTLE_TIME = 7 

-- State

local roundActive = false
local forceEndRound = false
local roundJanitor = Janitor.new()

local currentBunnyTable: RoundTypeBase.BunnyTable? = nil
local currentRoundType: RoundTypeManager.RoundType? = nil

type RoundType = RoundTypeBase.RoundTypeBase


-- Private

local function randomPositionOnSurface(model: Model, part: BasePart)
	local modelRoot = model.PrimaryPart
	assert(modelRoot, "Model must have a PrimaryPart set")

	local size = part.Size
	local offset = Vector3.new(
		math.random() * size.X - size.X / 2,
		size.Y / 2 + modelRoot.Size.Y / 2,
		math.random() * size.Z - size.Z / 2
	)

	model:SetPrimaryPartCFrame(part.CFrame * CFrame.new(offset))
end


local function handlePlayerRemoving(player: Player)
	if not currentBunnyTable or not roundActive then
		return
	end

	local playerData = currentBunnyTable[player]
	if not playerData then
		return
	end

	print(`[RoundService] {player.Name} left during round`)

	if playerData.BunnyModel and playerData.BunnyModel.Parent then
		playerData.BunnyModel:Destroy()
	end

	currentBunnyTable[player] = nil

	if currentRoundType then
		currentRoundType:onPlayerRemoved(player)
	end

	-- Force end if no players remain
	local hasPlayers = next(currentBunnyTable) ~= nil
	if not hasPlayers then
		print("[RoundService] All players left, forcing round end")
		forceEndRound = true
	end
end

local function setModelNetworkOwner(model : Model)
	for _,v in model:GetDescendants() do
		if v:IsA("BasePart") then
			if v.Anchored then
				warn("anchored part detected in "..model.Name)
			else
				if v:IsDescendantOf(workspace) then
					v:SetNetworkOwner(nil)
				end
			end
		end
	end
end

local function setupBunnies(players: { Player }, spawnPlates: {BasePart}): RoundTypeBase.BunnyTable
	local bunnyTable: RoundTypeBase.BunnyTable = {}

	for _, player in players do
		if not player or not player.Parent then
			continue
		end
		
		player.Team = game.Teams.Playing

		local bunnyObject = BunnySpawner.New(player)

		bunnyTable[player] = {
			BunnyModel = bunnyObject.Model,
			SetOrientation = nil,
			SetPower = nil,
		}
		
		local destroyCon : RBXScriptConnection? = nil
		local tagCon : RBXScriptConnection? = nil

		local function onBunnyRemoved(w:number?)
			if roundActive and bunnyTable[player] then
				if bunnyTable[player]["BunnyModel"]  then
					local root = bunnyTable[player]["BunnyModel"].PrimaryPart
					if root and root:GetAttribute("LastInteractedWith") then
						local lastInteractedWithPlayer = Players:FindFirstChild(root:GetAttribute("LastInteractedWith")) :: Player?
						
						if lastInteractedWithPlayer then
							ServerEvents.KnockoutIncrease:Fire(lastInteractedWithPlayer)
						end
						
						GameNetworking.PlayerEliminatedX:Fire(root:GetAttribute("LastInteractedWith"),player.Name)
					end
				end
				
				
				if destroyCon then
					destroyCon:Disconnect()
				end
				if tagCon then
					tagCon:Disconnect()
				end
				
				bunnyTable[player] = nil
				player.Team = game.Teams.Lobby
				print(`[RoundService] {player.Name}'s bunny destroyed`)
				
				if w then
					task.wait(w)
				end
				if player and player.Parent then
					player:LoadCharacterAsync()
				end
			end
		end

		destroyCon = bunnyObject.Model.PrimaryPart.Destroying:Connect(onBunnyRemoved)

		tagCon = CollectionService:GetInstanceAddedSignal("PlayerTaggedForDestruction"):Connect(function(instance)
			if instance == bunnyObject.Model or instance == bunnyObject.Model.PrimaryPart then
				onBunnyRemoved(2)
			end
		end)

		randomPositionOnSurface(bunnyObject.Model, spawnPlates[math.random(1,#spawnPlates)])
		bunnyObject.Model.Parent = workspace.Game.RoundAssets
		
		setModelNetworkOwner(bunnyObject.Model)
		
		player.Character = bunnyObject.Model
		
		task.delay(0.5,function()
			bunnyObject:Activate()
		end)
		

		roundJanitor:Add(destroyCon, "Disconnect")
	end

	return bunnyTable
end

-- Round phases

local function runAimPhase(bunnyTable: RoundTypeBase.BunnyTable, aimPhaseDuration : number)
	local connection = BunnyNetworking.SendBunnyPowerAndRotatation.OnServerEvent:Connect(
		function(player: Player, power: number, orientation: Vector3)
			local playerData = bunnyTable[player]
			if playerData then
				playerData.SetPower = power
				playerData.SetOrientation = orientation
			end
		end
	)

	GameNetworking.TurnBegin:Fire()
	for i=aimPhaseDuration,1,-1 do
		task.wait(1)
		GameState.Value = `Revealing aims in {i}`
	end
	
	GameNetworking.TurnEnd:Fire()
	task.wait(NETWORK_BUFFER_TIME)

	connection:Disconnect()
end

local function runLaunchPhase(bunnyTable: RoundTypeBase.BunnyTable, physicsSettleTime : number)
	for plyr, playerRoundData in bunnyTable do
		local rootPart = playerRoundData.BunnyModel.PrimaryPart
		if not rootPart then
			continue
		end

		local power = playerRoundData.SetPower or 1
		local orientation = playerRoundData.SetOrientation or rootPart.CFrame.LookVector

		rootPart.Anchored = true

		local targetCFrame = CFrame.new(rootPart.Position, rootPart.Position + orientation)
		local tween = TweenService:Create(
			rootPart,
			TweenInfo.new(ROTATION_TWEEN_TIME),
			{ CFrame = targetCFrame }
		)

		tween:Play()
		tween.Completed:Once(function()
			--Spawn arrow
			
			local arrowSkin = PlayerDataService:Get(plyr,"CurrentArrowSkin")
			local aimArrow = nil
			
			if arrowSkin then
				local model = ItemData:GetKey(arrowSkin,"Model","Arrow")
				if model then
					aimArrow = model:Clone()
				else
					aimArrow = GameAssets.FallbackAimArrow:Clone()
				end
			else
				aimArrow = GameAssets.FallbackAimArrow:Clone()
			end
			
			aimArrow.Size = Vector3.new(4 + power, 0.221, 3)
			aimArrow.CFrame =(rootPart.CFrame * CFrame.fromOrientation(math.rad(90),0,math.rad(90)))+ rootPart.CFrame.LookVector*(4+(power/2))
			aimArrow.Parent = playerRoundData.BunnyModel
		
			task.wait(POST_ROTATION_DELAY)
			
			aimArrow:Destroy()

			if not rootPart then
				return
			end
			
			for _,v in SharedAssets.VFX.Jump:GetChildren() do
				local newVFX = v:Clone()
				newVFX.Parent = rootPart
				Debris:AddItem(newVFX,0.5)
			end
			
			rootPart.Anchored = false
			
			if rootPart and rootPart:IsDescendantOf(workspace) then
				rootPart:SetNetworkOwner(nil)
				
				local attach = playerRoundData.BunnyModel.PrimaryPart and playerRoundData.BunnyModel.PrimaryPart:FindFirstChildWhichIsA("Attachment")
				local alignRot = attach and attach:FindFirstChildWhichIsA("AlignOrientation")


				if alignRot then
					--alignRot.Enabled = false

					----Dumb fix
					--task.delay(physicsSettleTime-1,function()
					--	alignRot.Enabled = true
					--end)
				end

				--Away those suckers go
				local upForce = rootPart.CFrame.UpVector * (JUMP_POWER_BASE + ((MAX_JUMP_POWER-JUMP_POWER_BASE) / 10) * power)
				--rootPart:ApplyImpulse(upForce)
				local fwdForce = rootPart.CFrame.LookVector * (MIN_POWER + ((MAX_POWER-MIN_POWER) / 10) * power)

				local JUMP_DAMPENER = 1
				rootPart:ApplyImpulse((upForce + fwdForce)* JUMP_DAMPENER)	
			end
		
			
		end)

		playerRoundData.SetPower = nil
		playerRoundData.SetOrientation = nil
	end
	
	GameState.Value = "Launching..."
	
	task.wait(POST_ROTATION_DELAY)
	
	GameState.Value = "Round in progress"
	
	task.wait(physicsSettleTime)
end

local function checkForEnd(roundType: RoundTypeManager.RoundType): (boolean, string, Player?)
	if forceEndRound then
		return true, "none", nil
	end

	local result, winner = roundType:checkWinCondition()
	return result ~= "continue", result, winner
end

local function cleanupRound()
	currentBunnyTable = nil
	currentRoundType = nil
	roundActive = false
	forceEndRound = false

	roundJanitor:Cleanup()

	for _, child in workspace.Game.Map:GetChildren() do
		child:Destroy()
	end

	for _, child in workspace.Game.RoundAssets:GetChildren() do
		child:Destroy()
	end

	for _, player in game.Teams.Playing:GetPlayers() do
		player.Team = nil
		player:LoadCharacterAsync()		
	end
end

-- Public

function highlightBunny(bunnyModel : Model)
	local winAura = Instance.new("Highlight")
	winAura.FillColor = Color3.fromRGB(255, 255, 35)
	winAura.FillTransparency = 0.8
	winAura.OutlineColor = Color3.fromRGB(255, 247, 7)
	winAura.OutlineTransparency = 0

	winAura.Parent = bunnyModel

	for _,v in SharedAssets.VFX.Win:GetChildren() do
		local newVFX = v:Clone()
		newVFX.Parent = bunnyModel.PrimaryPart or bunnyModel and bunnyModel:FindFirstChildWhichIsA("BasePart")
	end
end

local function getPlayers(): {Player}
	local players = {}

	for _,plyr : Player in Players:GetPlayers() do
		if not plyr:GetAttribute("AFK") then
			table.insert(players,plyr)
		end
	end

	return players
end

function RoundService:StartGame(roundTypeName: string?): string?
	if roundActive then
		warn("[RoundService] Game already active")
		return" [RoundService] Game already active"
	end

	local players = getPlayers()
	if #players < GAMECONFIG.MIN_START_PLAYERS then
		warn("[RoundService] Not enough players")
		return "[RoundService] Not enough players"
	end

	-- Setup
	roundActive = true
	forceEndRound = false

	local roundType = RoundTypeManager:Create(roundTypeName or "Classic")
		--or RoundTypeManager:Create("Default")
	assert(roundType, "Failed to create round type")
	currentRoundType = roundType

	local aimPhaseDuration = roundType.aimPhaseDuration
	local physicsSettleTime = roundType.physicsSettleTime
	
	-- Map
	--TODO: move this elsewhere
	
	local availableMaps = roundType:getMapPool(ReplicatedStorage.SharedAssets.Maps:GetChildren())
	
	local map = availableMaps[math.random(1, #availableMaps)]:Clone()
	
	if #availableMaps >1 then
		local stringOptions = {}
		for i=1,#availableMaps do stringOptions[i] = availableMaps[i].Name end

		for _,v in Players:GetPlayers() do
			VotingNetworking.MapSel:FireClient(v,map.Name,stringOptions)
		end

		task.wait(8)
		
		local players = getPlayers()
		if #players < GAMECONFIG.MIN_START_PLAYERS then
			warn("[RoundService] Not enough players")
			return "[RoundService] Not enough players"
		end

	end

	map.Parent = workspace.Game.Map
	
	----

	local spawnPlates = {}
	for _,v in map:GetChildren() do
		if v:IsA("BasePart") and (v.Name == "SpawnPlate" or v:HasTag("SpawnPlate")) then
			--v.CustomPhysicalProperties = SPAWN_PLATE_PROPERTIES
			table.insert(spawnPlates,v)
		end
	end
	
	if #spawnPlates == 0 then
		warn("[RoundService] Error! Map had no spawn plates")
		return
	end

	-- Bunnies
	local bunnyTable = setupBunnies(players, spawnPlates)
	currentBunnyTable = bunnyTable
	
	-- Context
	local context: RoundTypeBase.RoundContext = {
		bunnies = bunnyTable,
		map = map,
		spawnPlates = spawnPlates,
		turnNumber = 0,
	}

	roundType:onRoundStart(context)
	
	for _,plyr in game.Players:GetPlayers() do
		GameNetworking.RoundBegin:FireClient(plyr)
	end

	
	task.wait(2)

	-- Game loop
	local finalResult: string = "none"
	local finalWinner: Player? | {Player} = nil

	while true do
		TurnNumber.Value +=1
		context.turnNumber += 1
		print(`[RoundService] Turn {context.turnNumber}`)

		roundType:onPreAim()
		runAimPhase(bunnyTable, aimPhaseDuration)

		local shouldEnd, result, winner = checkForEnd(roundType)
		if shouldEnd then
			finalResult, finalWinner = result, winner
			break
		end

		roundType:onPreLaunch()
		
		runLaunchPhase(bunnyTable, physicsSettleTime)
		roundType:onPostLaunch()

		local shouldEnd, result, winner = checkForEnd(roundType)
		if shouldEnd then
			finalResult, finalWinner = result, winner
			break
		end

		roundType:onTurnEnd()
	end

	-- End

	if finalResult == "winners" and typeof(finalWinner)=="table" then
		--No gamestate announcement
		for _,winnerPlayer in finalWinner do
			ServerEvents.Win:Fire(winnerPlayer)
			
			local bunnyModel =  bunnyTable[winnerPlayer] and bunnyTable[winnerPlayer]["BunnyModel"]
			
			if bunnyModel then
				highlightBunny(bunnyModel)
			end
		end
	elseif finalResult == "winner" and typeof(finalWinner)=="Instance" then
		ServerEvents.Win:Fire(finalWinner)
		
		GameState.Value = `{finalWinner.Name} wins!`
		
		local bunnyModel =  bunnyTable[finalWinner] and bunnyTable[finalWinner]["BunnyModel"]
		
		if bunnyModel then
			highlightBunny(bunnyModel)
		end
		
	elseif finalResult == "draw" then
		GameState.Value = "Draw!"
	else
		GameState.Value = "No winners..."
	end

	
	
	
	roundType:onRoundEnd()
	
	for _,plyr in game.Players:GetPlayers() do
		GameNetworking.RoundEnd:FireClient(plyr)
	end
	
	task.wait(4)
	
	TurnNumber.Value = 0
	cleanupRound()

	print("[RoundService] Game ended")
end

function RoundService:ForceEnd()
	if roundActive then
		forceEndRound = true
	end
end

function RoundService:IsRoundOn(): boolean
	return roundActive
end

function RoundService.Start()
	Players.PlayerRemoving:Connect(handlePlayerRemoving)
	RoundTypeManager:Init()
end

return RoundService