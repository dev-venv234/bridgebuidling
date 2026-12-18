-- CrashCam: when YOUR bridge breaks, the camera swoops in on the crash in slow motion
-- and shows "SO CLOSE!" plus which piece would have held. Only the lane owner sees this.
-- The server sends: Remotes.CrashCam(focus, weightText, holdText, tipText)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CrashCam")

local SLOWMO_TIME = 1.5 -- must match Waves (how long the slow motion lasts)
local TEXT_TIME = 3.5   -- how long the words stay on screen
local BOOM_SOUND = "rbxassetid://138533090376585"

----------------------------------------------------------------
-- The words on screen
----------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "CrashCamGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.IgnoreGuiInset = true
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local box = Instance.new("Frame")
box.AnchorPoint = Vector2.new(0.5, 0.5)
box.Position = UDim2.fromScale(0.5, 0.66)
box.Size = UDim2.new(0.92, 0, 0, 210)
box.BackgroundTransparency = 1
box.Parent = gui
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(760, 210)
limit.Parent = box
local pop = Instance.new("UIScale")
pop.Parent = box

local function label(height, y, color, strokeSize)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, height)
	l.Position = UDim2.fromOffset(0, y)
	l.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	l.TextScaled = true
	l.TextColor3 = color
	l.Parent = box
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = strokeSize
	stroke.Parent = l
	return l
end
local title = label(90, 0, Color3.fromRGB(255, 190, 40), 5)
title.Text = "SO CLOSE!"
local weightLine = label(32, 96, Color3.new(1, 1, 1), 3)
local holdLine = label(38, 132, Color3.fromRGB(140, 255, 130), 3)
local tipLine = label(28, 174, Color3.fromRGB(200, 230, 255), 2.5)

local function setTextVisible(alpha) -- alpha 0 = visible, 1 = gone
	for _, l in ipairs({ title, weightLine, holdLine, tipLine }) do
		l.TextTransparency = alpha
		l.UIStroke.Transparency = alpha
	end
end

----------------------------------------------------------------
-- The slow-motion replay
----------------------------------------------------------------
local playing = false

remote.OnClientEvent:Connect(function(focus, weightText, holdText, tipText)
	if playing then return end
	playing = true
	local camera = workspace.CurrentCamera
	local oldType = camera.CameraType
	local oldFov = camera.FieldOfView
	local startCFrame = camera.CFrame

	-- 1. the words pop up
	weightLine.Text = weightText or ""
	holdLine.Text = holdText or ""
	tipLine.Text = tipText or ""
	setTextVisible(0)
	gui.Enabled = true
	pop.Scale = 0.3
	TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	-- 2. slow-motion look: colors go dramatic, edges blur a little
	local color = Instance.new("ColorCorrectionEffect")
	color.Name = "CrashCamColor"
	color.Parent = camera
	local blur = Instance.new("BlurEffect")
	blur.Name = "CrashCamBlur"
	blur.Size = 0
	blur.Parent = camera
	TweenService:Create(color, TweenInfo.new(0.3), { Saturation = -0.45, Contrast = 0.2, TintColor = Color3.fromRGB(255, 235, 215) }):Play()
	TweenService:Create(blur, TweenInfo.new(0.3), { Size = 5 }):Play()

	-- a deep, slowed-down BOOM (only you hear it)
	local boom = Instance.new("Sound")
	boom.SoundId = BOOM_SOUND
	boom.PlaybackSpeed = 0.45
	boom.Volume = 0.7
	boom.Parent = SoundService
	boom:Play()
	game:GetService("Debris"):AddItem(boom, 6)

	-- 3. the camera: swoop in (0.35s), slowly push closer (slow motion), swoop back (0.45s).
	-- We set the camera EVERY frame (BindToRenderStep), so nothing else can move it meanwhile.
	-- (we look from the side of the bridge, just above the river, so the vehicle doesn't block the hole)
	local closeUp = CFrame.lookAt(focus + Vector3.new(16, 1.5, 7), focus + Vector3.new(0, -2, -1))
	local closer = CFrame.lookAt(focus + Vector3.new(12, 0.5, 5), focus + Vector3.new(0, -2.5, -1))
	local SWOOP_IN, SWOOP_OUT = 0.35, 0.45
	local function smooth(a) return a * a * (3 - 2 * a) end -- starts and ends gently
	local started = os.clock()
	RunService:BindToRenderStep("CrashCam", Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock() - started
		local cf, fov
		if t < SWOOP_IN then
			local a = smooth(t / SWOOP_IN)
			cf, fov = startCFrame:Lerp(closeUp, a), oldFov + (55 - oldFov) * a
		elseif t < SLOWMO_TIME then
			cf, fov = closeUp:Lerp(closer, (t - SWOOP_IN) / (SLOWMO_TIME - SWOOP_IN)), 55
		else
			local a = smooth(math.min(1, (t - SLOWMO_TIME) / SWOOP_OUT))
			cf, fov = closer:Lerp(startCFrame, a), 55 + (oldFov - 55) * a
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = cf
		camera.FieldOfView = fov
	end)

	-- 4. at the end of the slow motion, the colors come back while the camera swoops home
	task.wait(SLOWMO_TIME)
	TweenService:Create(color, TweenInfo.new(SWOOP_OUT), { Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }):Play()
	TweenService:Create(blur, TweenInfo.new(SWOOP_OUT), { Size = 0 }):Play()
	task.wait(SWOOP_OUT)
	RunService:UnbindFromRenderStep("CrashCam")
	camera.CameraType = (oldType == Enum.CameraType.Scriptable) and Enum.CameraType.Custom or oldType
	camera.FieldOfView = oldFov
	color:Destroy()
	blur:Destroy()

	-- 5. the words stay a bit longer so there's time to read them, then fade
	task.wait(math.max(0, TEXT_TIME - SLOWMO_TIME - 0.45 - 0.5))
	for i = 1, 10 do
		setTextVisible(i / 10)
		task.wait(0.05)
	end
	gui.Enabled = false
	playing = false
end)
