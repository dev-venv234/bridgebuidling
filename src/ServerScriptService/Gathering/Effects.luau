-- Effects: everything that makes gathering FEEL good.
-- Sounds, flying chips, dust, shaking, "+1" popups, health bars,
-- trees falling over, rocks crumbling and things regrowing.
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Effects = {}

-- A tiny invisible part we can put sounds and particles on.
-- Debris removes it automatically after `lifetime` seconds.
local function makeAnchor(position, lifetime)
	local p = Instance.new("Part")
	p.Name = "FxAnchor"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Position = position
	p.Parent = workspace
	Debris:AddItem(p, lifetime)
	return p
end

-- Play a 3D sound at a spot in the world.
function Effects.playSound(soundId, position, volume, pitch)
	local anchor = makeAnchor(position, 4)
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume or 0.8
	s.PlaybackSpeed = pitch or (0.9 + math.random() * 0.2) -- small random pitch = less repetitive
	s.RollOffMaxDistance = 90
	s.Parent = anchor
	s:Play()
end

-- Throw little chips (wood or stone) out of the hit spot.
function Effects.chips(position, direction, colors, count, size, material)
	for _ = 1, count do
		local chip = Instance.new("Part")
		chip.Name = "Chip"
		chip.Size = Vector3.new(size, size * 0.5, size * 0.8) * (0.7 + math.random() * 0.6)
		chip.Color = colors[math.random(1, #colors)]
		chip.Material = material
		chip.CanQuery = false
		chip.CanTouch = false
		chip.Massless = true
		chip.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		-- fly out toward `direction`, upward, with some randomness
		local spread = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 14
		chip.AssemblyLinearVelocity = direction * (10 + math.random() * 8) + Vector3.new(0, 14 + math.random() * 10, 0) + spread
		chip.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30
		chip.Parent = workspace
		-- fade out, then disappear
		task.delay(0.9, function()
			if chip.Parent then
				TweenService:Create(chip, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			end
		end)
		Debris:AddItem(chip, 1.4)
	end
end

-- A soft puff of dust using a ParticleEmitter.
function Effects.dust(position, color, amount, bigness)
	local anchor = makeAnchor(position, 2)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, bigness * 0.5), NumberSequenceKeypoint.new(1, bigness) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(3, 7)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0 -- we only want a burst, not a stream
	e.Parent = anchor
	e:Emit(amount)
end

-- Make a model wobble from its base. Each new shake cancels the old one,
-- and it always starts from `basePivot`, so the model never drifts away.
local shakeTokens = {}
function Effects.shake(model, basePivot, degrees)
	local token = {}
	shakeTokens[model] = token
	local angle = math.random() * math.pi * 2
	local axis = Vector3.new(math.cos(angle), 0, math.sin(angle))
	task.spawn(function()
		for _, k in ipairs({ 1, -0.75, 0.5, -0.3, 0.12, 0 }) do
			if shakeTokens[model] ~= token or not model.Parent then
				return
			end
			model:PivotTo(basePivot * CFrame.fromAxisAngle(axis, math.rad(degrees * k)))
			task.wait(0.035)
		end
		if shakeTokens[model] == token then
			shakeTokens[model] = nil
		end
	end)
end

function Effects.stopShake(model)
	shakeTokens[model] = nil
end

-- Floating "+1 Wood" text that rises and fades.
function Effects.popup(position, text, color)
	local anchor = makeAnchor(position, 1.5)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(160, 50)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 80
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(40, 30, 20)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = label

	-- pop in big, then float up and fade out
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(gui, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 3.5, 0) }):Play()
	task.delay(0.6, function()
		TweenService:Create(label, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.6), { Transparency = 1 }):Play()
	end)
end

-- A small health bar above a tree or rock that shows how many hits are left.
function Effects.showHealth(model, hitsLeft, maxHits)
	local top = model:FindFirstChild("TopAttachment", true)
	if not top then return end
	local gui = model:FindFirstChild("HealthBar")
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "HealthBar"
		gui.Size = UDim2.fromOffset(90, 12)
		gui.AlwaysOnTop = true
		gui.Adornee = top
		local back = Instance.new("Frame")
		back.Name = "Back"
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
		back.Parent = gui
		Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = Color3.fromRGB(110, 220, 90)
		fill.Parent = back
		Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
		gui.Parent = model
	end
	gui.Enabled = true
	local fill = gui.Back.Fill
	TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.max(hitsLeft / maxHits, 0), 1) }):Play()
	-- hide again if nobody hits it for a moment
	local stamp = os.clock()
	gui:SetAttribute("LastShown", stamp)
	task.delay(2.5, function()
		if gui.Parent and gui:GetAttribute("LastShown") == stamp then
			gui.Enabled = false
		end
	end)
end

-- Fade every part of a model to invisible.
local function fadeModel(model, seconds)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			TweenService:Create(p, TweenInfo.new(seconds), { Transparency = 1 }):Play()
		end
	end
end

-- Tip a tree over, away from the player. Yields until the tree is gone.
function Effects.fallTree(model, awayDirection, config)
	Effects.stopShake(model)
	local bar = model:FindFirstChild("HealthBar")
	if bar then bar:Destroy() end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then p.CanCollide = false end
	end

	local base = model:GetPivot()
	-- Spin around this axis to tip the top toward `awayDirection`
	local axis = Vector3.yAxis:Cross(awayDirection).Unit
	local angle = Instance.new("NumberValue")
	angle.Changed:Connect(function(degrees)
		model:PivotTo(CFrame.new(base.Position) * CFrame.fromAxisAngle(axis, math.rad(degrees)) * base.Rotation)
	end)

	-- Slow start, fast finish, like real gravity
	local fall = TweenService:Create(angle, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 88 })
	fall:Play()
	fall.Completed:Wait()

	-- THUD! Sound, dust and leaves where the treetop lands
	local height = model:GetExtentsSize().Y
	local landing = base.Position + awayDirection * 9 + Vector3.new(0, 1, 0)
	Effects.playSound(config.Sounds.TreeFall, landing, 1, 1)
	Effects.dust(landing, Color3.fromRGB(200, 185, 150), 18, 6)
	Effects.chips(landing + Vector3.new(0, 2, 0), awayDirection, config.Colors.Leaves, 10, 0.8, Enum.Material.Grass)

	-- little bounce
	TweenService:Create(angle, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = 82 }):Play()
	task.wait(0.12)
	TweenService:Create(angle, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 88 }):Play()
	task.wait(0.7)

	fadeModel(model, 0.6)
	task.wait(0.6)
	angle:Destroy()
	model:Destroy()
end

-- Rock breaks apart: big burst of chips and dust, then shrinks away.
function Effects.crumbleRock(model, config)
	Effects.stopShake(model)
	local bar = model:FindFirstChild("HealthBar")
	if bar then bar:Destroy() end
	local center = model:GetPivot().Position + Vector3.new(0, 2, 0)
	Effects.playSound(config.Sounds.Mine, center, 1, 0.7) -- lower pitch = bigger crunch
	Effects.dust(center, Color3.fromRGB(170, 170, 175), 25, 7)
	for _, dir in ipairs({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }) do
		Effects.chips(center, dir, config.Colors.StoneChips, 4, 0.9, Enum.Material.Slate)
	end

	local size = Instance.new("NumberValue")
	size.Value = 1
	size.Changed:Connect(function(s)
		model:ScaleTo(math.max(s, 0.01))
	end)
	local shrink = TweenService:Create(size, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Value = 0.05 })
	shrink:Play()
	shrink.Completed:Wait()
	size:Destroy()
	model:Destroy()
end

-- Grow a fresh copy of a tree or rock from tiny to full size with a bouncy pop.
function Effects.regrow(model, parent)
	model:ScaleTo(0.05)
	model.Parent = parent
	local pos = model:GetPivot().Position + Vector3.new(0, 1, 0)
	Effects.dust(pos, Color3.fromRGB(150, 230, 120), 12, 3)

	local size = Instance.new("NumberValue")
	size.Value = 0.05
	size.Changed:Connect(function(s)
		model:ScaleTo(s)
	end)
	local grow = TweenService:Create(size, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
	grow:Play()
	grow.Completed:Wait()
	size:Destroy()
	model:ScaleTo(1)
end

return Effects
