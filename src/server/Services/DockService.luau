--!strict
--[[
	Hands out docks, which are any parts tagged "Dock". A dock's CFrame is where the
	deck of the ship goes, with the bow along -Z. Ships that sail in come from
	straight behind it, so keep that side clear. They leave for a dock as soon as
	there is one, so add those before the rest of an island.
]]

local CollectionService = game:GetService("CollectionService")

local RETRY_TIME = 1

local DockService = {}

local owners: { [Instance]: Instance } = {}

-- Yields until a dock is free. It's freed when its owner, a ship or a player, leaves
-- the game. Returns nil if that happens before there was a dock for them.
function DockService:Claim(owner: Instance): CFrame?
	while owner.Parent do
		for _, dock in CollectionService:GetTagged("Dock") do
			local current = owners[dock]
			if not current or not current.Parent then
				owners[dock] = owner
				return (dock :: BasePart).CFrame
			end
		end
		task.wait(RETRY_TIME)
	end
	return nil
end

-- Hands someone's dock on, so that it's only freed once the new owner is gone too.
function DockService:Pass(from: Instance, to: Instance): ()
	for dock, owner in owners do
		if owner == from then
			owners[dock] = to
		end
	end
end

return DockService
