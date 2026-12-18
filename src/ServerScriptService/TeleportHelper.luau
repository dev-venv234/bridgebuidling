-- TeleportHelper: teleport players, and try again if it doesn't work.
--   TeleportHelper.send(players, placeId, options, onFail)
-- Teleports can fail in two ways:
--   1) right away (TeleportAsync throws an error)  -> we wait a bit and retry
--   2) a moment later (TeleportInitFailed fires)    -> we retry just that player
-- After MAX_TRIES failed tries, onFail(player, reason) is called for each player
-- so the game can put them back in the lobby with a "Try again!" message.
-- (Teleports never work inside Studio, so in Studio you'll always see onFail.)
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

local TeleportHelper = {}
TeleportHelper.MaxTries = 3

local pending = {} -- [player] = { tries = n, placeId, options, onFail }

local function tryTeleport(players, placeId, options)
	return pcall(function()
		TeleportService:TeleportAsync(placeId, players, options)
	end)
end

local function giveUp(player, reason)
	local info = pending[player]
	pending[player] = nil
	if info and player.Parent then
		info.onFail(player, reason)
	end
end

function TeleportHelper.send(players, placeId, options, onFail)
	for _, player in ipairs(players) do
		pending[player] = { tries = 0, placeId = placeId, options = options, onFail = onFail }
	end
	for try = 1, TeleportHelper.MaxTries do
		-- only players that are still here
		local stillHere = {}
		for _, player in ipairs(players) do
			if player.Parent and pending[player] then
				pending[player].tries = try
				table.insert(stillHere, player)
			end
		end
		if #stillHere == 0 then return true end
		local ok, err = tryTeleport(stillHere, placeId, options)
		if ok then
			return true -- on its way! (TeleportInitFailed below still watches for late failures)
		end
		warn(("Teleport try %d/%d failed: %s"):format(try, TeleportHelper.MaxTries, tostring(err)))
		if try < TeleportHelper.MaxTries then
			task.wait(try * 1.5) -- wait a little longer each time
		else
			for _, player in ipairs(stillHere) do
				giveUp(player, tostring(err))
			end
		end
	end
	return false
end

-- A teleport that started fine but failed a moment later: retry that one player
TeleportService.TeleportInitFailed:Connect(function(player, result, message, placeId, options)
	local info = pending[player]
	if not info then return end
	warn(("Teleport for %s failed later (%s): %s"):format(player.Name, tostring(result), tostring(message)))
	if info.tries >= TeleportHelper.MaxTries then
		giveUp(player, message)
		return
	end
	info.tries += 1
	task.wait(info.tries * 1.5)
	local ok, err = tryTeleport({ player }, info.placeId, info.options)
	if not ok then
		giveUp(player, tostring(err))
	end
end)

Players.PlayerRemoving:Connect(function(player)
	pending[player] = nil -- they left (probably teleported!)
end)

return TeleportHelper
