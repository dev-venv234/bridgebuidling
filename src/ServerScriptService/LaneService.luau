-- LaneService: the 5 lanes (one bridge per player).
-- Who owns which lane is stored as attributes:
--   Lane model:  Owner (UserId, 0 = free), OwnerName, Phase ("Build"/"Wave"), Wave (1-5), CenterX
--   Player:      Lane (1-5)
local Players = game:GetService("Players")

local LaneService = {}
local lanesFolder = workspace:WaitForChild("Lanes")

-- Fill the middle lane first, then outwards, so small games are close together
LaneService.FillOrder = { 3, 2, 4, 1, 5 }

function LaneService.getLane(index)
	if not index then return nil end
	return lanesFolder:FindFirstChild("Lane" .. index)
end

function LaneService.getPlayerLane(player)
	return LaneService.getLane(player:GetAttribute("Lane"))
end

function LaneService.getOwner(lane)
	local userId = lane:GetAttribute("Owner")
	if userId == 0 then return nil end
	return Players:GetPlayerByUserId(userId)
end

function LaneService.allLanes()
	return lanesFolder:GetChildren()
end

-- The floating "Mig's bridge" sign
local function updateSign(lane)
	local name = lane:GetAttribute("OwnerName")
	lane.NameAnchor.NameSign.Label.Text = (name ~= "") and (name .. "'s bridge") or "Free lane"
end

-- Back to an empty river crossing at wave 1
function LaneService.resetLane(lane)
	for _, piece in ipairs(lane.Pieces:GetChildren()) do
		piece:Destroy()
	end
	for _, slot in ipairs(lane.Slots:GetChildren()) do
		slot:SetAttribute("PieceId", nil)
		slot:SetAttribute("Pillar", nil)
		slot.Transparency = 0.8
	end
	local supports = lane:FindFirstChild("Supports")
	if supports then supports:ClearAllChildren() end
	lane:SetAttribute("Phase", "Build")
	lane:SetAttribute("Wave", 1)
	-- sabotage stuff (see the Sabotage script)
	lane:SetAttribute("ShieldUntil", 0)
	lane:SetAttribute("TermitesUntil", 0)
	lane:SetAttribute("NukeAt", 0)
	-- a running wave checks this number to know its lane was reset
	lane:SetAttribute("ResetCount", (lane:GetAttribute("ResetCount") or 0) + 1)
end

-- Give a player the first free lane. Returns nil if all 5 are taken.
function LaneService.assign(player)
	for _, index in ipairs(LaneService.FillOrder) do
		local lane = LaneService.getLane(index)
		if lane and lane:GetAttribute("Owner") == 0 then
			LaneService.resetLane(lane)
			lane:SetAttribute("Owner", player.UserId)
			lane:SetAttribute("OwnerName", player.DisplayName)
			updateSign(lane)
			player:SetAttribute("Lane", index)
			return lane
		end
	end
	return nil
end

function LaneService.release(player)
	local lane = LaneService.getPlayerLane(player)
	if lane then
		LaneService.resetLane(lane)
		lane:SetAttribute("Owner", 0)
		lane:SetAttribute("OwnerName", "")
		updateSign(lane)
	end
	player:SetAttribute("Lane", nil)
end

-- Put the player at their lane, looking at their bridge
function LaneService.sendHome(player)
	local lane = LaneService.getPlayerLane(player)
	local character = player.Character
	if lane and character then
		local spot = lane.LaneSpawn.Position + Vector3.new(0, 2, 0)
		character:PivotTo(CFrame.lookAt(spot, spot + Vector3.zAxis))
	end
end

-- Put a bridge piece into a slot (used by Building and by the Repair Kit)
local BridgePieces = require(game:GetService("ReplicatedStorage").BridgePieces)
local TweenService = game:GetService("TweenService")
function LaneService.buildPiece(lane, slot, pieceId)
	local def = BridgePieces[pieceId]
	local piece = Instance.new("Part")
	piece.Name = slot.Name
	piece.Anchored = true
	piece.Material = def.Material
	piece.Color = def.Color
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	piece.CFrame = slot.CFrame
	piece:SetAttribute("PieceId", pieceId)
	piece:SetAttribute("Strength", LaneService.strengthFor(lane, slot.Name, pieceId))
	piece:SetAttribute("SlotName", slot.Name)
	-- start small, then grow with a bouncy "pop"
	piece.Size = def.Size * Vector3.new(0.3, 1, 0.3)
	piece.Parent = lane.Pieces
	TweenService:Create(piece, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = def.Size }):Play()
	slot:SetAttribute("PieceId", pieceId)
	slot.Transparency = 1 -- hide the blue build square under the piece
	return piece
end

-- How strong is a piece in this square? A concrete pillar underneath makes it 2x stronger.
function LaneService.strengthFor(lane, slotName, pieceId)
	local def = BridgePieces[pieceId]
	local slot = lane.Slots:FindFirstChild(slotName)
	local multiplier = (slot and slot:GetAttribute("Pillar")) and BridgePieces.Pillar.Multiplier or 1
	return def.Strength * multiplier
end

-- Build a concrete pillar in the river under a square (it grows up out of the water)
function LaneService.buildPillar(lane, slot)
	local supports = lane:FindFirstChild("Supports")
	if not supports then
		supports = Instance.new("Folder")
		supports.Name = "Supports"
		supports.Parent = lane
	end
	local def = BridgePieces.Pillar
	local x, z = slot.Position.X, slot.Position.Z
	local pillar = Instance.new("Model")
	pillar.Name = slot.Name

	local function concrete(name, size, position, shade)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Position = position
		p.Anchored = true
		p.CanQuery = false
		p.Material = def.Material
		p.Color = def.Color:Lerp(Color3.new(0, 0, 0), shade or 0)
		p.Parent = pillar
		return p
	end
	concrete("Footing", Vector3.new(3.8, 0.8, 3.8), Vector3.new(x, 0.4, z), 0.15)
	local column = concrete("Column", Vector3.new(2.8, 0.5, 2.8), Vector3.new(x, 0.8, z))
	concrete("Cap", Vector3.new(3.4, 0.5, 3.4), Vector3.new(x, 6.75, z), 0.08)
	pillar.Parent = supports

	-- grow the column up to the bridge
	TweenService:Create(column, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = Vector3.new(2.8, def.Size.Y - 1.2, 2.8),
		Position = Vector3.new(x, 0.8 + (def.Size.Y - 1.2) / 2, z),
	}):Play()
	slot:SetAttribute("Pillar", true)

	-- tie beams to pillars right next to this one (same row) so they look like real supports
	local row, col = slot.Name:match("Slot_(%d+)_(%d+)")
	row, col = tonumber(row), tonumber(col)
	for _, otherCol in ipairs({ col - 1, col + 1 }) do
		local other = lane.Slots:FindFirstChild(("Slot_%d_%d"):format(row, otherCol))
		if other and other:GetAttribute("Pillar") then
			local a, b = math.min(col, otherCol), math.max(col, otherCol)
			local beamName = ("Beam_%d_%d_%d"):format(row, a, b)
			if not supports:FindFirstChild(beamName) then
				local beam = Instance.new("Part")
				beam.Name = beamName
				beam.Anchored = true
				beam.CanQuery = false
				beam.Material = def.Material
				beam.Color = def.Color:Lerp(Color3.new(0, 0, 0), 0.12)
				beam.Size = Vector3.new(math.abs(other.Position.X - x), 1, 1.2)
				beam.Position = Vector3.new((other.Position.X + x) / 2, 5.2, z)
				beam.Parent = supports
			end
		end
	end

	-- the piece on top (if there is one) gets stronger right away
	local piece = lane.Pieces:FindFirstChild(slot.Name)
	if piece and not piece:FindFirstChild("Termites") then
		piece:SetAttribute("Strength", LaneService.strengthFor(lane, slot.Name, piece:GetAttribute("PieceId")))
	end
end

return LaneService
