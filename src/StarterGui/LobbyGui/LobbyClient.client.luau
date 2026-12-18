-- LobbyClient:
--   In the LOBBY: when your cart leaves, show a big "Off to the arena!" screen
--                 (it also stays up during the teleport as a loading screen).
--   In an ARENA:  a "LOBBY" button to go back to the floating island.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local lobbyRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Lobby")
local player = Players.LocalPlayer
local gui = script.Parent
local FONT = Font.fromEnum(Enum.Font.FredokaOne)

local mode = workspace:GetAttribute("GameMode")
while not mode do
	workspace:GetAttributeChangedSignal("GameMode"):Wait()
	mode = workspace:GetAttribute("GameMode")
end

local function corner(parent, radius)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, radius); c.Parent = parent
end
local function label(parent, text, size, position, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1; l.Size = size; l.Position = position
	l.Text = text; l.TextScaled = true; l.TextColor3 = color or Color3.new(1, 1, 1); l.FontFace = FONT
	l.Parent = parent
	return l
end

---------------------------------------------------------------------
-- The "Off to the arena!" screen
---------------------------------------------------------------------
local function makeTravelScreen(parent)
	local screen = Instance.new("Frame")
	screen.Name = "TravelScreen"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundColor3 = Color3.fromRGB(40, 25, 70)
	screen.Parent = parent
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(90, 50, 160), Color3.fromRGB(30, 20, 50))
	gradient.Rotation = 90
	gradient.Parent = screen
	local title = label(screen, "OFF TO THE ARENA!", UDim2.new(0.8, 0, 0.12, 0), UDim2.fromScale(0.1, 0.36), Color3.fromRGB(255, 215, 60))
	local s = Instance.new("UIStroke"); s.Thickness = 4; s.Parent = title
	label(screen, "Get ready to build the best bridge!", UDim2.new(0.8, 0, 0.06, 0), UDim2.fromScale(0.1, 0.5), Color3.new(1, 1, 1))
	return screen
end

if mode == "Lobby" then
	local hint = label(gui, "Hop in a mine cart to play!", UDim2.fromOffset(420, 34), UDim2.new(0.5, -210, 0, 70), Color3.fromRGB(255, 240, 180))
	local hs = Instance.new("UIStroke"); hs.Thickness = 3; hs.Parent = hint

	local screen
	lobbyRemote.OnClientEvent:Connect(function(action)
		if action == "Departing" then
			hint.Visible = false
			task.delay(2.6, function() -- after the cart rolls into the portal
				screen = makeTravelScreen(gui)
				screen.BackgroundTransparency = 1
				TweenService:Create(screen, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
				-- keep showing it while the teleport loads
				local teleportGui = Instance.new("ScreenGui")
				teleportGui.IgnoreGuiInset = true
				makeTravelScreen(teleportGui)
				TeleportService:SetTeleportGui(teleportGui)
			end)
		elseif action == "TeleportFailed" then
			task.delay(0.5, function()
				if screen then screen:Destroy() screen = nil end
				hint.Visible = true
			end)
		end
	end)
else
	-----------------------------------------------------------------
	-- Arena: LOBBY button (asks first, so nobody leaves by accident)
	-----------------------------------------------------------------
	local button = Instance.new("TextButton")
	button.Position = UDim2.fromOffset(16, 576) -- this screen ignores the top bar, so 576 here = just under the STYLE button
	button.Size = UDim2.fromOffset(190, 44)
	button.BackgroundColor3 = Color3.fromRGB(70, 80, 100)
	button.Text = ""
	button.Parent = gui
	corner(button, 12)
	label(button, "BACK TO LOBBY", UDim2.new(1, -16, 1, -12), UDim2.fromOffset(8, 6))

	local ask = Instance.new("Frame")
	ask.AnchorPoint = Vector2.new(0.5, 0.5)
	ask.Position = UDim2.fromScale(0.5, 0.5)
	ask.Size = UDim2.fromOffset(380, 170)
	ask.BackgroundColor3 = Color3.fromRGB(35, 38, 50)
	ask.Visible = false
	ask.Parent = gui
	corner(ask, 18)
	label(ask, "Go back to the lobby?", UDim2.new(1, -30, 0, 40), UDim2.fromOffset(15, 18))
	label(ask, "You'll leave this race.", UDim2.new(1, -30, 0, 24), UDim2.fromOffset(15, 60), Color3.fromRGB(200, 205, 220))
	local yes = Instance.new("TextButton"); yes.Size = UDim2.fromOffset(150, 46); yes.Position = UDim2.fromOffset(25, 105)
	yes.BackgroundColor3 = Color3.fromRGB(70, 200, 80); yes.Text = ""; yes.Parent = ask; corner(yes, 12)
	label(yes, "YES", UDim2.new(1, -16, 1, -12), UDim2.fromOffset(8, 6))
	local no = Instance.new("TextButton"); no.Size = UDim2.fromOffset(150, 46); no.Position = UDim2.fromOffset(205, 105)
	no.BackgroundColor3 = Color3.fromRGB(210, 70, 70); no.Text = ""; no.Parent = ask; corner(no, 12)
	label(no, "STAY", UDim2.new(1, -16, 1, -12), UDim2.fromOffset(8, 6))

	button.Activated:Connect(function() ask.Visible = true end)
	no.Activated:Connect(function() ask.Visible = false end)
	yes.Activated:Connect(function()
		ask.Visible = false
		lobbyRemote:FireServer("BackToLobby")
	end)
end
