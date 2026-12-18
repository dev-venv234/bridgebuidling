-- Waves: press "Send Wave!" and ONE vehicle drives across YOUR bridge (your lane).
--   * Every square under the vehicle needs a piece, or it falls in (SPLASH!).
--   * Close to a piece's Strength (70-100%)? It creaks, wobbles and glows orange, but holds.
--   * Heavier than a piece's Strength? That piece SNAPS into chunks (CRASH!), and the owner
--     gets a slow-motion replay that says which piece would have held.
--   * Get it across and you earn coins, then your next wave unlocks.
--   * Beat the last wave (the Giant Robot) first to win the round! (RoundService handles the win)
-- The looks and sounds of all this live in the BridgeFX module.
-- Waves only work while the round is "Playing".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local WaveList = require(ReplicatedStorage.WaveList)
local BridgePieces = require(ReplicatedStorage.BridgePieces)
local Effects = require(ServerScriptService.Gathering.Effects)
local LaneService = require(ServerScriptService.LaneService)
local RoundService = require(ServerScriptService.RoundService)
local BridgeFX = require(ServerScriptService.BridgeFX)
local CosmeticFX = require(ServerScriptService.CosmeticFX) -- vehicle skins from the shop

local remotes = ReplicatedStorage.Remotes

-- Where things are (see CLAUDE.md for the map). X positions are relative to the lane's center.
local START_Z = 50        -- vehicles appear on the near cliff
local END_Z = 114         -- ...and are safe once they reach the far cliff
local DECK_Y = 8          -- top of the cliffs and the bridge
local GAP_START_Z = 70    -- first bridge row starts here
local ROW_LENGTH = 4
local ROWS = 6
local LANE_OFFSETS = { -4, 0, 4 } -- the 3 columns of squares, left to right
local COLUMN_HALF = 2

local SLOWMO_TIME = 1.5   -- seconds of slow motion when your bridge breaks

local SOUNDS = {
	Horn = "rbxassetid://9114402335",
	Stomp = "rbxassetid://138533090376585",
}
local GOLD = Color3.fromRGB(255, 215, 60)
local GREEN = Color3.fromRGB(120, 235, 110)
local RED = Color3.fromRGB(255, 110, 100)
local CONFETTI = {
	Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 210, 60), Color3.fromRGB(90, 200, 255),
	Color3.fromRGB(120, 235, 110), Color3.fromRGB(220, 120, 255),
}

---------------------------------------------------------------------
-- Little helpers
---------------------------------------------------------------------
local function announceTo(player, title, subtitle, color)
	if player and player.Parent then
		remotes.Announce:FireClient(player, title, subtitle, color)
	end
end

local function giveCoins(player, amount)
	local stats = player and player:FindFirstChild("leaderstats")
	if stats and stats:FindFirstChild("Coins") then
		stats.Coins.Value += amount
	end
end

-- A floating name tag like "Car - weight 40"
local function addNameTag(vehicle, info)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(200, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, vehicle:GetExtentsSize().Y + 2, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Adornee = vehicle.PrimaryPart
	gui.Parent = vehicle
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = ("%s - weight %d"):format(info.Name, info.Weight)
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Parent = label
end

---------------------------------------------------------------------
-- What is under the vehicle right now?
-- Returns: hole (true/false), weakPieces (pieces that are too weak),
--          heavyLoad ([piece] = how much of its Strength is used, like 0.8 = 80%)
---------------------------------------------------------------------
local function checkUnder(lane, info, z)
	local hole = false
	local weakPieces = {}
	local heavyLoad = {}
	-- the middle half of the vehicle is what presses on the bridge
	local zMin, zMax = z - info.Length / 4, z + info.Length / 4
	local xMin, xMax = -info.Width / 2 + 0.3, info.Width / 2 - 0.3

	for row = 1, ROWS do
		local rowStart = GAP_START_Z + (row - 1) * ROW_LENGTH
		local rowEnd = rowStart + ROW_LENGTH
		if zMax > rowStart and zMin < rowEnd then
			for column, offsetX in ipairs(LANE_OFFSETS) do
				if xMax > offsetX - COLUMN_HALF and xMin < offsetX + COLUMN_HALF then
					local piece = lane.Pieces:FindFirstChild(("Slot_%d_%d"):format(row, column))
					if not piece then
						hole = true
					else
						local load = info.Weight / piece:GetAttribute("Strength")
						if load > 1 then
							table.insert(weakPieces, piece) -- too heavy: it will snap
						elseif load >= BridgeFX.STRESS_START then
							heavyLoad[piece] = load -- holding... but only just!
						end
					end
				end
			end
		end
	end
	return hole, weakPieces, heavyLoad
end

---------------------------------------------------------------------
-- The vehicle falls into the river (BridgeFX handles slow motion + splash)
---------------------------------------------------------------------
local function dropVehicle(vehicle, info)
	for _, p in ipairs(vehicle:GetDescendants()) do
		if p:IsA("BasePart") then p.CanCollide = true end
	end
	local root = vehicle.PrimaryPart
	root.Anchored = false -- gravity takes over!
	root.AssemblyLinearVelocity = Vector3.new(0, -2, info.Speed * 0.5)
	root.AssemblyAngularVelocity = Vector3.new(math.random(-2, 2), 0, math.random(-2, 2))
	Debris:AddItem(vehicle, 6)
	return { root = root, model = vehicle, big = true }
end

-- Moving parts: wheels ROLL (welds named "SpinWeld") and the Person's legs/arms
-- SWING (welds named "SwingWeld"). We turn each weld a little every frame.
local function findMovers(vehicle)
	local movers = {}
	for _, weld in ipairs(vehicle:GetDescendants()) do
		if weld:IsA("Weld") and (weld.Name == "SpinWeld" or weld.Name == "SwingWeld") then
			table.insert(movers, { weld = weld, base = weld.C0 })
		end
	end
	return movers
end

local function animateMovers(movers, distance, time)
	for _, m in ipairs(movers) do
		local weld = m.weld
		if weld.Name == "SpinWeld" then
			-- rolled distance / wheel radius = how far the wheel turned
			weld.C0 = m.base * CFrame.Angles(distance / weld:GetAttribute("Radius"), 0, 0)
		else
			-- swing back and forth around the hip/shoulder
			local pivotY = weld:GetAttribute("PivotY")
			local angle = math.sin(time * weld:GetAttribute("Speed") + weld:GetAttribute("Phase")) * math.rad(weld:GetAttribute("Amp"))
			weld.C0 = m.base * CFrame.new(0, pivotY, 0) * CFrame.Angles(angle, 0, 0) * CFrame.new(0, -pivotY, 0)
		end
	end
end

-- "A" or "An"? (An Iron Plate, A Steel Plate)
local function aOrAn(name)
	return (name:sub(1, 1):match("[AEIOUaeiou]") and "An " or "A ") .. name
end

---------------------------------------------------------------------
-- One wave on one lane, from start to finish
---------------------------------------------------------------------
local function runWave(lane, player)
	local waveNumber = lane:GetAttribute("Wave")
	local info = WaveList[waveNumber]
	local centerX = lane:GetAttribute("CenterX")
	local resetCount = lane:GetAttribute("ResetCount")
	-- if a new round starts (or the player leaves) the lane is reset: stop this wave
	local function laneWasReset()
		return lane:GetAttribute("ResetCount") ~= resetCount
	end

	if info.Boss then
		announceTo(player, "BOSS WAVE!", ("The %s is coming! Weight %d!"):format(info.Name:upper(), info.Weight), Color3.fromRGB(255, 90, 70))
	else
		announceTo(player, ("Wave %d: %s!"):format(waveNumber, info.Name), ("Weight %d - is your bridge strong enough?"):format(info.Weight), Color3.new(1, 1, 1))
	end

	-- Spawn the vehicle on the near cliff of this lane
	local vehicle = ServerStorage.Vehicles[info.Name]:Clone()
	CosmeticFX.applyVehicleSkin(vehicle, CosmeticFX.wearing(player, "VehicleSkin"))
	addNameTag(vehicle, info)
	vehicle:PivotTo(CFrame.new(centerX, DECK_Y, START_Z))
	vehicle.Parent = workspace
	Effects.dust(Vector3.new(centerX, DECK_Y + 1, START_Z), Color3.fromRGB(230, 230, 230), 15, 4)
	Effects.playSound(SOUNDS.Horn, Vector3.new(centerX, DECK_Y + 2, START_Z), info.Boss and 1 or 0.7, info.Boss and 0.55 or 1) -- bosses honk LOW
	task.wait(1.2)

	-- Drive forward a little every frame and check the bridge underneath
	local z = START_Z
	local timeDriving = 0
	local result = "crossed"
	local weakPieces = {}
	local lastStep = 0 -- for the robot's stomping
	local creaking = {} -- pieces that are creaking under the vehicle right now
	local movers = findMovers(vehicle)
	local function relaxAll()
		for piece in pairs(creaking) do BridgeFX.relax(piece) end
		creaking = {}
	end
	while z < END_Z do
		local dt = RunService.Heartbeat:Wait()
		if laneWasReset() then
			relaxAll()
			vehicle:Destroy()
			return
		end
		timeDriving += dt
		z += info.Speed * dt
		-- bounce as it moves (bosses bounce bigger and slower)
		local speed = info.BounceSpeed or 10
		local bounce = math.abs(math.sin(timeDriving * speed)) * (info.Bounce or 0.15)
		local sway = info.Stomp and math.sin(timeDriving * speed) * 0.05 or 0
		vehicle:PivotTo(CFrame.new(centerX, DECK_Y + bounce, z) * CFrame.Angles(0, 0, sway))
		animateMovers(movers, z - START_Z, timeDriving)
		-- STOMP! every time the robot's foot comes down
		local step = math.floor(timeDriving * speed / math.pi)
		if info.Stomp and step ~= lastStep then
			lastStep = step
			Effects.playSound(SOUNDS.Stomp, Vector3.new(centerX, DECK_Y, z), 0.5, 0.45)
			Effects.dust(Vector3.new(centerX, DECK_Y + 0.5, z), Color3.fromRGB(200, 190, 170), 10, 4)
		end

		local hole, heavyLoad
		hole, weakPieces, heavyLoad = checkUnder(lane, info, z)
		-- heavy (70-100%): creak + wobble. Pieces the vehicle has left spring back.
		for piece, load in pairs(heavyLoad) do
			BridgeFX.setStress(piece, load)
			creaking[piece] = true
		end
		for piece in pairs(creaking) do
			if not heavyLoad[piece] then
				BridgeFX.relax(piece)
				creaking[piece] = nil
			end
		end
		if #weakPieces > 0 then
			result = "crash"
			break
		elseif hole then
			result = "hole"
			break
		end
	end

	relaxAll() -- whatever happened, the wobbling stops now

	if result == "crossed" then
		-- Hooray! Coins and confetti
		local spot = Vector3.new(centerX, DECK_Y + 3, END_Z)
		giveCoins(player, info.Coins)
		Effects.playSound(SOUNDS.Horn, spot, 0.8, 1.15)
		Effects.chips(spot, Vector3.zero, CONFETTI, 25, 0.5, Enum.Material.SmoothPlastic)
		Effects.popup(spot + Vector3.new(0, 3, 0), ("+%d Coins"):format(info.Coins), GOLD)
		task.delay(1, function()
			if vehicle.Parent then
				Effects.dust(vehicle:GetPivot().Position + Vector3.new(0, 2, 0), Color3.new(1, 1, 1), 15, 4)
				vehicle:Destroy()
			end
		end)

		if waveNumber >= #WaveList then
			RoundService.reportWin(lane, player) -- you beat the Tank! The round handles the rest.
		else
			announceTo(player, ("Wave %d cleared!"):format(waveNumber), ("+%d coins. Next up: %s"):format(info.Coins, WaveList[waveNumber + 1].Name), GREEN)
			lane:SetAttribute("Wave", waveNumber + 1)
		end
	elseif result == "crash" then
		-- Too heavy: remember what broke (for the message), then SNAP!
		local broken = weakPieces[1]
		local pieceId = broken:GetAttribute("PieceId")
		local slotName = broken:GetAttribute("SlotName")
		local strength = broken:GetAttribute("Strength")
		local def = BridgePieces[pieceId]

		local falling = {}
		local focus = Vector3.zero -- the middle of the break (the camera looks here)
		for _, piece in ipairs(weakPieces) do
			focus += piece.Position
			for _, chunk in ipairs(BridgeFX.snap(lane, piece)) do
				table.insert(falling, { root = chunk })
			end
		end
		focus /= #weakPieces
		table.insert(falling, dropVehicle(vehicle, info))
		BridgeFX.fall(falling, SLOWMO_TIME) -- everything drops in slow motion

		-- Tell the owner what happened, and which piece would have held
		local holdText, tipText
		if strength < def.Strength then
			holdText = "Termites made your wood weak!" -- it would have held without them
		else
			local holds, withPillar = BridgeFX.wouldHold(lane, slotName, info.Weight)
			holdText = aOrAn(holds) .. " would have held it!"
			if withPillar then
				local thing = aOrAn(withPillar) -- "A Stone Slab" -> "a Stone Slab"
				tipText = "Or " .. thing:sub(1, 1):lower() .. thing:sub(2) .. " on a Pillar!"
			end
		end
		local weightText = ("%s weighs %d - your %s holds %d"):format(info.Name, info.Weight, def.DisplayName, strength)
		if player and player.Parent then
			remotes.CrashCam:FireClient(player, focus, weightText, holdText, tipText)
		end
	else
		-- A hole in the bridge (no slow motion: nothing broke)
		BridgeFX.fall({ dropVehicle(vehicle, info) }, 0)
		announceTo(player, "SPLASH!", ("There's a hole! Fill every square the %s drives over."):format(info.Name), RED)
	end

	task.wait(3)
	if not laneWasReset() then
		lane:SetAttribute("Phase", "Build")
	end
end

---------------------------------------------------------------------
-- The "Send Wave!" button
---------------------------------------------------------------------
remotes.SendWave.OnServerEvent:Connect(function(player)
	local lane = LaneService.getPlayerLane(player)
	if not lane then return end
	if workspace:GetAttribute("RoundState") ~= "Playing" then
		announceTo(player, "Not yet!", "Waves unlock when the round starts.", Color3.fromRGB(255, 220, 120))
		return
	end
	if lane:GetAttribute("Phase") ~= "Build" then return end -- a wave is already going
	lane:SetAttribute("Phase", "Wave")
	task.spawn(runWave, lane, player)
end)
