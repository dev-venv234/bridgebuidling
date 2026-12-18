-- Config: all the numbers for gathering live here, so they are easy to tweak.
local Config = {}

Config.RegrowTime = 10       -- seconds before a chopped tree / mined rock comes back
Config.SwingCooldown = 0.45  -- seconds between swings
Config.HitDelay = 0.15       -- wait this long after clicking so the hit lands mid-swing
Config.Reach = 8             -- how close (in studs) you must stand to the tree or rock
Config.CoinsPerNode = 1       -- bonus coins for chopping down a tree or breaking a rock

-- How many hits each resource takes before it is used up
Config.HitsToBreak = {
	Wood = 5,
	Stone = 6,
}

-- Which tool you need for each resource (shown when you use the wrong one)
Config.ToolNeeded = {
	Wood = "Axe",
	Stone = "Pickaxe",
}

-- Sounds (free Pro Sound Effects from the Creator Store)
Config.Sounds = {
	Chop = "rbxassetid://9120950231",
	Mine = "rbxassetid://9118627392",
	TreeFall = "rbxassetid://9120796401",
}

-- Colors used for popups and flying chips
Config.Colors = {
	Wood = Color3.fromRGB(255, 196, 120),
	Stone = Color3.fromRGB(215, 222, 235),
	WoodChips = { Color3.fromRGB(196, 140, 86), Color3.fromRGB(232, 190, 130), Color3.fromRGB(124, 84, 52) },
	StoneChips = { Color3.fromRGB(128, 128, 134), Color3.fromRGB(160, 160, 166), Color3.fromRGB(96, 96, 104) },
	Leaves = { Color3.fromRGB(76, 160, 72), Color3.fromRGB(104, 186, 92) },
}

-- Mine resources (Iron ore and Gold, found in the mine shaft)
Config.HitsToBreak.Iron = 8
Config.HitsToBreak.Gold = 5
Config.ToolNeeded.Iron = "Pickaxe"
Config.ToolNeeded.Gold = "Pickaxe"
Config.Colors.Iron = Color3.fromRGB(235, 160, 120)
Config.Colors.Gold = Color3.fromRGB(255, 215, 60)
Config.Colors.Coins = Color3.fromRGB(255, 215, 60)

-- Crystal (deep mine): the best material
Config.HitsToBreak.Crystal = 10
Config.ToolNeeded.Crystal = "Pickaxe"
Config.Colors.Crystal = Color3.fromRGB(200, 170, 255)

-- Which counter a resource goes into (Gold turns straight into Coins!)
Config.CounterFor = {
	Gold = "Coins",
}
-- How much you get per hit at tool level 1 (it's multiplied by your tool level)
Config.AmountPerHit = {
	Gold = 2,
}
-- Chip colors for each resource (falls back to stone chips)
Config.ChipColors = {
	Wood = Config.Colors.WoodChips,
	Stone = Config.Colors.StoneChips,
	Iron = { Color3.fromRGB(190, 110, 70), Color3.fromRGB(120, 120, 128), Color3.fromRGB(150, 85, 55) },
	Gold = { Color3.fromRGB(255, 210, 60), Color3.fromRGB(255, 235, 140), Color3.fromRGB(110, 110, 118) },
	Crystal = { Color3.fromRGB(170, 130, 255), Color3.fromRGB(110, 200, 255), Color3.fromRGB(230, 210, 255) },
}

return Config
