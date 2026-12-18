-- BridgePieces: every piece you can build. Shared by the server (rules)
-- and the client (build menu), so both always agree.
-- Strength matters: a vehicle heavier than a piece's Strength breaks it!
-- NeedsUnlock = true means you must buy it in the Shop first.
-- Family = what it's made of (Wood/Stone/Metal/Crystal): picks the creak and break sounds.
local BridgePieces = {}

-- The order the pieces appear in the build menu (wood -> stone -> iron -> steel)
BridgePieces.Order = { "WoodPlank", "StoneSlab", "IronPlate", "SteelPlate", "ConcreteSlab", "CrystalPlate", "Pillar" }

BridgePieces.WoodPlank = {
	DisplayName = "Wood Plank",
	Family = "Wood", -- breaks with a wood sound
	Resource = "Wood",  -- what it costs...
	Cost = 2,           -- ...and how much
	Strength = 20,
	Size = Vector3.new(3.9, 1, 3.9),
	Material = Enum.Material.WoodPlanks,
	Color = Color3.fromRGB(176, 124, 76),
}

BridgePieces.StoneSlab = {
	DisplayName = "Stone Slab",
	Family = "Stone", -- breaks with a stone sound
	Resource = "Stone",
	Cost = 2,
	Strength = 60,
	Size = Vector3.new(3.9, 1, 3.9),
	Material = Enum.Material.Cobblestone,
	Color = Color3.fromRGB(150, 150, 156),
}

BridgePieces.IronPlate = {
	DisplayName = "Iron Plate",
	Family = "Metal", -- breaks with a metal sound
	Resource = "Iron", -- dig Iron in the mine!
	Cost = 3,
	Strength = 100,
	NeedsUnlock = true,
	Size = Vector3.new(3.9, 1, 3.9),
	Material = Enum.Material.DiamondPlate,
	Color = Color3.fromRGB(125, 132, 145),
}

BridgePieces.SteelPlate = {
	DisplayName = "Steel Plate",
	Family = "Metal", -- breaks with a metal sound
	Resource = "Iron", -- steel is made from LOTS of iron
	Cost = 5,
	Strength = 200,
	NeedsUnlock = true,
	Size = Vector3.new(3.9, 1, 3.9),
	Material = Enum.Material.Metal,
	Color = Color3.fromRGB(175, 200, 230),
}

BridgePieces.ConcreteSlab = {
	DisplayName = "Concrete Slab",
	Family = "Stone", -- breaks with a stone sound
	Resource = "Stone", -- concrete is made from lots of stone
	Cost = 5,
	Strength = 300,
	NeedsUnlock = true,
	Size = Vector3.new(3.9, 1, 3.9),
	Material = Enum.Material.Concrete,
	Color = Color3.fromRGB(196, 194, 188),
}

BridgePieces.CrystalPlate = {
	DisplayName = "Crystal Plate",
	Family = "Crystal", -- breaks with a crystal sound
	Resource = "Crystal", -- dig Crystal in the DEEP mine!
	Cost = 4,
	Strength = 700,
	NeedsUnlock = true,
	Size = Vector3.new(3.9, 1, 3.9),
	Material = Enum.Material.Glass,
	Color = Color3.fromRGB(150, 120, 255),
}

-- Not a bridge piece: a concrete PILLAR that stands in the river under a square.
-- Whatever piece sits on top of a pillar becomes TWICE as strong.
BridgePieces.Pillar = {
	DisplayName = "Pillar",
	Kind = "Support",
	Resource = "Stone",
	Cost = 3,
	Multiplier = 2,
	NeedsUnlock = true,
	Size = Vector3.new(2.8, 7.4, 2.8),
	Material = Enum.Material.Concrete,
	Color = Color3.fromRGB(205, 203, 196),
}

return BridgePieces
