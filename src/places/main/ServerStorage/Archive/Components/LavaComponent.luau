--!strict
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Component"))

local SharedAssets = ReplicatedStorage.SharedAssets

local LavaComponent = Component.new({
	Tag        = "Lava",
	Extensions = {  },
})

local tagged : {[Instance]:boolean} = {}

local function randomFloat(min : number, max : number): number
	return min + math.random() * (max - min)
end

function LavaComponent.Construct(self)
	
	local LavaInstance = self.Instance :: BasePart
	
	LavaInstance.Touched:Connect(function(instance : Instance)
		if instance.Parent and not tagged[instance.Parent] and instance.Parent:IsA("Model") and instance.Parent:FindFirstChildWhichIsA("Humanoid") and instance.Parent.PrimaryPart then
			
			local instParent = instance.Parent
			
			tagged[instParent]= true
			local root = instance.Parent.PrimaryPart::BasePart
			CollectionService:AddTag(root,"PlayerTaggedForDestruction")
			
			local attach = root:FindFirstChild("Attachment")
			if attach then
				attach:Destroy()
			end
			
			--root:ApplyImpulse(root.CFrame.UpVector * 800)
			local impulse = Vector3.new(
				randomFloat(-50, 50),
				randomFloat(-50, 50),
				randomFloat(-50, 50)
			)

			root:ApplyAngularImpulse(impulse)
			
			local vfxAttach = SharedAssets.VFX.Splash.Attachment:Clone()
			vfxAttach.Parent = root
			
			task.wait(2)
			tagged[instParent]= nil
			instance.Parent:Destroy()
		end
	end)
end


return LavaComponent
