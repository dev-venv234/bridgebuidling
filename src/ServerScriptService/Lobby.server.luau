-- Lobby: the mine cart station on the floating island, and getting players
-- between the LOBBY and their ARENA.
--   * Sit in a cart (up to 5). 15 seconds after the first rider gets in (or right
--     away when it's full) it rolls into the portal and sends everyone aboard -
--     even just 1 player - to the SAME brand-new private arena.
--   * Before any teleport we SAVE the player's data, so the next server has it.
--   * Teleports retry up to 3 times (TeleportHelper). If they still fail, the
--     player stays in the lobby and sees "Try again!".
--   * Arenas hold 5 players. A 6th player is sent back to the lobby.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

local GameMode = require(ServerScriptService.GameMode)
local TeleportHelper = require(ServerScriptService.TeleportHelper)
local Effects = require(ServerScriptService.Gathering.Effects)
local lobbyRemote = ReplicatedStorage.Remotes.Lobby
local announceRemote = ReplicatedStorage.Remotes.Announce
local saveNow = ServerStorage:WaitForChild("SaveNow")

local WAIT_TIME = 15      -- seconds a cart waits after the first rider
local MAX_RIDERS = 5      -- one arena = 5 lanes
local ARENA_MAX = 5       -- most players allowed in one arena
local RIDE_DISTANCE = 32  -- studs from the station to the portal
local YELLOW = Color3.fromRGB(255, 220, 120)

local function tell(player, title, subtitle, color)
	if player.Parent then
		announceRemote:FireClient(player, title, subtitle, color or YELLOW)
	end
end

-- Save everybody in the list at the same time, and wait until all are done
local function saveAll(players)
	local left = #players
	for _, player in ipairs(players) do
		task.spawn(function()
			saveNow:Invoke(player)
			left -= 1
		end)
	end
	local started = os.clock()
	while left > 0 and os.clock() - started < 10 do
		task.wait(0.1)
	end
end

-- Send one player back to the lobby (a normal public server of this place)
local function sendToLobby(player, why)
	saveAll({ player })
	-- tell the next server "this player wants the LOBBY" (Studio uses this to pick the mode)
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ Mode = "Lobby" })
	TeleportHelper.send({ player }, game.PlaceId, options, function(failedPlayer)
		saveNow:Invoke(failedPlayer, "TeleportFailed")
		tell(failedPlayer, "Try again!", "We couldn't reach the lobby. Press the button again.")
	end)
end

---------------------------------------------------------------------
-- ARENA servers
---------------------------------------------------------------------
if GameMode.Mode ~= "Lobby" then
	-- "Back to Lobby" button
	lobbyRemote.OnServerEvent:Connect(function(player, action)
		if action == "BackToLobby" then
			sendToLobby(player)
		end
	end)
	-- arenas hold 5 players: a 6th goes back to the lobby
	Players.PlayerAdded:Connect(function(player)
		if #Players:GetPlayers() > ARENA_MAX then
			task.wait(3) -- let them load in first so they can see the message
			tell(player, "This arena is full!", "Sending you back to the lobby - hop in another cart.")
			task.wait(2)
			sendToLobby(player)
		end
	end)
	return
end

---------------------------------------------------------------------
-- From here on: LOBBY servers only
---------------------------------------------------------------------
local lobby = workspace:WaitForChild("Lobby")
local spawnSpot = lobby.LobbySpawn

-- No tools in the lobby (they're for the arena)
local function removeTools(player)
	for _, place in ipairs({ player:FindFirstChild("Backpack"), player.Character }) do
		for _, item in ipairs(place and place:GetChildren() or {}) do
			if item:IsA("Tool") then item:Destroy() end
		end
	end
end
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		removeTools(player)
	end)
end)

local function backToSpawn(player)
	if player.Character then
		player.Character:PivotTo(spawnSpot.CFrame + Vector3.new(0, 4, 0))
	end
end

-- Fell off the island somehow? Back to the spawn you go.
task.spawn(function()
	while true do
		for _, player in ipairs(Players:GetPlayers()) do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and root.Position.Y < spawnSpot.Position.Y - 40 then
				backToSpawn(player)
			end
		end
		task.wait(0.5)
	end
end)

---------------------------------------------------------------------
-- The carts
---------------------------------------------------------------------
local function getRiders(cart)
	local riders = {}
	for _, seat in ipairs(cart:GetChildren()) do
		if seat:IsA("Seat") and seat.Occupant then
			local player = Players:GetPlayerFromCharacter(seat.Occupant.Parent)
			if player then table.insert(riders, player) end
		end
	end
	return riders
end

local function setSeatsOpen(cart, open)
	for _, seat in ipairs(cart:GetChildren()) do
		if seat:IsA("Seat") then seat.Disabled = not open end
	end
end

local function setStatus(cart, text)
	cart.SignAnchor.CartSign.Status.Text = text
end

local function unseat(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Sit then
		humanoid.Sit = false
		humanoid.Jump = true
	end
end

local function rideTo(cart, offset, seconds)
	local home = cart:GetAttribute("Home")
	local start = cart:GetPivot()
	local goal = home + Vector3.new(0, 0, -offset)
	local t = 0
	while t < seconds do
		t += RunService.Heartbeat:Wait()
		local alpha = math.min(t / seconds, 1)
		alpha = alpha * alpha -- start slow, speed up
		cart:PivotTo(start:Lerp(goal, alpha))
	end
end

-- A teleport didn't work after all the retries: put them back and say "Try again!"
local function onTeleportFailed(player)
	saveNow:Invoke(player, "TeleportFailed")
	unseat(player)
	lobbyRemote:FireClient(player, "TeleportFailed")
	task.wait(0.2)
	backToSpawn(player)
	tell(player, "Try again!", "We couldn't reach the arena. Hop in a cart again!")
end

-- Make one private arena for these riders (retry a few times if Roblox is busy)
local function reserveArena()
	for try = 1, 3 do
		local ok, code = pcall(function()
			return TeleportService:ReserveServer(game.PlaceId)
		end)
		if ok then return code end
		warn(("ReserveServer try %d failed: %s"):format(try, tostring(code)))
		task.wait(try)
	end
	return nil
end

local function depart(cart, riders)
	setSeatsOpen(cart, false)
	setStatus(cart, "All aboard!")
	for _, player in ipairs(riders) do
		lobbyRemote:FireClient(player, "Departing")
	end
	Effects.playSound("rbxassetid://9114402335", cart:GetPivot().Position, 0.7, 0.8) -- toot toot
	-- save everyone while the cart starts rolling (only ONCE: save slots don't like quick repeats)
	local saveDone = false
	task.spawn(function()
		saveAll(riders)
		saveDone = true
	end)
	task.wait(1)
	rideTo(cart, RIDE_DISTANCE, 2.5)
	Effects.dust(cart:GetPivot().Position + Vector3.new(0, 3, 0), Color3.fromRGB(200, 160, 255), 30, 6)

	local stillHere = {}
	for _, player in ipairs(riders) do
		if player.Parent then table.insert(stillHere, player) end
	end
	-- don't teleport until the save has finished (at most 10 seconds)
	local waited = 0
	while not saveDone and waited < 10 do
		task.wait(0.1)
		waited += 0.1
	end

	-- ONE reserved server for the whole cart = everyone in this cart plays together
	local accessCode = reserveArena()
	if accessCode then
		local options = Instance.new("TeleportOptions")
		options.ReservedServerAccessCode = accessCode
		options:SetTeleportData({ Mode = "Arena" }) -- (Studio uses this to pick the mode)
		TeleportHelper.send(stillHere, game.PlaceId, options, onTeleportFailed)
	else
		for _, player in ipairs(stillHere) do
			task.spawn(onTeleportFailed, player)
		end
	end

	-- the cart comes back for the next group
	task.wait(4)
	for _, player in ipairs(getRiders(cart)) do unseat(player) end
	cart:PivotTo(cart:GetAttribute("Home"))
	setSeatsOpen(cart, true)
end

for _, cart in ipairs(lobby.Carts:GetChildren()) do
	task.spawn(function()
		local leaveAt = nil
		while true do
			local riders = getRiders(cart)
			if #riders == 0 then
				leaveAt = nil
				setStatus(cart, ("Hop in! 0/%d"):format(MAX_RIDERS))
			else
				-- the 15 second countdown starts when the FIRST rider gets in
				leaveAt = leaveAt or (os.clock() + WAIT_TIME)
				local secondsLeft = math.max(0, math.ceil(leaveAt - os.clock()))
				setStatus(cart, ("%d/%d - leaving in %d"):format(#riders, MAX_RIDERS, secondsLeft))
				if #riders >= MAX_RIDERS or secondsLeft <= 0 then
					depart(cart, riders) -- even 1 rider goes!
					leaveAt = nil
				end
			end
			task.wait(0.25)
		end
	end)
end
