-- BridgeFX: how the bridge LOOKS and SOUNDS when vehicles drive on it.
-- (Waves decides WHAT happens. This module makes it feel good.)
--
--   BridgeFX.setStress(piece, ratio)  -> heavy load (70-100% of Strength): creak, wobble, orange
--   BridgeFX.relax(piece)              -> the load is gone: spring back to normal
--   BridgeFX.snap(lane, piece)         -> too heavy: break into 4-6 chunks, returns the chunks
--   BridgeFX.fall(items, slowTime)     -> things fall into the river (in slow motion at first)
--   BridgeFX.wouldHold(lane, slotName, weight) -> which piece would have been strong enough?

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local BridgePieces = require(ReplicatedStorage.BridgePieces)
local Effects = require(ServerScriptService.Gathering.Effects)
local LaneService = require(ServerScriptService.LaneService)
local CosmeticFX = require(ServerScriptService.CosmeticFX) -- Style Shop crash effects

local BridgeFX = {}

----------------------------------------------------------------
-- SETTINGS
----------------------------------------------------------------
BridgeFX.STRESS_START = 0.7 -- at 70% of a piece's Strength it starts to creak
BridgeFX.SLOW = 0.15        -- slow motion speed (0.15 = about 7 times slower)
local WATER_Y = 4           -- top of the river water
local ORANGE = Color3.fromRGB(255, 120, 30)

-- Sounds for each Family (see BridgePieces). All from Pro Sound Effects.
local SOUNDS = {
	Creak = "rbxassetid://9126263691", -- wood groan / creak
	Snap = {
		Wood = "rbxassetid://9120963881",    -- wood splintering under a truck
		Stone = "rbxassetid://9118585250",   -- big rock crack
		Metal = "rbxassetid://9116617045",   -- metal clank
		Crystal = "rbxassetid://9116384473", -- magic burst
	},
	Splash = "rbxassetid://9125703162",
}
-- the same creak sounds different for each material
local CREAK_PITCH = { Wood = 1, Stone = 0.7, Metal = 0.5, Crystal = 1.5 }

local function familyOf(piece)
	local def = BridgePieces[piece:GetAttribute("PieceId")]
	return (def and def.Family) or "Stone"
end

----------------------------------------------------------------
-- STRESS: creak, wobble and turn orange (but hold!)
----------------------------------------------------------------
local stressed = {} -- [piece] = { base = CFrame, color = Color3, amount = 0..1, started = time }

function BridgeFX.setStress(piece, ratio)
	-- how close to breaking: 0 at 70%, 1 at 100%
	local amount = math.clamp((ratio - BridgeFX.STRESS_START) / (1 - BridgeFX.STRESS_START), 0, 1)
	local info = stressed[piece]
	if info then
		info.amount = amount -- already creaking: just update how much
		return
	end
	stressed[piece] = { base = piece.CFrame, color = piece.Color, amount = amount, started = os.clock() }
	-- first moment of stress: CREAK, and a little dust drops off the bottom
	local family = familyOf(piece)
	Effects.playSound(SOUNDS.Creak, piece.Position, 0.7 + amount * 0.5, CREAK_PITCH[family] * (0.95 + math.random() * 0.1))
	Effects.dust(piece.Position - Vector3.new(0, 0.8, 0), Color3.fromRGB(190, 175, 150), 6, 1.5)
end

function BridgeFX.relax(piece)
	local info = stressed[piece]
	if not info then return end
	stressed[piece] = nil
	if piece.Parent and piece.Anchored then
		-- spring back into place (Back easing overshoots a tiny bit: boing!)
		TweenService:Create(piece, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			CFrame = info.base,
			Color = info.color,
		}):Play()
	end
end

-- Every frame: wobble and tint all the creaking pieces
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for piece, info in pairs(stressed) do
		-- the piece is gone or got blasted off the bridge: forget it
		if not piece.Parent or piece.Parent.Name ~= "Pieces" or not piece.Anchored then
			stressed[piece] = nil
			continue
		end
		local t = now - info.started
		local a = info.amount
		local sag = 0.06 + 0.14 * a                         -- bends down under the weight
		local shake = math.sin(t * 30) * (0.02 + 0.05 * a)  -- trembles
		local tilt = math.rad(0.5 + 1.5 * a)
		piece.CFrame = info.base
			* CFrame.new(0, -sag + shake, 0)
			* CFrame.Angles(math.sin(t * 23) * tilt, 0, math.cos(t * 19) * tilt)
		-- glows orange, pulsing faster when it's close to breaking
		local glow = 0.5 + 0.3 * a + math.sin(t * (8 + 8 * a)) * 0.1
		piece.Color = info.color:Lerp(ORANGE, glow)
	end
end)

----------------------------------------------------------------
-- SNAP: the piece breaks into 4-6 chunks
----------------------------------------------------------------
-- Cut the piece into a grid: 2x2 = 4 chunks, 3x2 = 6 chunks (5 = two of them stay stuck together)
local function cutPositions(count, length)
	local cuts = { -length / 2 }
	for i = 1, count - 1 do
		local even = -length / 2 + length * i / count
		table.insert(cuts, even + (math.random() - 0.5) * length * 0.25) -- wonky cuts look broken
	end
	table.insert(cuts, length / 2)
	return cuts
end

function BridgeFX.snap(lane, piece)
	stressed[piece] = nil
	local family = familyOf(piece)
	local size, cf = piece.Size, piece.CFrame
	local center = piece.Position

	-- the square is empty again
	local slot = lane.Slots:FindFirstChild(piece:GetAttribute("SlotName") or "")
	if slot then
		slot:SetAttribute("PieceId", nil)
		slot.Transparency = 0.8
	end

	-- CRACK! (each material has its own sound) + a burst of little bits
	Effects.playSound(SOUNDS.Snap[family], center, 1, 0.85 + math.random() * 0.15)
	Effects.chips(center, Vector3.zero, { piece.Color, piece.Color:Lerp(Color3.new(0, 0, 0), 0.3) }, 6, 0.5, piece.Material)
	Effects.dust(center, Color3.fromRGB(200, 190, 170), 12, 3)
	CosmeticFX.crash(lane, center) -- fireworks or rubber ducks, if the owner bought them

	-- how many chunks: 4, 5 or 6
	local count = math.random(4, 6)
	local xCuts = cutPositions(count == 4 and 2 or 3, size.X)
	local zCuts = cutPositions(2, size.Z)
	local cells = {}
	for ix = 1, #xCuts - 1 do
		for iz = 1, #zCuts - 1 do
			table.insert(cells, { x0 = xCuts[ix], x1 = xCuts[ix + 1], z0 = zCuts[iz], z1 = zCuts[iz + 1] })
		end
	end
	if count == 5 then -- glue the last two cells together
		local a, b = cells[#cells - 1], table.remove(cells)
		a.x0, a.x1 = math.min(a.x0, b.x0), math.max(a.x1, b.x1)
		a.z0, a.z1 = math.min(a.z0, b.z0), math.max(a.z1, b.z1)
	end

	local chunks = {}
	for _, cell in ipairs(cells) do
		local chunk = Instance.new("Part")
		chunk.Name = "BridgeChunk"
		chunk.Size = Vector3.new(cell.x1 - cell.x0 - 0.08, size.Y * (0.75 + math.random() * 0.25), cell.z1 - cell.z0 - 0.08)
		local offset = Vector3.new((cell.x0 + cell.x1) / 2, 0, (cell.z0 + cell.z1) / 2)
		chunk.CFrame = cf * CFrame.new(offset) * CFrame.Angles(math.rad(math.random(-8, 8)), math.rad(math.random(-8, 8)), math.rad(math.random(-8, 8)))
		chunk.Color = piece.Color
		chunk.Material = piece.Material
		chunk.Transparency = piece.Transparency
		chunk.CanQuery = false
		chunk.CanTouch = false
		-- fly apart from the middle, mostly downward (the vehicle is pushing down!)
		local out = Vector3.new(offset.X, 0, offset.Z)
		out = out.Magnitude > 0.01 and out.Unit or Vector3.new(1, 0, 0)
		chunk.AssemblyLinearVelocity = out * (3 + math.random() * 4) + Vector3.new(0, math.random(-4, 5), 0)
		chunk.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 10
		chunk.Parent = workspace
		table.insert(chunks, chunk)
		-- fade away after a while (wood chunks float for a bit first)
		task.delay(5, function()
			if chunk.Parent then
				TweenService:Create(chunk, TweenInfo.new(1), { Transparency = 1 }):Play()
			end
		end)
		Debris:AddItem(chunk, 6.2)
	end
	piece:Destroy()
	return chunks
end

----------------------------------------------------------------
-- FALL: things drop into the river. Slow motion first, then normal speed.
-- Roblox can't slow down time, so we fake it:
--   * every speed is multiplied by SLOW
--   * a force pushes UP almost as hard as gravity pulls DOWN, so they fall gently
-- When slow motion ends (or they hit the water) the speeds go back to normal.
----------------------------------------------------------------
local function startSlow(entry)
	local root = entry.root
	local s = BridgeFX.SLOW
	root.AssemblyLinearVelocity *= s
	root.AssemblyAngularVelocity *= s
	local attach = Instance.new("Attachment")
	attach.Name = "SlowMoAttachment"
	attach.Parent = root
	local force = Instance.new("VectorForce")
	force.Name = "SlowMo"
	force.Attachment0 = attach
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	-- real slow motion makes gravity feel weaker by s*s (that's how time works!)
	force.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * (1 - s * s), 0)
	force.Parent = root
	entry.slowParts = { attach, force }
end

local function endSlow(entry)
	if not entry.slowParts then return end
	for _, thing in ipairs(entry.slowParts) do thing:Destroy() end
	entry.slowParts = nil
	local root = entry.root
	if root.Parent then
		local s = BridgeFX.SLOW
		local v = root.AssemblyLinearVelocity / s
		local w = root.AssemblyAngularVelocity / s
		root.AssemblyLinearVelocity = v.Magnitude > 80 and v.Unit * 80 or v
		root.AssemblyAngularVelocity = w.Magnitude > 25 and w.Unit * 25 or w
	end
end

-- items = list of { root = part, model = (optional model), big = true/false }
-- slowTime = seconds of slow motion (0 = none)
function BridgeFX.fall(items, slowTime)
	local list = {}
	for _, item in ipairs(items) do
		if item.root and item.root.Parent then
			pcall(function() item.root:SetNetworkOwner(nil) end) -- the server moves it, so everyone sees the same thing
			local entry = { root = item.root, model = item.model, big = item.big }
			if slowTime > 0 then startSlow(entry) end
			table.insert(list, entry)
		end
	end

	local started = os.clock()
	local smallSplashSound = false
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - started
		local busy = false
		for _, entry in ipairs(list) do
			if entry.done then continue end
			local root = entry.root
			if not root.Parent then
				entry.done = true
				continue
			end
			local bottomY = entry.model and entry.model:GetPivot().Position.Y or root.Position.Y
			local inWater = bottomY < WATER_Y + 0.3
			if t > slowTime or inWater then
				endSlow(entry) -- back to normal speed
			end
			if inWater then
				entry.done = true
				-- SPLASH!
				local spot = Vector3.new(root.Position.X, WATER_Y, root.Position.Z)
				if entry.big then
					Effects.playSound(SOUNDS.Splash, spot, 1)
					Effects.dust(spot, Color3.fromRGB(200, 235, 255), 30, 6)
				else
					Effects.dust(spot, Color3.fromRGB(210, 240, 255), 6, 2)
					if not smallSplashSound then
						smallSplashSound = true
						Effects.playSound(SOUNDS.Splash, spot, 0.35, 1.4)
					end
				end
			elseif t > 8 then
				entry.done = true -- stuck somewhere: stop watching it
				endSlow(entry)
			end
			if not entry.done then busy = true end
		end
		if not busy then connection:Disconnect() end
	end)
end

----------------------------------------------------------------
-- Which piece would have been strong enough for this square?
-- Returns the name (like "Iron Plate") and, if there's no pillar here,
-- a cheaper piece that would hold WITH a pillar under it.
----------------------------------------------------------------
function BridgeFX.wouldHold(lane, slotName, weight)
	local holds, withPillar
	local slot = lane.Slots:FindFirstChild(slotName)
	local hasPillar = slot and slot:GetAttribute("Pillar")
	for _, id in ipairs(BridgePieces.Order) do
		local def = BridgePieces[id]
		if def.Kind ~= "Support" then
			if not holds and LaneService.strengthFor(lane, slotName, id) >= weight then
				holds = def.DisplayName
			end
			if not withPillar and not hasPillar and def.Strength * BridgePieces.Pillar.Multiplier >= weight then
				withPillar = def.DisplayName
			end
		end
	end
	if withPillar == holds then withPillar = nil end -- no cheaper trick
	return holds, withPillar
end

return BridgeFX
