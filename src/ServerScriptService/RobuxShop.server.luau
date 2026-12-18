-- RobuxShop: the Robux part of the shop (passes, bundles, cosmetics), all SERVER-side.
--   * Passes (2x Materials, Build Budget, VIP): checked with UserOwnsGamePassAsync
--     when you join, so benefits apply automatically. Buying opens the Robux window.
--   * Bundles and cosmetics are Developer Products, handled safely by ProcessReceipt
--     (each receipt is remembered in a DataStore so nobody gets charged twice).
--   * VIP: [VIP] chat tag (drawn by the ChatNotes client script), +25% materials
--     (applied in Gathering), VIP Gold bridge color.
--   * Starter Pack: hands out its materials at the start of EVERY round.
-- What you own is saved as player attributes (Owns_<Item>) and saved by SaveData.
-- The items and their placeholder IDs are listed in ReplicatedStorage.RobuxShopItems.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local Items = require(ReplicatedStorage.RobuxShopItems)
local RankConfig = require(ReplicatedStorage.RankConfig)
local CosmeticFX = require(ServerScriptService.CosmeticFX)
local Effects = require(ServerScriptService.Gathering.Effects)

local remote = ReplicatedStorage.Remotes.RobuxShop
local announce = ReplicatedStorage.Remotes.Announce
local lanesFolder = workspace:WaitForChild("Lanes")

local GOLD = Color3.fromRGB(255, 215, 90)
local RED = Color3.fromRGB(255, 110, 100)
local PURCHASE_SOUND = "rbxassetid://9113849583"
local receiptStore = DataStoreService:GetDataStore("RobuxShopReceipts_v1")

---------------------------------------------------------------------
-- Owning, wearing and granting
---------------------------------------------------------------------
local function owns(player, id)
	return player:GetAttribute("Owns_" .. id) == true
end

-- VIP Gold comes free with the VIP pass; rank skins come free with a rank
local function canWear(player, id)
	local item = Items[id]
	if not item then return false end
	if item.RequiresPass then
		return player:GetAttribute("Owns_" .. item.RequiresPass) == true
	end
	if item.UnlockRank then
		return (player:GetAttribute("Rank") or 1) >= RankConfig.indexOf(item.UnlockRank)
	end
	return owns(player, id)
end

local function equip(player, id)
	local item = Items[id]
	if item and canWear(player, id) then
		player:SetAttribute("Equip_" .. item.Kind, id)
	end
end

-- Give an item (bought, or free in a Studio test) and celebrate
local function grant(player, id)
	if owns(player, id) then return end -- never grant twice
	player:SetAttribute("Owns_" .. id, true)
	local item = Items[id]
	if item and item.Kind == "Pass" then
		if id == "VIP" then player:SetAttribute("Owns_VIPGold", true) end
	elseif item and item.Kind ~= "Bundle" then
		equip(player, id) -- wear new cosmetics right away
	end
	if item and item.Kind == "Bundle" and item.Materials then
		-- Starter Pack materials: for THIS round too (it re-grants every round)
		local stats = player:FindFirstChild("leaderstats")
		if stats then
			for name, amount in pairs(item.Materials) do
				local counter = stats:FindFirstChild(name)
				if counter then counter.Value += amount end
			end
		end
		for _, cosmeticId in ipairs(item.Cosmetics or {}) do
			grant(player, cosmeticId) -- the 2 free cosmetics in the pack
		end
	end
	announce:FireClient(player, "NEW ITEM!", (Items[id].Title or id) .. " is yours. Enjoy!", GOLD)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		Effects.playSound(PURCHASE_SOUND, root.Position, 0.8, 1)
		Effects.chips(root.Position + Vector3.new(0, 3, 0), Vector3.zero, { GOLD, Color3.new(1, 1, 1) }, 18, 0.4, Enum.Material.Neon)
	end
end

---------------------------------------------------------------------
-- Passes: which ones does this player own? (benefits apply automatically)
---------------------------------------------------------------------
local function givePass(player, id)
	player:SetAttribute("Owns_" .. id, true)
	if id == "VIP" then
		player:SetAttribute("Owns_VIPGold", true) -- VIPs get the VIP Gold bridge color for free
	end
end

local function checkPasses(player)
	for _, id in ipairs(Items.Order) do
		local item = Items[id]
		if item.Kind == "Pass" and item.GamePassId and item.GamePassId > 0 then
			-- try 3 times so one Roblox hiccup doesn't take away a paid perk
			local ok, has
			for attempt = 1, 3 do
				ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, item.GamePassId)
				if ok or not player.Parent then break end
				task.wait(attempt * 2)
			end
			if ok and has then
				givePass(player, id)
			elseif not ok then
				warn("RobuxShop: could not check pass " .. id .. " for " .. player.Name)
			end
		end
	end
end

local function itemForPass(passId)
	for _, id in ipairs(Items.Order) do
		local item = Items[id]
		if item.GamePassId == passId then return id end
	end
	return nil
end

local function itemForProduct(productId)
	for _, id in ipairs(Items.Order) do
		local item = Items[id]
		if item.ProductId == productId then return id end
	end
	return nil
end

---------------------------------------------------------------------
-- The shop window's buttons
---------------------------------------------------------------------
remote.OnServerEvent:Connect(function(player, action, id)
	if type(id) ~= "string" then return end
	local item = Items[id]
	if type(item) ~= "table" then return end

	if action == "Buy" then
		if item.Kind == "Pass" then
			if owns(player, id) then return end
			if item.GamePassId > 0 then
				local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, item.GamePassId, Enum.InfoType.GamePass)
				if ok and info and info.IsForSale then
					MarketplaceService:PromptGamePassPurchase(player, item.GamePassId)
				else
					announce:FireClient(player, "Coming soon!", "This pass isn't for sale yet.", Color3.fromRGB(255, 220, 120))
				end
			elseif RunService:IsStudio() and Items.FREE_IN_STUDIO then
				grant(player, id) -- Studio test: free
			else
				announce:FireClient(player, "Coming soon!", "This pass isn't for sale yet.", Color3.fromRGB(255, 220, 120))
			end
		elseif item.RequiresPass then
			-- VIP Gold: free, but only for VIPs
			if canWear(player, id) then
				player:SetAttribute("Owns_" .. id, true)
				equip(player, id)
			else
				announce:FireClient(player, "VIP only!", "Become a VIP to wear this.", RED)
			end
		elseif item.DailyDay then
			-- Streak rewards: DailyReward hands them out, never sold
			if owns(player, id) then
				equip(player, id)
			else
				announce:FireClient(player, "Daily reward!", ("Log in %d days in a row to unlock this."):format(item.DailyDay), RED)
			end
		elseif item.UnlockRank then
			-- Rank skins: earned by playing, not bought
			if canWear(player, id) then
				player:SetAttribute("Owns_" .. id, true)
				equip(player, id)
			else
				announce:FireClient(player, "Keep playing!",
					("Reach rank %s to unlock this. Earn XP every round!"):format(string.upper(item.UnlockRank)), RED)
			end
		else
			-- Developer product (bundle or cosmetic)
			if owns(player, id) then
				equip(player, id)
			elseif item.ProductId and item.ProductId > 0 then
				MarketplaceService:PromptProductPurchase(player, item.ProductId)
			elseif RunService:IsStudio() and Items.FREE_IN_STUDIO then
				grant(player, id) -- Studio test: free
			else
				announce:FireClient(player, "Coming soon!", "This item isn't for sale yet.", Color3.fromRGB(255, 220, 120))
			end
			end
		elseif action == "Equip" then
			equip(player, id)
		elseif action == "Unequip" then
			if player:GetAttribute("Equip_" .. item.Kind) == id then
				player:SetAttribute("Equip_" .. item.Kind, nil)
			end
		end
end)

-- The Robux purchase window for a PASS closed
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local id = itemForPass(passId)
	if purchased and id then
		givePass(player, id) -- the benefits turn on right away
		announce:FireClient(player, "NEW PASS!", (Items[id].Title or id) .. " is active. Enjoy!", GOLD)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			Effects.playSound(PURCHASE_SOUND, root.Position, 0.8, 1)
			Effects.chips(root.Position + Vector3.new(0, 3, 0), Vector3.zero, { GOLD, Color3.new(1, 1, 1) }, 18, 0.4, Enum.Material.Neon)
		end
	end
end)

---------------------------------------------------------------------
-- Developer products: ProcessReceipt runs on the SERVER, never the client.
-- Each receipt is remembered so a purchase is never granted twice.
---------------------------------------------------------------------
MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- try again when they're back
	end
	local id = itemForProduct(receiptInfo.ProductId)
	if not id then
		warn("RobuxShop: unknown product id " .. receiptInfo.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet -- never keep money for nothing
	end

	-- Have we seen this exact receipt before? Then it's already granted.
	local key = "Receipts_" .. receiptInfo.PlayerId
	local ok, history = pcall(function()
		return receiptStore:GetAsync(key)
	end)
	if ok and type(history) == "table" and history[receiptInfo.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	-- Their saved data must be loaded first, or we couldn't store the item
	local saveNow = ServerStorage:FindFirstChild("SaveNow")
	if not saveNow or not player:GetAttribute("SaveLoaded") then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	grant(player, id) -- grant is idempotent: owning already means no second grant

	-- Store it BEFORE telling Roblox it's done. If saving fails, Roblox asks again later.
	if not saveNow:Invoke(player, "Purchase") then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Remember the receipt (if this fails we still allow it: the item is saved)
	task.spawn(function()
		local saved = pcall(function()
			receiptStore:UpdateAsync(key, function(old)
				old = type(old) == "table" and old or {}
				old[receiptInfo.PurchaseId] = true
				-- keep the list small: only the newest 50 receipts
				local count, newest = 0, {}
				for purchaseId in pairs(old) do
					count += 1
					table.insert(newest, purchaseId)
				end
				if count > 50 then
					table.sort(newest, function(a, b) return a > b end)
					local trimmed = {}
					for i = 1, 50 do trimmed[newest[i]] = true end
					return trimmed
				end
				return old
			end)
		end)
		if not saved then
			warn("RobuxShop: could not record receipt for " .. player.Name .. " (purchase still granted)")
		end
	end)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

---------------------------------------------------------------------
-- Starter Pack: its materials are handed out at the start of EVERY round
-- (RoundService resets Wood/Stone/Iron/Crystal when a round begins)
---------------------------------------------------------------------
local function grantStarterMaterials(player)
	local item = Items.StarterPack
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	for name, amount in pairs(item.Materials) do
		local counter = stats:FindFirstChild(name)
		if counter then counter.Value += amount end
	end
end

workspace:GetAttributeChangedSignal("RoundState"):Connect(function()
	if workspace:GetAttribute("RoundState") ~= "Intermission" then return end
	task.delay(1, function() -- wait for RoundService to finish the reset
		for _, player in ipairs(Players:GetPlayers()) do
			if player:GetAttribute("Owns_StarterPack") and player.Parent then
				grantStarterMaterials(player)
			end
		end
	end)
end)

---------------------------------------------------------------------
-- Bridge trails: a glowing ribbon on every piece the owner builds
---------------------------------------------------------------------
local function trailForLane(lane)
	local owner = Players:GetPlayerByUserId(lane:GetAttribute("Owner") or 0)
	return CosmeticFX.wearing(owner, "BridgeTrail")
end

local function applyTrails(lane)
	local trailId = trailForLane(lane)
	for _, piece in ipairs(lane.Pieces:GetChildren()) do
		CosmeticFX.applyTrail(piece, trailId)
	end
end

for _, lane in ipairs(lanesFolder:GetChildren()) do
	lane:WaitForChild("Pieces").ChildAdded:Connect(function(piece)
		task.defer(function() -- let LaneService finish setting it up first
			if piece.Parent then CosmeticFX.applyTrail(piece, trailForLane(lane)) end
		end)
	end)
	lane:GetAttributeChangedSignal("Owner"):Connect(function() applyTrails(lane) end)
end

local function applyMyTrails(player)
	local lane = lanesFolder:FindFirstChild("Lane" .. tostring(player:GetAttribute("Lane")))
	if lane then applyTrails(lane) end
end

---------------------------------------------------------------------
-- Hook up each player
---------------------------------------------------------------------
local function onPlayerAdded(player)
	task.spawn(checkPasses, player)
	player.AttributeChanged:Connect(function(name)
		if name == "Equip_BridgeTrail" or name:sub(1, 5) == "Owns_" then
			applyMyTrails(player)
		end
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end