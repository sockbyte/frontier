local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Promise = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Promise"))
local Signal = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Signal"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))
local Util = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Util"))
local ConfigurableComponent = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("ConfigurableComponent"))
local Net = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Net"))
local t = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("t"))

local player = Players.LocalPlayer

local HealthComponent = ConfigurableComponent.new({
	Tag = "HealthComponent",
	Extensions = {},
})

local componentTypes = require(script.HealthComponentTypes)

type damageTypeKeys = componentTypes.damageTypeKeys

type damageTypes = componentTypes.damageTypeKeys

type Limb = componentTypes.Limb

type HealthSchematic = componentTypes.HealthSchematic

type HealthData = componentTypes.HealthData

type HealthComponent = componentTypes.HealthComponent

function HealthComponent:Construct()
	local cfg = HealthComponent.getConfig(self.Instance)
	local schematicFolder = ReplicatedStorage.SharedData.HealthSchematic

	assert(typeof(cfg and cfg["Schematic"]) == "string", "Must provide schematic to health component")

	local healthSchematic = schematicFolder:FindFirstChild(cfg["Schematic"], true)

	if healthSchematic then
		local schematic: HealthSchematic = Util.deepcopy(require(healthSchematic))
		local totalHealth = 0

		for _, limb in schematic["Limbs"] do
			totalHealth += limb["totalHP"]
			limb["hp"] = limb["totalHP"]
			limb["dmgTypes"] = {
				brute = 0,
				burn = 0,
				tox = 0,
				oxy = 0,
			}
		end

		self.Data = {}

		self.Data.Alive = true
		self.Data.TotalHP = totalHealth
		self.Data.HP = totalHealth
		self.Data.Limbs = schematic["Limbs"]
		self.Data.DysfunctionalOrgans = {}

		self.Chems = {}

		self.OrganDestroyed = Signal.new()
		self.OrganFixed = Signal.new()
		self.LimbDestroyed = Signal.new()
		self.LimbHPChanged = Signal.new()
		self.Died = Signal.new()

		self.UpdateCallback = nil

		self.Janitor = Janitor.new()

		self.Janitor:Add(self.OrganDestroyed, "Destroy")
		self.Janitor:Add(self.OrganFixed, "Destroy")
		self.Janitor:Add(self.LimbDestroyed, "Destroy")
		self.Janitor:Add(self.LimbHPChanged, "Destroy")
		self.Janitor:Add(self.Died, "Destroy")
	else
		error("No schematic with name: " .. tostring(cfg["Schematic"]))
	end
end

function HealthComponent:Start() end

function HealthComponent:UpdateStatsCallback(callback: ((HealthData) -> ())?)
	if callback then
		self.UpdateCallback = callback
	end

	if typeof(self.UpdateCallback) == "function" then
		self.UpdateCallback(self.Data)
	end
end

function HealthComponent:OnDeath()
	self.Data.Alive = false

	self:UpdateStatsCallback()

	self.Died:Fire()

	CollectionService:RemoveTag(self.Instance, "HealthComponent")
end

function HealthComponent:Stop()
	if self.Janitor then
		self.Janitor:Destroy()
	end
end

function HealthComponent:_chooseRandomVitalLimbName(): string?
	local candidates = {}
	for name, limb in pairs(self.Data.Limbs) do
		if limb.vital then
			table.insert(candidates, name)
		end
	end
	if #candidates == 0 then
		for name, _ in pairs(self.Data.Limbs) do
			table.insert(candidates, name)
		end
	end
	if #candidates == 0 then
		return nil
	end
	return candidates[math.random(1, #candidates)]
end

function HealthComponent:_findLimbWithRelevantDamage(dmgType: damageTypeKeys?): string?
	local bestName, bestValue = nil, 0
	for name, limb in pairs(self.Data.Limbs) do
		local dmgSum = 0
		if dmgType then
			dmgSum = (limb.dmgTypes and limb.dmgTypes[dmgType]) or 0
		else
			local dt = limb.dmgTypes or {}
			dmgSum = (dt.brute or 0) + (dt.burn or 0) + (dt.tox or 0) + (dt.oxy or 0)
		end
		if dmgSum > bestValue then
			bestValue = dmgSum
			bestName = name
		end
	end
	if bestValue > 0 then
		return bestName
	end
	return nil
end

function HealthComponent:HasLimb(limbName: string): boolean
	return self.Data.Limbs[limbName] ~= nil
end

function HealthComponent:DestroyOrgan(limb: string, organName: string)
	local limbData = self.Data.Limbs[limb]

	if limbData and limbData.organs and limbData.organs[organName] then
		if not table.find(self.Data.DysfunctionalOrgans, organName) then
			table.insert(self.Data.DysfunctionalOrgans, organName)

			self.OrganDestroyed:Fire(organName)
		end
	end
end

function HealthComponent:FixOrgan(organName: string)
	local foundOrgan = table.find(self.Data.DysfunctionalOrgans, organName)

	if foundOrgan then
		table.remove(self.Data.DysfunctionalOrgans, foundOrgan)
		self.OrganFixed:Fire(organName)
	else
		warn("Could not find organ to fix, " .. tostring(debug.traceback()))
	end
end

function HealthComponent:TakeDamage(limbName: string?, amount: number, dmgType: damageTypeKeys?): number?
	assert(amount >= 0, "TakeDamage amount should be non-negative")
	if self.Data.HP <= 0 or amount <= 0 then
		return
	end

	local targetName = limbName or self:_chooseRandomVitalLimbName()
	if not targetName then
		return nil
	end

	local limbData: Limb = self.Data.Limbs[targetName]
	if not limbData or not limbData.hp then
		error("Invalid limb: " .. tostring(targetName))
	end

	local dt = dmgType or "brute"
	local oldLimbHP = limbData.hp

	limbData.hp = limbData.hp - amount
	limbData.dmgTypes[dt] = (limbData.dmgTypes[dt] or 0) + amount

	-- track the change for events (actualChange will be negative)
	local actualChange = limbData.hp - oldLimbHP

	if oldLimbHP > 0 and limbData.hp <= 0 then
		--this limb just "broke" or was destroyed
		self.LimbDestroyed:Fire(targetName)

		if limbData.vital then
			self:OnDeath()
		end
	end

	if actualChange ~= 0 then
		self.LimbHPChanged:Fire(targetName, limbData.hp, actualChange)
	end

	self.Data.HP = math.clamp(self.Data.HP + actualChange, 0, self.Data.TotalHP)
	print(self.Data)
	if self.Data.HP <= 0 then
		self:OnDeath()
	end

	self:UpdateStatsCallback()
	return limbData.hp
end

function HealthComponent:HealDamage(limbName: string?, amount: number, dmgType: damageTypeKeys?): number?
	assert(amount >= 0, "HealDamage amount should be non-negative")

	if self.Data.HP <= 0 then
		return
	end

	local targetName = limbName
	if not targetName then
		targetName = self:_findLimbWithRelevantDamage(dmgType)
		if not targetName then
			return nil
		end
	end

	local limbData: Limb = self.Data.Limbs[targetName]
	if not limbData or not limbData.hp then
		error("Invalid limb: " .. tostring(targetName))
	end

	local healType = dmgType
	if not healType then
		local dt = limbData.dmgTypes or {}
		local bestType, bestVal = nil, 0
		for k, v in pairs(dt) do
			if v > bestVal then
				bestVal = v
				bestType = k
			end
		end
		if not bestType or bestVal <= 0 then
			return nil
		end
		healType = bestType
	end

	local pool = (limbData.dmgTypes and limbData.dmgTypes[healType]) or 0
	if pool <= 0 then
		return nil
	end

	local missingHP = limbData.totalHP - limbData.hp
	if missingHP <= 0 then
		return nil
	end

	local healByPool = math.min(amount, pool)
	local healActual = math.min(healByPool, missingHP)
	if healActual <= 0 then
		return nil
	end

	limbData.dmgTypes[healType] = math.clamp(pool - healActual, 0, math.huge)
	local oldHP = limbData.hp
	limbData.hp = math.clamp(limbData.hp + healActual, 0, limbData.totalHP)

	local actualChange = limbData.hp - oldHP

	if limbData.hp == 0 then
		self.LimbDestroyed:Fire(targetName)
		if limbData.vital then
			self:OnDeath()
			return nil
		end
	elseif actualChange ~= 0 then
		self.LimbHPChanged:Fire(targetName, limbData.hp, actualChange)
	end

	self.Data.HP = math.clamp(self.Data.HP + actualChange, 0, self.Data.TotalHP)

	if self.Data.HP == 0 then
		self:OnDeath()
	end

	self:UpdateStatsCallback()

	return limbData.hp
end

return HealthComponent
