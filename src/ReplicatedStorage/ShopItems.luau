-- ShopItems: everything you can buy with Coins. Shared by the server
-- (checks and takes the coins) and the client (draws the shop window).
--   Kind = "Unlock" -> unlocks a bridge piece (sets player attribute "Unlocked_<Piece>")
--   Kind = "Tool"   -> raises a tool level (player attribute like "AxeLevel": 1, 2, 3)
local ShopItems = {}

ShopItems.Order = { "Pillar", "IronPlate", "SteelPlate", "ConcreteSlab", "CrystalPlate", "AxeUpgrade", "PickaxeUpgrade" }

ShopItems.IronPlate = {
	Kind = "Unlock",
	Piece = "IronPlate",
	Title = "Iron Plates",
	Description = "Holds weight 100. Strong enough for the Truck!",
	Stats = "Build cost: 3 Iron each - Holds 100",
	Price = 25,
	Color = Color3.fromRGB(125, 132, 145),
}

ShopItems.SteelPlate = {
	Kind = "Unlock",
	Piece = "SteelPlate",
	Title = "Steel Plates",
	Description = "Holds weight 200. Strong enough for the Tank!",
	Stats = "Build cost: 5 Iron each - Holds 200",
	Price = 40,
	Color = Color3.fromRGB(175, 200, 230),
}

ShopItems.AxeUpgrade = {
	Kind = "Tool",
	Attribute = "AxeLevel",
	Resource = "Wood",
	Title = "Better Axe",
	Description = "Chop %d Wood with every hit!", -- %d = the next level
	Prices = { 15, 35 }, -- price for level 2, then level 3
	Color = Color3.fromRGB(176, 124, 76),
}

ShopItems.PickaxeUpgrade = {
	Kind = "Tool",
	Attribute = "PickaxeLevel",
	Resource = "Stone",
	Title = "Better Pickaxe",
	Description = "Mine %d Stone with every hit!",
	Prices = { 15, 35 },
	Color = Color3.fromRGB(150, 150, 156),
}

ShopItems.Pillar = {
	Kind = "Unlock",
	Piece = "Pillar",
	Title = "Concrete Pillars",
	Description = "Build under a square: the piece on top gets 2x STRONGER!",
	Stats = "Build cost: 3 Stone each - 2x any piece on top",
	Price = 20,
	Color = Color3.fromRGB(205, 203, 196),
}

ShopItems.ConcreteSlab = {
	Kind = "Unlock",
	Piece = "ConcreteSlab",
	Title = "Concrete Slabs",
	Description = "Holds weight 300. Strong enough for the Monster Truck!",
	Stats = "Build cost: 5 Stone each - Holds 300",
	Price = 60,
	Color = Color3.fromRGB(196, 194, 188),
}

ShopItems.CrystalPlate = {
	Kind = "Unlock",
	Piece = "CrystalPlate",
	Title = "Crystal Plates",
	Description = "Holds weight 700! Made from Crystal in the DEEP mine.",
	Stats = "Build cost: 4 Crystal each - Holds 700",
	Price = 100,
	Color = Color3.fromRGB(150, 120, 255),
}

ShopItems.MaxToolLevel = 3

return ShopItems
