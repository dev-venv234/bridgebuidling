-- HudClient: everything on your screen that isn't the build menu or the shop.
--   1) Coins / Wood / Stone / Iron counters (top-left) that bounce when they change
--   2) Round status pill (top-middle): "Get ready: 12" / "Race to wave 5!" / "Podium!"
--   3) Race panel (right side): every player's progress toward wave 5
--   4) The big SEND WAVE button (bottom-right) for YOUR lane
--   5) Big announcements like "CRASH!" or "Mig WINS!" (top-middle)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local WaveList = require(ReplicatedStorage:WaitForChild("WaveList"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local gui = script.Parent
local stats = player:WaitForChild("leaderstats")
local lanesFolder = workspace:WaitForChild("Lanes")

local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local TOTAL_WAVES = #WaveList

-- Makes a TextLabel with our usual style (saves lots of repeated lines)
local function makeLabel(parent, text, size, position, color)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.FontFace = FONT
	label.Parent = parent
	return label
end

local function bounce(uiScale, from)
	uiScale.Scale = from
	TweenService:Create(uiScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function myLane()
	return lanesFolder:FindFirstChild("Lane" .. tostring(player:GetAttribute("Lane")))
end

---------------------------------------------------------------------
-- 1) Counters
---------------------------------------------------------------------
local RESOURCES = {
	{ name = "Coins", color = Color3.fromRGB(255, 205, 50) },
	{ name = "Wood",  color = Color3.fromRGB(176, 124, 76) },
	{ name = "Stone", color = Color3.fromRGB(150, 150, 156) },
	{ name = "Iron",  color = Color3.fromRGB(190, 110, 70) },
	{ name = "Crystal", color = Color3.fromRGB(170, 130, 255) },
}

local list = Instance.new("Frame")
list.BackgroundTransparency = 1
list.Position = UDim2.fromOffset(16, 70)
list.Size = UDim2.fromOffset(190, 250)
list.Parent = gui
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

for i, info in ipairs(RESOURCES) do
	local value = stats:WaitForChild(info.name)

	local box = Instance.new("Frame")
	box.LayoutOrder = i
	box.Size = UDim2.fromOffset(190, 44)
	box.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
	box.BackgroundTransparency = 0.2
	box.Parent = list
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 14)
	local scale = Instance.new("UIScale")
	scale.Parent = box

	local icon = Instance.new("Frame") -- colored square (a circle for coins)
	icon.Size = UDim2.fromOffset(28, 28)
	icon.Position = UDim2.fromOffset(8, 8)
	icon.BackgroundColor3 = info.color
	icon.Parent = box
	Instance.new("UICorner", icon).CornerRadius = UDim.new(info.name == "Coins" and 1 or 0, info.name == "Coins" and 0 or 8)

	local label = makeLabel(box, "", UDim2.new(1, -52, 1, -10), UDim2.fromOffset(44, 5))
	label.TextXAlignment = Enum.TextXAlignment.Left

	local function refresh()
		label.Text = info.name .. ": " .. value.Value
	end
	refresh()
	value.Changed:Connect(function()
		refresh()
		bounce(scale, 1.2)
	end)
end

---------------------------------------------------------------------
-- 2) Round status pill
---------------------------------------------------------------------
local pill = Instance.new("Frame")
pill.AnchorPoint = Vector2.new(0.5, 0)
pill.Position = UDim2.new(0.5, 0, 0, 12)
pill.Size = UDim2.fromOffset(340, 38)
pill.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
pill.BackgroundTransparency = 0.15
pill.Parent = gui
Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)
local pillText = makeLabel(pill, "", UDim2.new(1, -24, 1, -10), UDim2.fromOffset(12, 5))

local function refreshPill()
	local state = workspace:GetAttribute("RoundState")
	local round = workspace:GetAttribute("RoundNumber") or 1
	if state == "Intermission" then
		pillText.Text = ("Round %d - Get ready: %d"):format(round, workspace:GetAttribute("Countdown") or 0)
		pillText.TextColor3 = Color3.fromRGB(255, 230, 150)
	elseif state == "Playing" then
		pillText.Text = ("Round %d - Race to wave %d!"):format(round, TOTAL_WAVES)
		pillText.TextColor3 = Color3.fromRGB(150, 240, 140)
	elseif state == "Podium" then
		pillText.Text = ("Round %d - Winners!"):format(round)
		pillText.TextColor3 = Color3.fromRGB(255, 215, 60)
	else
		pillText.Text = "Starting..."
		pillText.TextColor3 = Color3.new(1, 1, 1)
	end
end

---------------------------------------------------------------------
-- 3) Race panel: one row per player with 5 dots (filled = waves beaten)
---------------------------------------------------------------------
local race = Instance.new("Frame")
race.AnchorPoint = Vector2.new(1, 0)
race.Position = UDim2.new(1, -16, 0.32, 0)
race.Size = UDim2.fromOffset(290, 40)
race.AutomaticSize = Enum.AutomaticSize.Y
race.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
race.BackgroundTransparency = 0.2
race.Parent = gui
Instance.new("UICorner", race).CornerRadius = UDim.new(0, 14)
local racePad = Instance.new("UIPadding")
racePad.PaddingTop = UDim.new(0, 8); racePad.PaddingBottom = UDim.new(0, 10)
racePad.PaddingLeft = UDim.new(0, 10); racePad.PaddingRight = UDim.new(0, 10)
racePad.Parent = race
local raceLayout = Instance.new("UIListLayout")
raceLayout.Padding = UDim.new(0, 6)
raceLayout.SortOrder = Enum.SortOrder.LayoutOrder
raceLayout.Parent = race
local raceTitle = makeLabel(race, "RACE TO WAVE " .. TOTAL_WAVES, UDim2.new(1, 0, 0, 22), UDim2.new(), Color3.fromRGB(255, 215, 60))
raceTitle.LayoutOrder = 0

local raceRows = {} -- [lane] = row frame
local function refreshRace()
	for _, lane in ipairs(lanesFolder:GetChildren()) do
		local row = raceRows[lane]
		local ownerName = lane:GetAttribute("OwnerName")
		if ownerName == "" then
			if row then row.Visible = false end
		else
			if not row then
				row = Instance.new("Frame")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 24)
				row.Parent = race
				local name = makeLabel(row, "", UDim2.new(1, -(TOTAL_WAVES * 21 + 6), 1, 0), UDim2.new(), Color3.new(1, 1, 1))
				name.Name = "PlayerName"
				name.TextXAlignment = Enum.TextXAlignment.Left
				for d = 1, TOTAL_WAVES do
					local dot = Instance.new("Frame")
					dot.Name = "Dot" .. d
					dot.AnchorPoint = Vector2.new(1, 0.5)
					dot.Position = UDim2.new(1, -(TOTAL_WAVES - d) * 21, 0.5, 0)
					dot.Size = UDim2.fromOffset(16, 16)
					dot.Parent = row
					Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
				end
				raceRows[lane] = row
			end
			row.Visible = true
			local isMe = lane:GetAttribute("Owner") == player.UserId
			row.PlayerName.Text = isMe and ("> " .. ownerName) or ownerName
			row.PlayerName.TextColor3 = lane:GetAttribute("Color") or Color3.new(1, 1, 1) -- each lane has its own color
			local beaten = (lane:GetAttribute("Wave") or 1) - 1
			for d = 1, TOTAL_WAVES do
				row["Dot" .. d].BackgroundColor3 = (d <= beaten) and Color3.fromRGB(120, 235, 110) or Color3.fromRGB(70, 74, 88)
			end
			-- players closest to winning go to the top
			row.LayoutOrder = 100 - beaten * 10 + lane:GetAttribute("Index")
		end
	end
end

---------------------------------------------------------------------
-- 4) SEND WAVE button (for your own lane)
---------------------------------------------------------------------
local button = Instance.new("TextButton")
button.AnchorPoint = Vector2.new(1, 1)
button.Position = UDim2.new(1, -20, 1, -20)
button.Size = UDim2.fromOffset(260, 86)
button.Text = ""
button.Parent = gui
Instance.new("UICorner", button).CornerRadius = UDim.new(0, 18)
local buttonStroke = Instance.new("UIStroke")
buttonStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
buttonStroke.Thickness = 4
buttonStroke.Parent = button
local buttonScale = Instance.new("UIScale")
buttonScale.Parent = button
local buttonTitle = makeLabel(button, "", UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 6))
local buttonInfo = makeLabel(button, "", UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 52), Color3.fromRGB(235, 255, 235))

local function setButton(enabled, title, info)
	button.BackgroundColor3 = enabled and Color3.fromRGB(70, 200, 80) or Color3.fromRGB(110, 110, 120)
	buttonStroke.Color = enabled and Color3.fromRGB(20, 80, 20) or Color3.fromRGB(50, 50, 60)
	button.AutoButtonColor = enabled
	buttonTitle.Text = title
	buttonInfo.Text = info
end

local function refreshButton()
	local lane = myLane()
	local state = workspace:GetAttribute("RoundState")
	if not lane then
		setButton(false, "NO LANE", "Wait for a free lane")
		return
	end
	local waveNumber = lane:GetAttribute("Wave") or 1
	local info = WaveList[waveNumber]
	if state == "Intermission" then
		setButton(false, "GET READY...", ("Waves unlock in %d"):format(workspace:GetAttribute("Countdown") or 0))
	elseif state == "Podium" then
		setButton(false, "ROUND OVER", "Next round soon!")
	elseif lane:GetAttribute("Phase") == "Wave" then
		setButton(false, "WAVE GOING...", "Watch your bridge!")
	else
		setButton(true, ("SEND WAVE %d"):format(waveNumber), ("%s - weight %d"):format(info.Name, info.Weight))
	end
end

button.Activated:Connect(function()
	local lane = myLane()
	if lane and workspace:GetAttribute("RoundState") == "Playing" and lane:GetAttribute("Phase") ~= "Wave" then
		bounce(buttonScale, 0.85)
		remotes.SendWave:FireServer()
	end
end)

---------------------------------------------------------------------
-- Keep everything up to date (attributes change on the server; we listen)
---------------------------------------------------------------------
local function refreshAll()
	refreshPill()
	refreshButton()
	refreshRace()
end
for _, name in ipairs({ "RoundState", "RoundNumber", "Countdown" }) do
	workspace:GetAttributeChangedSignal(name):Connect(refreshAll)
end
player:GetAttributeChangedSignal("Lane"):Connect(refreshAll)
local function watchLane(lane)
	lane.AttributeChanged:Connect(refreshAll)
end
for _, lane in ipairs(lanesFolder:GetChildren()) do watchLane(lane) end
lanesFolder.ChildAdded:Connect(watchLane)
refreshAll()

-- In the lobby there's no race: hide the race parts of the screen
local function applyMode()
	local inLobby = workspace:GetAttribute("GameMode") == "Lobby"
	pill.Visible = not inLobby
	race.Visible = not inLobby
	button.Visible = not inLobby
end
applyMode()
workspace:GetAttributeChangedSignal("GameMode"):Connect(applyMode)

---------------------------------------------------------------------
-- 5) Announcements
---------------------------------------------------------------------
local banner = Instance.new("Frame")
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 80)
banner.Size = UDim2.fromOffset(620, 110)
banner.BackgroundTransparency = 1
banner.Visible = false
banner.Parent = gui
local bannerScale = Instance.new("UIScale")
bannerScale.Parent = banner
local title = makeLabel(banner, "", UDim2.new(1, 0, 0, 64), UDim2.fromOffset(0, 0))
local subtitle = makeLabel(banner, "", UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 68))
for _, label in ipairs({ title, subtitle }) do
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(25, 25, 35)
	stroke.Parent = label
end

local lastAnnouncement = 0
remotes.Announce.OnClientEvent:Connect(function(titleText, subtitleText, color)
	lastAnnouncement += 1
	local myNumber = lastAnnouncement
	title.Text = titleText
	title.TextColor3 = color or Color3.new(1, 1, 1)
	subtitle.Text = subtitleText or ""
	banner.Visible = true
	bounce(bannerScale, 0.4)
	-- hide it after a few seconds (unless a newer message replaced it)
	task.delay(3.5, function()
		if lastAnnouncement == myNumber then
			banner.Visible = false
		end
	end)
end)
