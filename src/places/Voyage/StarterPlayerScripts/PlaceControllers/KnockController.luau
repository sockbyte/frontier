--!strict
-- While we're knocked: the time left, the ways out, and dragging ourselves along.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Ships = require(Modules:WaitForChild("Ships"))
local UI = require(Modules:WaitForChild("UI"))
local KnockNetworking = require(ReplicatedStorage:WaitForChild("Network"):WaitForChild("KnockNetworking"))
local Course = require(ReplicatedStorage:WaitForChild("Course"))

local CRAWL_SPEED = 3
local CRAWL_FORCE = 9000
local FALL_SPEED = 8

type Use = (any) -> any -- Fusion's own type trips up the checker

local KnockController = {}

local player = Players.LocalPlayer
local scope = Fusion.scoped(Fusion)
local timeLeft = scope:Value(nil :: number?) -- nil while we're up
local canSelfRevive = scope:Value(false)

-- Pulls the body the way we're trying to walk.
local function createCrawl(root: BasePart): LinearVelocity
	local crawl = Instance.new("LinearVelocity")
	crawl.Attachment0 = root:FindFirstChild("RootAttachment") :: Attachment
	crawl.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	crawl.PrimaryTangentAxis = Vector3.xAxis
	crawl.SecondaryTangentAxis = Vector3.zAxis
	crawl.MaxForce = CRAWL_FORCE
	crawl.Enabled = false
	crawl.Parent = root
	return crawl
end

-- Of the ship we're lying on, or the sea.
local function getDeckVelocity(): Vector3
	local own = Ships.Get(Ships.GetCaptainId(player))
	if own and player:GetAttribute("Swimming") then
		return Course.GetFlow(own)
	end
	local captainId = Ships.GetAboard(player)
	local ship = captainId and Ships.Get(captainId)
	return if ship and ship.PrimaryPart then ship.PrimaryPart.AssemblyLinearVelocity else Vector3.zero
end

local function onKnocked(dyingAt: number): ()
	UI.Menu:set(nil)
	ProximityPromptService.Enabled = false

	local character = player.Character :: Model
	local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = character.PrimaryPart :: BasePart
	local crawl = createCrawl(root)
	humanoid.EvaluateStateMachine = false -- It would move us along with ships on top of the crawl
	root.AssemblyAngularVelocity = -root.CFrame.RightVector * FALL_SPEED -- Or they'd slump down sitting
	while player:GetAttribute("Knocked") == dyingAt do
		timeLeft:set(math.max(0, math.ceil(dyingAt - workspace:GetServerTimeNow())))
		local direction, deck = humanoid.MoveDirection, getDeckVelocity()
		crawl.Enabled = direction.Magnitude > 0 or deck.Magnitude > 0 -- Or we'd slide around on it
		crawl.PlaneVelocity = Vector2.new(direction.X, direction.Z) * CRAWL_SPEED + Vector2.new(deck.X, deck.Z)
		RunService.PreSimulation:Wait()
	end

	crawl:Destroy()
	humanoid.EvaluateStateMachine = true
	ProximityPromptService.Enabled = true
	timeLeft:set(nil)
end

local function createButton(order: number, text: string, isMain: boolean, remote: any, isShown: any): TextButton
	return UI.Button(scope, {
		LayoutOrder = order,
		Size = UDim2.fromOffset(100, UI.ToolSize),
		Text = text,
		Visible = isShown,
		Modal = true, -- Frees the mouse in first person
	}, function()
		remote:FireServer()
	end, isMain)
end

function KnockController:Start(): ()
	UI.Screen(scope, "Knocked", {
		UI.Bar(
			scope,
			{
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -24 - UI.HotbarHeight),
				Visible = scope:Computed(function(use: Use)
					return use(timeLeft) ~= nil
				end),
			},
			Enum.FillDirection.Horizontal,
			{
				UI.Label(scope, {
					AutomaticSize = Enum.AutomaticSize.None,
					Size = UDim2.fromOffset(70, UI.ToolSize),
					TextSize = 20,
					Text = scope:Computed(function(use: Use)
						local seconds = use(timeLeft) or 0
						return string.format("%d:%02d", seconds // 60, seconds % 60)
					end),
				}),
				createButton(1, "Revive", true, KnockNetworking.SelfRevive, canSelfRevive),
				createButton(2, "Give up", false, KnockNetworking.GiveUp, true),
			}
		),
	})

	player:GetAttributeChangedSignal("CanSelfRevive"):Connect(function()
		canSelfRevive:set(player:GetAttribute("CanSelfRevive") == true)
	end)
	player:GetAttributeChangedSignal("Knocked"):Connect(function()
		local dyingAt = player:GetAttribute("Knocked") :: number?
		if dyingAt then
			onKnocked(dyingAt)
		end
	end)
end

return KnockController
