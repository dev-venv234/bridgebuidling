-- ShopClient: the ONE shop window, with three tabs:
--   PASSES    - Robux game passes (2x Materials, Build Budget, VIP)
--   COSMETICS - Robux skins and trails (looks only, never pay-to-win)
--   BUNDLES   - the Starter Pack
-- Open it with the yellow SHOP button (left side) or at a Style Shop stall (E).
-- Coin upgrades (tools, bridge pieces) have their own page: the shop stand (E)
-- or the COIN UPGRADES button in the window's corner. All buying happens on the SERVER;
-- this script only draws the window and sends requests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local ShopItems = require(ReplicatedStorage:WaitForChild("ShopItems"))
local RobuxItems = require(ReplicatedStorage:WaitForChild("RobuxShopItems"))
local CosmeticItems = require(ReplicatedStorage:WaitForChild("CosmeticItems"))
local RankConfig = require(ReplicatedStorage:WaitForChild("RankConfig"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local buyRemote = Remotes:WaitForChild("BuyItem") -- coin items
local robuxRemote = Remotes:WaitForChild("RobuxShop") -- passes, bundles, new cosmetics
local styleRemote = Remotes:WaitForChild("Cosmetics") -- the older game-pass cosmetics

local player = Players.LocalPlayer
local coins = player:WaitForChild("leaderstats"):WaitForChild("Coins")
local gui = script.Parent

local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local GOLD = Color3.fromRGB(255, 200, 60)
local GREEN = Color3.fromRGB(70, 200, 80)
local BLUE = Color3.fromRGB(60, 140, 230)
local GRAY = Color3.fromRGB(95, 95, 108)
local CARD = Color3.fromRGB(52, 56, 72)

-- A "ka-ching" for buying things (only you hear it)
local buySound = Instance.new("Sound")
buySound.SoundId = "rbxassetid://9113849583"
buySound.Volume = 0.8
buySound.Parent = gui

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent, text, size, position, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Text = text
	l.TextScaled = true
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

---------------------------------------------------------------------
-- The SHOP button (left side, under the counters)
---------------------------------------------------------------------
local openButton = Instance.new("TextButton")
openButton.Position = UDim2.fromOffset(16, 328)
openButton.Size = UDim2.fromOffset(190, 54)
openButton.BackgroundColor3 = Color3.fromRGB(255, 190, 40)
openButton.Text = ""
openButton.Parent = gui
corner(openButton, 14)
local openStroke = Instance.new("UIStroke")
openStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
openStroke.Thickness = 3
openStroke.Color = Color3.fromRGB(120, 70, 10)
openStroke.Parent = openButton
label(openButton, "SHOP", UDim2.new(1, -20, 1, -14), UDim2.fromOffset(10, 7), Color3.fromRGB(90, 45, 0))

---------------------------------------------------------------------
-- The shop window (with the tab bar under the title)
---------------------------------------------------------------------
local window = Instance.new("Frame")
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.5)
window.Size = UDim2.fromOffset(700, 500)
window.BackgroundColor3 = Color3.fromRGB(35, 38, 50)
window.Visible = false
window.Parent = gui
corner(window, 20)
local windowStroke = Instance.new("UIStroke")
windowStroke.Thickness = 4
windowStroke.Color = GOLD
windowStroke.Parent = window
local sizeLimit = Instance.new("UISizeConstraint")
sizeLimit.MaxSize = Vector2.new(700, 500)
sizeLimit.Parent = window
local windowScale = Instance.new("UIScale")
windowScale.Parent = window

local titleLabel = label(window, "SHOP", UDim2.new(1, -360, 0, 44), UDim2.fromOffset(180, 12), GOLD)

-- Small switch between the Robux shop and the coin upgrades
local upgradesButton = Instance.new("TextButton")
upgradesButton.Position = UDim2.fromOffset(14, 18)
upgradesButton.Size = UDim2.fromOffset(150, 36)
upgradesButton.BackgroundColor3 = CARD
upgradesButton.TextScaled = true
upgradesButton.TextColor3 = Color3.fromRGB(255, 230, 150)
upgradesButton.FontFace = FONT
upgradesButton.Parent = window
corner(upgradesButton, 10)
local coinsLabel = label(window, "", UDim2.new(1, -40, 0, 22), UDim2.fromOffset(20, 62), Color3.fromRGB(255, 230, 150))

local closeButton = Instance.new("TextButton")
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Position = UDim2.new(1, -14, 0, 14)
closeButton.Size = UDim2.fromOffset(50, 50)
closeButton.BackgroundColor3 = Color3.fromRGB(220, 70, 70)
closeButton.Text = "X"
closeButton.TextScaled = true
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.FontFace = FONT
closeButton.Parent = window
corner(closeButton, 12)

local footerText = RunService:IsStudio()
	and "Studio test: Robux items are FREE here. Real players pay Robux."
	or "Always ask a grown-up before buying with Robux!"
label(window, footerText, UDim2.new(1, -40, 0, 20), UDim2.new(0, 20, 1, -32), Color3.fromRGB(255, 225, 150))

---------------------------------------------------------------------
-- The tabs: one button + one scrolling card grid for each
---------------------------------------------------------------------
local TABS = RobuxItems.Tabs -- Passes, Cosmetics, Bundles
local PAGES = { "Upgrades", "Passes", "Cosmetics", "Bundles" } -- Upgrades has no tab
local tabButtons, grids = {}, {}
local activeTab = "Passes"
local lastShopTab = "Passes"
local tabRow

local function selectTab(name)
	activeTab = name
	local upgrades = name == "Upgrades"
	if not upgrades then lastShopTab = name end
	for _, n in ipairs(PAGES) do
		grids[n].Visible = n == name
	end
	for _, n in ipairs(TABS) do
		local selected = n == name
		tabButtons[n].BackgroundColor3 = selected and GOLD or CARD
		tabButtons[n].TextColor3 = selected and Color3.fromRGB(80, 45, 0) or Color3.new(1, 1, 1)
	end
	tabRow.Visible = not upgrades
	titleLabel.Text = upgrades and "UPGRADES" or "SHOP"
	upgradesButton.Text = upgrades and "< ROBUX SHOP" or "COIN UPGRADES"
end

tabRow = Instance.new("Frame")
tabRow.BackgroundTransparency = 1
tabRow.Position = UDim2.fromOffset(20, 90)
tabRow.Size = UDim2.new(1, -40, 0, 46)
tabRow.Parent = window
local tabList = Instance.new("UIListLayout")
tabList.FillDirection = Enum.FillDirection.Horizontal
tabList.Padding = UDim.new(0, 8)
tabList.SortOrder = Enum.SortOrder.LayoutOrder
tabList.Parent = tabRow

for i, name in ipairs(PAGES) do
	local grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 8
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.Position = UDim2.fromOffset(20, name == "Upgrades" and 90 or 146)
	grid.Size = UDim2.new(1, -40, 1, name == "Upgrades" and -128 or -184)
	grid.Visible = false
	grid.Parent = window
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(0.5, -14, 0, 184)
	gl.CellPadding = UDim2.fromOffset(16, 16)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	grids[name] = grid
end

for i, name in ipairs(TABS) do
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = i
	btn.Size = UDim2.new(1 / 3, -6, 1, 0)
	btn.BackgroundColor3 = CARD
	btn.TextScaled = true
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.FontFace = FONT
	btn.Text = string.upper(name)
	btn.Parent = tabRow
	corner(btn, 12)
	tabButtons[name] = btn
	btn.Activated:Connect(function()
		selectTab(name)
	end)

end

---------------------------------------------------------------------
-- UPGRADES tab: the coin items (same rules as the server's Shop script)
---------------------------------------------------------------------
local function getPrice(item)
	if item.Kind == "Unlock" then
		if player:GetAttribute("Unlocked_" .. item.Piece) then return nil end
		return item.Price
	else
		local level = player:GetAttribute(item.Attribute) or 1
		return item.Prices[level]
	end
end

local cards = {} -- [itemId] = { refresh = function }

for i, itemId in ipairs(ShopItems.Order) do
	local item = ShopItems[itemId]

	local card = Instance.new("Frame")
	card.LayoutOrder = i
	card.BackgroundColor3 = CARD
	card.Parent = grids.Upgrades
	corner(card, 14)

	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.fromOffset(40, 40)
	swatch.Position = UDim2.fromOffset(12, 12)
	swatch.BackgroundColor3 = item.Color
	swatch.Parent = card
	corner(swatch, 10)

	local title = label(card, item.Title, UDim2.new(1, -148, 0, 34), UDim2.fromOffset(62, 14))
	title.TextXAlignment = Enum.TextXAlignment.Left

	local badge = Instance.new("TextLabel")
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, -12, 0, 12)
	badge.Size = UDim2.fromOffset(66, 24)
	badge.BackgroundColor3 = item.Kind == "Tool" and Color3.fromRGB(255, 150, 60) or Color3.fromRGB(90, 160, 255)
	badge.Text = item.Kind == "Tool" and "TOOL" or "BRIDGE"
	badge.TextScaled = true
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.FontFace = FONT
	badge.Parent = card
	corner(badge, 8)

	local description = label(card, "", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 58), Color3.fromRGB(200, 210, 230))
	description.TextXAlignment = Enum.TextXAlignment.Left
	description.TextWrapped = true

	local stats = label(card, "", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 102), Color3.fromRGB(150, 200, 255))
	stats.TextXAlignment = Enum.TextXAlignment.Left
	stats.TextWrapped = true

	local buy = Instance.new("TextButton")
	buy.AnchorPoint = Vector2.new(0.5, 1)
	buy.Position = UDim2.new(0.5, 0, 1, -10)
	buy.Size = UDim2.new(1, -24, 0, 40)
	buy.Text = ""
	buy.Parent = card
	corner(buy, 10)
	local buyText = label(buy, "", UDim2.new(1, -16, 1, -10), UDim2.fromOffset(8, 5))

	local function refresh()
		local price = getPrice(item)
		if item.Kind == "Tool" then
			local level = player:GetAttribute(item.Attribute) or 1
			if price then
				description.Text = ("Level %d -> %d: "):format(level, level + 1) .. item.Description:format(level + 1)
				stats.Text = ("Now: %d %s per hit -> Next: %d"):format(level, item.Resource, level + 1)
			else
				description.Text = ("Level %d - the best there is!"):format(level)
				stats.Text = ("%d %s per hit - maxed out!"):format(level, item.Resource)
			end
		else
			description.Text = item.Description
			stats.Text = item.Stats or ""
		end

		if not price then
			buy.BackgroundColor3 = GRAY
			buy.AutoButtonColor = false
			buyText.Text = item.Kind == "Unlock" and "OWNED" or "MAX LEVEL"
		elseif coins.Value >= price then
			buy.BackgroundColor3 = GREEN
			buy.AutoButtonColor = true
			buyText.Text = ("BUY - %d Coins"):format(price)
		else
			buy.BackgroundColor3 = Color3.fromRGB(150, 80, 80)
			buy.AutoButtonColor = false
			buyText.Text = ("Need %d more Coins"):format(price - coins.Value)
		end
	end

	buy.Activated:Connect(function()
		local price = getPrice(item)
		if price and coins.Value >= price then
			buyRemote:FireServer(itemId)
		else
			pop(buy, 0.85) -- "nope" wiggle
		end
	end)

	cards[itemId] = { refresh = refresh, card = card }
end

---------------------------------------------------------------------
-- PASSES / COSMETICS / BUNDLES tabs: the Robux items
-- Each card shows: price (not yours yet) / USE (yours) / ON (wearing it)
---------------------------------------------------------------------
local robuxCards = {} -- [itemId] = { refresh, card }
local robuxPrice = {} -- [itemId] = real price from Roblox (when it's on sale)
local notForSale = {} -- [itemId] = true when it exists but has no price yet

local KIND_BADGES = {
	Pass = { "PASS", Color3.fromRGB(255, 150, 60) },
	Bundle = { "BUNDLE", Color3.fromRGB(90, 160, 255) },
	BridgeSkin = { "BRIDGE SKIN", Color3.fromRGB(120, 235, 110) },
	VehicleSkin = { "VEHICLE SKIN", Color3.fromRGB(255, 120, 200) },
	BridgeTrail = { "TRAIL", Color3.fromRGB(180, 140, 255) },
	CrashFX = { "CRASH FX", Color3.fromRGB(255, 100, 100) },
	NameTag = { "TAG", Color3.fromRGB(255, 215, 90) },
}

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 220, 110)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 100, 255)),
})

local function addRobuxCard(id, item, remote, freeInStudio, grid, order)
	local card = Instance.new("Frame")
	card.LayoutOrder = order
	card.BackgroundColor3 = CARD
	card.Parent = grid
	corner(card, 14)

	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.fromOffset(40, 40)
	swatch.Position = UDim2.fromOffset(12, 12)
	swatch.BackgroundColor3 = item.Color
	swatch.Parent = card
	corner(swatch, 10)
	if id == "RainbowBridge" or id == "RainbowTrail" then
		local g = Instance.new("UIGradient")
		g.Color = RAINBOW
		g.Parent = swatch
	end

	local title = label(card, item.Title, UDim2.new(1, -168, 0, 34), UDim2.fromOffset(62, 14))
	title.TextXAlignment = Enum.TextXAlignment.Left

	local badgeInfo = KIND_BADGES[item.Kind] or { "ITEM", GOLD }
	local badge = Instance.new("TextLabel")
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, -12, 0, 12)
	badge.Size = UDim2.fromOffset(86, 24)
	badge.BackgroundColor3 = badgeInfo[2]
	badge.Text = badgeInfo[1]
	badge.TextScaled = true
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.FontFace = FONT
	badge.Parent = card
	corner(badge, 8)

	local description = label(card, item.Description, UDim2.new(1, -24, 0, 44), UDim2.fromOffset(12, 58), Color3.fromRGB(200, 210, 230))
	description.TextXAlignment = Enum.TextXAlignment.Left
	description.TextWrapped = true

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, -10)
	button.Size = UDim2.new(1, -24, 0, 40)
	button.Text = ""
	button.Parent = card
	corner(button, 10)
	local buttonText = label(button, "", UDim2.new(1, -16, 1, -10), UDim2.fromOffset(8, 5))

	local function refresh()
		local owned = player:GetAttribute("Owns_" .. id) == true
		local wearing = owned and item.Kind and player:GetAttribute("Equip_" .. item.Kind) == id
		local idNumber = item.GamePassId or item.ProductId or 0
		local freeTest = RunService:IsStudio() and freeInStudio
		local text, color, clickable

		if item.Kind == "Pass" then
			if owned then
				text, color = "OWNED - ON!", GREEN
			elseif idNumber > 0 and notForSale[id] then
				text, color = "SOON", GRAY
			elseif idNumber > 0 then
				text, color, clickable = "R$ " .. tostring(robuxPrice[id] or item.Price), GOLD, true
			elseif freeTest then
				text, color, clickable = "FREE (test)", GOLD, true
			else
				text, color = "SOON", GRAY
			end
		elseif item.Kind == "Bundle" then
			if owned then
				text, color = "OWNED - every round!", GREEN
			elseif idNumber > 0 and notForSale[id] then
				text, color = "SOON", GRAY
			elseif idNumber > 0 then
				text, color, clickable = "R$ " .. tostring(robuxPrice[id] or item.Price), GOLD, true
			elseif freeTest then
				text, color, clickable = "FREE (test)", GOLD, true
			else
				text, color = "SOON", GRAY
			end
		else -- a cosmetic you can wear
			if wearing then
				text, color, clickable = "ON (tap to take off)", GREEN, true
			elseif owned then
				text, color, clickable = "USE", BLUE, true
			elseif item.RequiresPass then
				-- VIP Gold: free, but only for VIPs
				if player:GetAttribute("Owns_" .. item.RequiresPass) then
					text, color, clickable = "FREE - claim it!", GOLD, true
				else
					text, color = "VIP ONLY", GRAY
				end
			elseif item.DailyDay then
				text, color = ("%d-DAY LOGIN STREAK"):format(item.DailyDay), GRAY
			elseif item.UnlockRank then
				-- Rank skins: earned by leveling up, not bought
				if (player:GetAttribute("Rank") or 1) >= RankConfig.indexOf(item.UnlockRank) then
					text, color, clickable = "FREE - claim it!", GOLD, true
				else
					text, color = "REACH " .. string.upper(item.UnlockRank), GRAY
				end
			elseif idNumber > 0 and notForSale[id] then
				text, color = "SOON", GRAY
			elseif idNumber > 0 then
				text, color, clickable = "R$ " .. tostring(robuxPrice[id] or item.Price), GOLD, true
			elseif freeTest then
				text, color, clickable = "FREE (test)", GOLD, true
			else
				text, color = "SOON", GRAY
			end
		end

		button.BackgroundColor3 = color
		button.AutoButtonColor = clickable == true
		buttonText.Text = text
	end

	button.Activated:Connect(function()
		pop(button, 0.9)
		local owned = player:GetAttribute("Owns_" .. id) == true
		local wearing = owned and item.Kind and player:GetAttribute("Equip_" .. item.Kind) == id
		if item.Kind ~= "Pass" and item.Kind ~= "Bundle" then
			-- cosmetics: wear it, take it off, or buy it
			if wearing then
				remote:FireServer("Unequip", id)
			elseif owned then
				remote:FireServer("Equip", id)
			else
				remote:FireServer("Buy", id)
			end
		elseif not owned then
			remote:FireServer("Buy", id)
		end
	end)

	robuxCards[id] = { refresh = refresh, card = card }
end

-- The new Robux items: passes, bundles, and the new cosmetics
for i, id in ipairs(RobuxItems.Order) do
	local item = RobuxItems[id]
	local tab = item.Kind == "Pass" and "Passes" or (item.Kind == "Bundle" and "Bundles" or "Cosmetics")
	addRobuxCard(id, item, robuxRemote, RobuxItems.FREE_IN_STUDIO, grids[tab], i)
end

-- Retired game-pass cosmetics: only shown to players who already own them
for i, id in ipairs(CosmeticItems.Order) do
	addRobuxCard(id, CosmeticItems[id], styleRemote, CosmeticItems.FREE_IN_STUDIO, grids.Cosmetics, 100 + i)
end

---------------------------------------------------------------------
-- Ask Roblox for the real prices of passes and products that exist
---------------------------------------------------------------------
local function refreshAll()
	for _, id in ipairs(CosmeticItems.Order) do
		robuxCards[id].card.Visible = player:GetAttribute("Owns_" .. id) == true
	end
	coinsLabel.Text = ("You have %d Coins"):format(coins.Value)
	for _, c in pairs(cards) do
		c.refresh()
	end
	for _, c in pairs(robuxCards) do
		c.refresh()
	end
end

refreshAll()
coins.Changed:Connect(refreshAll)

-- When the server confirms a purchase or an equip, an attribute changes.
player.AttributeChanged:Connect(function(attributeName)
	refreshAll()
	if attributeName:sub(1, 5) == "Owns_" and player:GetAttribute(attributeName) then
		local c = robuxCards[attributeName:sub(6)]
		if c then
			buySound:Play()
			pop(c.card, 1.15) -- the card you bought does a happy bounce
		end
	end
end)

task.spawn(function()
	local function fetchPrice(id, item)
		local passId = item.GamePassId or 0
		local productId = item.ProductId or 0
		if passId == 0 and productId == 0 then return end
		local infoType = passId > 0 and Enum.InfoType.GamePass or Enum.InfoType.Product
		local number = passId > 0 and passId or productId
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, number, infoType)
		if ok and info then
			if info.IsForSale and info.PriceInRobux then
				robuxPrice[id] = info.PriceInRobux
			else
				notForSale[id] = true
			end
		end
	end
	for _, id in ipairs(RobuxItems.Order) do
		fetchPrice(id, RobuxItems[id])
	end
	refreshAll()
end)

---------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------
local openedAtStand = false -- true if opened with a stand's prompt (E)

local function openShop(tab)
	if window.Visible then
		if tab then selectTab(tab) end
		return
	end
	-- fit small screens (phones)
	local view = workspace.CurrentCamera.ViewportSize
	windowScale.Scale = math.min(1, (view.X - 20) / 700, (view.Y - 20) / 500)
	refreshAll()
	selectTab(tab or lastShopTab)
	window.Visible = true
	pop(window, 0.6)
end

local function closeShop()
	window.Visible = false
	openedAtStand = false
end

openButton.Activated:Connect(function()
	if window.Visible then
		closeShop()
	else
		openedAtStand = false
		openShop()
	end
end)
closeButton.Activated:Connect(closeShop)
upgradesButton.Activated:Connect(function()
	selectTab(activeTab == "Upgrades" and lastShopTab or "Upgrades")
end)
selectTab("Passes")

-- The prompt on the shop stand counter opens the UPGRADES tab
local stand = workspace:FindFirstChild("ShopStand")
local counter = stand and stand:FindFirstChild("Counter")
local standPrompt = counter and counter:FindFirstChild("OpenShopPrompt")
if standPrompt then
	standPrompt.Triggered:Connect(function()
		openedAtStand = true
		openShop("Upgrades")
	end)
	-- walking away from the stand closes it (only if you opened it there)
	standPrompt.PromptHidden:Connect(function()
		if openedAtStand then closeShop() end
	end)
end

-- Every Style Shop stall (arena hub + lobby island) opens the COSMETICS tab
local function hookStylePrompt(prompt)
	prompt.Triggered:Connect(function()
		openedAtStand = true
		openShop("Cosmetics")
	end)
	prompt.PromptHidden:Connect(function()
		if openedAtStand then closeShop() end
	end)
end
for _, prompt in ipairs(CollectionService:GetTagged("StylePrompt")) do
	hookStylePrompt(prompt)
end
CollectionService:GetInstanceAddedSignal("StylePrompt"):Connect(hookStylePrompt)