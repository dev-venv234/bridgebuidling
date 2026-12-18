-- Cosmetics: the STYLE SHOP on the server (Robux, looks only - never pay-to-win).
--   * When you join: checks which Game Passes you own  -> Player attribute Owns_<ItemId>
--   * These older pass cosmetics are RETIRED: not sold any more, but people who
--     already bought them keep them and can still wear them.
--   * Remotes.Cosmetics("Equip", id)  -> wear it          -> Player attribute Equip_<Kind>
--   * Remotes.Cosmetics("Unequip", id)-> take it off
--   * Bridge skins repaint your lane's pieces, the VIP tag floats over your head.
--     Crash effects are played by BridgeFX (through CosmeticFX).
-- The items themselves are listed in ReplicatedStorage.CosmeticItems.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local CosmeticItems = require(ReplicatedStorage.CosmeticItems)
local CosmeticFX = require(ServerScriptService.CosmeticFX)
local Effects = require(ServerScriptService.Gathering.Effects)

local remote = ReplicatedStorage.Remotes.Cosmetics
local announce = ReplicatedStorage.Remotes.Announce
local lanesFolder = workspace:WaitForChild("Lanes")
local GOLD = Color3.fromRGB(255, 215, 90)
local PURCHASE_SOUND = "rbxassetid://9113849583"

---------------------------------------------------------------------
-- Owning and wearing
---------------------------------------------------------------------
local function owns(player, id)
	return player:GetAttribute("Owns_" .. id) == true
end

local function equip(player, id)
	local item = CosmeticItems[id]
	if item and owns(player, id) then
		player:SetAttribute("Equip_" .. item.Kind, id)
	end
end

-- You got a new item (bought, or free in a Studio test): wear it right away + celebrate!
local function grant(player, id)
	player:SetAttribute("Owns_" .. id, true)
	equip(player, id)
	announce:FireClient(player, "NEW STYLE!", CosmeticItems[id].Title .. " is yours. Looking good!", GOLD)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		Effects.playSound(PURCHASE_SOUND, root.Position, 0.8, 1)
		Effects.chips(root.Position + Vector3.new(0, 3, 0), Vector3.zero, { GOLD, Color3.new(1, 1, 1) }, 18, 0.4, Enum.Material.Neon)
	end
end

-- Which Game Passes does this player have?
local function checkPasses(player)
	for _, id in ipairs(CosmeticItems.Order) do
		local passId = CosmeticItems[id].GamePassId
		if passId and passId > 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
			if ok and has then
				player:SetAttribute("Owns_" .. id, true)
			end
		end
	end
end

local function itemForPass(passId)
	for _, id in ipairs(CosmeticItems.Order) do
		if CosmeticItems[id].GamePassId == passId then return id end
	end
	return nil
end

---------------------------------------------------------------------
-- Buttons in the Style Shop window
---------------------------------------------------------------------
remote.OnServerEvent:Connect(function(player, action, id)
	local item = type(id) == "string" and CosmeticItems[id]
	if type(item) ~= "table" or not item.Kind then return end

	if action == "Equip" then
		equip(player, id)
	elseif action == "Unequip" then
		if player:GetAttribute("Equip_" .. item.Kind) == id then
			player:SetAttribute("Equip_" .. item.Kind, nil)
		end
	end
end)

-- The Roblox purchase window closed
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local id = itemForPass(passId)
	if purchased and id then
		grant(player, id)
	end
end)

---------------------------------------------------------------------
-- BRIDGE SKINS: paint every piece on the owner's lane
---------------------------------------------------------------------
local function skinForLane(lane)
	local owner = Players:GetPlayerByUserId(lane:GetAttribute("Owner") or 0)
	return CosmeticFX.wearing(owner, "BridgeSkin")
end

local function repaintLane(lane)
	local skin = skinForLane(lane)
	for _, piece in ipairs(lane.Pieces:GetChildren()) do
		CosmeticFX.applySkin(piece, skin)
	end
end

for _, lane in ipairs(lanesFolder:GetChildren()) do
	-- a new piece is built: paint it
	lane:WaitForChild("Pieces").ChildAdded:Connect(function(piece)
		task.defer(function() -- let LaneService finish setting it up first
			if piece.Parent then CosmeticFX.applySkin(piece, skinForLane(lane)) end
		end)
	end)
	-- the lane gets a new owner
	lane:GetAttributeChangedSignal("Owner"):Connect(function() repaintLane(lane) end)
end

local function repaintMyLane(player)
	local lane = lanesFolder:FindFirstChild("Lane" .. tostring(player:GetAttribute("Lane")))
	if lane then repaintLane(lane) end
end

---------------------------------------------------------------------
-- VIP NAME TAG: a gold tag over your head
---------------------------------------------------------------------
local function updateTag(player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then return end
	local old = head:FindFirstChild("VipTag")
	local wearing = CosmeticFX.wearing(player, "NameTag") == "VipTag"
	if not wearing then
		if old then old:Destroy() end
		return
	end
	if old then return end
	local tag = Instance.new("BillboardGui")
	tag.Name = "VipTag"
	tag.Size = UDim2.fromOffset(160, 46)
	tag.StudsOffset = Vector3.new(0, 3.4, 0)
	tag.MaxDistance = 90
	tag.LightInfluence = 0
	tag.Parent = head
	local vip = Instance.new("TextLabel")
	vip.BackgroundColor3 = Color3.fromRGB(60, 40, 10)
	vip.BackgroundTransparency = 0.15
	vip.Size = UDim2.fromScale(1, 1)
	vip.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	vip.TextScaled = true
	vip.TextColor3 = GOLD
	vip.Text = "VIP " .. player.DisplayName
	vip.Parent = tag
	local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0.4, 0); corner.Parent = vip
	local stroke = Instance.new("UIStroke"); stroke.Color = GOLD; stroke.Thickness = 2; stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; stroke.Parent = vip
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 8); pad.Parent = vip
end

---------------------------------------------------------------------
-- Hook up each player
---------------------------------------------------------------------
local function onPlayerAdded(player)
	task.spawn(checkPasses, player)
	-- whenever what you own or wear changes, update the looks
	player.AttributeChanged:Connect(function(name)
		if name:sub(1, 5) == "Owns_" or name:sub(1, 6) == "Equip_" or name == "Lane" then
			repaintMyLane(player)
			updateTag(player)
		end
	end)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 5)
		updateTag(player)
	end)
	if player.Character then updateTag(player) end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end
