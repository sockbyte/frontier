--!strict
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))

local SharedAssets = ReplicatedStorage.SharedAssets

local Cactus = Component.new({
	Tag        = "Cactus",
	Extensions = {  },
})

local tagged : {[Instance]:boolean} = {}

function Cactus.Construct(self)
	
	local Cactus = self.Instance :: Model
	
	local elasticity = 0.95
	
	local base = Cactus:FindFirstChild("Base") :: MeshPart
	base.CanCollide = true
	
	local spikes = Cactus:FindFirstChild("Spikes"):: MeshPart
	spikes.CanCollide = false
	
	base.CustomPhysicalProperties = PhysicalProperties.new(0.7,0.3,elasticity,0,100)
end


return Cactus
