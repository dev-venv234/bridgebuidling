-- Uniform: dresses every player in the ARENA as a bridge builder.
--   * hard hat (yellow)
--   * safety vest in their LANE COLOR with silver reflective stripes
--   * dark work shirt, leather gloves, tool belt and blue jeans
-- The look is built by the Outfit module (a child of this script).
-- This script only decides WHEN to dress someone:
--   1. when their character spawns (every respawn)
--   2. again when their own avatar finishes loading (so late hats get removed)
--   3. whenever they get a new lane (new vest color)

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local GameMode = require(ServerScriptService.GameMode)
local LaneService = require(ServerScriptService.LaneService)
local Outfit = require(script.Outfit)

-- Change to true if you also want the uniform in the lobby
local USE_IN_LOBBY = false
if GameMode.Mode ~= "Arena" and not USE_IN_LOBBY then return end

-- The vest matches your lane's color. No lane yet? Classic safety orange.
local function vestColorFor(player)
	local lane = LaneService.getPlayerLane(player)
	return (lane and lane:GetAttribute("Color")) or Outfit.DEFAULT_VEST_COLOR
end

-- Put the uniform on this player's current character
local function dress(player)
	local character = player.Character
	if not character or not character.Parent then return end
	if not character:WaitForChild("Head", 5) then return end
	if player.Character ~= character then return end -- they respawned while we waited
	Outfit.apply(character, vestColorFor(player))
end

local function onPlayerAdded(player)
	-- 1. every (re)spawn
	local function onCharacter(character)
		Outfit.watch(character) -- takes off hats/clothes that finish loading later
		dress(player)
	end
	player.CharacterAdded:Connect(onCharacter)

	-- 2. their own avatar finished loading: dress again (this replaces any hat that just appeared)
	player.CharacterAppearanceLoaded:Connect(function()
		dress(player)
	end)

	-- 3. new lane = new vest color
	player:GetAttributeChangedSignal("Lane"):Connect(function()
		dress(player)
	end)

	if player.Character then task.spawn(onCharacter, player.Character) end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do -- Studio: you may join before this runs
	task.spawn(onPlayerAdded, player)
end
