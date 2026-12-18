-- SabotageItems: attacks you can buy against other bridges, and ways to protect yours.
-- Shared by the server (Sabotage script) and the client (SabotageClient window),
-- so prices and rules always match. Paid with COINS only (never Robux).
local SabotageItems = {}

SabotageItems.AttackOrder = { "Bomb", "Termites", "Nuke" }
SabotageItems.DefenseOrder = { "Shield", "Repair" }

SabotageItems.Bomb = {
	Title = "Bomb",
	Description = "Breaks 1-2 pieces",
	Price = 20,
	Color = Color3.fromRGB(60, 60, 70),
}
SabotageItems.Termites = {
	Title = "Termites",
	Description = "Wood is super weak for 20s",
	Price = 30,
	Duration = 20,         -- seconds
	WeakStrength = 5,      -- wood strength while termites munch (normal is 20)
	Color = Color3.fromRGB(150, 100, 50),
}
SabotageItems.Nuke = {
	Title = "Nuke",
	Description = "10s warning, then the whole bridge goes BOOM! Once per round.",
	Price = 150,
	Countdown = 10,        -- seconds of siren before it lands (time to buy a Shield!)
	Color = Color3.fromRGB(220, 60, 60),
}

SabotageItems.Shield = {
	Title = "Shield",
	Description = "Blocks every attack for 60s",
	Price = 25,
	Duration = 60,
	Color = Color3.fromRGB(110, 200, 255),
}
SabotageItems.Repair = {
	Title = "Repair Kit",
	Description = "Rebuilds up to 4 pieces lost to attacks",
	Price = 15,
	MaxPieces = 4,
	Color = Color3.fromRGB(120, 220, 120),
}

-- Fairness rules
SabotageItems.HitShieldTime = 25   -- after you get attacked, you're safe for this long
SabotageItems.LeaderDiscount = 0.5 -- attacks on whoever is winning cost half

-- Who is in the lead? (the one lane with the highest wave, and it must be past wave 1)
function SabotageItems.getLeaderLane(lanesFolder)
	local best, bestWave, tie = nil, 1, false
	for _, lane in ipairs(lanesFolder:GetChildren()) do
		if lane:GetAttribute("Owner") ~= 0 then
			local wave = lane:GetAttribute("Wave") or 1
			if wave > bestWave then
				best, bestWave, tie = lane, wave, false
			elseif wave == bestWave and best then
				tie = true
			end
		end
	end
	if tie then return nil end
	return best
end

-- The real price of an attack on this target lane
function SabotageItems.getAttackPrice(attackId, targetLane, lanesFolder)
	local item = SabotageItems[attackId]
	local price = item.Price
	if targetLane and targetLane == SabotageItems.getLeaderLane(lanesFolder) then
		price = math.floor(price * SabotageItems.LeaderDiscount)
	end
	return price
end

return SabotageItems
