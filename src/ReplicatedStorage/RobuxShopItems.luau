-- RobuxShopItems: everything in the ROBUX part of the shop (passes, bundles, cosmetics).
-- Shared by the server (checks purchases) and the client (draws the shop tabs).
--
-- =====================================================================
--  YOUR IDS GO HERE - swap the 0s for the real IDs when you create them
-- =====================================================================
--  GAME PASSES (Creator Dashboard > your game > Monetization > Passes):
--    DoubleMaterials  (79 Robux)  -> doubles materials earned
--    BuildBudget      (149 Robux) -> more parts per bridge
--    VIP              (199 Robux) -> chat tag, materials bonus, VIP color
--  DEVELOPER PRODUCTS (Monetization > Developer Products):
--    StarterPack      (39 Robux)  -> materials every round + 2 cosmetics
--    NeonBridge       (25 Robux)  -> bridge skin
--    IceBridge        (49 Robux)  -> bridge skin
--    LavaBridge       (99 Robux)  -> bridge skin
--    RedRacer         (25 Robux)  -> vehicle skin
--    ChromeRide       (49 Robux)  -> vehicle skin
--    GoldenTrail      (25 Robux)  -> bridge trail
--    RainbowTrail     (49 Robux)  -> bridge trail
--    StarTrail        (99 Robux)  -> bridge trail
--  PASTE YOUR IDS into the IDS table right below (the only place to change them).
--  While an ID is 0 the button shows SOON (in Studio, buying is FREE to test).
-- =====================================================================
local IDS = {
	-- Game passes
	DoubleMaterials = 0,
	BuildBudget     = 0,
	VIP             = 0,
	-- Developer products
	StarterPack     = 0,
	NeonBridge      = 0,
	IceBridge       = 0,
	LavaBridge      = 0,
	RedRacer        = 0,
	ChromeRide      = 0,
	GoldenTrail     = 0,
	RainbowTrail    = 0,
	StarTrail       = 0,
}

local RobuxShopItems = {}

RobuxShopItems.FREE_IN_STUDIO = true -- in Studio, "buying" is free so you can test

-- Build budget: how many parts (pieces + pillars) a bridge may use per round.
RobuxShopItems.BuildBudget = { Default = 24, WithPass = 36 } -- grid max is 36

-- How much extra the VIP pass gives on every material hit (1.25 = +25%)
RobuxShopItems.VipMaterialBonus = 1.25

RobuxShopItems.Order = {
	"DoubleMaterials", "BuildBudget", "VIP", -- passes
	"StarterPack", -- bundles
	"NeonBridge", "IceBridge", "LavaBridge", -- bridge skins
	"RedRacer", "ChromeRide", -- vehicle skins
	"GoldenTrail", "RainbowTrail", "StarTrail", -- bridge trails
	"VIPGold", -- free with the VIP pass
	"SunriseTrail", "StreakBridge", -- daily login streak rewards (see DailyRewardConfig)
	"OakBridge", "SteelBridge", "MarbleBridge", "MasterGold", -- free rank-up unlocks
}

-- Tabs in the shop window ("Upgrades" tab with the coin items lives in ShopItems)
RobuxShopItems.Tabs = { "Passes", "Cosmetics", "Bundles" }

---------------------------------------------------------------------
-- PASSES (game passes: buy once, benefit forever, applied on join)
---------------------------------------------------------------------
RobuxShopItems.DoubleMaterials = {
	Kind = "Pass",
	Title = "2x Materials",
	Description = "Every hit on a tree or rock gives DOUBLE materials. Forever!",
	Price = 79,
	GamePassId = IDS.DoubleMaterials,
	Color = Color3.fromRGB(120, 235, 110),
}

RobuxShopItems.BuildBudget = {
	Kind = "Pass",
	Title = "Bigger Build Budget",
	Description = ("Build %d parts per bridge instead of %d. Pillars everywhere!"):format(
		RobuxShopItems.BuildBudget.WithPass, RobuxShopItems.BuildBudget.Default),
	Price = 149,
	GamePassId = IDS.BuildBudget,
	Color = Color3.fromRGB(90, 160, 255),
}

RobuxShopItems.VIP = {
	Kind = "Pass",
	Title = "VIP",
	Description = "[VIP] chat tag, +25% materials forever, and the VIP Gold bridge color.",
	Price = 199,
	GamePassId = IDS.VIP,
	Color = Color3.fromRGB(255, 215, 90),
}

---------------------------------------------------------------------
-- BUNDLES (one-time developer products)
---------------------------------------------------------------------
RobuxShopItems.StarterPack = {
	Kind = "Bundle",
	Title = "Starter Pack",
	Description = "A bundle of materials EVERY round, plus 2 cosmetics: Neon Bridge + Golden Trail!",
	Price = 39,
	ProductId = IDS.StarterPack,
	Color = Color3.fromRGB(255, 150, 60),
	-- materials handed out at the start of every round (they reset each round)
	Materials = { Wood = 20, Stone = 20, Iron = 12, Crystal = 6 },
	-- cosmetics that come free with the pack
	Cosmetics = { "NeonBridge", "GoldenTrail" },
}

---------------------------------------------------------------------
-- COSMETICS (developer products, looks only - never pay-to-win)
-- Kind = which slot it uses; you can wear one of each Kind at a time.
---------------------------------------------------------------------
RobuxShopItems.NeonBridge = {
	Title = "Neon Bridge",
	Kind = "BridgeSkin",
	Description = "Your bridge glows in neon colors!",
	Price = 25,
	ProductId = IDS.NeonBridge,
	Color = Color3.fromRGB(0, 255, 180),
}

RobuxShopItems.IceBridge = {
	Title = "Ice Bridge",
	Kind = "BridgeSkin",
	Description = "A cool icy-blue bridge, fresh from the freezer.",
	Price = 49,
	ProductId = IDS.IceBridge,
	Color = Color3.fromRGB(150, 220, 255),
}

RobuxShopItems.LavaBridge = {
	Title = "Lava Bridge",
	Kind = "BridgeSkin",
	Description = "Smoking hot red and orange rows. Handle with care!",
	Price = 99,
	ProductId = IDS.LavaBridge,
	Color = Color3.fromRGB(255, 100, 40),
}

RobuxShopItems.RedRacer = {
	Title = "Red Racer",
	Kind = "VehicleSkin",
	Description = "Every vehicle that drives over your bridge turns racing red.",
	Price = 25,
	ProductId = IDS.RedRacer,
	Color = Color3.fromRGB(230, 40, 40),
}

RobuxShopItems.ChromeRide = {
	Title = "Chrome Ride",
	Kind = "VehicleSkin",
	Description = "Mirror-polished chrome vehicles. So shiny!",
	Price = 49,
	ProductId = IDS.ChromeRide,
	Color = Color3.fromRGB(200, 205, 215),
}

RobuxShopItems.GoldenTrail = {
	Title = "Golden Trail",
	Kind = "BridgeTrail",
	Description = "A glowing golden ribbon runs along your bridge.",
	Price = 25,
	ProductId = IDS.GoldenTrail,
	Color = Color3.fromRGB(255, 200, 60),
}

RobuxShopItems.RainbowTrail = {
	Title = "Rainbow Trail",
	Kind = "BridgeTrail",
	Description = "A rainbow ribbon flows along your bridge.",
	Price = 49,
	ProductId = IDS.RainbowTrail,
	Color = Color3.fromRGB(120, 200, 255),
}

RobuxShopItems.StarTrail = {
	Title = "Star Trail",
	Kind = "BridgeTrail",
	Description = "White sparkles trail behind every piece you build.",
	Price = 99,
	ProductId = IDS.StarTrail,
	Color = Color3.fromRGB(255, 255, 255),
}

-- Daily streak rewards: not for sale. DailyDay = the login-streak day that gives it.
RobuxShopItems.SunriseTrail = {
	Title = "Sunrise Trail",
	Kind = "BridgeTrail",
	Description = "EARNED with a 3-day login streak: a warm sunrise ribbon.",
	Price = 0,
	DailyDay = 3,
	Color = Color3.fromRGB(255, 140, 110),
}

RobuxShopItems.StreakBridge = {
	Title = "Streak Bridge",
	Kind = "BridgeSkin",
	Description = "EARNED with a 7-day login streak: deep violet and teal stripes.",
	Price = 0,
	DailyDay = 7,
	Color = Color3.fromRGB(150, 90, 230),
}

-- Free with the VIP pass (no separate purchase)
RobuxShopItems.VIPGold = {
	Title = "VIP Gold",
	Kind = "BridgeSkin",
	Description = "VIP ONLY: a majestic gold bridge, just for VIPs.",
	Price = 0, -- free once you own the VIP pass
	RequiresPass = "VIP",
	Color = Color3.fromRGB(255, 215, 90),
}

---------------------------------------------------------------------
-- RANK SKINS (free unlocks - you earn these by leveling up, not buying)
-- UnlockRank = the rank that hands them out (see ReplicatedStorage.RankConfig)
---------------------------------------------------------------------
RobuxShopItems.OakBridge = {
	Title = "Oak Bridge",
	Kind = "BridgeSkin",
	Description = "EARNED at rank BUILDER: warm, sturdy oak wood.",
	Price = 0,
	UnlockRank = "Builder",
	Color = Color3.fromRGB(160, 110, 60),
}

RobuxShopItems.SteelBridge = {
	Title = "Steel Bridge",
	Kind = "BridgeSkin",
	Description = "EARNED at rank ENGINEER: tough blue-steel planks.",
	Price = 0,
	UnlockRank = "Engineer",
	Color = Color3.fromRGB(120, 140, 160),
}

RobuxShopItems.MarbleBridge = {
	Title = "Marble Bridge",
	Kind = "BridgeSkin",
	Description = "EARNED at rank ARCHITECT: pure white marble.",
	Price = 0,
	UnlockRank = "Architect",
	Color = Color3.fromRGB(235, 235, 240),
}

RobuxShopItems.MasterGold = {
	Title = "Master Gold",
	Kind = "BridgeSkin",
	Description = "EARNED at rank MASTER BUILDER: the shiniest gold there is.",
	Price = 0,
	UnlockRank = "Master Builder",
	Color = Color3.fromRGB(255, 200, 60),
}

return RobuxShopItems