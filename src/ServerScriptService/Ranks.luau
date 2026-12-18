-- Ranks: the level system behind the ranks. XP is the only thing saved;
-- your rank is always worked out from your XP (see ReplicatedStorage.RankConfig).
--   * RoundService awards XP at the end of every round (survive more waves = more XP).
--   * Reaching a new rank: celebration popup, the rank's bridge skin for FREE,
--     and a title above your head that everyone can see.
--   * The first XP change after joining is your saved XP loading back in -
--     that one is silent (no popup for progress you already had).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankConfig = require(ReplicatedStorage.RankConfig)
local RobuxShopItems = require(ReplicatedStorage.RobuxShopItems)
local Effects = require(script.Parent.Gathering.Effects)

-- Tells the player's screen about XP gains and rank-ups (drawn by RankHud.RankClient)
local rankEvent = ReplicatedStorage.Remotes.RankEvent
local CELEBRATE_SOUND = "rbxassetid://9113849583"

local Ranks = {}

-- [player] = true once their saved XP has loaded (rank-ups before that are silent)
local initialized = {}

local function xpOf(player)
	return player:GetAttribute("XP") or 0
end

---------------------------------------------------------------------
-- The title above the player's head
---------------------------------------------------------------------
local function setTitle(player)
	local character = player.Character
	-- a fresh character may not have its head yet: wait for it
	local head = character and character:WaitForChild("Head", 10)
	if not head then return end
	local rank = RankConfig.Ranks[player:GetAttribute("Rank") or 1]

	local billboard = head:FindFirstChild("RankTitle")
	if not billboard then
		billboard = Instance.new("BillboardGui")
		billboard.Name = "RankTitle"
		billboard.Size = UDim2.fromOffset(150, 36)
		billboard.StudsOffset = Vector3.new(0, 2.6, 0)
		billboard.MaxDistance = 120
		billboard.AlwaysOnTop = true
		billboard.Parent = head
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.Size = UDim2.new(1, 0, 1, 0)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		text.TextStrokeTransparency = 0.5
		text.Parent = billboard
	end
	local text = billboard:FindFirstChild("Text")
	text.Text = "[" .. string.upper(rank.Name) .. "]"
	text.TextColor3 = rank.Color
end

---------------------------------------------------------------------
-- Rank-ups: new rank, free skin, title, and (usually) a celebration
---------------------------------------------------------------------
local function unlockMessage(rankIndex)
	local rank = RankConfig.Ranks[rankIndex]
	if rank.Skin then
		local item = RobuxShopItems[rank.Skin]
		return ("New title above your head + the %s skin!"):format(item and item.Title or rank.Skin)
	end
	return "Keep building to unlock more!"
end

local function updateRank(player, celebrate)
	local oldIndex = player:GetAttribute("Rank") or 1
	local newIndex = RankConfig.rankIndexForXp(xpOf(player))
	if newIndex <= oldIndex then return end

	player:SetAttribute("Rank", newIndex)
	player:SetAttribute("RankName", RankConfig.Ranks[newIndex].Name)

	-- Every rank skin up to this rank is yours (even if you jumped two ranks)
	for i = 2, newIndex do
		local skin = RankConfig.Ranks[i].Skin
		if skin and RobuxShopItems[skin] then
			player:SetAttribute("Owns_" .. skin, true)
		end
	end
	-- A rank earned just now is worn right away. (When saved XP loads back in,
	-- keep whatever skin the player chose last time.)
	local newSkin = RankConfig.Ranks[newIndex].Skin
	if celebrate and newSkin and RobuxShopItems[newSkin] then
		player:SetAttribute("Equip_" .. RobuxShopItems[newSkin].Kind, newSkin)
	end

	setTitle(player)

	if not celebrate then return end
	local rank = RankConfig.Ranks[newIndex]
	rankEvent:FireClient(player, "RankUp", newIndex, unlockMessage(newIndex))
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		Effects.playSound(CELEBRATE_SOUND, root.Position, 0.8, 1.2)
		Effects.chips(root.Position + Vector3.new(0, 3, 0), Vector3.zero,
			{ rank.Color, Color3.new(1, 1, 1) }, 24, 0.5, Enum.Material.Neon)
	end
end

---------------------------------------------------------------------
-- Giving XP (RoundService calls this at the end of every round)
---------------------------------------------------------------------
function Ranks.awardRoundXp(player, waves, won)
	if not player.Parent then return end
	local xp = RankConfig.XP.Play + math.max(0, waves or 0) * RankConfig.XP.PerWave
	if won then xp += RankConfig.XP.Win end
	player:SetAttribute("XP", xpOf(player) + xp)
	updateRank(player, initialized[player])
	rankEvent:FireClient(player, "XP", xp, won)
end

---------------------------------------------------------------------
-- Hook up each player
---------------------------------------------------------------------
local function onCharacterAdded(player)
	setTitle(player)
end

local function onPlayerAdded(player)
	initialized[player] = false

	-- Saved XP loads in a moment after joining; the first change is the load,
	-- so give it a couple of seconds before rank-ups start celebrating.
	local function startTimer()
		task.delay(3, function()
			if player.Parent then initialized[player] = true end
		end)
	end
	if player:GetAttribute("SaveLoaded") then
		startTimer()
	else
		local conn
		conn = player:GetAttributeChangedSignal("SaveLoaded"):Connect(function()
			conn:Disconnect()
			startTimer()
		end)
	end

	-- XP can also arrive from anywhere else (events one day) - handle those too
	player:GetAttributeChangedSignal("XP"):Connect(function()
		updateRank(player, initialized[player])
	end)

	player.CharacterAdded:Connect(function() onCharacterAdded(player) end)
	if player.Character then onCharacterAdded(player) end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	initialized[player] = nil
end)

return Ranks