-- Building: puts bridge pieces into YOUR lane's build squares when you click with the Hammer.
-- The client (HammerClient) only ASKS. This script checks everything, because
-- players could try to cheat by sending fake requests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local BridgePieces = require(ReplicatedStorage.BridgePieces)
local RobuxShopItems = require(ReplicatedStorage.RobuxShopItems) -- build budget pass
-- Re-use the feel-good effects and sounds from the gathering system
local Effects = require(ServerScriptService.Gathering.Effects)
local GatherConfig = require(ServerScriptService.Gathering.Config)
local LaneService = require(ServerScriptService.LaneService)

local placeRemote = ReplicatedStorage.Remotes.PlaceBridgePiece

local MAX_BUILD_DISTANCE = 45 -- studs from the player to the slot
local PLACE_COOLDOWN = 0.2    -- seconds between placements
local lastPlaceTime = {}      -- [player] = time of their last placement
local RED = Color3.fromRGB(255, 120, 110)

-- Build budget: how many parts (pieces + pillars) a bridge may use per round.
-- The "Bigger Build Budget" pass raises it (numbers live in RobuxShopItems).
local function budgetLeft(player, lane)
	local budget = (player:GetAttribute("Owns_BuildBudget") and RobuxShopItems.BuildBudget.WithPass)
		or RobuxShopItems.BuildBudget.Default
	local used = #lane.Pieces:GetChildren() + #lane.Supports:GetChildren()
	return budget - used, budget
end

-- Small helper: play the swing animation on whatever tool the player holds
local function swing(character)
	local tool = character:FindFirstChildOfClass("Tool")
	if tool then
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
	end
end

placeRemote.OnServerEvent:Connect(function(player, slot, pieceId)
	-- 1) Is the request sensible? You can only build on YOUR OWN lane.
	if typeof(slot) ~= "Instance" then return end
	local lane = LaneService.getPlayerLane(player)
	if not lane or slot.Parent ~= lane.Slots then return end
	if type(pieceId) ~= "string" then return end
	local def = BridgePieces[pieceId]
	if type(def) ~= "table" or not def.Resource then return end
	local popupSpot = slot.Position + Vector3.new(0, 2, 0)

	-- Iron and Steel must be bought in the Shop first
	if def.NeedsUnlock and not player:GetAttribute("Unlocked_" .. pieceId) then
		Effects.popup(popupSpot, "Buy it in the Shop first!", RED)
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	if (root.Position - slot.Position).Magnitude > MAX_BUILD_DISTANCE then return end

	local now = os.clock()
	if lastPlaceTime[player] and now - lastPlaceTime[player] < PLACE_COOLDOWN then return end
	lastPlaceTime[player] = now

	-- No building while a vehicle is driving across, or on the podium
	if lane:GetAttribute("Phase") == "Wave" then
		Effects.popup(popupSpot, "Wait for the wave!", RED)
		return
	end
	if workspace:GetAttribute("RoundState") == "Podium" then return end

	-- Concrete PILLARS go under a square (the piece on top gets 2x stronger)
	if def.Kind == "Support" then
		if slot:GetAttribute("Pillar") then
			Effects.popup(popupSpot, "Already has a pillar!", RED)
			return
		end
		local left, budget = budgetLeft(player, lane)
		if left <= 0 then
			Effects.popup(popupSpot, ("Budget full! %d parts max"):format(budget), RED)
			return
		end
		local stats = player:FindFirstChild("leaderstats")
		local wallet = stats and stats:FindFirstChild(def.Resource)
		if not wallet then return end
		if wallet.Value < def.Cost then
			Effects.popup(popupSpot, ("Need %d more %s!"):format(def.Cost - wallet.Value, def.Resource), RED)
			return
		end
		wallet.Value -= def.Cost
		LaneService.buildPillar(lane, slot)
		swing(character)
		local water = Vector3.new(slot.Position.X, 4.5, slot.Position.Z)
		Effects.playSound(GatherConfig.Sounds.Mine, water, 0.8, 0.7)
		Effects.dust(water, Color3.fromRGB(200, 230, 255), 14, 3) -- splash!
		Effects.popup(popupSpot, ("PILLAR! 2x strength  -%d %s"):format(def.Cost, def.Resource), Color3.fromRGB(220, 220, 215))
		return
	end

	-- 2) Already the same piece there? Nothing to do.
	local currentId = slot:GetAttribute("PieceId")
	if currentId == pieceId then return end
	if not currentId then -- a NEW part: does it fit the build budget? (swaps don't count)
		local left, budget = budgetLeft(player, lane)
		if left <= 0 then
			Effects.popup(popupSpot, ("Budget full! %d parts max"):format(budget), RED)
			return
		end
	end

	-- 3) Can they afford it?
	local stats = player:FindFirstChild("leaderstats")
	local wallet = stats and stats:FindFirstChild(def.Resource)
	if not wallet then return end
	if wallet.Value < def.Cost then
		local missing = def.Cost - wallet.Value
		Effects.popup(popupSpot, ("Need %d more %s!"):format(missing, def.Resource), RED)
		return
	end

	-- 4) Pay, and give back the old piece's cost if we are swapping it out
	wallet.Value -= def.Cost
	if currentId then
		local oldDef = BridgePieces[currentId]
		stats[oldDef.Resource].Value += oldDef.Cost
		local oldPiece = lane.Pieces:FindFirstChild(slot.Name)
		if oldPiece then oldPiece:Destroy() end
	end

	-- 5) Build it!
	LaneService.buildPiece(lane, slot, pieceId)

	-- 6) Feedback
	swing(character)
	local sound = def.Resource == "Wood" and GatherConfig.Sounds.Chop or GatherConfig.Sounds.Mine
	Effects.playSound(sound, slot.Position, 0.8, 0.8)
	Effects.dust(slot.Position + Vector3.new(0, 0.5, 0), Color3.fromRGB(220, 205, 170), 8, 2.5)
	Effects.popup(popupSpot, ("-%d %s"):format(def.Cost, def.Resource), GatherConfig.Colors[def.Resource] or Color3.new(1, 1, 1))
end)

Players.PlayerRemoving:Connect(function(player)
	lastPlaceTime[player] = nil
end)
