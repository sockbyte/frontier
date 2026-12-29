local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packet = require(ReplicatedStorage.Packages.Packet)

export type Packet = Packet.Packet

local remotes = {
	-- Client fires → server responds with status
	-- Uses Response() so :Fire() on client yields and returns the values
	GetDailyRewardStatus = Packet("DailyRewards/GetStatus")
		:Response(
			Packet.NumberU8,      -- nextDay
			Packet.Boolean8,      -- canClaim
			Packet.Boolean8,      -- streakBroken
			Packet.NumberU32      -- secondsUntilClaim
		) :: Packet.Packet<(), (number, boolean, boolean, number)>,

	-- Client fires → server responds with claim result
	ClaimDailyReward = Packet("DailyRewards/Claim")
		:Response(
			Packet.Boolean8,      -- success
			Packet.NumberU8,      -- day
			Packet.String      -- message
		) :: Packet.Packet<(), (boolean, number, string)>,
}

return remotes :: typeof(remotes)