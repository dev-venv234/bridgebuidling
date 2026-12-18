-- DailyRewardClient: the "daily reward" popup. It only draws and asks; the server decides.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("DailyRewardConfig"))
local Items = require(ReplicatedStorage:WaitForChild("RobuxShopItems"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DailyReward")
local gui = script.Parent

local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local DARK = Color3.fromRGB(35, 38, 50)
local CARD = Color3.fromRGB(52, 56, 72)
local GOLD = Color3.fromRGB(255, 200, 60)
local GREEN = Color3.fromRGB(70, 200, 80)
local SOFT = Color3.fromRGB(200, 210, 230)

local function make(className, props, parent)
	local object = Instance.new(className)
	for key, value in pairs(props) do object[key] = value end
	object.Parent = parent
	return object
end

local function round(object, radius)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
end

local function text(parent, value, x, y, w, h, color)
	return make("TextLabel", { BackgroundTransparency = 1, FontFace = FONT, TextScaled = true, Text = value,
		TextColor3 = color or Color3.new(1, 1, 1), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) }, parent)
end

local function materialsText(materials)
	local parts = {}
	for _, name in ipairs({ "Wood", "Stone", "Iron", "Crystal" }) do
		if materials[name] then table.insert(parts, materials[name] .. " " .. name) end
	end
	return table.concat(parts, ",  ")
end

local window, claimButton, claimLabel, statusLabel, offeredStreak

local function close()
	if window then window:Destroy() end
	window = nil
end

local function show(streak)
	close()
	offeredStreak = streak
	local today = Config.rewardDay(streak)
	local reward = Config.Days[today]

	window = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(384, 266), BackgroundColor3 = DARK, Active = true }, gui)
	round(window, 18)
	make("UIStroke", { Thickness = 4, Color = GOLD }, window)

	text(window, "DAILY REWARD", 60, 12, 264, 30, GOLD)
	text(window, ("Day %d streak"):format(streak), 60, 44, 264, 20, SOFT)
	local later = make("TextButton", { Position = UDim2.fromOffset(336, 10), Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = Color3.fromRGB(220, 70, 70), Text = "X", TextScaled = true, FontFace = FONT,
		TextColor3 = Color3.new(1, 1, 1) }, window)
	round(later, 10)
	later.Activated:Connect(close)

	-- the seven days: done, today, still to come
	for day = 1, #Config.Days do
		local box = make("Frame", { Position = UDim2.fromOffset(14 + (day - 1) * 52, 74),
			Size = UDim2.fromOffset(46, 52),
			BackgroundColor3 = day == today and GOLD or (day < today and GREEN or CARD) }, window)
		round(box, 8)
		text(box, "Day " .. day, 3, 6, 40, 16)
		local bonus = Config.Days[day].Cosmetic
		text(box, day < today and "DONE" or (bonus and "SKIN" or "MATS"), 3, 28, 40, 16,
			bonus and day > today and Color3.fromRGB(255, 160, 220) or Color3.new(1, 1, 1))
	end

	text(window, materialsText(reward.Materials), 16, 136, 352, 22)
	local bonusName = reward.Cosmetic and Items[reward.Cosmetic].Title
	text(window, bonusName and ("+ " .. bonusName .. " (" .. (reward.Cosmetic == "SunriseTrail" and "bridge trail" or "bridge skin") .. ")")
		or "Come back tomorrow for more!", 16, 162, 352, 18, bonusName and Color3.fromRGB(255, 160, 220) or SOFT)

	claimButton = make("TextButton", { Position = UDim2.fromOffset(72, 190), Size = UDim2.fromOffset(240, 46),
		BackgroundColor3 = GREEN, Text = "" }, window)
	round(claimButton, 12)
	claimLabel = text(claimButton, "CLAIM", 10, 7, 220, 32)
	statusLabel = text(window, "Miss a day and the streak restarts.", 16, 242, 352, 14, SOFT)

	claimButton.Activated:Connect(function()
		if claimLabel.Text ~= "CLAIM" then return end
		claimLabel.Text = "CLAIMING..."
		remote:FireServer("Claim")
	end)

	-- fit phones
	local view = workspace.CurrentCamera.ViewportSize
	local fit = math.min(1, (view.X - 20) / 384, (view.Y - 20) / 266)
	local scale = make("UIScale", { Scale = fit * 0.6 }, window)
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = fit }):Play()
end

remote.OnClientEvent:Connect(function(kind, value)
	if kind == "Offer" then
		show(value)
	elseif kind == "Claimed" and window then
		claimLabel.Text = "CLAIMED!"
		claimButton.BackgroundColor3 = Color3.fromRGB(95, 95, 108)
		local inArena = workspace:GetAttribute("GameMode") == "Arena"
		statusLabel.Text = inArena and "Enjoy! See you tomorrow." or "Your materials arrive in your next race."
		local mine = window
		task.delay(2.5, function()
			if window == mine then close() end
		end)
	elseif kind == "Failed" and window then
		claimLabel.Text = "CLAIM"
		statusLabel.Text = value
	end
end)

remote:FireServer("Ready")
