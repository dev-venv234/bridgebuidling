-- RoundService: the race! Rounds repeat forever:
--   1) "Intermission": everything resets. Gather and build, but no waves yet.
--   2) "Playing":      press SEND WAVE. First bridge to beat wave 5 wins!
--   3) "Podium":       top 3 stand on the podium, confetti, coins. Then back to 1.
-- State is shared with every player's screen through workspace attributes:
--   RoundState, RoundNumber, Countdown
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local LaneService = require(ServerScriptService.LaneService)
local Effects = require(ServerScriptService.Gathering.Effects)
local Ranks = require(ServerScriptService.Ranks)
local WaveList = require(ReplicatedStorage.WaveList)

local RoundService = {}

RoundService.IntermissionTime = 20 -- seconds to get ready before waves unlock
RoundService.PodiumTime = 8        -- seconds on the podium
RoundService.WinBonus = 100        -- extra coins for the winner
RoundService.PlayBonus = 15        -- coins for everyone else who played
RoundService.ResetMaterials = true -- Wood/Stone/Iron go back to 0 each round (fair race!)

local GOLD = Color3.fromRGB(255, 215, 60)
local GREEN = Color3.fromRGB(120, 235, 110)
local CONFETTI = {
	Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 210, 60), Color3.fromRGB(90, 200, 255),
	Color3.fromRGB(120, 235, 110), Color3.fromRGB(220, 120, 255),
}

local winSignal = Instance.new("BindableEvent")
local winner = nil -- { lane = ..., player = ... }

local function announceAll(title, subtitle, color)
	ReplicatedStorage.Remotes.Announce:FireAllClients(title, subtitle, color)
end

local function addCoins(player, amount)
	local stats = player:FindFirstChild("leaderstats")
	if stats and stats:FindFirstChild("Coins") then
		stats.Coins.Value += amount
	end
end

-- Waves calls this when a player gets the Tank across
function RoundService.reportWin(lane, player)
	if workspace:GetAttribute("RoundState") ~= "Playing" or winner then return end
	winner = { lane = lane, player = player }
	winSignal:Fire()
end

---------------------------------------------------------------------
-- The three parts of a round
---------------------------------------------------------------------
local function getReady(roundNumber)
	workspace:SetAttribute("RoundState", "Intermission")
	winner = nil
	for _, lane in ipairs(LaneService.allLanes()) do
		LaneService.resetLane(lane)
	end
	if RoundService.ResetMaterials then
		for _, player in ipairs(Players:GetPlayers()) do
			local stats = player:FindFirstChild("leaderstats")
			for _, name in ipairs({ "Wood", "Stone", "Iron", "Crystal" }) do
				if stats and stats:FindFirstChild(name) then stats[name].Value = 0 end
			end
		end
	end
	announceAll(("Round %d: Get ready!"):format(roundNumber), "Gather and build! Waves unlock soon.", Color3.new(1, 1, 1))
	for secondsLeft = RoundService.IntermissionTime, 1, -1 do
		workspace:SetAttribute("Countdown", secondsLeft)
		task.wait(1)
	end
	workspace:SetAttribute("Countdown", 0)
end

local function race(roundNumber)
	workspace:SetAttribute("RoundState", "Playing")
	announceAll(("Round %d: GO!"):format(roundNumber), "Beat the final BOSS first to win!", GREEN)
	winSignal.Event:Wait() -- wait here until somebody wins
end

local function celebrate()
	workspace:SetAttribute("RoundState", "Podium")
	local winnerName = winner.player and winner.player.DisplayName or "Someone"
	announceAll(("%s WINS!"):format(winnerName), "Everyone gets coins for playing!", GOLD)

	-- Ranking: the winner first, then whoever got furthest
	local ranking = {}
	for _, lane in ipairs(LaneService.allLanes()) do
		local owner = LaneService.getOwner(lane)
		if owner and lane ~= winner.lane then
			table.insert(ranking, { player = owner, wave = lane:GetAttribute("Wave") })
		end
	end
	table.sort(ranking, function(a, b) return a.wave > b.wave end)
	if winner.player and winner.player.Parent then
		table.insert(ranking, 1, { player = winner.player })
	end

	-- Coins AND XP for everybody: extra for the winner, more XP for more waves
	for place, entry in ipairs(ranking) do
		local won = entry.player == winner.player
		addCoins(entry.player, won and RoundService.WinBonus or RoundService.PlayBonus)
		-- a lane's "Wave" is the NEXT wave to beat, so survived = Wave - 1.
		-- The winner has beaten every one of them.
		local waves = won and #WaveList or math.max(0, (entry.wave or 1) - 1)
		Ranks.awardRoundXp(entry.player, waves, won)
	end

	-- Top 3 go on the podium
	local podium = workspace:FindFirstChild("Podium")
	for place = 1, 3 do
		local entry = ranking[place]
		local spot = podium and podium:FindFirstChild("Spot" .. place)
		if entry and spot and entry.player.Character then
			entry.player.Character:PivotTo(spot.CFrame)
		end
	end

	-- Confetti!
	if podium then
		for burst = 1, 6 do
			task.delay(burst * 0.6, function()
				local center = podium.Place1.Position + Vector3.new(0, 8, 0)
				Effects.chips(center, Vector3.zero, CONFETTI, 18, 0.5, Enum.Material.SmoothPlastic)
			end)
		end
	end
	task.wait(RoundService.PodiumTime)

	for _, player in ipairs(Players:GetPlayers()) do
		LaneService.sendHome(player)
	end
end

-- Runs forever (started once by the RoundManager script)
function RoundService.start()
	local roundNumber = 0
	while true do
		roundNumber += 1
		workspace:SetAttribute("RoundNumber", roundNumber)
		getReady(roundNumber)
		race(roundNumber)
		celebrate()
	end
end

return RoundService
