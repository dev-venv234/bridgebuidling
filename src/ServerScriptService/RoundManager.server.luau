-- RoundManager: gives every player a lane, keeps them at it, and starts the rounds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local LaneService = require(ServerScriptService.LaneService)
local RoundService = require(ServerScriptService.RoundService)
local GameMode = require(ServerScriptService.GameMode)

-- Lanes and rounds only happen in ARENA servers (not in the lobby)
if GameMode.Mode ~= "Arena" then return end

local function onPlayerAdded(player)
	local lane = LaneService.assign(player)
	if not lane then
		ReplicatedStorage.Remotes.Announce:FireClient(player, "All lanes are full!", "Watch and cheer - you'll get a lane when someone leaves.", Color3.fromRGB(255, 200, 120))
	end

	-- Every time you (re)spawn, appear at your own lane
	local function onCharacter(character)
		character:WaitForChild("HumanoidRootPart")
		task.wait() -- let Roblox finish placing the character first
		if workspace:GetAttribute("RoundState") ~= "Podium" then
			LaneService.sendHome(player)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then task.spawn(onCharacter, player.Character) end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do -- Studio: you may join before this runs
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	LaneService.release(player)
	-- someone was waiting without a lane? give it to them
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and not other:GetAttribute("Lane") then
			if LaneService.assign(other) then
				LaneService.sendHome(other)
			end
			break
		end
	end
end)

task.spawn(RoundService.start)
