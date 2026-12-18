-- DailyReward: the login streak, all decided on the SERVER.
--   * Claim once per UTC day. Claim on the very next day = streak +1, otherwise back to 1.
--   * The record is changed with UpdateAsync, so two servers can't both pay out.
--   * Materials are banked first and handed out in the arena (they'd be lost in the
--     lobby, and the podium is followed by a reset).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.DailyRewardConfig)
local Items = require(ReplicatedStorage.RobuxShopItems)
local remote = ReplicatedStorage.Remotes.DailyReward

-- Studio tests use their own store, so they never touch real players' streaks
local store = DataStoreService:GetDataStore(RunService:IsStudio() and "DailyReward_Studio" or "DailyReward_v1")
local DAY = 86400

local busy = {} -- [player] = true while we are talking to the DataStore for them

local function keyFor(player)
	return "Player_" .. player.UserId
end

local function dayNumber(time)
	return math.floor(time / DAY)
end

-- What the next claim would be: streak number, or nil if already claimed today
local function nextStreak(record, now)
	if not record or not record.LastClaim then return 1 end
	local gap = dayNumber(now) - dayNumber(record.LastClaim)
	if gap <= 0 then return nil end
	return gap == 1 and (record.Streak or 0) + 1 or 1
end

local function giveItems(player, record)
	for id in pairs(record and record.Items or {}) do
		if Items[id] then player:SetAttribute("Owns_" .. id, true) end
	end
end

-- Banked materials -> the player's counters (arena only, never right before a reset)
local function deliver(player)
	if busy[player] or workspace:GetAttribute("GameMode") ~= "Arena" then return end
	local state = workspace:GetAttribute("RoundState")
	if state ~= "Intermission" and state ~= "Playing" then return end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end

	busy[player] = true
	local taken
	local ok = pcall(function()
		store:UpdateAsync(keyFor(player), function(old)
			taken = nil
			if not (old and old.Pending) then return nil end
			taken = old.Pending
			old.Pending = nil
			return old, { player.UserId }
		end)
	end)
	busy[player] = nil
	if ok and taken and player.Parent then
		for name, amount in pairs(taken) do
			local counter = stats:FindFirstChild(name)
			if counter then counter.Value += amount end
		end
		remote:FireClient(player, "Delivered", taken)
	end
end

local function sendOffer(player)
	local ok, record = pcall(store.GetAsync, store, keyFor(player))
	if not ok then
		warn("DailyReward: could not load " .. player.Name .. ": " .. tostring(record))
		return
	end
	if not player.Parent then return end
	giveItems(player, record)
	local streak = nextStreak(record, os.time())
	if streak then
		remote:FireClient(player, "Offer", streak)
	end
	deliver(player)
end

local function claim(player)
	if busy[player] then return end
	busy[player] = true
	local claimed, streak
	local ok, err = pcall(function()
		store:UpdateAsync(keyFor(player), function(old)
			claimed = nil
			local now = os.time()
			local record = old or {}
			streak = nextStreak(record, now)
			if not streak then return nil end -- already claimed today: change nothing
			local reward = Config.Days[Config.rewardDay(streak)]
			record.LastClaim = now
			record.Streak = streak
			record.Pending = record.Pending or {}
			for name, amount in pairs(reward.Materials) do
				record.Pending[name] = (record.Pending[name] or 0) + amount
			end
			if reward.Cosmetic then
				record.Items = record.Items or {}
				record.Items[reward.Cosmetic] = true
			end
			claimed = record
			return record, { player.UserId }
		end)
	end)
	busy[player] = nil
	if not player.Parent then return end

	if not ok then
		warn("DailyReward: claim failed for " .. player.Name .. ": " .. tostring(err))
		remote:FireClient(player, "Failed", "Couldn't save. Please try again.")
	elseif not claimed then
		remote:FireClient(player, "Failed", "Already claimed today. Come back tomorrow!")
	else
		giveItems(player, claimed)
		remote:FireClient(player, "Claimed", streak)
		deliver(player)
	end
end

local lastRequest = {}
remote.OnServerEvent:Connect(function(player, action)
	-- one request per second is plenty (protects the DataStore from spam)
	if lastRequest[player] and os.clock() - lastRequest[player] < 1 then return end
	lastRequest[player] = os.clock()
	if action == "Ready" then
		sendOffer(player)
	elseif action == "Claim" then
		claim(player)
	end
end)

-- Banked materials arrive at the start of the next round
workspace:GetAttributeChangedSignal("RoundState"):Connect(function()
	if workspace:GetAttribute("RoundState") ~= "Intermission" then return end
	task.delay(1.5, function() -- after RoundService has reset the materials
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(deliver, player)
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	busy[player] = nil
	lastRequest[player] = nil
end)
