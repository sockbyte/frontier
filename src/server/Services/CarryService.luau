--!strict
-- What players hold in their hands. It isn't saved until it's on the ship.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Carry = require(Modules:WaitForChild("Carry"))
local PartModels = require(Modules:WaitForChild("PartModels"))
local Util = require(Modules:WaitForChild("Util"))

local CarryService = {}

-- Raises a hand to hold something.
local function reach(character: Model, side: string, target: Attachment): ()
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hand, arm = character:FindFirstChild(side .. "Hand"), character:FindFirstChild(side .. "UpperArm")
	if not humanoid or not hand or not arm then
		return
	end

	local control = Instance.new("IKControl")
	control.Type = Enum.IKControlType.Position
	control.ChainRoot = arm
	control.EndEffector = hand
	control.Target = target
	control.Parent = humanoid
	target.Destroying:Once(function()
		control:Destroy()
	end)
end

-- Stacks the items in front of the character.
local function show(character: Model, name: string, count: number): ()
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local held = Instance.new("Model")
	held.Name = "Carried"
	local size = PartModels.Create(name):GetExtentsSize()
	local front = root.CFrame * CFrame.new(0, -1, -1 - size.Z / 2)
	for i = 1, count do
		local model = PartModels.Create(name)
		Util.attach(root, model, front * CFrame.new(0, (i - 1) * size.Y, 0))
		for _, block in model:GetChildren() :: { any } do
			block.CanCollide = false
			block.CanQuery = false
			block.CanTouch = false
		end
		model.Parent = held
	end
	held.Parent = character

	local reachX = math.min(size.X / 2, 1.2)
	for side, x in { Left = -reachX, Right = reachX } :: { [string]: number } do
		local target = Instance.new("Attachment")
		target.Parent = held:FindFirstChildWhichIsA("BasePart", true)
		target.WorldPosition = (front * CFrame.new(x, 0, 0)).Position
		reach(character, side, target)
	end
end

local function setHeld(player: Player, name: string?, count: number): ()
	player:SetAttribute("Carrying", name)
	player:SetAttribute("CarryCount", count)

	local character = player.Character
	local old = character and character:FindFirstChild("Carried")
	if old then
		old:Destroy()
	end
	if character and name then
		show(character, name, count)
	end
end

-- Returns false if their hands are full.
function CarryService:Add(player: Player, name: string): boolean
	if not Carry.HasRoom(player, name) then
		return false
	end

	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:UnequipTools()
	end
	local _, count = Carry.Get(player)
	setHeld(player, name, count + 1)
	return true
end

-- Empties a player's hands and returns what they held.
function CarryService:Take(player: Player): (string?, number)
	local name, count = Carry.Get(player)
	if name then
		setHeld(player, nil, 0)
	end
	return name, count
end

return CarryService
