-- Bridge test: a plank vs. escalating waves
local plank = Instance.new("Part")
plank.Name = "Plank"
plank.Size = Vector3.new(20, 1, 6)
plank.Position = Vector3.new(0, 10, 0)
plank.Anchored = true
plank.BrickColor = BrickColor.new("Brown")
plank:SetAttribute("Strength", 100) -- try 100 to see it survive
plank.Parent = workspace

local function spawnVehicle(name, weight, color)
	local v = Instance.new("Part")
	v.Name = name
	v.Size = Vector3.new(4, 3, 4)
	v.Position = Vector3.new(-12, 12, 0)
	v.Anchored = true
	v.BrickColor = BrickColor.new(color)
	v:SetAttribute("Weight", weight)
	v.Parent = workspace
	return v
end

local waves = {
	{name = "Person", weight = 10, color = "Bright yellow"},
	{name = "Car",    weight = 40, color = "Bright blue"},
	{name = "Truck",  weight = 80, color = "Bright red"},
	{name = "Tank",   weight = 150, color = "Dark green"}
}

task.wait(3)
for i, wave in ipairs(waves) do
	print("Wave " .. i .. ": " .. wave.name)
	local v = spawnVehicle(wave.name, wave.weight, wave.color)

	for x = -12, 12, 0.5 do
		v.Position = Vector3.new(x, 12, 0)
		local onBridge = math.abs(x) < 10
		if onBridge and wave.weight > plank:GetAttribute("Strength") then
			plank.Anchored = false
			v.Anchored = false
			print("Bridge collapsed on wave " .. i .. "!")
			return
		end
		task.wait(0.05)
	end

	v:Destroy()
	print("Wave " .. i .. " passed")
	task.wait(1)
end
print("Bridge survived all waves!")

