-- Sabotage: spend COINS to mess with other players' bridges, or protect your own.
--   Attacks:  Bomb (breaks 1-2 pieces), Termites (wood super weak for 20s),
--             Nuke (10s siren, then the whole bridge goes boom; once per round)
--   Defenses: Shield (blocks attacks for 60s), Repair Kit (rebuilds pieces lost to attacks)
--   Fairness: after you get hit you get a free short shield, and attacks on the
--             leader cost half. A collapse is never a knockout: you just rebuild.
-- Lane attributes used: ShieldUntil, TermitesUntil, NukeAt (server times)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local SabotageItems = require(ReplicatedStorage.SabotageItems)
local BridgePieces = require(ReplicatedStorage.BridgePieces)
local LaneService = require(ServerScriptService.LaneService)
local Effects = require(ServerScriptService.Gathering.Effects)
local GatherConfig = require(ServerScriptService.Gathering.Config)

local lanesFolder = workspace:WaitForChild("Lanes")
local remote = ReplicatedStorage.Remotes.Sabotage
local announceRemote = ReplicatedStorage.Remotes.Announce
local chatRemote = ReplicatedStorage.Remotes.ChatNote -- puts a line in everyone's chat window

local SOUNDS = {
	Boom = "rbxassetid://138533090376585",
	Siren = "rbxassetid://9118781307",
	Munch = "rbxassetid://9120805690",
}
local RED = Color3.fromRGB(255, 110, 100)
local BLUE = Color3.fromRGB(130, 210, 255)
local YELLOW = Color3.fromRGB(255, 220, 120)
local GREEN = Color3.fromRGB(120, 235, 110)

local lostPieces = {}  -- [lane] = list of { slot = "Slot_r_c", pieceId = "WoodPlank" } broken by attacks
local lastAction = {}  -- [player] = time, so you can't spam the button

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function now()
	return workspace:GetServerTimeNow()
end

local function tell(player, title, subtitle, color)
	if player and player.Parent then
		announceRemote:FireClient(player, title, subtitle, color)
	end
end

local function isShielded(lane)
	return (lane:GetAttribute("ShieldUntil") or 0) > now()
end

local function giveShield(lane, seconds)
	lane:SetAttribute("ShieldUntil", math.max(lane:GetAttribute("ShieldUntil") or 0, now() + seconds))
end

local function getCoins(player)
	local stats = player:FindFirstChild("leaderstats")
	return stats and stats:FindFirstChild("Coins")
end

local function bridgeCenter(lane)
	return Vector3.new(lane:GetAttribute("CenterX"), 8, 82)
end

-- A big visual-only explosion (it never hurts players)
local function boom(position, size, pitch)
	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.BlastRadius = size
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.ExplosionType = Enum.ExplosionType.NoCraters
	explosion.Parent = workspace
	Effects.playSound(SOUNDS.Boom, position, 1, pitch or 1)
	Effects.dust(position, Color3.fromRGB(90, 85, 80), 25, size)
end

-- A piece gets blasted off the bridge. We remember it for the Repair Kit.
local function blowUpPiece(lane, piece)
	if piece.Parent ~= lane.Pieces then return end
	lostPieces[lane] = lostPieces[lane] or {}
	table.insert(lostPieces[lane], { slot = piece:GetAttribute("SlotName"), pieceId = piece:GetAttribute("PieceId") })
	local slot = lane.Slots:FindFirstChild(piece:GetAttribute("SlotName"))
	if slot then
		slot:SetAttribute("PieceId", nil)
		slot.Transparency = 0.8
	end
	Effects.chips(piece.Position, Vector3.zero, GatherConfig.Colors.StoneChips, 5, 0.6, piece.Material)
	piece.Parent = workspace
	piece.Anchored = false
	piece.AssemblyLinearVelocity = Vector3.new(math.random(-20, 20), math.random(25, 40), math.random(-20, 20))
	piece.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
	Debris:AddItem(piece, 4)
end

---------------------------------------------------------------------
-- BOMB: falls from the sky, then breaks 1-2 pieces
---------------------------------------------------------------------
local function dropBomb(lane)
	local pieces = lane.Pieces:GetChildren()
	if #pieces == 0 then return end
	local target = pieces[math.random(1, #pieces)]
	local spot = target.Position

	local bomb = Instance.new("Part")
	bomb.Name = "Bomb"
	bomb.Shape = Enum.PartType.Ball
	bomb.Size = Vector3.one * 2.6
	bomb.Color = Color3.fromRGB(30, 30, 35)
	bomb.Material = Enum.Material.SmoothPlastic
	bomb.Anchored = true
	bomb.CanCollide = false
	bomb.CanQuery = false
	bomb.Position = spot + Vector3.new(0, 45, 0)
	bomb.Parent = workspace
	local fuse = Instance.new("Part")
	fuse.Size = Vector3.new(0.3, 0.9, 0.3)
	fuse.Color = Color3.fromRGB(200, 170, 120)
	fuse.Anchored = true
	fuse.CanCollide = false
	fuse.CanQuery = false
	fuse.Position = bomb.Position + Vector3.new(0, 1.6, 0)
	fuse.Parent = bomb
	local spark = Instance.new("ParticleEmitter")
	spark.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	spark.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80))
	spark.LightEmission = 1
	spark.Size = NumberSequence.new(0.6)
	spark.Rate = 40
	spark.Lifetime = NumberRange.new(0.2, 0.4)
	spark.Speed = NumberRange.new(2, 5)
	spark.SpreadAngle = Vector2.new(180, 180)
	spark.Parent = fuse

	-- fall (faster and faster)
	local fall = TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(bomb, fall, { Position = spot + Vector3.new(0, 1.5, 0) }):Play()
	TweenService:Create(fuse, fall, { Position = spot + Vector3.new(0, 3.1, 0) }):Play()
	task.wait(1.3)
	bomb:Destroy()

	boom(spot, 8)
	-- break the piece it landed on, and sometimes one next to it
	local toBreak = { target }
	if math.random() < 0.6 then
		local nearest, nearestDist = nil, math.huge
		for _, p in ipairs(lane.Pieces:GetChildren()) do
			local d = (p.Position - spot).Magnitude
			if p ~= target and d < nearestDist then nearest, nearestDist = p, d end
		end
		if nearest then table.insert(toBreak, nearest) end
	end
	for _, p in ipairs(toBreak) do
		blowUpPiece(lane, p)
	end
end

---------------------------------------------------------------------
-- TERMITES: every wood piece gets super weak for a while
---------------------------------------------------------------------
local function endTermites(lane)
	lane:SetAttribute("TermitesUntil", 0)
	for _, piece in ipairs(lane.Pieces:GetChildren()) do
		local bugs = piece:FindFirstChild("Termites")
		if bugs then
			bugs:Destroy()
			local def = BridgePieces[piece:GetAttribute("PieceId")]
			piece:SetAttribute("Strength", LaneService.strengthFor(lane, piece:GetAttribute("SlotName"), piece:GetAttribute("PieceId")))
			piece.Color = piece:GetAttribute("SkinColor") or def.Color -- keeps a Style Shop skin
		end
	end
end

local function sendTermites(lane)
	local info = SabotageItems.Termites
	local untilTime = now() + info.Duration
	lane:SetAttribute("TermitesUntil", untilTime)
	for _, piece in ipairs(lane.Pieces:GetChildren()) do
		local def = BridgePieces[piece:GetAttribute("PieceId")]
		if def and def.Resource == "Wood" and not piece:FindFirstChild("Termites") then
			piece:SetAttribute("Strength", info.WeakStrength)
			piece.Color = def.Color:Lerp(Color3.fromRGB(60, 40, 20), 0.45) -- looks chewed
			local bugs = Instance.new("ParticleEmitter")
			bugs.Name = "Termites"
			bugs.Color = ColorSequence.new(Color3.fromRGB(70, 45, 20))
			bugs.Size = NumberSequence.new(0.25)
			bugs.Rate = 12
			bugs.Lifetime = NumberRange.new(0.8, 1.4)
			bugs.Speed = NumberRange.new(0.5, 1.5)
			bugs.SpreadAngle = Vector2.new(180, 180)
			bugs.Acceleration = Vector3.new(0, -2, 0)
			bugs.Parent = piece
		end
	end
	Effects.playSound(SOUNDS.Munch, bridgeCenter(lane), 0.6, 1.6)
	task.delay(info.Duration, function()
		if lane:GetAttribute("TermitesUntil") == untilTime then
			endTermites(lane)
		end
	end)
end

---------------------------------------------------------------------
-- NUKE: siren + target marker, then everything goes. A Shield in time blocks it!
---------------------------------------------------------------------
local function launchNuke(lane, attacker)
	local info = SabotageItems.Nuke
	local ownerName = lane:GetAttribute("OwnerName")
	local resetCount = lane:GetAttribute("ResetCount")
	workspace:SetAttribute("NukeRound", workspace:GetAttribute("RoundNumber"))
	lane:SetAttribute("NukeAt", now() + info.Countdown)
	announceRemote:FireAllClients("NUKE INCOMING!", ("%s has %d seconds to buy a Shield!"):format(ownerName, info.Countdown), RED)

	local center = bridgeCenter(lane)
	-- big red target circle on the bridge
	local marker = Instance.new("Part")
	marker.Name = "NukeMarker"
	marker.Shape = Enum.PartType.Cylinder
	marker.Size = Vector3.new(0.3, 30, 30)
	marker.CFrame = CFrame.new(center + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.rad(90))
	marker.Color = Color3.fromRGB(255, 40, 40)
	marker.Material = Enum.Material.Neon
	marker.Transparency = 0.5
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.Parent = workspace
	-- the siren
	local sirenHolder = Instance.new("Part")
	sirenHolder.Transparency = 1; sirenHolder.Anchored = true; sirenHolder.CanCollide = false; sirenHolder.CanQuery = false
	sirenHolder.Position = center + Vector3.new(0, 6, 0)
	sirenHolder.Parent = workspace
	local siren = Instance.new("Sound")
	siren.SoundId = SOUNDS.Siren
	siren.Looped = true
	siren.Volume = 0.8
	siren.RollOffMaxDistance = 250
	siren.Parent = sirenHolder
	siren:Play()

	local function cleanup()
		marker:Destroy()
		sirenHolder:Destroy()
		lane:SetAttribute("NukeAt", 0)
	end

	-- countdown: the marker pulses; a shield (or a new round) stops it
	for _ = 1, info.Countdown * 2 do
		TweenService:Create(marker, TweenInfo.new(0.25), { Transparency = 0.15 }):Play()
		task.wait(0.25)
		TweenService:Create(marker, TweenInfo.new(0.25), { Transparency = 0.6 }):Play()
		task.wait(0.25)
		if lane:GetAttribute("ResetCount") ~= resetCount then
			cleanup()
			return
		end
		if isShielded(lane) then
			cleanup()
			announceRemote:FireAllClients("BLOCKED!", ("%s's shield stopped the nuke!"):format(ownerName), BLUE)
			return
		end
	end
	cleanup()

	-- KABOOM
	local flash = Instance.new("Part")
	flash.Shape = Enum.PartType.Ball
	flash.Size = Vector3.one * 4
	flash.Position = center
	flash.Color = Color3.fromRGB(255, 220, 140)
	flash.Material = Enum.Material.Neon
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanQuery = false
	flash.Parent = workspace
	TweenService:Create(flash, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 60, Transparency = 1, Color = Color3.fromRGB(255, 120, 40) }):Play()
	Debris:AddItem(flash, 1)
	boom(center, 20, 0.6)
	for _, offset in ipairs({ Vector3.new(-6, 4, -8), Vector3.new(6, 6, 6), Vector3.new(0, 10, 0) }) do
		task.delay(0.15, Effects.dust, center + offset, Color3.fromRGB(110, 100, 90), 30, 12)
	end
	for _, piece in ipairs(lane.Pieces:GetChildren()) do
		blowUpPiece(lane, piece)
	end
	giveShield(lane, SabotageItems.HitShieldTime)
	tell(LaneService.getOwner(lane), "Your bridge got nuked!", "Use a Repair Kit or rebuild. You're shielded for a bit.", RED)
end

---------------------------------------------------------------------
-- Requests from the Sabotage window
---------------------------------------------------------------------
local function tryAttack(player, myLane, targetIndex, attackId)
	local item = SabotageItems[attackId]
	if type(attackId) ~= "string" or not table.find(SabotageItems.AttackOrder, attackId) then return end
	if type(targetIndex) ~= "number" then return end
	local target = LaneService.getLane(targetIndex)
	if not target or target == myLane or target:GetAttribute("Owner") == 0 then return end
	local targetName = target:GetAttribute("OwnerName")

	if isShielded(target) then
		tell(player, "Shielded!", targetName .. "'s bridge is protected right now.", BLUE)
		return
	end
	if (target:GetAttribute("NukeAt") or 0) > now() then
		tell(player, "Wait!", "A nuke is already on its way there.", YELLOW)
		return
	end
	if attackId == "Nuke" and workspace:GetAttribute("NukeRound") == workspace:GetAttribute("RoundNumber") then
		tell(player, "No more nukes!", "Only one nuke per round.", YELLOW)
		return
	end
	if attackId ~= "Termites" and #target.Pieces:GetChildren() == 0 then
		tell(player, "Nothing to hit!", targetName .. " hasn't built anything yet.", YELLOW)
		return
	end
	if attackId == "Termites" then
		local hasWood = false
		for _, p in ipairs(target.Pieces:GetChildren()) do
			if p:GetAttribute("PieceId") == "WoodPlank" then hasWood = true break end
		end
		if not hasWood then
			tell(player, "No wood there!", "Termites only eat Wood Planks.", YELLOW)
			return
		end
	end

	local price = SabotageItems.getAttackPrice(attackId, target, lanesFolder)
	local coins = getCoins(player)
	if not coins or coins.Value < price then
		tell(player, "Not enough coins", ("You need %d coins."):format(price), YELLOW)
		return
	end
	coins.Value -= price

	tell(player, item.Title .. " sent!", ("It's heading for %s's bridge!"):format(targetName), GREEN)
	-- everyone sees it in chat: "[SABOTAGE] Sam used Bomb on Alex's bridge!"
	chatRemote:FireAllClients(("[SABOTAGE] %s used %s on %s's bridge!"):format(player.DisplayName, item.Title, targetName), RED)
	local victim = LaneService.getOwner(target)
	if attackId == "Bomb" then
		tell(victim, "INCOMING BOMB!", player.DisplayName .. " threw a bomb at your bridge!", RED)
		task.spawn(function()
			dropBomb(target)
			giveShield(target, SabotageItems.HitShieldTime)
		end)
	elseif attackId == "Termites" then
		tell(victim, "TERMITES!", player.DisplayName .. " sent termites! Your wood is weak for 20s.", RED)
		sendTermites(target)
		giveShield(target, SabotageItems.HitShieldTime)
	elseif attackId == "Nuke" then
		task.spawn(launchNuke, target, player)
	end
end

local function tryDefense(player, myLane, defenseId)
	local item = SabotageItems[defenseId]
	if type(defenseId) ~= "string" or not table.find(SabotageItems.DefenseOrder, defenseId) then return end
	local coins = getCoins(player)

	if defenseId == "Repair" then
		-- only charge if there is something to fix
		local list = lostPieces[myLane] or {}
		local fixable = {}
		for i = #list, 1, -1 do -- newest first
			local entry = list[i]
			local slot = myLane.Slots:FindFirstChild(entry.slot)
			if slot and not slot:GetAttribute("PieceId") and #fixable < item.MaxPieces then
				table.insert(fixable, { slot = slot, pieceId = entry.pieceId, index = i })
			end
		end
		if #fixable == 0 then
			tell(player, "Nothing to repair", "Repair Kits fix pieces lost to attacks.", YELLOW)
			return
		end
		if not coins or coins.Value < item.Price then
			tell(player, "Not enough coins", ("You need %d coins."):format(item.Price), YELLOW)
			return
		end
		coins.Value -= item.Price
		table.sort(fixable, function(x, y) return x.index > y.index end)
		for _, fix in ipairs(fixable) do
			table.remove(list, fix.index)
			LaneService.buildPiece(myLane, fix.slot, fix.pieceId)
			Effects.dust(fix.slot.Position + Vector3.new(0, 0.5, 0), Color3.fromRGB(150, 230, 150), 8, 2.5)
		end
		tell(player, "Repaired!", ("%d pieces are back."):format(#fixable), GREEN)
		return
	end

	-- Shield
	if not coins or coins.Value < item.Price then
		tell(player, "Not enough coins", ("You need %d coins."):format(item.Price), YELLOW)
		return
	end
	coins.Value -= item.Price
	giveShield(myLane, item.Duration)
	tell(player, "Shield up!", ("Your bridge is safe for %d seconds."):format(item.Duration), BLUE)
end

remote.OnServerEvent:Connect(function(player, action, a, b)
	if workspace:GetAttribute("RoundState") ~= "Playing" then
		tell(player, "Not yet!", "Sabotage opens when the round starts.", YELLOW)
		return
	end
	local t = os.clock()
	if lastAction[player] and t - lastAction[player] < 1 then return end
	lastAction[player] = t
	local myLane = LaneService.getPlayerLane(player)
	if not myLane then return end
	if action == "Attack" then
		tryAttack(player, myLane, a, b)
	elseif action == "Defend" then
		tryDefense(player, myLane, a)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastAction[player] = nil
end)

---------------------------------------------------------------------
-- Shield bubbles: show a glowing dome over every shielded bridge
---------------------------------------------------------------------
local function makeDome(lane)
	local dome = Instance.new("Part")
	dome.Name = "ShieldDome"
	dome.Size = Vector3.new(22, 18, 42)
	dome.Position = bridgeCenter(lane) + Vector3.new(0, 1, 0)
	dome.Color = Color3.fromRGB(120, 200, 255)
	dome.Material = Enum.Material.ForceField
	dome.Anchored = true
	dome.CanCollide = false
	dome.CanQuery = false
	dome.CanTouch = false
	dome.CastShadow = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = dome
	dome.Parent = lane
	return dome
end

task.spawn(function()
	while true do
		for _, lane in ipairs(lanesFolder:GetChildren()) do
			local dome = lane:FindFirstChild("ShieldDome")
			if isShielded(lane) and not dome then
				makeDome(lane)
			elseif not isShielded(lane) and dome then
				dome:Destroy()
			end
		end
		task.wait(0.25)
	end
end)

-- A new round (or a player leaving) resets the lane: forget its lost pieces
for _, lane in ipairs(lanesFolder:GetChildren()) do
	lane:GetAttributeChangedSignal("ResetCount"):Connect(function()
		lostPieces[lane] = nil
	end)
end
