--!strict
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))

local SharedAssets = ReplicatedStorage.SharedAssets

local SlidingPlate = Component.new({
	Tag        = "SlidingPlate",
	Extensions = {  },
})

local tagged : {[Instance]:boolean} = {}

function SlidingPlate.Construct(self)
	
	local SlidingPlate = self.Instance :: BasePart
	
	local friction = 0.175
	
	SlidingPlate.CustomPhysicalProperties = PhysicalProperties.new(0.7,friction,0,100,2)
end


return SlidingPlate
