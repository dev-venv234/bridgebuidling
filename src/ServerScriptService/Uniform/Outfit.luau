-- Outfit: builds the bridge-builder uniform on ONE character.
-- Works for R15 and R6. Safe to run again (it removes the old uniform first).
--
--   Outfit.apply(character, vestColor)  -> dress the character
--   Outfit.watch(character)             -> keep hats/other clothes off if they load late
--   Outfit.remove(character)            -> take the uniform off again

local Outfit = {}

----------------------------------------------------------------
-- SETTINGS: change these to restyle the uniform
----------------------------------------------------------------
Outfit.DEFAULT_VEST_COLOR = Color3.fromRGB(255, 140, 30) -- safety orange (no lane yet)
Outfit.HAT_COLOR    = Color3.fromRGB(255, 200, 35)  -- hard-hat yellow
Outfit.SHIRT_COLOR  = Color3.fromRGB(70, 76, 88)    -- dark gray work shirt
Outfit.GLOVE_COLOR  = Color3.fromRGB(196, 146, 84)  -- leather work gloves
Outfit.BELT_COLOR   = Color3.fromRGB(92, 60, 34)    -- brown tool belt
Outfit.STRIPE_COLOR = Color3.fromRGB(222, 226, 232) -- silver reflective tape
Outfit.PANTS_TEMPLATE = "rbxassetid://129458425"    -- blue jeans (free Toolbox clothing)
Outfit.SHIRT_TEMPLATE = "" -- optional: put a shirt template id here ("rbxassetid://123") to use a textured shirt
local HARD_HAT_MESH = "rbxassetid://1073659"        -- the classic Roblox hard hat shape

-- Every uniform piece gets this attribute, so we can find (and never delete) our own stuff
local TAG = "Uniform"

-- Accessories we take off: hats, plus 3D (layered) clothes that would cover the uniform.
-- Hair, face, shoes, backpacks etc. stay on.
local REMOVE_TYPES = {
	[Enum.AccessoryType.Hat] = true,
	[Enum.AccessoryType.TShirt] = true,
	[Enum.AccessoryType.Shirt] = true,
	[Enum.AccessoryType.Jacket] = true,
	[Enum.AccessoryType.Sweater] = true,
	[Enum.AccessoryType.Pants] = true,
	[Enum.AccessoryType.Shorts] = true,
	[Enum.AccessoryType.DressSkirt] = true,
}

----------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------

-- A plain, weightless, non-colliding part for the uniform
local function newPart(name, size, color, parent)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false -- clicks and raycasts pass through it
	p.CanTouch = false
	p.Massless = true  -- doesn't change how the character walks or jumps
	p.Parent = parent
	return p
end

-- Glue `part` onto `base`, at `offset` (measured from base's center)
local function weld(part, base, offset)
	part.CFrame = base.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = base
	w.Part1 = part
	w.C0 = offset
	w.Parent = part
end

-- Is this accessory something we should take off?
local function isUnwantedAccessory(acc)
	if acc:GetAttribute(TAG) then return false end -- it's ours!
	if REMOVE_TYPES[acc.AccessoryType] then return true end
	-- old hats don't say what they are: a hat sits on the "HatAttachment"
	if acc.AccessoryType == Enum.AccessoryType.Unknown then
		local handle = acc:FindFirstChild("Handle")
		return handle ~= nil and handle:FindFirstChild("HatAttachment") ~= nil
	end
	return false
end

-- Anything in the character that the uniform replaces
local function isUnwanted(child)
	if child:GetAttribute(TAG) then return false end
	if child:IsA("Accessory") then return isUnwantedAccessory(child) end
	if child.ClassName == "Hat" then return true end -- very old hat type
	return child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic")
end

----------------------------------------------------------------
-- Clothes: shirt, gloves-ready arms and jeans
----------------------------------------------------------------
local SHIRT_PARTS = {
	R15 = { "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand",
		"RightUpperArm", "RightLowerArm", "RightHand" },
	R6 = { "Torso", "Left Arm", "Right Arm" },
}

local function dressClothes(character, isR15)
	-- take off hats, their shirt, T-shirt, pants and 3D clothes
	for _, child in ipairs(character:GetChildren()) do
		if isUnwanted(child) then child:Destroy() end
	end

	-- work shirt: a textured shirt if one is set, otherwise dark gray sleeves
	if Outfit.SHIRT_TEMPLATE ~= "" then
		local shirt = Instance.new("Shirt")
		shirt.Name = "WorkShirt"
		shirt.ShirtTemplate = Outfit.SHIRT_TEMPLATE
		shirt:SetAttribute(TAG, true)
		shirt.Parent = character
	else
		for _, name in ipairs(SHIRT_PARTS[isR15 and "R15" or "R6"]) do
			local part = character:FindFirstChild(name)
			if part then part.Color = Outfit.SHIRT_COLOR end
		end
		-- also tell BodyColors, so Roblox doesn't paint the old colors back
		local bodyColors = character:FindFirstChildOfClass("BodyColors")
		if bodyColors then
			bodyColors.TorsoColor3 = Outfit.SHIRT_COLOR
			bodyColors.LeftArmColor3 = Outfit.SHIRT_COLOR
			bodyColors.RightArmColor3 = Outfit.SHIRT_COLOR
		end
	end

	-- jeans
	local pants = Instance.new("Pants")
	pants.Name = "WorkPants"
	pants.PantsTemplate = Outfit.PANTS_TEMPLATE
	pants:SetAttribute(TAG, true)
	pants.Parent = character
end

----------------------------------------------------------------
-- Hard hat (sits on the head's HatAttachment, like a normal hat)
----------------------------------------------------------------
-- How big is the hair? Returns its width and how high it sticks up (measured from the head)
local function hairSize(character, head)
	local width, top = 0, 0
	for _, acc in ipairs(character:GetChildren()) do
		local handle = acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair and acc:FindFirstChild("Handle")
		if handle then
			-- check all 8 corners of the hair's box, seen from the head
			local offset = head.CFrame:ToObjectSpace(handle.CFrame)
			local half = handle.Size / 2
			for _, x in ipairs({ -1, 1 }) do
				for _, y in ipairs({ -1, 1 }) do
					for _, z in ipairs({ -1, 1 }) do
						local corner = offset * Vector3.new(x * half.X, y * half.Y, z * half.Z)
						width = math.max(width, math.abs(corner.X) * 2)
						top = math.max(top, corner.Y)
					end
				end
			end
		end
	end
	return width, top
end

local function buildHardHat(humanoid, head)
	-- bigger heads get a bigger hat
	local scale = 1.05
	if head:IsA("MeshPart") then
		scale = math.clamp(head.Size.X / 1.2, 0.85, 1.6) * 1.05
	end
	-- big hair? make the hat wide enough to sit over it, and lift it a little
	local headTop = head:FindFirstChild("HatAttachment") and head.HatAttachment.Position.Y or head.Size.Y / 2
	local hairWidth, hairTop = hairSize(humanoid.Parent, head)
	scale = math.clamp(math.max(scale, 1.05 * hairWidth / 1.3), 0.9, 1.6)
	local lift = math.clamp((hairTop - headTop) * 0.4, 0, 0.25)
	local forward = 0.3 * math.max(0, scale - 1.05) -- bigger hat: brim slides forward over the bangs

	local hat = Instance.new("Accessory")
	hat.Name = "HardHat"
	hat.AccessoryType = Enum.AccessoryType.Hat
	hat:SetAttribute(TAG, true)

	local handle = newPart("Handle", Vector3.new(1, 0.8, 1) * scale, Outfit.HAT_COLOR, hat)
	handle.Material = Enum.Material.Plastic
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = HARD_HAT_MESH
	mesh.Scale = Vector3.one * scale
	mesh.Parent = handle

	-- where the hat touches the head
	local attach = Instance.new("Attachment")
	attach.Name = "HatAttachment"
	attach.Position = Vector3.new(0, -0.15 * scale - lift, 0.1 * scale - forward)
	attach.Parent = handle

	humanoid:AddAccessory(hat) -- Roblox glues HatAttachment to the head's HatAttachment
	return hat
end

----------------------------------------------------------------
-- Safety vest (lane color + silver stripes), wrapped around the torso
----------------------------------------------------------------
local function buildVest(humanoid, torso, isR15, vestColor)
	local s = torso.Size
	-- the vest is a box a little bigger than the torso
	local top = s.Y / 2 + 0.04
	local bottom = isR15 and (-s.Y / 2 - 0.1) or (-s.Y / 2 + 0.42)
	local h = top - bottom
	local w = s.X + 0.12
	local d = s.Z + 0.16
	local centerY = (top + bottom) / 2

	local vest = Instance.new("Accessory")
	vest.Name = "SafetyVest"
	vest:SetAttribute(TAG, true)

	local handle = newPart("Handle", Vector3.new(w, h, d), vestColor, vest)
	handle:SetAttribute("VestColor", true)

	-- Accessories hang on attachments. We use the chest attachment (BodyFrontAttachment)
	-- and work out where it must sit inside the vest so the vest lands centered on the torso.
	local chest = torso:FindFirstChild("BodyFrontAttachment")
	local vestOnTorso = CFrame.new(0, centerY, 0)
	if chest then
		local attach = Instance.new("Attachment")
		attach.Name = "BodyFrontAttachment"
		attach.CFrame = vestOnTorso:Inverse() * chest.CFrame
		attach.Parent = handle
	end

	-- silver stripes (each is a thin box just bigger than the vest, so it wraps around it)
	local tape = 0.03                        -- how far the tape sticks out
	local band = math.max(0.12, h * 0.1)     -- tape width
	local function stripe(name, size, offset)
		local p = newPart(name, size, Outfit.STRIPE_COLOR, vest)
		p.Reflectance = 0.3 -- a bit shiny, like real reflective tape
		weld(p, handle, offset)
	end
	-- two bands all the way around the body
	local lowY = -h / 2 + h * 0.24
	local highY = -h / 2 + h * 0.52
	stripe("BandLow", Vector3.new(w + tape * 2, band, d + tape * 2), CFrame.new(0, lowY, 0))
	stripe("BandHigh", Vector3.new(w + tape * 2, band, d + tape * 2), CFrame.new(0, highY, 0))
	-- two stripes going up the front, over the shoulders and down the back
	local upH = h / 2 - highY + tape
	for _, side in ipairs({ -1, 1 }) do
		stripe("Shoulder", Vector3.new(band, upH, d + tape * 2),
			CFrame.new(side * w * 0.27, highY + upH / 2, 0))
	end
	-- zipper down the front
	local zip = newPart("Zipper", Vector3.new(0.06, h - 0.04, 0.03), vestColor:Lerp(Color3.new(0, 0, 0), 0.45), vest)
	weld(zip, handle, CFrame.new(0, 0, -d / 2 - 0.01))

	-- if the torso has no chest attachment (unusual rig), just glue it on directly
	if chest then
		humanoid:AddAccessory(vest)
	else
		vest.Parent = humanoid.Parent
		weld(handle, torso, vestOnTorso)
	end
	return vest, bottom
end

----------------------------------------------------------------
-- Tool belt + work gloves
----------------------------------------------------------------
local function buildGear(character, torso, isR15, vestBottom)
	local gear = Instance.new("Model")
	gear.Name = "WorkGear"
	gear:SetAttribute(TAG, true)

	-- tool belt just under the vest, with a buckle and a pouch on the right hip
	local s = torso.Size
	local beltY = vestBottom - 0.12
	local belt = newPart("Belt", Vector3.new(s.X + 0.1, 0.24, s.Z + 0.1), Outfit.BELT_COLOR, gear)
	belt.Material = Enum.Material.Fabric
	weld(belt, torso, CFrame.new(0, beltY, 0))
	local buckle = newPart("Buckle", Vector3.new(0.32, 0.2, 0.05), Color3.fromRGB(200, 170, 80), gear)
	buckle.Material = Enum.Material.Metal
	weld(buckle, torso, CFrame.new(0, beltY, -s.Z / 2 - 0.07))
	local pouch = newPart("Pouch", Vector3.new(0.42, 0.42, 0.3), Outfit.BELT_COLOR:Lerp(Color3.new(0, 0, 0), 0.15), gear)
	pouch.Material = Enum.Material.Fabric
	weld(pouch, torso, CFrame.new(s.X / 2 - 0.25, beltY - 0.18, -s.Z / 2 - 0.12))
	local pencil = newPart("Pencil", Vector3.new(0.07, 0.34, 0.07), Color3.fromRGB(255, 210, 60), gear)
	weld(pencil, torso, CFrame.new(s.X / 2 - 0.15, beltY + 0.1, -s.Z / 2 - 0.18) * CFrame.Angles(0, 0, math.rad(-12)))

	-- work gloves
	local function glove(base, height, centerY)
		-- R6 arms are one block, so the glove is a leather box over the bottom of the arm, with a cuff
		local size = base.Size
		local g = newPart("Glove", Vector3.new(size.X + 0.04, height, size.Z + 0.04), Outfit.GLOVE_COLOR, gear)
		weld(g, base, CFrame.new(0, centerY, 0))
		local cuff = newPart("Cuff", Vector3.new(size.X + 0.1, 0.12, size.Z + 0.1), Outfit.GLOVE_COLOR:Lerp(Color3.new(0, 0, 0), 0.2), gear)
		weld(cuff, base, CFrame.new(0, centerY + height / 2 - 0.04, 0))
	end
	if isR15 then
		-- R15 has real hands: just paint them leather color
		for _, name in ipairs({ "LeftHand", "RightHand" }) do
			local hand = character:FindFirstChild(name)
			if hand then hand.Color = Outfit.GLOVE_COLOR end
		end
	else
		for _, name in ipairs({ "Left Arm", "Right Arm" }) do
			local arm = character:FindFirstChild(name)
			if arm then glove(arm, 0.6, -arm.Size.Y / 2 + 0.28) end
		end
	end

	gear.Parent = character
	return gear
end

----------------------------------------------------------------
-- PUBLIC
----------------------------------------------------------------

-- Take our uniform off (used before putting a fresh one on)
function Outfit.remove(character)
	for _, child in ipairs(character:GetChildren()) do
		if child:GetAttribute(TAG) then child:Destroy() end
	end
end

-- Dress a character. vestColor = the lane's Color3.
function Outfit.apply(character, vestColor)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return false end
	local isR15 = humanoid.RigType == Enum.HumanoidRigType.R15
	local head = character:FindFirstChild("Head")
	local torso = character:FindFirstChild(isR15 and "UpperTorso" or "Torso")
	if not head or not torso then return false end

	Outfit.remove(character)
	dressClothes(character, isR15)
	buildHardHat(humanoid, head)
	local _, vestBottom = buildVest(humanoid, torso, isR15, vestColor or Outfit.DEFAULT_VEST_COLOR)
	buildGear(character, torso, isR15, vestBottom)
	return true
end

-- Hats and clothes can finish loading AFTER we dressed someone.
-- Watch the character and take them straight off again.
function Outfit.watch(character)
	character.ChildAdded:Connect(function(child)
		if isUnwanted(child) then
			task.defer(function() -- wait a moment: Roblox doesn't like removing things mid-add
				if child.Parent == character then child:Destroy() end
			end)
		end
	end)
end

return Outfit
