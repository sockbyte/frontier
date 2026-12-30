--!strict
--[[
	Everything players gather from an island. Any model works, as long as it has
	the tag "Resource" and a "Type" attribute from ResourceDefs.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local ResourceDefs = require(Modules:WaitForChild("ResourceDefs"))
local ToolDefs = require(Modules:WaitForChild("ToolDefs"))
local Util = require(Modules:WaitForChild("Util"))
local ResourceNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("ResourceNetworking"))
local Services = ServerScriptService:WaitForChild("Services")
local ItemService = require(Services:WaitForChild("ItemService"))
local VoyageService = require(Services:WaitForChild("VoyageService"))

local FALL_TIME = 1 -- Matches ResourceController
local DROP_SPACING = 5
local FLAT = Vector3.new(1, 0, 1)

local ResourceService = {}

-- Lists every item it drops, one by one.
local function getDrops(resource: Instance): { string }
	local drops = {}
	for name, count in ResourceDefs[resource:GetAttribute("Type") :: string].Drops do
		for _ = 1, count do
			table.insert(drops, name)
		end
	end
	return drops
end

-- Lays the drops out along where it fell, or scatters them around it.
local function spawnDrops(resource: Model, direction: Vector3, falls: boolean?): ()
	local bounds, size = resource:GetBoundingBox()
	local base = bounds.Position - Vector3.yAxis * (size.Y / 2 - 2)
	local facing = CFrame.lookAlong(base, direction)
	local drops = getDrops(resource)
	for i, name in drops do
		local offset = if falls
			then CFrame.new(0, 0, -i * DROP_SPACING)
			else CFrame.Angles(0, i / #drops * math.pi * 2, 0) * CFrame.new(0, 0, -2)
		ItemService:Spawn(name, facing * offset * CFrame.Angles(0, math.pi / 2, 0))
	end
end

-- Uses a player's tool on a resource, from where they're standing.
function ResourceService:Hit(player: Player, resource: Model, toolName: string, from: Vector3): ()
	local def, tool = ResourceDefs[resource:GetAttribute("Type") :: string], ToolDefs[toolName]
	if not def or not tool or def.Tool ~= tool.Kind then
		return
	end

	local health = (resource:GetAttribute("Health") or def.Health or 1) :: number - tool.Damage
	resource:SetAttribute("Health", health)

	local direction = CFrame.lookAt(from * FLAT, resource:GetBoundingBox().Position * FLAT).LookVector
	ResourceNetworking.Hit:FireAllClients(resource, direction, health <= 0)
	if health <= 0 then
		resource:RemoveTag("Resource") -- So it can't be hit again
		VoyageService:AddEssence(player, def.Essence)
		task.delay(if def.Falls then FALL_TIME else 0, function()
			spawnDrops(resource, direction, def.Falls)
			resource:Destroy()
		end)
	end
end

-- Resources that don't need a tool get a prompt, and go straight to the player.
local function onResourceAdded(instance: Instance): ()
	local resource = instance :: Model
	local def = ResourceDefs[resource:GetAttribute("Type") :: string]
	if not def then
		warn(`[Resource] {resource:GetFullName()} has an unknown Type`)
		return
	end
	if def.Tool then
		return
	end

	local drops = getDrops(resource)
	local block = resource:FindFirstChildWhichIsA("BasePart", true) :: BasePart
	Util.createItemPrompt(block, drops[1]).Triggered:Connect(function(player: Player)
		if not resource.Parent or not ItemService:Give(player, drops[1]) then
			return
		end
		for i = 2, #drops do
			if not ItemService:Give(player, drops[i]) then
				ItemService:Spawn(drops[i], block.CFrame)
			end
		end
		resource:Destroy()
		VoyageService:AddEssence(player, def.Essence)
	end)
end

function ResourceService:Start(): ()
	CollectionService:GetInstanceAddedSignal("Resource"):Connect(onResourceAdded)
	for _, resource in CollectionService:GetTagged("Resource") do
		onResourceAdded(resource)
	end
end

return ResourceService
