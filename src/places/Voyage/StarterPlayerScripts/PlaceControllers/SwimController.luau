--!strict
--[[
	Keeps us afloat: we bob on the waves, move about slower than on land, and climb out with a jump
	at anything that isn't too high, like a ship's side or a shore. While knocked we only float.

	It takes over from the Humanoid, as Roblox's own swimming needs terrain water. The animations are
	the swimming ones that every avatar comes with, so others see them too.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ships = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Ships"))
local Course = require(ReplicatedStorage:WaitForChild("Course"))
local Swim = require(ReplicatedStorage:WaitForChild("Swim"))

local PACE = 0.65 -- Of how fast we walk
local FORCE = 40000 -- For each stud of an avatar's height
local PULL = 5 -- How closely we follow the waves
local RISE = 9 -- How fast we come up at most
local DRAG = 900 -- How quickly water stops a fall, in studs/s²
local START = 45 -- How quickly we get going and stop
local TURN = 9
local FADE = 0.25

local CLIMB_REACH = 11 -- How high above us an edge can be, and how far ahead
local CLIMB_AHEAD = 6
local CLIMB_ONTO = 2 -- How far in we go
local CLIMB_SPEED = 20
local CLIMB_TIME = 1.5 -- At most, in case something's in the way
local CLIMB_ROOM = 5 -- Over where we get out

type Climb = { Part: BasePart, Place: Vector3, Top: number, Until: number } -- Both are from the part, which can move
type Body = {
	Character: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Move: LinearVelocity,
	Turn: AlignOrientation,
	Tracks: { [string]: AnimationTrack },
	Playing: AnimationTrack?,
	Climb: Climb?,
	Goal: number, -- In the last step
	WasJumping: boolean,
}

local SwimController = {}

local player = Players.LocalPlayer
local body: Body? = nil -- Only while we're in the water

-- The ones the avatar has for its Animate script.
local function loadTracks(character: Model, humanoid: Humanoid): { [string]: AnimationTrack }
	local tracks: { [string]: AnimationTrack } = {}
	local animate, animator = character:FindFirstChild("Animate"), humanoid:FindFirstChildOfClass("Animator")
	for _, name in if animate and animator then { "swim", "swimidle", "climb" } else {} do
		local animation = (animate :: Instance):FindFirstChild(name)
		animation = animation and animation:FindFirstChildOfClass("Animation")
		if animation then
			local track = (animator :: Animator):LoadAnimation(animation :: Animation)
			track.Priority = Enum.AnimationPriority.Movement
			track.Looped = true
			tracks[name] = track
		end
	end
	return tracks
end

local function play(current: Body, name: string, speed: number): ()
	local track = current.Tracks[name]
	if track ~= current.Playing then
		if current.Playing then
			current.Playing:Stop(FADE)
		end
		current.Playing = track
		if track then
			track:Play(FADE)
		end
	end
	if track then
		track:AdjustSpeed(speed)
	end
end

local function enter(character: Model, humanoid: Humanoid, root: BasePart): Body
	local attachment = root:FindFirstChild("RootAttachment") :: Attachment
	local move = Instance.new("LinearVelocity")
	move.Name = "Swim"
	move.Attachment0 = attachment
	move.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	move.VectorVelocity = root.AssemblyLinearVelocity
	move.Parent = root

	local turn = Instance.new("AlignOrientation")
	turn.Name = "SwimTurn"
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = attachment
	turn.MaxTorque = math.huge
	turn.Responsiveness = TURN
	turn.CFrame = CFrame.lookAlong(Vector3.zero, root.CFrame.LookVector * Vector3.new(1, 0, 1))
	turn.Parent = root

	return {
		Character = character,
		Humanoid = humanoid,
		Root = root,
		Move = move,
		Turn = turn,
		Tracks = loadTracks(character, humanoid),
		Playing = nil,
		Climb = nil,
		Goal = root.Position.Y,
		WasJumping = true, -- So that holding it while falling in doesn't get us out right away
	}
end

local function leave(current: Body): ()
	current.Move:Destroy()
	current.Turn:Destroy()
	for _, track in current.Tracks do
		track:Stop(FADE)
		track:Destroy()
	end
	current.Humanoid.EvaluateStateMachine = not player:GetAttribute("Knocked") -- See KnockController
	body = nil
end

local function cast(character: Model, from: Vector3, direction: Vector3): RaycastResult?
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	return workspace:Raycast(from, direction, params)
end

-- The closest place ahead where we could stand, past a railing if there is one.
local function findClimb(current: Body, ahead: Vector3): Climb?
	local root, last = current.Root, CLIMB_AHEAD
	local top, found: Climb? = -math.huge, nil
	for step = -3, CLIMB_AHEAD * 2 do -- From behind us, as sides can lean out over the water
		local distance = step / 2
		if distance > last then
			break
		end
		local from = root.Position + ahead * distance + Vector3.yAxis * CLIMB_REACH
		local hit = cast(current.Character, from, Vector3.yAxis * -CLIMB_REACH)
		if hit then
			top = math.max(top, hit.Position.Y)
			local isRoom = not cast(current.Character, hit.Position + hit.Normal * 0.1, Vector3.yAxis * CLIMB_ROOM)
			if distance > 0 and hit.Normal.Y > 0.6 and isRoom then
				local part = hit.Instance :: BasePart
				last = if found then last else math.min(distance + CLIMB_ONTO, last)
				found = {
					Part = part,
					Place = part.CFrame:PointToObjectSpace(hit.Position),
					Top = top - hit.Position.Y,
					Until = os.clock() + CLIMB_TIME,
				}
			end
		end
	end
	return found
end

-- Up beside it first, and then over it. Returns how fast to go, or nil once we're there.
local function getClimb(current: Body, climb: Climb): Vector3?
	local root = current.Root
	local place = climb.Part.CFrame:PointToWorldSpace(climb.Place)
	local over = place.Y + climb.Top + current.Humanoid.HipHeight + root.Size.Y / 2
	local across = (place - root.Position) * Vector3.new(1, 0, 1)
	if not climb.Part.Parent or os.clock() > climb.Until or across.Magnitude < 0.5 then
		return nil
	end
	local isUp = root.Position.Y > over
	local velocity = climb.Part:GetVelocityAtPosition(place)
	return velocity + (if isUp then across.Unit * CLIMB_SPEED else Vector3.yAxis * CLIMB_SPEED)
end

local function canStand(current: Body): boolean
	local reach = current.Humanoid.HipHeight + current.Root.Size.Y / 2 + 0.1
	return cast(current.Character, current.Root.Position, Vector3.yAxis * -reach) ~= nil
end

-- Where to look: ahead, or with the camera in first person and with the mouse locked.
local function getLook(direction: Vector3): Vector3?
	local rotation = (UserSettings() :: any):GetService("UserGameSettings").RotationType
	if rotation == Enum.RotationType.CameraRelative then
		return workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	return if direction.Magnitude > 0.1 then direction else nil
end

local function approach(from: Vector3, to: Vector3, most: number): Vector3
	local offset = to - from
	return if offset.Magnitude > most then from + offset.Unit * most else to
end

local function swim(current: Body, ship: Model, step: number): ()
	local humanoid, root, move = current.Humanoid, current.Root, current.Move
	local isKnocked = player:GetAttribute("Knocked") ~= nil
	humanoid.EvaluateStateMachine = false
	current.Turn.Enabled = not isKnocked

	local goal = Swim.GetGoal(ship, root)
	local rise = (goal - current.Goal) / step + (goal - root.Position.Y) * PULL
	current.Goal = goal
	local velocity, force = move.VectorVelocity, FORCE * root.Size.Y
	local up = velocity.Y + math.clamp(math.clamp(rise, -RISE, RISE) - velocity.Y, -DRAG * step, DRAG * step)
	if isKnocked then -- KnockController does the rest
		current.Climb = nil
		move.MaxAxesForce = Vector3.yAxis * force
		move.VectorVelocity = Vector3.yAxis * up
		play(current, "", 1)
		return
	end

	local direction = humanoid.MoveDirection
	local look = getLook(direction)
	if look and look.Magnitude > 0.01 then
		current.Turn.CFrame = CFrame.lookAlong(Vector3.zero, look)
	end

	local isJumping = humanoid.Jump
	if isJumping and not current.WasJumping and not current.Climb then
		current.Climb = findClimb(current, if direction.Magnitude > 0.1 then direction.Unit else root.CFrame.LookVector)
	end
	current.WasJumping = isJumping

	local climb = current.Climb
	local climbing = climb and getClimb(current, climb)
	if climbing then
		local isRising = climbing.Y > CLIMB_SPEED / 2
		move.MaxAxesForce = Vector3.new(if isRising then 0 else force, force, if isRising then 0 else force) -- The side it goes up along pushes us out
		move.VectorVelocity = climbing
		play(current, "climb", 1.6)
		return
	end
	current.Climb = nil

	local flow = Course.GetFlow(ship)
	local speed = humanoid.WalkSpeed * PACE
	local across = approach(velocity * Vector3.new(1, 0, 1), flow + direction * speed, START * step)
	move.MaxAxesForce = Vector3.one * force
	move.VectorVelocity = across + Vector3.yAxis * up
	if direction.Magnitude > 0.1 then
		play(current, "swim", 1.1)
	else
		play(current, "swimidle", 1)
	end
end

local function update(step: number): ()
	local character, ship = player.Character, Ships.Get(Ships.GetCaptainId(player))
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character.PrimaryPart
	if body and (body.Character ~= character or not root) then
		leave(body)
	end
	if not character or not humanoid or not root or not ship or not ship:GetAttribute("Sea") then
		return
	end

	local isIn = humanoid.Health > 0 and Swim.IsIn(ship, root, body ~= nil)
	if body and body.Climb then
		isIn = isIn or humanoid.Health > 0 and getClimb(body, body.Climb) ~= nil
	elseif isIn and body and canStand(body) then
		isIn = Swim.IsIn(ship, root, false) -- They can walk from here
	end
	if isIn and not body then
		body = enter(character, humanoid, root)
	elseif body and not isIn then
		leave(body)
	end
	if body then
		swim(body, ship, step)
	end
end

function SwimController:Start(): ()
	RunService.PreSimulation:Connect(update)
end

return SwimController
