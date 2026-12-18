-- CosmeticFX: what Style Shop items LOOK like in the world.
--   CosmeticFX.applySkin(piece, skinId)  -> paint a bridge piece (or back to normal if skinId is nil)
--   CosmeticFX.crash(lane, position)     -> the lane owner's crash effect (fireworks / ducks)
-- Only looks! Nothing here changes Strength or coins.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local BridgePieces = require(ReplicatedStorage.BridgePieces)
local Effects = require(ServerScriptService.Gathering.Effects)

local CosmeticFX = {}

local SOUNDS = {
	Pop = "rbxassetid://138533090376585",    -- the boom, played high = firework pop
	Squeak = "rbxassetid://9125994778",      -- squeaky toy (Pro Sound Effects)
}

-- Does this player own AND wear an item of this kind? Returns the item id.
function CosmeticFX.wearing(player, kind)
	if not player then return nil end
	local id = player:GetAttribute("Equip_" .. kind)
	if id and player:GetAttribute("Owns_" .. id) then
		return id
	end
	return nil
end

----------------------------------------------------------------
-- Bridge skins: new colors, same material (so you can still tell wood from steel)
----------------------------------------------------------------
local function skinColor(skinId, slotName, baseColor)
	local row, column = string.match(slotName or "", "Slot_(%d+)_(%d+)")
	row, column = tonumber(row) or 1, tonumber(column) or 1
	if skinId == "GoldBridge" then
		return Color3.fromRGB(255, 196, 50):Lerp(baseColor, 0.2)
	elseif skinId == "RainbowBridge" then
		return Color3.fromHSV(((row - 1) / 6) % 1, 0.6, 1) -- each row a different color
	elseif skinId == "CandyBridge" then
		return ((row + column) % 2 == 0) and Color3.fromRGB(255, 130, 190) or Color3.fromRGB(255, 245, 248)
	elseif skinId == "NeonBridge" then
		return Color3.fromHSV(((column - 1) / 3) % 1, 0.9, 1):Lerp(baseColor, 0.15) -- each column a neon color
	elseif skinId == "IceBridge" then
		return Color3.fromRGB(170, 225, 255):Lerp(baseColor, 0.25)
	elseif skinId == "LavaBridge" then
		return ((row % 2 == 0) and Color3.fromRGB(255, 120, 30) or Color3.fromRGB(220, 50, 20)):Lerp(baseColor, 0.2)
	elseif skinId == "StreakBridge" then
		return (row % 2 == 0) and Color3.fromRGB(150, 90, 230) or Color3.fromRGB(50, 200, 190)
	elseif skinId == "VIPGold" then
		return Color3.fromRGB(255, 200, 60):Lerp(baseColor, 0.15)
	elseif skinId == "OakBridge" then
		return Color3.fromRGB(150, 105, 60):Lerp(baseColor, 0.3)
	elseif skinId == "SteelBridge" then
		return Color3.fromRGB(125, 145, 165):Lerp(baseColor, 0.3)
	elseif skinId == "MarbleBridge" then
		return Color3.fromRGB(240, 240, 245):Lerp(baseColor, 0.15)
	elseif skinId == "MasterGold" then
		return Color3.fromRGB(255, 200, 60):Lerp(baseColor, 0.1)
	end
	return nil
end

function CosmeticFX.applySkin(piece, skinId)
	local def = BridgePieces[piece:GetAttribute("PieceId")]
	if not def then return end
	local color = skinId and skinColor(skinId, piece:GetAttribute("SlotName"), def.Color)
	piece:SetAttribute("SkinColor", color) -- remembered so termites can put it back later
	if not piece:FindFirstChild("Termites") then -- chewed wood keeps its chewed look for now
		piece.Color = color or def.Color
	end
	piece.Reflectance = (skinId == "GoldBridge" or skinId == "VIPGold" or skinId == "MasterGold") and 0.15 or 0
end

----------------------------------------------------------------
-- Vehicle skins: tint the vehicle driving over the owner's bridge
----------------------------------------------------------------
function CosmeticFX.applyVehicleSkin(vehicle, skinId)
	if not skinId then return end
	for _, part in ipairs(vehicle:GetDescendants()) do
		if part:IsA("BasePart") then
			if skinId == "RedRacer" then
				part.Color = part.Color:Lerp(Color3.fromRGB(230, 40, 40), 0.75)
			elseif skinId == "ChromeRide" then
				part.Color = part.Color:Lerp(Color3.fromRGB(200, 205, 215), 0.85)
				part.Reflectance = 0.35
			end
		end
	end
end

----------------------------------------------------------------
-- Bridge trails: a glowing ribbon along each piece the owner builds
----------------------------------------------------------------
local TRAIL_COLORS = {
	GoldenTrail = ColorSequence.new(Color3.fromRGB(255, 200, 60)),
	SunriseTrail = ColorSequence.new(Color3.fromRGB(255, 110, 140), Color3.fromRGB(255, 210, 90)),
	StarTrail = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 220, 255)),
	RainbowTrail = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 235, 110)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 200, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 120, 255)),
	}),
}

function CosmeticFX.applyTrail(piece, trailId)
	local old = piece:FindFirstChild("SkinTrail")
	if old then old:Destroy() end
	local colors = trailId and TRAIL_COLORS[trailId]
	if not colors then return end
	-- two attachments on the left and right edges of the piece
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailA0"
	a0.Position = Vector3.new(-piece.Size.X / 2, 0, 0)
	a0.Parent = piece
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailA1"
	a1.Position = Vector3.new(piece.Size.X / 2, 0, 0)
	a1.Parent = piece
	local trail = Instance.new("Trail")
	trail.Name = "SkinTrail"
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = colors
	trail.LightEmission = 1
	trail.Transparency = NumberSequence.new(0.2)
	trail.Parent = piece
end

----------------------------------------------------------------
-- Crash effects
----------------------------------------------------------------
local FIREWORK_COLORS = {
	Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 220, 60), Color3.fromRGB(90, 200, 255),
	Color3.fromRGB(120, 255, 120), Color3.fromRGB(230, 120, 255),
}

local function fireworks(position)
	for i = 1, 3 do
		task.delay((i - 1) * 0.25, function()
			local color = FIREWORK_COLORS[math.random(#FIREWORK_COLORS)]
			-- the rocket flies up...
			local rocket = Instance.new("Part")
			rocket.Name = "FireworkRocket"
			rocket.Size = Vector3.new(0.4, 0.4, 0.4)
			rocket.Material = Enum.Material.Neon
			rocket.Color = color
			rocket.Anchored = true
			rocket.CanCollide = false
			rocket.CanQuery = false
			rocket.CanTouch = false
			rocket.Position = position + Vector3.new(math.random(-3, 3), 0, math.random(-3, 3))
			rocket.Parent = workspace
			local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.2, 0); a0.Parent = rocket
			local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.2, 0); a1.Parent = rocket
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = ColorSequence.new(color)
			trail.Lifetime = 0.4
			trail.LightEmission = 1
			trail.Parent = rocket
			local top = rocket.Position + Vector3.new(math.random(-4, 4), 18 + math.random() * 8, math.random(-4, 4))
			TweenService:Create(rocket, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = top }):Play()
			Debris:AddItem(rocket, 2.5)
			-- ...and BURSTS into sparkles
			task.delay(0.7, function()
				rocket.Transparency = 1
				local burst = Instance.new("ParticleEmitter")
				burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				burst.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
				burst.LightEmission = 1
				burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
				burst.Lifetime = NumberRange.new(0.8, 1.4)
				burst.Speed = NumberRange.new(14, 22)
				burst.SpreadAngle = Vector2.new(180, 180)
				burst.Drag = 3
				burst.Acceleration = Vector3.new(0, -8, 0)
				burst.Rate = 0
				burst.Parent = rocket
				burst:Emit(70)
				local flash = Instance.new("PointLight")
				flash.Color = color
				flash.Brightness = 6
				flash.Range = 30
				flash.Parent = rocket
				TweenService:Create(flash, TweenInfo.new(0.8), { Brightness = 0 }):Play()
				Effects.playSound(SOUNDS.Pop, top, 0.6, 1.7 + math.random() * 0.3)
			end)
		end)
	end
end

local DUCK_SCALE = 1.5 -- how big the ducks are
local function makeDuck()
	local function bit(name, size, color, shapeMesh)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * DUCK_SCALE
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanQuery = false
		p.CanTouch = false
		if shapeMesh then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
		return p
	end
	local yellow = Color3.fromRGB(255, 220, 40)
	local body = bit("Duck", Vector3.new(1.4, 1, 1.8), yellow, true)
	-- very light, so it FLOATS on the river
	body.CustomPhysicalProperties = PhysicalProperties.new(0.25, 0.3, 0.5)
	local parts = {
		{ bit("Head", Vector3.new(0.9, 0.9, 0.9), yellow, true), CFrame.new(0, 0.6, -0.6) },
		{ bit("Beak", Vector3.new(0.45, 0.18, 0.4), Color3.fromRGB(255, 140, 30)), CFrame.new(0, 0.55, -1.15) },
		{ bit("EyeL", Vector3.new(0.16, 0.16, 0.16), Color3.new(0, 0, 0), true), CFrame.new(-0.25, 0.75, -0.98) },
		{ bit("EyeR", Vector3.new(0.16, 0.16, 0.16), Color3.new(0, 0, 0), true), CFrame.new(0.25, 0.75, -0.98) },
		{ bit("Tail", Vector3.new(0.5, 0.35, 0.4), yellow, true), CFrame.new(0, 0.3, 0.9) },
	}
	for _, info in ipairs(parts) do
		local p, offset = info[1], info[2]
		p.Massless = true
		p.CFrame = body.CFrame * (offset - offset.Position) + body.CFrame:VectorToWorldSpace(offset.Position * DUCK_SCALE)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = body, p
		weld.Parent = p
		p.Parent = body
	end
	-- keep the duck UPRIGHT (head up), like a real rubber duck. It can still spin around.
	local attach = Instance.new("Attachment")
	attach.Axis = Vector3.new(0, 1, 0) -- the duck's "up"
	attach.Parent = body
	local upright = Instance.new("AlignOrientation")
	upright.Mode = Enum.OrientationAlignmentMode.OneAttachment
	upright.AlignType = Enum.AlignType.PrimaryAxisParallel
	upright.PrimaryAxis = Vector3.new(0, 1, 0) -- point it at the sky
	upright.Attachment0 = attach
	upright.Responsiveness = 12
	upright.MaxTorque = 10000
	upright.Parent = body
	return body
end

local function rubberDucks(position)
	for i = 1, 6 do
		local duck = makeDuck()
		duck.CFrame = CFrame.new(position + Vector3.new(math.random(-2, 2), 1.5, math.random(-2, 2))) * CFrame.Angles(0, math.random() * 6.28, 0)
		duck.Parent = workspace
		duck.AssemblyLinearVelocity = Vector3.new(math.random(-8, 8), 18 + math.random() * 10, math.random(-8, 8))
		duck.AssemblyAngularVelocity = Vector3.new(0, math.random(-5, 5), 0)
		if i <= 3 then
			task.delay(i * 0.15, Effects.playSound, SOUNDS.Squeak, position, 0.7, 0.9 + math.random() * 0.4)
		end
		-- bob in the river for a while, then fade away
		task.delay(11, function()
			for _, p in ipairs(duck:GetDescendants()) do
				if p:IsA("BasePart") then TweenService:Create(p, TweenInfo.new(1), { Transparency = 1 }):Play() end
			end
			TweenService:Create(duck, TweenInfo.new(1), { Transparency = 1 }):Play()
		end)
		Debris:AddItem(duck, 12.2)
	end
end

local lastCrash = {} -- [lane] = time, so 3 pieces breaking at once = ONE show
function CosmeticFX.crash(lane, position)
	if os.clock() - (lastCrash[lane] or 0) < 1 then return end
	local ownerId = lane:GetAttribute("Owner")
	local owner = ownerId and Players:GetPlayerByUserId(ownerId)
	local fx = CosmeticFX.wearing(owner, "CrashFX")
	if not fx then return end
	lastCrash[lane] = os.clock()
	if fx == "Fireworks" then
		fireworks(position)
	elseif fx == "RubberDucks" then
		rubberDucks(position)
	end
end

return CosmeticFX
