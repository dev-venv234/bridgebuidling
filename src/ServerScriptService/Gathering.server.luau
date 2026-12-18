-- Gathering: chop trees with the Axe and mine rocks with the Pickaxe.
--   * Config (child module)  = numbers you can tweak
--   * Effects (child module) = sounds, particles, shakes, popups, falling trees
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Config = require(script.Config)
local Effects = require(script.Effects)

local resourcesFolder = workspace:WaitForChild("Resources")

---------------------------------------------------------------------
-- 1) Each player gets Wood and Stone counters (shown top right)
---------------------------------------------------------------------
local function giveCounters(player)
	if player:FindFirstChild("leaderstats") then return end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	stats.Parent = player

	for _, name in ipairs({ "Coins", "Wood", "Stone", "Iron", "Crystal" }) do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
end

Players.PlayerAdded:Connect(giveCounters)
-- In Studio you can join BEFORE this script gets here, so also
-- give counters to anyone who is already in the game.
for _, player in ipairs(Players:GetPlayers()) do
	giveCounters(player)
end

---------------------------------------------------------------------
-- 2) Remember every tree and rock in workspace.Resources
---------------------------------------------------------------------
-- nodes[model] = { template = a spare copy for regrowing, hitsLeft = number, busy = true/false }
local nodes = {}

local function registerNode(model, template)
	local resource = model:GetAttribute("ResourceType")
	nodes[model] = {
		resource = resource,
		lane = model:GetAttribute("Lane"), -- informational only; any player can mine any node
		template = template or model:Clone(),
		pivot = model:GetPivot(),
		radius = model:GetAttribute("Radius") or 1, -- cached so swings don't call GetAttribute
		hitsLeft = Config.HitsToBreak[resource],
		busy = false,
	}
end

for _, model in ipairs(resourcesFolder:GetChildren()) do
	if model:IsA("Model") and model:GetAttribute("ResourceType") then
		registerNode(model)
	end
end

-- Find the closest tree or rock the character is standing next to.
-- All trees and rocks are mineable by any player.
local function findNearestNode(rootPart)
	local best, bestDistance = nil, math.huge
	for model, node in pairs(nodes) do
		local offset = node.pivot.Position - rootPart.Position
		local flatDistance = Vector3.new(offset.X, 0, offset.Z).Magnitude - node.radius
		if flatDistance <= Config.Reach and flatDistance < bestDistance then
			best, bestDistance = model, flatDistance
		end
	end
	return best
end

---------------------------------------------------------------------
-- 3) What happens when a tree/rock is used up
---------------------------------------------------------------------
local function breakNode(model, node, awayDirection)
	node.busy = true
	nodes[model] = nil -- it can't be hit while it's gone

	if node.resource == "Wood" then
		Effects.fallTree(model, awayDirection, Config)
	else
		Effects.crumbleRock(model, Config)
	end

	-- Wait, then grow a fresh one in the same place
	task.wait(Config.RegrowTime)
	local fresh = node.template:Clone()
	fresh:PivotTo(node.pivot)
	Effects.regrow(fresh, resourcesFolder)
	registerNode(fresh, node.template)
end

---------------------------------------------------------------------
-- 4) One successful hit on a tree or rock
---------------------------------------------------------------------
local function hitNode(player, rootPart, model, node)
	if node.busy or nodes[model] ~= node then return end

	-- Where on the tree/rock did we hit? (the side facing the player)
	local center = node.pivot.Position
	local toPlayer = rootPart.Position - center
	toPlayer = Vector3.new(toPlayer.X, 0, toPlayer.Z)
	toPlayer = toPlayer.Magnitude > 0.01 and toPlayer.Unit or Vector3.zAxis
	local hitPoint = center + toPlayer * node.radius + Vector3.new(0, node.resource == "Wood" and 3 or 2, 0)

	-- Give the reward. Upgraded tools (from the Shop) give more per hit!
	node.hitsLeft -= 1
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local levelName = node.resource == "Wood" and "AxeLevel" or "PickaxeLevel"
	local amount = (player:GetAttribute(levelName) or 1) * (Config.AmountPerHit[node.resource] or 1)
	local counterName = Config.CounterFor[node.resource] or node.resource -- Gold -> Coins
	-- Robux passes boost MATERIALS (not coins): 2x Materials doubles, VIP adds +25%
	if counterName ~= "Coins" then
		if player:GetAttribute("Owns_DoubleMaterials") then amount *= 2 end
		if player:GetAttribute("Owns_VIP") then amount = math.ceil(amount * 1.25) end
	end
	local counter = stats[counterName]
	counter.Value += amount

	-- Feedback!
	if node.resource == "Wood" then
		Effects.playSound(Config.Sounds.Chop, hitPoint, 0.9)
		Effects.chips(hitPoint, toPlayer, Config.Colors.WoodChips, 6, 0.45, Enum.Material.Wood)
		-- a couple of leaves flutter down from the top
		local top = model:FindFirstChild("TopAttachment", true)
		if top then
			Effects.chips(top.WorldPosition - Vector3.new(0, 5, 0), toPlayer, Config.Colors.Leaves, 2, 0.7, Enum.Material.Grass)
		end
		Effects.shake(model, node.pivot, 3)
	else
		Effects.playSound(Config.Sounds.Mine, hitPoint, 0.9)
		Effects.chips(hitPoint, toPlayer, Config.ChipColors[node.resource] or Config.Colors.StoneChips, 6, 0.5, Enum.Material.Slate)
		Effects.dust(hitPoint, Color3.fromRGB(180, 180, 185), 5, 2)
		Effects.shake(model, node.pivot, 2)
	end
	Effects.popup(hitPoint + toPlayer * 1.5, "+" .. amount .. " " .. counterName, Config.Colors[node.resource])
	Effects.showHealth(model, node.hitsLeft, Config.HitsToBreak[node.resource])

	if node.hitsLeft <= 0 then
		-- Bonus coin for finishing it off
		if stats:FindFirstChild("Coins") then
			stats.Coins.Value += Config.CoinsPerNode
			task.delay(0.4, Effects.popup, hitPoint + Vector3.new(0, 3, 0), "+" .. Config.CoinsPerNode .. " Coin", Color3.fromRGB(255, 215, 60))
		end
		task.spawn(breakNode, model, node, -toPlayer)
	end
end

---------------------------------------------------------------------
-- 5) Axe and Pickaxe: swing when the player clicks
---------------------------------------------------------------------
local setUpTools = {} -- so we never connect the same tool twice

local function setupTool(tool)
	if setUpTools[tool] or not tool:IsA("Tool") then return end
	setUpTools[tool] = true
	local lastSwing = 0

	tool.Activated:Connect(function()
		local character = tool.Parent
		local player = Players:GetPlayerFromCharacter(character)
		local rootPart = character and character:FindFirstChild("HumanoidRootPart")
		if not player or not rootPart then return end

		-- cooldown so you can't click super fast
		if os.clock() - lastSwing < Config.SwingCooldown then return end
		lastSwing = os.clock()

		-- Play the built-in "slash" swing animation.
		-- Roblox's default Animate script looks for a StringValue called "toolanim".
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool

		local model = findNearestNode(rootPart)
		if not model then
			-- Explain WHY nothing happened instead of failing silently.
			Effects.popup(rootPart.Position + Vector3.new(0, 4, 0), "Get closer to a tree or rock!", Color3.fromRGB(255, 120, 110))
			return
		end
		local node = nodes[model]

		-- Wrong tool? Tell the player which one to use.
		if Config.ToolNeeded[node.resource] ~= tool.Name then
			Effects.popup(rootPart.Position + Vector3.new(0, 4, 0), "Use your " .. Config.ToolNeeded[node.resource] .. "!", Color3.fromRGB(255, 120, 110))
			return
		end

		task.delay(Config.HitDelay, hitNode, player, rootPart, model, node)
	end)
end

-- Every Axe and Pickaxe is tagged "GatherTool". This runs for each copy
-- Roblox gives a player (in their Backpack), even after they respawn.
CollectionService:GetInstanceAddedSignal("GatherTool"):Connect(setupTool)
for _, tool in ipairs(CollectionService:GetTagged("GatherTool")) do
	setupTool(tool)
end
