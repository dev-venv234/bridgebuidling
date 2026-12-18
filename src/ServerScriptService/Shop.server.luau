-- Shop: spend Coins on new bridge materials and better tools.
-- The shop WINDOW is drawn by StarterGui.ShopGui.ShopClient; this script only
-- checks and completes purchases, because only the server can be trusted with coins.
-- What a player owns is saved as attributes on the Player:
--   Unlocked_IronPlate = true      AxeLevel = 1, 2 or 3      PickaxeLevel = 1, 2 or 3
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local ShopItems = require(ReplicatedStorage.ShopItems)
local buyRemote = ReplicatedStorage.Remotes.BuyItem

---------------------------------------------------------------------
-- Tool looks: level 1 = plain metal, 2 = shiny iron, 3 = GOLD
---------------------------------------------------------------------
local TOOL_LOOKS = {
	[1] = { color = Color3.fromRGB(170, 175, 185), reflectance = 0 },
	[2] = { color = Color3.fromRGB(150, 200, 255), reflectance = 0.2 },
	[3] = { color = Color3.fromRGB(255, 200, 50), reflectance = 0.35 },
}
local TOOL_LEVEL_ATTRIBUTE = { Axe = "AxeLevel", Pickaxe = "PickaxeLevel" }

local function paintTool(tool, level)
	if level <= 1 then return end -- level 1 keeps its normal look
	local look = TOOL_LOOKS[level] or TOOL_LOOKS[1]
	for _, part in ipairs(tool:GetDescendants()) do
		-- every metal part except the wooden handle gets the new color
		if part:IsA("BasePart") and part.Name ~= "Handle" then
			part.Color = look.color
			part.Reflectance = look.reflectance
		end
	end
end

local function paintPlayersTools(player)
	local places = { player:FindFirstChild("Backpack"), player.Character }
	for _, place in ipairs(places) do
		for _, tool in ipairs(place and place:GetChildren() or {}) do
			local attributeName = TOOL_LEVEL_ATTRIBUTE[tool.Name]
			if tool:IsA("Tool") and attributeName then
				paintTool(tool, player:GetAttribute(attributeName) or 1)
			end
		end
	end
end

-- Fresh tools are handed out every time you respawn; paint those too.
CollectionService:GetInstanceAddedSignal("GatherTool"):Connect(function(tool)
	task.defer(function()
		local player = tool.Parent and tool.Parent:IsA("Backpack") and tool.Parent.Parent
		if player and player:IsA("Player") then
			paintPlayersTools(player)
		end
	end)
end)

---------------------------------------------------------------------
-- New players start at level 1 with nothing unlocked
---------------------------------------------------------------------
local function setupPlayer(player)
	if player:GetAttribute("AxeLevel") == nil then player:SetAttribute("AxeLevel", 1) end
	if player:GetAttribute("PickaxeLevel") == nil then player:SetAttribute("PickaxeLevel", 1) end
	-- repaint when a level changes (buying, or SaveData loading your old level)
	player:GetAttributeChangedSignal("AxeLevel"):Connect(function() paintPlayersTools(player) end)
	player:GetAttributeChangedSignal("PickaxeLevel"):Connect(function() paintPlayersTools(player) end)
end
Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	setupPlayer(player)
end

---------------------------------------------------------------------
-- How much does this item cost for this player right now?
-- Returns nil if they already own it / it's maxed out.
---------------------------------------------------------------------
local function getPrice(player, item)
	if item.Kind == "Unlock" then
		if player:GetAttribute("Unlocked_" .. item.Piece) then return nil end
		return item.Price
	elseif item.Kind == "Tool" then
		local level = player:GetAttribute(item.Attribute) or 1
		return item.Prices[level] -- level 1 -> Prices[1] buys level 2, etc. (nil when maxed)
	end
	return nil
end

buyRemote.OnServerEvent:Connect(function(player, itemId)
	if type(itemId) ~= "string" then return end
	local item = ShopItems[itemId]
	if type(item) ~= "table" or not item.Kind then return end

	local price = getPrice(player, item)
	if not price then return end -- already owned or maxed

	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Coins")
	if not coins or coins.Value < price then return end

	-- Pay and give!
	coins.Value -= price
	if item.Kind == "Unlock" then
		player:SetAttribute("Unlocked_" .. item.Piece, true)
	else
		player:SetAttribute(item.Attribute, (player:GetAttribute(item.Attribute) or 1) + 1)
	end
end)
