-- DailyRewardConfig: what each day of the login streak gives. Shared by server and client.
-- After day 7 the rewards start over at day 1 (the streak number keeps counting).
-- A "day" is a calendar day in UTC, measured with the SERVER's os.time().
local DailyRewardConfig = {}

DailyRewardConfig.Days = {
	{ Materials = { Wood = 10, Stone = 5 } },
	{ Materials = { Wood = 15, Stone = 10, Iron = 3 } },
	{ Materials = { Wood = 20, Stone = 15, Iron = 6 }, Cosmetic = "SunriseTrail" },
	{ Materials = { Wood = 25, Stone = 20, Iron = 9 } },
	{ Materials = { Wood = 30, Stone = 25, Iron = 12, Crystal = 3 } },
	{ Materials = { Wood = 35, Stone = 30, Iron = 15, Crystal = 6 } },
	{ Materials = { Wood = 40, Stone = 35, Iron = 20, Crystal = 10 }, Cosmetic = "StreakBridge" },
}

function DailyRewardConfig.rewardDay(streak)
	return (streak - 1) % #DailyRewardConfig.Days + 1
end

return DailyRewardConfig
