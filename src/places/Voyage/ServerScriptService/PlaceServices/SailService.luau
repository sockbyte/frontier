--!strict
--[[
	Moves ships along their course (see Course) and rocks them on the waves.

	Constraints pull them there, rather than their CFrame being set, so that they have a real
	velocity. Whoever's on deck keeps it when they jump. It's softened, which gives them their
	weight and is much smoother for clients: with RigidityEnabled they'd have no velocity.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Course = require(ReplicatedStorage:WaitForChild("Course"))
local Waves = require(ReplicatedStorage:WaitForChild("Waves"))

-- Where the hull feels the water, as parts of the size of the deck
local ACROSS = { -0.3, 0, 0.3 }
local ALONG = { -0.4, -0.2, 0, 0.2, 0.4 }
local PULL = 20 -- How closely ships follow the course, up to 200
local TURN = 10 -- And the waves

type Sail = { Deck: BasePart, Dock: CFrame, Position: AlignPosition, Rotation: AlignOrientation }

local SailService = {}

local sails: { [Model]: Sail } = {}

-- Where a ship should be now: flat on the water, as far as its size allows.
local function getGoal(ship: Model, sail: Sail): CFrame
	local size, dock = sail.Deck.Size, sail.Dock
	local middle = sail.Deck.Position + Course.GetDrift(ship)
	local xs: { number }, zs: { number } = {}, {}
	for _, across in ACROSS do
		for _, along in ALONG do
			local point = middle + dock:VectorToWorldSpace(Vector3.new(across * size.X, 0, along * size.Z))
			table.insert(xs, point.X)
			table.insert(zs, point.Z)
		end
	end

	local swell, chop = Waves.GetHeights(Waves.GetPhases(xs, zs), Waves.GetState(ship))
	local rise, roll, rollSize, pitch, pitchSize = 0, 0, 0, 0, 0
	for i in xs do
		local height = swell[i] + chop[i]
		local x, z = ACROSS[(i - 1) // #ALONG + 1] * size.X, ALONG[(i - 1) % #ALONG + 1] * size.Z
		rise += height / #xs
		roll += x * height
		rollSize += x * x
		pitch += z * height
		pitchSize += z * z
	end
	return dock
		* CFrame.new(0, rise, Course.GetDistance(ship))
		* CFrame.Angles(-math.atan(pitch / pitchSize), 0, math.atan(roll / rollSize))
end

-- Sets a ship afloat for as long as it exists. It needs the attributes that Course and Waves use.
function SailService:Launch(ship: Model): ()
	local deck = ship.PrimaryPart :: BasePart

	local attachment = Instance.new("Attachment")
	attachment.Parent = deck

	local position = Instance.new("AlignPosition")
	position.Mode = Enum.PositionAlignmentMode.OneAttachment
	position.Attachment0 = attachment
	position.MaxForce = math.huge
	position.Responsiveness = PULL
	position.Position = deck.Position
	position.Parent = attachment

	local rotation = Instance.new("AlignOrientation")
	rotation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	rotation.Attachment0 = attachment
	rotation.MaxTorque = math.huge
	rotation.Responsiveness = TURN
	rotation.CFrame = deck.CFrame.Rotation
	rotation.Parent = attachment

	sails[ship] = {
		Deck = deck,
		Dock = ship:GetAttribute("Dock") :: CFrame,
		Position = position,
		Rotation = rotation,
	}
	deck.Anchored = false
end

function SailService:Start(): ()
	RunService.PreSimulation:Connect(function()
		for ship, sail in sails do
			if not ship:IsDescendantOf(workspace) then
				sails[ship] = nil
				continue
			end

			-- Building resets the owner, and a player getting the ship could steer it
			if sail.Deck:GetNetworkOwnershipAuto() then
				sail.Deck:SetNetworkOwner(nil)
			end
			local goal = getGoal(ship, sail)
			sail.Position.Position = goal.Position
			sail.Rotation.CFrame = goal.Rotation
		end
	end)
end

return SailService
