-- CosmeticItems: everything in the STYLE SHOP (paid with Robux).
-- RULE: cosmetics are ONLY for looks. They never make a bridge stronger,
-- never give coins, and nothing is random (no loot boxes).
--
-- Each item is a Game Pass. To sell one for real:
--   1. Creator Dashboard > your game > Monetization > Passes > Create a Pass
--   2. Copy the pass ID number and paste it into GamePassId below.
--   3. Set the price on the pass page (Price below is only shown until then).
-- While GamePassId is 0, the button says SOON (in Studio it's FREE so you can test).
--
-- Kind = which slot it uses. You can wear one item of each Kind at a time.
local CosmeticItems = {}

CosmeticItems.FREE_IN_STUDIO = true -- in Studio, "buying" is free so you can test the looks

CosmeticItems.Order = { "GoldBridge", "RainbowBridge", "CandyBridge", "Fireworks", "RubberDucks", "VipTag" }

CosmeticItems.Kinds = {
	BridgeSkin = "Bridge Skin",
	CrashFX = "Crash Effect",
	NameTag = "Name Tag",
}

CosmeticItems.GoldBridge = {
	Title = "Gold Bridge",
	Kind = "BridgeSkin",
	Description = "Every piece you build shines like gold.",
	Price = 99,
	GamePassId = 2075493780,
	Color = Color3.fromRGB(255, 200, 60),
}

CosmeticItems.RainbowBridge = {
	Title = "Rainbow Bridge",
	Kind = "BridgeSkin",
	Description = "Each row of your bridge is a rainbow color.",
	Price = 149,
	GamePassId = 2076147809,
	Color = Color3.fromRGB(120, 200, 255),
}

CosmeticItems.CandyBridge = {
	Title = "Candy Bridge",
	Kind = "BridgeSkin",
	Description = "Pink and white, like a candy cane!",
	Price = 99,
	GamePassId = 2075643809,
	Color = Color3.fromRGB(255, 140, 200),
}

CosmeticItems.Fireworks = {
	Title = "Fireworks",
	Kind = "CrashFX",
	Description = "When your bridge breaks: FIREWORKS!",
	Price = 75,
	GamePassId = 2075253848,
	Color = Color3.fromRGB(255, 90, 90),
}

CosmeticItems.RubberDucks = {
	Title = "Rubber Ducks",
	Kind = "CrashFX",
	Description = "When your bridge breaks: squeaky ducks!",
	Price = 75,
	GamePassId = 2075553893,
	Color = Color3.fromRGB(255, 225, 60),
}

CosmeticItems.VipTag = {
	Title = "VIP Name Tag",
	Kind = "NameTag",
	Description = "A shiny gold VIP tag over your head.",
	Price = 199,
	GamePassId = 2074335883,
	Color = Color3.fromRGB(255, 215, 90),
}

return CosmeticItems
