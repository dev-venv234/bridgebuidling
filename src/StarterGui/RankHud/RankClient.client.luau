-- RankClient: the small rank + XP bar (top middle) and the RANK UP popup.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local RankConfig = require(ReplicatedStorage:WaitForChild("RankConfig"))
local rankEvent = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RankEvent")
local player = Players.LocalPlayer
local gui = script.Parent

local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local DARK = Color3.fromRGB(30, 34, 44)

local function make(className, props, parent)
	local object = Instance.new(className)
	for key, value in pairs(props) do object[key] = value end
	object.Parent = parent
	return object
end

local function round(object, radius)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
end

local function text(parent, props)
	props.BackgroundTransparency = 1
	props.FontFace = FONT
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	return make("TextLabel", props, parent)
end

---------------------------------------------------------------------
-- The XP bar, just under the round timer
---------------------------------------------------------------------
local bar = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 54),
	Size = UDim2.fromOffset(230, 34), BackgroundColor3 = DARK, BackgroundTransparency = 0.15 }, gui)
round(bar, 10)
local barScale = make("UIScale", {}, bar)
local rankLabel = text(bar, { Position = UDim2.fromOffset(8, 3), Size = UDim2.new(0.6, -8, 0, 18),
	TextXAlignment = Enum.TextXAlignment.Left })
local xpLabel = text(bar, { Position = UDim2.new(0.6, 0, 0, 5), Size = UDim2.new(0.4, -8, 0, 14),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(210, 220, 240) })
local track = make("Frame", { Position = UDim2.new(0, 8, 1, -10), Size = UDim2.new(1, -16, 0, 6),
	BackgroundColor3 = Color3.fromRGB(70, 74, 88), BorderSizePixel = 0 }, bar)
round(track, 3)
local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 }, track)
round(fill, 3)

local function refresh()
	local xp = player:GetAttribute("XP") or 0
	local index = RankConfig.rankIndexForXp(xp)
	local rank = RankConfig.Ranks[index]
	local nextXp = RankConfig.nextXp(index)
	rankLabel.Text = ("Lv %d  %s"):format(index, string.upper(rank.Name))
	rankLabel.TextColor3 = rank.Color
	fill.BackgroundColor3 = rank.Color
	xpLabel.Text = nextXp and ("%d / %d XP"):format(xp, nextXp) or "MAX RANK"
	local progress = nextXp and math.clamp((xp - rank.XP) / (nextXp - rank.XP), 0, 1) or 1
	TweenService:Create(fill, TweenInfo.new(0.6), { Size = UDim2.fromScale(progress, 1) }):Play()
end
player:GetAttributeChangedSignal("XP"):Connect(refresh)
refresh()

local function showGain(amount, won)
	local gain = text(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90),
		Size = UDim2.fromOffset(230, 22), TextColor3 = Color3.fromRGB(150, 210, 255),
		Text = ("+%d XP  %s"):format(amount, won and "WINNER!" or "") })
	make("UIStroke", { Thickness = 2, Color = DARK }, gain)
	barScale.Scale = 1.2
	TweenService:Create(barScale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(3, function() gain:Destroy() end)
end

---------------------------------------------------------------------
-- RANK UP popup (its own ScreenGui so it sits above the other windows)
---------------------------------------------------------------------
local popupGui = make("ScreenGui", { Name = "RankUpGui", DisplayOrder = 30, ResetOnSpawn = false },
	player:WaitForChild("PlayerGui"))
local current

local function showRankUp(index, message)
	local rank = RankConfig.Ranks[index]
	if current then current:Destroy() end
	local card = make("TextButton", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(320, 170), BackgroundColor3 = DARK, Text = "", AutoButtonColor = false }, popupGui)
	round(card, 18)
	make("UIStroke", { Thickness = 4, Color = rank.Color, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	text(card, { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 0, 28), Text = "RANK UP!" })
	text(card, { Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 0, 42),
		Text = string.upper(rank.Name), TextColor3 = rank.Color })
	text(card, { Position = UDim2.fromOffset(16, 92), Size = UDim2.new(1, -32, 0, 44), Text = message,
		TextWrapped = true })
	text(card, { Position = UDim2.fromOffset(12, 144), Size = UDim2.new(1, -24, 0, 14), Text = "Tap to close",
		TextColor3 = Color3.fromRGB(160, 170, 190) })
	local scale = make("UIScale", { Scale = 0.3 }, card)
	TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	current = card
	card.Activated:Connect(function() card:Destroy() end)
	task.delay(7, function() card:Destroy() end)
end

rankEvent.OnClientEvent:Connect(function(kind, a, b)
	if kind == "XP" then
		showGain(a, b)
	elseif kind == "RankUp" then
		showRankUp(a, b)
	end
end)
