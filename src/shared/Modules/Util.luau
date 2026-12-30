local Util = {}
--v1.1

--Has been superceeded by tableutils
function Util.deepcopy<T>(original: T): T
	--warn("deprecated function usage")
	local clone = table.clone(original)

	for key, value in original do
		if type(value) == "table" then
			clone[key] = Util.deepcopy(value)
		end
	end

	return clone
end

--function Util.setupViewportWith(viewportFrame : ViewportFrame, model : Model | Instance, rot : Vector3)

--	local viewportModel

--	if not model:IsA("Model") then
--		viewportModel = Instance.new("Model")
--		model.Parent = viewportModel
--	else
--		viewportModel = model:Clone()
--	end

--	viewportModel.Parent = viewportFrame

--	-- Get the bounding box center of the model
--	local boundingCFrame, boundingSize = viewportModel:GetBoundingBox()
--	local center = boundingCFrame.Position

--	-- Rotate the model around its center by 45 degrees on the Y axis

--	local rotationCFrame =  CFrame.new(center)
--	if rot  then
--		rotationCFrame = rotationCFrame * CFrame.Angles(rot.X, rot.Y, rot.Z) * CFrame.new(-center)
--	end
--	viewportModel:PivotTo(rotationCFrame * boundingCFrame)

--	-- Recalculate center after rotation (should be the same, but just to be safe)
--	local newBoundingCFrame, _ = viewportModel:GetBoundingBox()
--	local newCenter = newBoundingCFrame.Position

--	-- Create and configure the camera
--	local camera = viewportFrame:FindFirstChildWhichIsA("Camera") or Instance.new("Camera")
--	camera.Parent = viewportFrame
--	viewportFrame.CurrentCamera = camera

--	-- Position the camera at the center + offset, looking at the center
--	local offset = Vector3.new(0, 1, 1)
--	local cameraPosition = newCenter + offset
--	camera.CFrame = CFrame.lookAt(cameraPosition, newCenter)

--	return viewportModel, camera
--end
function Util.setupViewportWith(viewportFrame: ViewportFrame, model: Model | Instance, rot: Vector3?)
	local viewportModel: Model
	local wrappedSingle = false

	if not model:IsA("Model") then
		wrappedSingle = true
		viewportModel = Instance.new("Model")
		local newInst = model
		newInst.Parent = viewportModel
	else
		viewportModel = model
	end
	viewportModel.Parent = viewportFrame

	-- Default to 180° yaw, then add any user-provided rotation
	local userRot = rot or Vector3.new(0, 0, 0)
	local defaultYaw = Vector3.new(0, math.pi, 0)
	local finalRot = defaultYaw + userRot
	local rotCF = CFrame.Angles(finalRot.X, finalRot.Y, finalRot.Z)

	if wrappedSingle then
		local part = viewportModel:GetChildren()[1]
		if part and part:IsA("BasePart") then
			local c = part.CFrame
			local p = c.Position
			part.CFrame = CFrame.new(p) * rotCF * CFrame.new(-p) * c
		else
			local bcf = viewportModel:GetBoundingBox()
			viewportModel:PivotTo(rotCF * bcf)
		end
	else
		local bcf = viewportModel:GetBoundingBox()
		local center = bcf.Position
		viewportModel:PivotTo(CFrame.new())
		viewportModel:PivotTo(CFrame.new(center) * rotCF)
	end

	local newBoundsCF, newBoundsSize = viewportModel:GetBoundingBox()
	local newCenter = newBoundsCF.Position

	local camera = viewportFrame:FindFirstChildWhichIsA("Camera") or Instance.new("Camera")
	camera.Parent = viewportFrame
	viewportFrame.CurrentCamera = camera

	local maxDim = math.max(newBoundsSize.X, newBoundsSize.Y, newBoundsSize.Z)

	-- Closer framing (was 1.6 and min 3)
	local distance = math.max(2, maxDim * 1.15)
	local height = newBoundsSize.Y * 0.15
	local offset = Vector3.new(0, height, distance)

	local cameraPos = newCenter + offset
	camera.CFrame = CFrame.lookAt(cameraPos, newCenter)

	return viewportModel, camera
end

function Util.setupViewportClone(viewportFrame: ViewportFrame, model: Model | Instance, rot: Vector3?)
	local viewportModel: Model
	local wrappedSingle = false

	if not model:IsA("Model") then
		wrappedSingle = true
		viewportModel = Instance.new("Model")
		local newInst = model:Clone()
		newInst.Parent = viewportModel
	else
		viewportModel = model:Clone()
	end
	viewportModel.Parent = viewportFrame

	-- Default to 180° yaw, then add any user-provided rotation
	local userRot = rot or Vector3.new(0, 0, 0)
	local defaultYaw = Vector3.new(0, math.pi, 0)
	local finalRot = defaultYaw + userRot
	local rotCF = CFrame.Angles(finalRot.X, finalRot.Y, finalRot.Z)

	if wrappedSingle then
		local part = viewportModel:GetChildren()[1]
		if part and part:IsA("BasePart") then
			local c = part.CFrame
			local p = c.Position
			part.CFrame = CFrame.new(p) * rotCF * CFrame.new(-p) * c
		else
			local bcf = viewportModel:GetBoundingBox()
			viewportModel:PivotTo(rotCF * bcf)
		end
	else
		local bcf = viewportModel:GetBoundingBox()
		local center = bcf.Position
		viewportModel:PivotTo(CFrame.new())
		viewportModel:PivotTo(CFrame.new(center) * rotCF)
	end

	local newBoundsCF, newBoundsSize = viewportModel:GetBoundingBox()
	local newCenter = newBoundsCF.Position

	local camera = viewportFrame:FindFirstChildWhichIsA("Camera") or Instance.new("Camera")
	camera.Parent = viewportFrame
	viewportFrame.CurrentCamera = camera

	local maxDim = math.max(newBoundsSize.X, newBoundsSize.Y, newBoundsSize.Z)

	-- Closer framing (was 1.6 and min 3)
	local distance = math.max(2, maxDim * 1.15)
	local height = newBoundsSize.Y * 0.15
	local offset = Vector3.new(0, height, distance)

	local cameraPos = newCenter + offset
	camera.CFrame = CFrame.lookAt(cameraPos, newCenter)

	return viewportModel, camera
end

export type HighlightOptions = {
	FillColor: Color3?,
	FillTransparency: number?,
	OutlineColor: Color3?,
	OutlineTransparency: number?,
	DepthMode: Enum.HighlightDepthMode?,
	Enabled: boolean?,
	Name: string?,
	Parent: Instance?,
	Adornee: Instance?,
}

function Util.createHighlight(options: HighlightOptions): Highlight
	options = options or {}

	local highlight = Instance.new("Highlight")
	highlight.FillColor = options.FillColor or Color3.fromRGB(255, 255, 0)
	highlight.FillTransparency = options.FillTransparency or 0.5
	highlight.OutlineColor = options.OutlineColor or Color3.fromRGB(255, 255, 255)
	highlight.OutlineTransparency = options.OutlineTransparency or 0
	highlight.DepthMode = options.DepthMode or Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Enabled = if options.Enabled == nil then true else options.Enabled
	highlight.Name = options.Name or "Highlight"

	if options.Adornee then
		highlight.Adornee = options.Adornee
	end

	if options.Parent then
		highlight.Parent = options.Parent
	end

	return highlight
end

function Util.round(num: number, dp: number): number
	local mult = 10 ^ dp
	return math.floor(num * mult + 0.5) / mult
end

function Util.weld(part1: BasePart, part2: BasePart): WeldConstraint
	if not (part1 and part2 and part1:IsA("BasePart") and part2:IsA("BasePart")) then
		error("Both arguments must be BasePart objects.")
	end

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part1
	weld.Part1 = part2
	weld.Parent = part1 -- Parent the weld to one of the parts for organization

	return weld
end

-- Moves an anchored model or part into place and makes it part of another.
function Util.attach(to: BasePart, model: PVInstance, cframe: CFrame): ()
	model:PivotTo(cframe)
	for _, block in if model:IsA("BasePart") then { model } else model:GetChildren() :: any do
		block.Massless = true
		block.Anchored = false -- Before the weld, or it would stop a ship that's sailing
		Util.weld(block, to) -- Kept in the block, so it goes when the block does
	end
end

-- A key press that does the same whichever of these keys it is. Destroy the context to end it.
function Util.createAction(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	return action
end

-- An interaction with no text, just the button to press.
function Util.createPrompt(parent: Instance): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = ""
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

-- A prompt that gives an item, or takes building materials if there's none. Only
-- shows when it would do something (see PromptController).
function Util.createItemPrompt(parent: Instance, item: string?): ProximityPrompt
	local prompt = Util.createPrompt(parent)
	prompt:SetAttribute("Item", item)
	prompt:AddTag("ItemPrompt")
	return prompt
end

-- Runs for every character that spawns, including any that already have.
function Util.onCharacter(callback: (Player, Model) -> ()): ()
	local Players = game:GetService("Players")
	local function onPlayerAdded(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			callback(player, character)
		end)
		if player.Character then
			callback(player, player.Character)
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

function Util.playPartSound(part: Part, sound: Sound): ()
	local newSound = sound:Clone()
	newSound.Parent = part
	newSound.Ended:Once(function()
		if newSound then
			newSound:Destroy()
		end
	end)
	newSound:Play()
end

function Util.tableToString(tbl: {}, visited): string
	if type(tbl) ~= "table" then
		error("Expected a table, got " .. type(tbl))
	end

	-- Initialize the visited table on first call
	visited = visited or {}

	-- Check if the table has already been visited (to prevent circular references)
	if visited[tbl] then
		return '"<circular reference>"'
	end

	-- Mark this table as visited
	visited[tbl] = true

	local function ValueToString(v)
		if type(v) == "string" then
			return '"' .. v .. '"'
		elseif type(v) == "table" then
			return Util.tableToString(v, visited)
		else
			return tostring(v)
		end
	end

	local result = "{"
	local first = true
	for k, v in pairs(tbl) do
		if not first then
			result = result .. ", "
		end
		first = false

		if type(k) == "string" then
			result = result .. '["' .. k .. '"] = ' .. ValueToString(v)
		else
			result = result .. "[" .. tostring(k) .. "] = " .. ValueToString(v)
		end
	end
	result = result .. "}"

	return result
end

function Util.pickRandomUnique<k>(tbl: { k }, x: number): { k }
	local n = #tbl
	assert(x <= n, "x must be ≤ number of elements")

	local copy = table.clone(tbl)

	for i = 1, x do
		local j = math.random(i, n)
		copy[i], copy[j] = copy[j], copy[i]
	end

	local result = table.create(x)
	for i = 1, x do
		result[i] = copy[i]
	end

	return result
end
function Util.roundToDP(num: number, dp: number): number
	local mult = 10 ^ dp
	return math.floor(num * mult + 0.5) / mult
end

function Util.weightedRandom<k>(dictionary: { [k & any]: number }): k
	local totalWeight = 0
	for _, weight in pairs(dictionary) do
		totalWeight = totalWeight + weight
	end

	local rand = math.random() * totalWeight
	local lastKey -- fallback for floating point edge case

	for key, weight in pairs(dictionary) do
		rand = rand - weight
		lastKey = key
		if rand <= 0 then
			return key
		end
	end

	return lastKey -- fallback: return last key instead of nil
end

return Util
