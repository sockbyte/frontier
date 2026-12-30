--!strict
-- Gives everyone the basic tools, until there's a gear system.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local PartModels = require(Modules:WaitForChild("PartModels"))
local ToolDefs = require(Modules:WaitForChild("ToolDefs"))
local Util = require(Modules:WaitForChild("Util"))
local ResourceService = require(script.Parent:WaitForChild("ResourceService"))

local STARTING_TOOLS = { "Axe", "Pickaxe" }
local SWING_DELAY = 0.2 -- Until the blade lands
local REACH = 4

local ToolService = {}

local function getResource(part: BasePart): Model?
	local model = part:FindFirstAncestorWhichIsA("Model")
	while model and not model:HasTag("Resource") do
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return model
end

local function swing(player: Player, tool: Tool): ()
	local character = player.Character
	if not character or tool.Parent ~= character then
		return
	end

	local pivot = character:GetPivot()
	for _, part in workspace:GetPartBoundsInRadius((pivot * CFrame.new(0, 0, -REACH / 2)).Position, REACH) do
		local resource = getResource(part)
		if resource then
			ResourceService:Hit(player, resource, tool.Name, pivot.Position)
			return
		end
	end
end

local function createTool(player: Player, name: string): Tool
	local def = ToolDefs[name]
	local tool = PartModels.CreateTool(name)
	tool.Grip = CFrame.new(0, -1, 0)

	local lastSwing = 0
	tool.Activated:Connect(function()
		if os.clock() - lastSwing < def.Cooldown then
			return
		end
		lastSwing = os.clock()

		-- The default Animate script plays its slash for this
		local animation = Instance.new("StringValue")
		animation.Name = "toolanim"
		animation.Value = "Slash"
		animation.Parent = tool
		task.delay(SWING_DELAY, swing, player, tool)
	end)
	return tool
end

function ToolService:Init(): ()
	Util.onCharacter(function(player: Player)
		local backpack = player:WaitForChild("Backpack")
		for _, name in STARTING_TOOLS do
			createTool(player, name).Parent = backpack
		end
	end)
end

return ToolService
