-- HammerClient: runs on YOUR screen while you hold the Hammer.
--  * shows a menu to pick a bridge piece (or a concrete Pillar)
--  * shows a see-through "ghost" where it will go (red = not enough materials)
--  * when you click, asks the server (Building script) to build it
-- Pieces go ON the bridge squares. Pillars go UNDER them, in the river.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BridgePieces = require(ReplicatedStorage:WaitForChild("BridgePieces"))
local placeRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PlaceBridgePiece")

local tool = script.Parent
local player = Players.LocalPlayer
local mouse = player:GetMouse()
local lanesFolder = workspace:WaitForChild("Lanes")
local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local HINT_TEXT = "Pick a piece, then click a blue square over the river!"

local selectedId = BridgePieces.Order[1]
local hoveredSlot = nil
local menu, ghost, loopConnection, hintLabel
local buttonStrokes = {} -- [pieceId] = white outline (shows what's selected)
local lockCovers = {}    -- [pieceId] = dark "LOCKED" cover

-- Your own lane (the server tells us with the "Lane" attribute)
local function getMyLane()
	return lanesFolder:FindFirstChild("Lane" .. tostring(player:GetAttribute("Lane")))
end

-- Some things must be bought in the Shop first
local function isLocked(pieceId)
	return BridgePieces[pieceId].NeedsUnlock == true and not player:GetAttribute("Unlocked_" .. pieceId)
end

local function canAfford(def)
	local stats = player:FindFirstChild("leaderstats")
	local wallet = stats and stats:FindFirstChild(def.Resource)
	return wallet ~= nil and wallet.Value >= def.Cost
end

---------------------------------------------------------------------
-- The build menu at the bottom of the screen
---------------------------------------------------------------------
local function refreshMenu()
	for id, stroke in pairs(buttonStrokes) do
		stroke.Enabled = (id == selectedId)
	end
	for id, cover in pairs(lockCovers) do
		cover.Visible = isLocked(id)
	end
end

local function makeLabel(parent, text, size, position, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Text = text
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.FontFace = FONT
	l.Parent = parent
	return l
end

local function flashHint(text)
	if not hintLabel then return end
	hintLabel.Text = text
	hintLabel.TextColor3 = Color3.fromRGB(255, 205, 50)
	task.delay(2, function()
		if hintLabel then
			hintLabel.Text = HINT_TEXT
			hintLabel.TextColor3 = Color3.new(1, 1, 1)
		end
	end)
end

local BUTTON_W, BUTTON_H, GAP = 112, 100, 8

local function buildMenu()
	local gui = Instance.new("ScreenGui")
	gui.Name = "BuildMenu"
	gui.ResetOnSpawn = false

	local holder = Instance.new("Frame") -- everything in here shrinks on small screens
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -130)
	local count = #BridgePieces.Order
	holder.Size = UDim2.fromOffset(count * BUTTON_W + (count - 1) * GAP, BUTTON_H + 34)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local function fit()
		local width = workspace.CurrentCamera.ViewportSize.X
		scale.Scale = math.min(1, (width - 40) / holder.Size.X.Offset)
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	hintLabel = makeLabel(holder, HINT_TEXT, UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 0))
	hintLabel.TextXAlignment = Enum.TextXAlignment.Center
	local hs = Instance.new("UIStroke"); hs.Thickness = 2; hs.Parent = hintLabel

	for i, id in ipairs(BridgePieces.Order) do
		local def = BridgePieces[id]
		local button = Instance.new("TextButton")
		button.Name = id
		button.Position = UDim2.fromOffset((i - 1) * (BUTTON_W + GAP), 34)
		button.Size = UDim2.fromOffset(BUTTON_W, BUTTON_H)
		button.BackgroundColor3 = def.Kind == "Support" and Color3.fromRGB(55, 60, 75) or Color3.fromRGB(40, 44, 56)
		button.BackgroundTransparency = 0.15
		button.Text = ""
		button.Parent = holder
		Instance.new("UICorner", button).CornerRadius = UDim.new(0, 12)

		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Thickness = 4
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Parent = button
		buttonStrokes[id] = stroke

		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.fromOffset(24, def.Kind == "Support" and 30 or 24)
		swatch.Position = UDim2.fromOffset(8, 8)
		swatch.BackgroundColor3 = def.Color
		swatch.Parent = button
		Instance.new("UICorner", swatch).CornerRadius = UDim.new(0, 6)

		makeLabel(button, def.DisplayName, UDim2.new(1, -42, 0, 30), UDim2.fromOffset(36, 6))
		makeLabel(button, ("%d %s"):format(def.Cost, def.Resource), UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 42), Color3.fromRGB(255, 220, 150))
		local info = def.Kind == "Support" and "2x strength!" or ("Holds " .. def.Strength)
		makeLabel(button, info, UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 70), Color3.fromRGB(170, 220, 255))

		local cover = Instance.new("TextLabel")
		cover.Size = UDim2.fromScale(1, 1)
		cover.BackgroundColor3 = Color3.fromRGB(10, 10, 15)
		cover.BackgroundTransparency = 0.25
		cover.Text = "LOCKED\nBuy in Shop"
		cover.TextScaled = true
		cover.TextColor3 = Color3.fromRGB(255, 205, 50)
		cover.FontFace = FONT
		cover.ZIndex = 5
		cover.Parent = button
		Instance.new("UICorner", cover).CornerRadius = UDim.new(0, 12)
		lockCovers[id] = cover

		button.Activated:Connect(function()
			if isLocked(id) then
				flashHint("Buy " .. def.DisplayName .. "s in the Shop first!")
				return
			end
			selectedId = id
			refreshMenu()
			if def.Kind == "Support" then
				flashHint("Click a square: a pillar grows under it!")
			end
		end)
	end

	refreshMenu()
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

---------------------------------------------------------------------
-- The ghost preview
---------------------------------------------------------------------
local function makeGhost()
	local part = Instance.new("Part")
	part.Name = "BuildGhost"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false -- so the mouse "looks through" it
	part.CanTouch = false
	part.Transparency = 0.45
	local box = Instance.new("SelectionBox")
	box.Name = "Outline"
	box.Adornee = part
	box.LineThickness = 0.06
	box.Parent = part
	return part
end

-- What square is the mouse pointing at? (one of YOUR pieces counts too)
local function getPointedSlot()
	local target = mouse.Target
	local lane = getMyLane()
	if not target or not lane then return nil end
	if target.Parent == lane.Slots then
		return target
	end
	if target.Parent == lane.Pieces then
		return lane.Slots:FindFirstChild(target:GetAttribute("SlotName"))
	end
	return nil -- other players' bridges don't count
end

-- Runs every frame while the Hammer is out
local function update()
	hoveredSlot = getPointedSlot()
	local def = BridgePieces[selectedId]
	local show = false
	if hoveredSlot then
		if def.Kind == "Support" then
			-- pillar: a column in the river under the square
			if not hoveredSlot:GetAttribute("Pillar") then
				ghost.Size = def.Size
				ghost.CFrame = CFrame.new(hoveredSlot.Position.X, def.Size.Y / 2, hoveredSlot.Position.Z)
				show = true
			end
		elseif hoveredSlot:GetAttribute("PieceId") ~= selectedId then
			ghost.Size = def.Size
			ghost.CFrame = hoveredSlot.CFrame + Vector3.new(0, 0.05, 0)
			show = true
		end
	end
	if show then
		local ok = canAfford(def)
		ghost.Material = def.Material
		ghost.Color = ok and def.Color or Color3.fromRGB(255, 80, 80)
		ghost.Outline.Color3 = ok and Color3.new(1, 1, 1) or Color3.fromRGB(255, 80, 80)
		ghost.Parent = workspace
	else
		ghost.Parent = nil
	end
end

---------------------------------------------------------------------
-- Equip / unequip / click
---------------------------------------------------------------------
player.AttributeChanged:Connect(function()
	if menu then refreshMenu() end -- something got unlocked in the Shop
end)

tool.Equipped:Connect(function()
	menu = buildMenu()
	ghost = makeGhost()
	loopConnection = RunService.RenderStepped:Connect(update)
end)

tool.Unequipped:Connect(function()
	if loopConnection then loopConnection:Disconnect() end
	if menu then menu:Destroy() end
	if ghost then ghost:Destroy() end
	menu, ghost, loopConnection, hoveredSlot, hintLabel = nil, nil, nil, nil, nil
end)

tool.Activated:Connect(function()
	if hoveredSlot then
		placeRemote:FireServer(hoveredSlot, selectedId)
	end
end)
