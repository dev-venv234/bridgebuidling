-- SaveData: remembers each player's progress between visits using a DataStore.
-- What gets saved: Coins, XP (your rank comes from it), AxeLevel, PickaxeLevel, unlocked pieces, TutorialDone and Style Shop items you wear.
-- (The bridge itself is NOT saved: it's a shared world, and later each round starts fresh.)
--
-- When it saves: every 60 seconds, when you leave, and when the server shuts down.
-- Safety rule: if loading FAILED, we never save that player. Otherwise we could
-- overwrite their real progress with zeros!
--
-- Testing in Studio needs: Home > Game Settings > Security >
-- "Enable Studio Access to API Services" turned ON.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BridgePieces = require(ReplicatedStorage.BridgePieces)
local RobuxShopItems = require(ReplicatedStorage.RobuxShopItems) -- Robux shop items (owned products get saved)
local announceRemote = ReplicatedStorage.Remotes.Announce

local store = DataStoreService:GetDataStore("PlayerData_v1")
local AUTOSAVE_SECONDS = 60
local COUNTERS = { "Coins" } -- leaderstats values (Wood/Stone/Iron reset every round, so not saved)
local LEVELS = { "AxeLevel", "PickaxeLevel" }       -- player attributes

local loadedOk = {} -- [player] = true once their data loaded without errors

-- Try something up to 3 times (DataStores sometimes fail for a moment)
local function tryThreeTimes(what, func)
	for attempt = 1, 3 do
		local ok, result = pcall(func)
		if ok then
			return true, result
		end
		warn(("SaveData: %s failed (try %d): %s"):format(what, attempt, tostring(result)))
		task.wait(attempt)
	end
	return false, nil
end

local function keyFor(player)
	return "Player_" .. player.UserId
end

---------------------------------------------------------------------
-- Turn a player's progress into a simple table we can store
---------------------------------------------------------------------
local function collect(player)
	local data = { Version = 1, Unlocked = {} }
	local stats = player:FindFirstChild("leaderstats")
	for _, name in ipairs(COUNTERS) do
		local value = stats and stats:FindFirstChild(name)
		data[name] = value and value.Value or 0
	end
	for _, name in ipairs(LEVELS) do
		data[name] = player:GetAttribute(name) or 1
	end
	for _, pieceId in ipairs(BridgePieces.Order) do
		if player:GetAttribute("Unlocked_" .. pieceId) then
			data.Unlocked[pieceId] = true
		end
	end
	data.TutorialDone = player:GetAttribute("TutorialDone") == true
	-- The rank system: only XP is saved (the rank is always worked out from it)
	data.XP = player:GetAttribute("XP") or 0
	-- Style Shop: what you're wearing (what you OWN is checked with Roblox every visit)
	data.Equipped = {}
	for _, kind in ipairs({ "BridgeSkin", "CrashFX", "NameTag", "VehicleSkin", "BridgeTrail" }) do
		data.Equipped[kind] = player:GetAttribute("Equip_" .. kind)
	end
	-- Robux shop: owned bundles and cosmetics (passes are re-checked with Roblox each visit)
	data.RobuxOwned = {}
	for _, id in ipairs(RobuxShopItems.Order) do
		-- passes (and pass perks) are NOT saved: Roblox is asked again every visit
		local item = RobuxShopItems[id]
		if player:GetAttribute("Owns_" .. id) and item.Kind ~= "Pass" and not item.RequiresPass then
			data.RobuxOwned[id] = true
		end
	end
	return data
end

---------------------------------------------------------------------
-- Put saved progress back onto the player.
-- We ADD saved counters to the current ones, so anything you gathered
-- in the first second (before loading finished) isn't lost.
---------------------------------------------------------------------
local function apply(player, data)
	local stats = player:WaitForChild("leaderstats", 10)
	if stats then
		for _, name in ipairs(COUNTERS) do
			local value = stats:WaitForChild(name, 5)
			if value and type(data[name]) == "number" then
				value.Value += data[name]
			end
		end
	end
	for _, name in ipairs(LEVELS) do
		if type(data[name]) == "number" then
			player:SetAttribute(name, math.max(player:GetAttribute(name) or 1, data[name]))
		end
	end
	if data.TutorialDone == true then
		player:SetAttribute("TutorialDone", true)
	end
	-- XP: added to whatever they have (in case a round ended before loading finished)
	if type(data.XP) == "number" and data.XP > 0 then
		player:SetAttribute("XP", (player:GetAttribute("XP") or 0) + data.XP)
	end
	if type(data.Equipped) == "table" then
		for _, kind in ipairs({ "BridgeSkin", "CrashFX", "NameTag", "VehicleSkin", "BridgeTrail" }) do
			if type(data.Equipped[kind]) == "string" and not player:GetAttribute("Equip_" .. kind) then
				player:SetAttribute("Equip_" .. kind, data.Equipped[kind])
			end
		end
	end
	if type(data.RobuxOwned) == "table" then
		for id, owned in pairs(data.RobuxOwned) do
			local item = RobuxShopItems[id]
			if owned == true and item and item.Kind ~= "Pass" and not item.RequiresPass then
				player:SetAttribute("Owns_" .. id, true)
			end
		end
	end
	if type(data.Unlocked) == "table" then
		for pieceId, unlocked in pairs(data.Unlocked) do
			if unlocked == true and BridgePieces[pieceId] then
				player:SetAttribute("Unlocked_" .. pieceId, true)
			end
		end
	end
end

---------------------------------------------------------------------
-- Load and save
---------------------------------------------------------------------
local function load(player)
	local ok, data = tryThreeTimes("loading " .. player.Name, function()
		return store:GetAsync(keyFor(player))
	end)
	if not player.Parent then return end -- they left while we were loading
	player:SetAttribute("SaveLoaded", true) -- the tutorial waits for this

	if not ok then
		announceRemote:FireClient(player, "Saving is off", "We couldn't load your progress, so this visit won't be saved.", Color3.fromRGB(255, 110, 100))
		return
	end

	if type(data) == "table" then
		apply(player, data)
	end
	-- only now is it safe to save (saving halfway through apply would lose data)
	loadedOk[player] = true
	if type(data) == "table" then
		announceRemote:FireClient(player, "Welcome back!", "Your coins and upgrades are here.", Color3.fromRGB(120, 235, 110))
	end
end

-- Returns true if the save worked
local function save(player)
	if not loadedOk[player] then return false end -- never overwrite data we couldn't load
	local data = collect(player)
	local ok = tryThreeTimes("saving " .. player.Name, function()
		store:UpdateAsync(keyFor(player), function()
			return data
		end)
	end)
	return ok
end

---------------------------------------------------------------------
-- "Save now!" for teleports. The Lobby calls this RIGHT BEFORE teleporting someone,
-- so the next server loads their newest coins. (ServerStorage.SaveNow, a BindableFunction)
--   SaveNow:Invoke(player)                   -> saves, returns true/false
--   SaveNow:Invoke(player, "TeleportFailed") -> they're staying after all
---------------------------------------------------------------------
local savedForTeleport = {} -- [player] = true when we saved just before a teleport
local saveNow = Instance.new("BindableFunction")
saveNow.Name = "SaveNow"
saveNow.OnInvoke = function(player, action)
	if action == "Purchase" then
		return save(player) -- RobuxShop: a paid item must be stored before we accept the money
	end
	if action == "TeleportFailed" then
		savedForTeleport[player] = nil
		return true
	end
	local ok = save(player)
	savedForTeleport[player] = ok or nil
	return ok
end
saveNow.Parent = game:GetService("ServerStorage")

---------------------------------------------------------------------
-- Hook it all up
---------------------------------------------------------------------
Players.PlayerAdded:Connect(load)
for _, player in ipairs(Players:GetPlayers()) do -- Studio: you may join before this runs
	task.spawn(load, player)
end

Players.PlayerRemoving:Connect(function(player)
	-- if we just saved them for a teleport, don't save again (the new server
	-- may already be using their data)
	if not savedForTeleport[player] then
		save(player)
	end
	savedForTeleport[player] = nil
	loadedOk[player] = nil
end)

-- The server is shutting down (or you pressed Stop in Studio): save everyone first
game:BindToClose(function()
	local waiting = 0
	for _, player in ipairs(Players:GetPlayers()) do
		waiting += 1
		task.spawn(function()
			save(player)
			waiting -= 1
		end)
	end
	local started = os.clock()
	while waiting > 0 and os.clock() - started < 25 do
		task.wait(0.1)
	end
end)

-- Autosave, in case the game crashes
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_SECONDS)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(save, player)
		end
	end
end)
