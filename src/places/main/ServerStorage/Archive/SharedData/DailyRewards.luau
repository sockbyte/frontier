local DailyRewardsConfig = {
	Rewards = {
		[1] = { Type = "Carrots", Amount = 150,  Description = "150 Carrots" },
		[2] = { Type = "Spins", Amount = 3,  Description = "3 Spins" },
		[3] = { Type = "Carrots", Amount = 300,  Description = "300 Carrots" },
		[4] = { Type = "Spins",   Amount = 5,    Description = "5 Spins" },
		[5] = { Type = "Carrots", Amount = 600,  Description = "600 Carrots" },
		[6] = { Type = "Carrots", Amount = 1250, Description = "1250 Carrots" },
		[7] = { Type = "Egg", Amount = "Random", Description = "Mystery Egg" },
	},
	CooldownSeconds = 24 * 60 * 60, -- 24 hours
	StreakExpirySeconds = 48 * 60 * 60, -- 48 hours to keep streak
	MaxStreak = 7,
}

return DailyRewardsConfig