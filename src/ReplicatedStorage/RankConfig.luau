-- RankConfig: the level/rank system, shared by the server and the client.
--   * You earn XP at the end of every round: XP for each wave your bridge
--     survived, plus a big bonus for winning.
--   * Each rank shows a title over your head and unlocks a bridge skin
--     (the skins themselves live in RobuxShopItems, like every other skin).
--   * Rank is always worked out from XP, so only XP needs to be saved.
local RankConfig = {}

-- XP handed out at the end of a round
RankConfig.XP = {
	Win = 100,    -- beat the boss first
	Play = 15,    -- just for playing the round
	PerWave = 10, -- for each wave your bridge survived
}

-- The ranks, in order. XP = total XP needed to reach this rank.
-- Skin = the bridge skin you unlock (from RobuxShopItems).
RankConfig.Ranks = {
	{ Name = "Apprentice",      XP = 0,    Color = Color3.fromRGB(190, 190, 200) },
	{ Name = "Builder",        XP = 250,  Skin = "OakBridge",     Color = Color3.fromRGB(140, 200, 90) },
	{ Name = "Engineer",       XP = 600,  Skin = "SteelBridge",   Color = Color3.fromRGB(100, 180, 255) },
	{ Name = "Architect",      XP = 1200, Skin = "MarbleBridge",  Color = Color3.fromRGB(235, 235, 245) },
	{ Name = "Master Builder", XP = 2500, Skin = "MasterGold",    Color = Color3.fromRGB(255, 200, 60) },
}

-- Which rank index (1..#Ranks) does this much XP earn?
function RankConfig.rankIndexForXp(xp)
	local index = 1
	for i, rank in ipairs(RankConfig.Ranks) do
		if xp >= rank.XP then index = i end
	end
	return index
end

-- XP needed for the rank AFTER this index (nil at max rank)
function RankConfig.nextXp(index)
	local nextRank = RankConfig.Ranks[index + 1]
	return nextRank and nextRank.XP or nil
end

-- Index of a rank by name ("Builder" -> 2)
function RankConfig.indexOf(name)
	for i, rank in ipairs(RankConfig.Ranks) do
		if rank.Name == name then return i end
	end
	return 1
end

return RankConfig