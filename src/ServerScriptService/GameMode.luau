-- GameMode: is this server the LOBBY or an ARENA?
--   Normal public servers  -> "Lobby": the floating island with the mine carts.
--   Reserved servers (made when a cart leaves) -> "Arena": 5 lanes and the race.
-- In Studio there are no real public/reserved servers, so:
--   * if you ARRIVED by teleport (cart or BACK TO LOBBY), the teleport says where you
--     were sent: TeleportData.Mode = "Lobby" or "Arena"
--   * otherwise the workspace attribute "StudioTestMode" ("Arena" or "Lobby") decides.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local GameMode = {}

-- Studio only: wait (a few seconds at most) for the first player and read their teleport data
local function studioTeleportMode()
	local player = Players:GetPlayers()[1]
	local started = os.clock()
	while not player and os.clock() - started < 5 do
		task.wait()
		player = Players:GetPlayers()[1]
	end
	local data = player and player:GetJoinData().TeleportData
	if type(data) == "table" and (data.Mode == "Lobby" or data.Mode == "Arena") then
		return data.Mode, player
	end
	return nil, player
end

local mode
if RunService:IsStudio() then
	local fromTeleport, firstPlayer = studioTeleportMode()
	mode = fromTeleport or workspace:GetAttribute("StudioTestMode") or "Arena"
	-- if the first character already appeared at the wrong spawn, spawn it again
	if fromTeleport and firstPlayer then
		task.defer(function()
			if firstPlayer.Parent and firstPlayer.Character then firstPlayer:LoadCharacter() end
		end)
	end
else
	-- reserved servers have a PrivateServerId but no owner
	local isReserved = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
	mode = isReserved and "Arena" or "Lobby"
end

GameMode.Mode = mode
workspace:SetAttribute("GameMode", mode) -- so every player's screen knows too

-- only the right spawn is switched on
workspace.Lobby.LobbySpawn.Enabled = (mode == "Lobby")
workspace.SpawnLocation.Enabled = (mode == "Arena")

return GameMode
