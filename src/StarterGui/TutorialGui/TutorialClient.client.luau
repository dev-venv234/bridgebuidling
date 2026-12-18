-- TutorialClient: a step-by-step guide for new players (only in the arena, only once).
-- A glowing beam of light points at what to do next. "Skip" ends it any time.
-- Each step has: text (what to do), target (where the beam goes), done (when it's finished).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local gui = script.Parent
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Tutorial")
local FONT = Font.fromEnum(Enum.Font.FredokaOne)

---------------------------------------------------------------------
-- Should we even run? (arena only, and not if you already did it)
---------------------------------------------------------------------
local mode = workspace:GetAttribute("GameMode")
while not mode do
	workspace:GetAttributeChangedSignal("GameMode"):Wait()
	mode = workspace:GetAttribute("GameMode")
end
if mode ~= "Arena" then return end

-- wait (up to 8s) for your save to load, so we know if you finished it before
local waited = 0
while not player:GetAttribute("SaveLoaded") and waited < 8 do
	task.wait(0.2); waited += 0.2
end
if player:GetAttribute("TutorialDone") then return end

local stats = player:WaitForChild("leaderstats")
local lanesFolder = workspace:WaitForChild("Lanes")
local function myLane()
	return lanesFolder:FindFirstChild("Lane" .. tostring(player:GetAttribute("Lane")))
end
while not myLane() do task.wait(0.5) end

---------------------------------------------------------------------
-- Helpers to find things to point at
---------------------------------------------------------------------
local function nearestOwn(resourceType)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local best, bestDist = nil, math.huge
	for _, model in ipairs(workspace.Resources:GetChildren()) do
		if model:GetAttribute("ResourceType") == resourceType and model:GetAttribute("Lane") == player:GetAttribute("Lane") then
			local pos = model:GetPivot().Position
			local d = root and (pos - root.Position).Magnitude or 0
			if d < bestDist then best, bestDist = pos, d end
		end
	end
	return best
end

local function nextEmptyMiddleSlot()
	local lane = myLane()
	for row = 1, 6 do
		local slot = lane.Slots:FindFirstChild(("Slot_%d_2"):format(row))
		if slot and not slot:GetAttribute("PieceId") then return slot end
	end
	return nil
end

---------------------------------------------------------------------
-- The steps
---------------------------------------------------------------------
local STEPS = {
	{
		text = "Press 1 to take your AXE, then click YOUR tree to chop it!",
		target = function() return nearestOwn("Wood") end,
		done = function() return stats.Wood.Value >= 2 end,
	},
	{
		text = "Press 2 for your PICKAXE and mine YOUR rock!",
		target = function() return nearestOwn("Stone") end,
		done = function() return stats.Stone.Value >= 1 end,
	},
	{
		text = "Get 2 Wood, press 3 for the HAMMER, then click a blue square on your bridge!",
		target = function() local s = nextEmptyMiddleSlot(); return s and s.Position end,
		done = function() return #myLane().Pieces:GetChildren() >= 1 end,
	},
	{
		text = "Fill the whole MIDDLE line across the river. Chop more trees if you need Wood!",
		target = function() local s = nextEmptyMiddleSlot(); return s and s.Position end,
		done = function() return nextEmptyMiddleSlot() == nil end,
	},
	{
		text = "When the top says GO, press SEND WAVE! Get the Person across your bridge.",
		pointAtSendButton = true,
		done = function() return (myLane():GetAttribute("Wave") or 1) >= 2 end,
	},
	{
		text = "AWESOME! Cars need a WIDER bridge, trucks need STRONGER pieces. Use PILLARS under your bridge, visit the SHOP, and beat the final BOSS first to WIN!",
		final = true,
	},
}

---------------------------------------------------------------------
-- The tutorial box (bottom-left)
---------------------------------------------------------------------
local box = Instance.new("Frame")
box.AnchorPoint = Vector2.new(0, 1)
box.Position = UDim2.new(0, 16, 1, -16)
box.Size = UDim2.fromOffset(330, 120)
box.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
box.BackgroundTransparency = 0.1
box.Parent = gui
Instance.new("UICorner", box).CornerRadius = UDim.new(0, 16)
local stroke = Instance.new("UIStroke"); stroke.Thickness = 3; stroke.Color = Color3.fromRGB(255, 215, 60); stroke.Parent = box
local boxScale = Instance.new("UIScale"); boxScale.Parent = box

local stepLabel = Instance.new("TextLabel")
stepLabel.BackgroundTransparency = 1; stepLabel.Position = UDim2.fromOffset(12, 8); stepLabel.Size = UDim2.fromOffset(200, 20)
stepLabel.TextScaled = true; stepLabel.TextXAlignment = Enum.TextXAlignment.Left
stepLabel.TextColor3 = Color3.fromRGB(255, 215, 60); stepLabel.FontFace = FONT; stepLabel.Parent = box

local textLabel = Instance.new("TextLabel")
textLabel.BackgroundTransparency = 1; textLabel.Position = UDim2.fromOffset(12, 32); textLabel.Size = UDim2.new(1, -24, 1, -42)
textLabel.TextScaled = true; textLabel.TextWrapped = true; textLabel.TextXAlignment = Enum.TextXAlignment.Left; textLabel.TextYAlignment = Enum.TextYAlignment.Top
textLabel.TextColor3 = Color3.new(1, 1, 1); textLabel.FontFace = FONT; textLabel.Parent = box

local skip = Instance.new("TextButton")
skip.AnchorPoint = Vector2.new(1, 0); skip.Position = UDim2.new(1, -8, 0, 6); skip.Size = UDim2.fromOffset(70, 24)
skip.BackgroundColor3 = Color3.fromRGB(80, 85, 100); skip.Text = "SKIP"; skip.TextScaled = true
skip.TextColor3 = Color3.new(1, 1, 1); skip.FontFace = FONT; skip.Parent = box
Instance.new("UICorner", skip).CornerRadius = UDim.new(0, 8)

-- "Got it!" button for the last step
local gotIt = Instance.new("TextButton")
gotIt.AnchorPoint = Vector2.new(1, 1); gotIt.Position = UDim2.new(1, -10, 1, -10); gotIt.Size = UDim2.fromOffset(110, 32)
gotIt.BackgroundColor3 = Color3.fromRGB(70, 200, 80); gotIt.Text = "GOT IT!"; gotIt.TextScaled = true
gotIt.TextColor3 = Color3.new(1, 1, 1); gotIt.FontFace = FONT; gotIt.Visible = false; gotIt.Parent = box
Instance.new("UICorner", gotIt).CornerRadius = UDim.new(0, 10)

-- bouncing "PRESS ME!" above the SEND WAVE button
local pressMe = Instance.new("TextLabel")
pressMe.AnchorPoint = Vector2.new(1, 1)
pressMe.Size = UDim2.fromOffset(200, 34)
pressMe.BackgroundTransparency = 1
pressMe.Text = "PRESS ME!"
pressMe.TextScaled = true
pressMe.TextColor3 = Color3.fromRGB(255, 215, 60)
pressMe.FontFace = FONT
pressMe.Visible = false
pressMe.Parent = gui
local pmStroke = Instance.new("UIStroke"); pmStroke.Thickness = 3; pmStroke.Parent = pressMe

---------------------------------------------------------------------
-- The glowing pointer in the world (only you can see it)
---------------------------------------------------------------------
local beam = Instance.new("Part")
beam.Name = "TutorialBeam"
beam.Shape = Enum.PartType.Cylinder
beam.Size = Vector3.new(14, 0.8, 0.8)
beam.Color = Color3.fromRGB(255, 215, 60)
beam.Material = Enum.Material.Neon
beam.Transparency = 0.35
beam.Anchored = true; beam.CanCollide = false; beam.CanQuery = false; beam.CanTouch = false; beam.CastShadow = false
local ball = Instance.new("Part")
ball.Name = "TutorialMarker"
ball.Shape = Enum.PartType.Ball
ball.Size = Vector3.one * 2.2
ball.Color = Color3.fromRGB(255, 230, 120)
ball.Material = Enum.Material.Neon
ball.Anchored = true; ball.CanCollide = false; ball.CanQuery = false; ball.CanTouch = false; ball.CastShadow = false

local currentTarget = nil
local clock = 0
local pointerConnection = RunService.RenderStepped:Connect(function(dt)
	clock += dt
	if currentTarget then
		local bob = math.abs(math.sin(clock * 3)) * 1.5
		beam.CFrame = CFrame.new(currentTarget + Vector3.new(0, 7 + 3, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ball.Position = currentTarget + Vector3.new(0, 18 + bob, 0)
		beam.Parent = workspace
		ball.Parent = workspace
	else
		beam.Parent = nil
		ball.Parent = nil
	end
	if pressMe.Visible then
		pressMe.Position = UDim2.new(1, -50, 1, -112 - math.abs(math.sin(clock * 4)) * 10)
	end
end)

---------------------------------------------------------------------
-- Running the steps
---------------------------------------------------------------------
local finished = false
local function finish()
	if finished then return end
	finished = true
	remote:FireServer("Done")
	pointerConnection:Disconnect()
	beam:Destroy(); ball:Destroy()
	gui:Destroy()
end
skip.Activated:Connect(finish)
gotIt.Activated:Connect(finish)

local ding = Instance.new("Sound")
ding.SoundId = "rbxassetid://9113849583" -- coin jingle = "step done!"
ding.Volume = 0.5
ding.Parent = gui

for index, step in ipairs(STEPS) do
	if finished then return end
	stepLabel.Text = ("TUTORIAL  %d / %d"):format(index, #STEPS)
	textLabel.Text = step.text
	boxScale.Scale = 0.85
	TweenService:Create(boxScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	pressMe.Visible = step.pointAtSendButton == true

	if step.final then
		currentTarget = nil
		gotIt.Visible = true
		textLabel.Size = UDim2.new(1, -24, 1, -84)
		return
	end
	-- wait until this step is done (checking a few times a second)
	while not finished and not step.done() do
		currentTarget = step.target and step.target() or nil
		task.wait(0.25)
	end
	if not finished then ding:Play() end
end
