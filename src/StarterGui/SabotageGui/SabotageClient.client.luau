-- SabotageClient: the Sabotage window.
-- Open it with the red SABOTAGE button (left side) or at the sabotage stand (press E).
--   1) Pick a target (another player's bridge)
--   2) Pick an attack: Bomb / Termites / Nuke
--   Or protect your own bridge: Shield / Repair Kit
-- The server (Sabotage script) checks coins and does the real work.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SabotageItems = require(ReplicatedStorage:WaitForChild("SabotageItems"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Sabotage")
local player = Players.LocalPlayer
local coins = player:WaitForChild("leaderstats"):WaitForChild("Coins")
local lanesFolder = workspace:WaitForChild("Lanes")
local gui = script.Parent

local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local GREEN = Color3.fromRGB(70, 200, 80)
local GRAY = Color3.fromRGB(95, 95, 108)
local RED_BTN = Color3.fromRGB(210, 70, 70)

local selectedLane = nil -- the target you picked

local function corner(parent, radius)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, radius); c.Parent = parent
end
local function label(parent, text, size, position, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size; l.Position = position
	l.Text = text; l.TextScaled = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.FontFace = FONT
	l.Parent = parent
	return l
end
local function pop(object, from)
	local scale = object:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", object)
	scale.Scale = from
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
local function now() return workspace:GetServerTimeNow() end
local function myLane() return lanesFolder:FindFirstChild("Lane" .. tostring(player:GetAttribute("Lane"))) end
local function shieldLeft(lane) return math.max(0, math.ceil((lane:GetAttribute("ShieldUntil") or 0) - now())) end

---------------------------------------------------------------------
-- The red SABOTAGE button (under the SHOP button)
---------------------------------------------------------------------
local openButton = Instance.new("TextButton")
openButton.Position = UDim2.fromOffset(16, 390)
openButton.Size = UDim2.fromOffset(190, 54)
openButton.BackgroundColor3 = Color3.fromRGB(150, 70, 200)
openButton.Text = ""
openButton.Parent = gui
corner(openButton, 14)
local openStroke = Instance.new("UIStroke"); openStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; openStroke.Thickness = 3; openStroke.Color = Color3.fromRGB(60, 20, 90); openStroke.Parent = openButton
label(openButton, "SABOTAGE", UDim2.new(1, -20, 1, -14), UDim2.fromOffset(10, 7))

---------------------------------------------------------------------
-- The window
---------------------------------------------------------------------
local window = Instance.new("Frame")
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.52)
window.Size = UDim2.fromOffset(720, 470)
window.BackgroundColor3 = Color3.fromRGB(35, 30, 48)
window.Visible = false
window.Parent = gui
corner(window, 20)
local ws = Instance.new("UIStroke"); ws.Thickness = 4; ws.Color = Color3.fromRGB(170, 100, 230); ws.Parent = window
local sizeLimit = Instance.new("UISizeConstraint"); sizeLimit.MaxSize = Vector2.new(720, 470); sizeLimit.Parent = window

label(window, "SABOTAGE", UDim2.new(1, -140, 0, 44), UDim2.fromOffset(70, 10), Color3.fromRGB(255, 110, 110))
local coinsLabel = label(window, "", UDim2.new(1, -40, 0, 22), UDim2.fromOffset(20, 54), Color3.fromRGB(255, 230, 150))
local closeButton = Instance.new("TextButton")
closeButton.AnchorPoint = Vector2.new(1, 0); closeButton.Position = UDim2.new(1, -14, 0, 12); closeButton.Size = UDim2.fromOffset(46, 46)
closeButton.BackgroundColor3 = Color3.fromRGB(220, 70, 70); closeButton.Text = "X"; closeButton.TextScaled = true
closeButton.TextColor3 = Color3.new(1, 1, 1); closeButton.FontFace = FONT; closeButton.Parent = window
corner(closeButton, 12)

-- left: targets
label(window, "1. Pick a target", UDim2.fromOffset(300, 26), UDim2.fromOffset(20, 86), Color3.fromRGB(220, 200, 255)).TextXAlignment = Enum.TextXAlignment.Left
local targetList = Instance.new("Frame")
targetList.BackgroundTransparency = 1
targetList.Position = UDim2.fromOffset(20, 118)
targetList.Size = UDim2.fromOffset(320, 230)
targetList.Parent = window
local tl = Instance.new("UIListLayout"); tl.Padding = UDim.new(0, 6); tl.SortOrder = Enum.SortOrder.LayoutOrder; tl.Parent = targetList
local noTargets = label(targetList, "No other players yet!", UDim2.new(1, 0, 0, 30), UDim2.new(), Color3.fromRGB(180, 180, 190))
local noTargetsTip = label(targetList, "Sabotage needs another player in your arena. Bring friends in your mine cart!", UDim2.new(1, 0, 0, 44), UDim2.new(), Color3.fromRGB(200, 200, 215))
noTargetsTip.TextWrapped = true

-- a red line that explains why a button can't be used right now
local hint = label(window, "", UDim2.fromOffset(330, 22), UDim2.fromOffset(370, 324), Color3.fromRGB(255, 130, 120))
local hintNumber = 0
local function showHint(text)
	hintNumber += 1
	local mine = hintNumber
	hint.Text = text
	pop(hint, 0.7)
	task.delay(2.5, function() if hintNumber == mine then hint.Text = "" end end)
end

-- right: attacks
label(window, "2. Pick an attack", UDim2.fromOffset(330, 26), UDim2.fromOffset(370, 86), Color3.fromRGB(220, 200, 255)).TextXAlignment = Enum.TextXAlignment.Left

local function makeItemButton(parent, item, position, size)
	local button = Instance.new("TextButton")
	button.Position = position
	button.Size = size
	button.Text = ""
	button.AutoButtonColor = true
	button.Parent = parent
	corner(button, 12)
	local swatch = Instance.new("Frame"); swatch.Size = UDim2.fromOffset(30, 30); swatch.Position = UDim2.fromOffset(10, 10)
	swatch.BackgroundColor3 = item.Color; swatch.Parent = button; corner(swatch, 8)
	local title = label(button, item.Title, UDim2.new(1, -150, 0, 26), UDim2.fromOffset(48, 7))
	title.TextXAlignment = Enum.TextXAlignment.Left
	local desc = label(button, item.Description, UDim2.new(1, -60, 0, 18), UDim2.fromOffset(48, 34), Color3.fromRGB(215, 215, 230))
	desc.TextXAlignment = Enum.TextXAlignment.Left
	local price = label(button, "", UDim2.fromOffset(100, 26), UDim2.new(1, -110, 0, 7), Color3.fromRGB(255, 225, 120))
	price.TextXAlignment = Enum.TextXAlignment.Right
	return button, price
end

local attackButtons = {}
for i, id in ipairs(SabotageItems.AttackOrder) do
	local button, priceLabel = makeItemButton(window, SabotageItems[id], UDim2.fromOffset(370, 118 + (i - 1) * 68), UDim2.fromOffset(330, 60))
	attackButtons[id] = { button = button, price = priceLabel }
	button.Activated:Connect(function()
		pop(button, 0.85)
		local price = SabotageItems.getAttackPrice(id, selectedLane, lanesFolder)
		if workspace:GetAttribute("RoundState") ~= "Playing" then
			showHint("Wait for the race to start!")
		elseif not selectedLane then
			showHint(noTargets.Visible and "Nobody to attack yet - bring a friend!" or "Pick a target on the left first!")
		elseif shieldLeft(selectedLane) > 0 then
			showHint("That bridge has a shield right now.")
		elseif coins.Value < price then
			showHint(("You need %d coins for that."):format(price))
		else
			remote:FireServer("Attack", selectedLane:GetAttribute("Index"), id)
		end
	end)
end

-- bottom: protect yourself
label(window, "Protect your bridge", UDim2.fromOffset(330, 24), UDim2.fromOffset(20, 358), Color3.fromRGB(170, 230, 255)).TextXAlignment = Enum.TextXAlignment.Left
local defenseButtons = {}
for i, id in ipairs(SabotageItems.DefenseOrder) do
	local button, priceLabel = makeItemButton(window, SabotageItems[id], UDim2.fromOffset(20 + (i - 1) * 345, 388), UDim2.fromOffset(335, 60))
	defenseButtons[id] = { button = button, price = priceLabel }
	button.Activated:Connect(function()
		pop(button, 0.85)
		if workspace:GetAttribute("RoundState") ~= "Playing" then
			showHint("Wait for the race to start!")
		elseif coins.Value < SabotageItems[id].Price then
			showHint(("You need %d coins for that."):format(SabotageItems[id].Price))
		else
			remote:FireServer("Defend", id)
		end
	end)
end

---------------------------------------------------------------------
-- Keep the window up to date
---------------------------------------------------------------------
local targetRows = {} -- [lane] = row button
local function refresh()
	coinsLabel.Text = ("You have %d Coins"):format(coins.Value)
	local playing = workspace:GetAttribute("RoundState") == "Playing"
	local mine = myLane()
	local leader = SabotageItems.getLeaderLane(lanesFolder)

	-- target rows
	local anyTarget = false
	for _, lane in ipairs(lanesFolder:GetChildren()) do
		local row = targetRows[lane]
		local isTarget = lane ~= mine and lane:GetAttribute("Owner") ~= 0
		if not isTarget then
			if row then row.Visible = false end
			if selectedLane == lane then selectedLane = nil end
		else
			anyTarget = true
			if not row then
				row = Instance.new("TextButton")
				row.Size = UDim2.new(1, 0, 0, 40)
				row.Text = ""
				row.BackgroundColor3 = Color3.fromRGB(55, 50, 72)
				row.Parent = targetList
				corner(row, 10)
				local stroke = Instance.new("UIStroke"); stroke.Name = "Pick"; stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; stroke.Thickness = 3; stroke.Color = Color3.new(1, 1, 1); stroke.Parent = row
				local dot = Instance.new("Frame"); dot.Name = "Dot"; dot.Size = UDim2.fromOffset(22, 22); dot.Position = UDim2.fromOffset(9, 9); dot.Parent = row; corner(dot, 11)
				local name = label(row, "", UDim2.new(1, -150, 1, -12), UDim2.fromOffset(40, 6)); name.Name = "PlayerName"; name.TextXAlignment = Enum.TextXAlignment.Left
				local status = label(row, "", UDim2.fromOffset(110, 22), UDim2.new(1, -116, 0, 9), Color3.fromRGB(255, 225, 120)); status.Name = "Status"; status.TextXAlignment = Enum.TextXAlignment.Right
				row.Activated:Connect(function()
					selectedLane = lane
					refresh()
				end)
				targetRows[lane] = row
			end
			row.Visible = true
			row.LayoutOrder = lane:GetAttribute("Index")
			row.Dot.BackgroundColor3 = lane:GetAttribute("Color") or Color3.new(1, 1, 1)
			row.PlayerName.Text = ("%s  (wave %d)"):format(lane:GetAttribute("OwnerName"), lane:GetAttribute("Wave") or 1)
			local shield = shieldLeft(lane)
			if shield > 0 then
				row.Status.Text = ("SHIELD %ds"):format(shield)
				row.Status.TextColor3 = Color3.fromRGB(130, 210, 255)
			elseif lane == leader then
				row.Status.Text = "LEADER -50%"
				row.Status.TextColor3 = Color3.fromRGB(255, 225, 120)
			else
				row.Status.Text = ""
			end
			row.Pick.Enabled = (selectedLane == lane)
		end
	end
	noTargets.Visible = not anyTarget
	noTargetsTip.Visible = not anyTarget
	if not selectedLane and anyTarget then
		if leader and leader ~= mine and leader:GetAttribute("Owner") ~= 0 then
			selectedLane = leader
		else
			for _, lane in ipairs(lanesFolder:GetChildren()) do
				if lane ~= mine and lane:GetAttribute("Owner") ~= 0 and (not selectedLane or lane:GetAttribute("Index") < selectedLane:GetAttribute("Index")) then
					selectedLane = lane
				end
			end
		end
		if selectedLane and targetRows[selectedLane] then targetRows[selectedLane].Pick.Enabled = true end
	end

	-- attack buttons
	local targetShielded = selectedLane and shieldLeft(selectedLane) > 0
	for id, b in pairs(attackButtons) do
		local price = SabotageItems.getAttackPrice(id, selectedLane, lanesFolder)
		local nukeUsed = id == "Nuke" and workspace:GetAttribute("NukeRound") == workspace:GetAttribute("RoundNumber")
		local ok = playing and selectedLane ~= nil and not targetShielded and not nukeUsed and coins.Value >= price
		b.button.BackgroundColor3 = ok and RED_BTN or GRAY
		b.button.AutoButtonColor = ok
		if nukeUsed then
			b.price.Text = "USED"
		else
			b.price.Text = price .. " Coins"
		end
	end
	-- defense buttons
	local myShield = mine and shieldLeft(mine) or 0
	for id, b in pairs(defenseButtons) do
		local item = SabotageItems[id]
		local ok = playing and mine ~= nil and coins.Value >= item.Price
		b.button.BackgroundColor3 = ok and GREEN or GRAY
		b.button.AutoButtonColor = ok
		if id == "Shield" and myShield > 0 then
			b.price.Text = ("ON %ds"):format(myShield)
		else
			b.price.Text = item.Price .. " Coins"
		end
	end
end

---------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------
local openedAtStand = false
local function open()
	if window.Visible then return end
	refresh()
	window.Visible = true
	pop(window, 0.6)
end
local function close()
	window.Visible = false
end
-- no sabotage in the lobby
local function applyMode()
	openButton.Visible = workspace:GetAttribute("GameMode") ~= "Lobby"
	if not openButton.Visible then window.Visible = false end
end
applyMode()
workspace:GetAttributeChangedSignal("GameMode"):Connect(applyMode)
openButton.Activated:Connect(function()
	if window.Visible then close() else openedAtStand = false; open() end
end)
closeButton.Activated:Connect(close)
local stand = workspace:WaitForChild("SabotageStand")
local prompt = stand:WaitForChild("Counter"):WaitForChild("OpenSabotagePrompt")
prompt.Triggered:Connect(function() openedAtStand = true; open() end)
prompt.PromptHidden:Connect(function() if openedAtStand then close() end end)

-- refresh a few times a second while open (shield timers count down)
task.spawn(function()
	while true do
		if window.Visible then refresh() end
		task.wait(0.3)
	end
end)
