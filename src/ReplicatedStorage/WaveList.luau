-- WaveList: the waves, in order. Shared by the server (Waves script)
-- and the client (the Send Wave button and race panel show what's coming).
--   Weight = how heavy it is. If Weight > a piece's Strength, that piece breaks!
--   Width  = how wide it is. Wide vehicles need the WHOLE bridge filled in.
--   Coins  = reward for getting it across.
--   Boss   = a big scary boss wave (special announcement)
--   Bounce / BounceSpeed / Stomp = how it moves (the robot stomps!)
-- The LAST wave is the final boss: beat it first to win the round.
return {
	{ Name = "Person",        Weight = 10,  Width = 2,    Length = 2,  Speed = 8,  Coins = 5 },
	{ Name = "Bike",          Weight = 15,  Width = 2,    Length = 5,  Speed = 14, Coins = 10 },
	{ Name = "Car",           Weight = 40,  Width = 5.4,  Length = 8,  Speed = 16, Coins = 20 },
	{ Name = "Truck",         Weight = 80,  Width = 7.4,  Length = 12, Speed = 12, Coins = 40 },
	{ Name = "Tank",          Weight = 150, Width = 9.6,  Length = 12, Speed = 8,  Coins = 60 },
	{ Name = "Monster Truck", Weight = 250, Width = 10.8, Length = 12, Speed = 11, Coins = 100, Boss = true, Bounce = 0.6, BounceSpeed = 7 },
	{ Name = "Giant Robot",   Weight = 500, Width = 10,   Length = 6,  Speed = 5,  Coins = 200, Boss = true, Bounce = 1.2, BounceSpeed = 3.5, Stomp = true },
}
