--!strict
--[[
	The only way to the other dev's backdrop island: a cheap copy of the island ahead, to look at
	until the real one is there. Their code is in src/vendor/IslandBackdrop just as they wrote it,
	and nothing else should require it.

	Their generator tells clients about each island by itself. Until there is one, a sample can
	stand in for it (see PlaceholderIsland).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IslandBackdrop = require(ReplicatedStorage:WaitForChild("IslandBackdrop")) :: any

local Backdrop = {}

-- For the server. The scale is for when the real island is smaller than the sample's.
function Backdrop.SetSample(sample: StringValue, scale: number): ()
	script:SetAttribute("Scale", scale)
	IslandBackdrop.send(IslandBackdrop.read(sample.Value))
end

-- For clients. Yields until there's an island and it's made, which takes a few seconds. Its pivot
-- is the middle of the island at sea level. Returns nil if it can't be made.
function Backdrop.Create(): Model?
	local data = IslandBackdrop.wait()
	local isMade, result = pcall(function()
		local model = IslandBackdrop.build(data)
		assert(model:GetAttribute("Triangles") > 0, "nothing in it could be made")
		return model
	end)
	if not isMade then
		warn(
			`[Backdrop] The island ahead won't show, as it couldn't be made: {result}. Published games need "Allow Mesh / Image APIs" on in Game Settings, Security.`
		)
		return nil
	end
	result:ScaleTo(script:GetAttribute("Scale") or 1)
	return result
end

return Backdrop
