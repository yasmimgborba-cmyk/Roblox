-- TOXIC MAP DRESSING: builds extra hazard props in the lobby when the server starts.
-- Everything goes into Workspace.Lobby.ToxicDressing, is anchored and non-colliding
-- where it could block a path. Edit the CLUSTERS / POSTS tables to move things.
local Debris = workspace:WaitForChild("Lobby")

local TOXIC = Color3.fromRGB(130, 255, 40)
local BARREL = { Color3.fromRGB(235, 200, 30), Color3.fromRGB(60, 120, 40), Color3.fromRGB(70, 70, 76) }

-- Free spots in the lobby quadrants (away from shops, leaderboards, pit and paths).
local CLUSTERS = {
	Vector3.new(96, 0, 92),
	Vector3.new(-96, 0, 92),
	Vector3.new(104, 0, -104),
	Vector3.new(-112, 0, -98),
}
-- Hazard posts around the lava pit (diagonals only, so the walk paths stay clear).
local POST_RADIUS = 78
local POST_ANGLES = { 25, 45, 65, 115, 135, 155, 205, 225, 245, 295, 315, 335 }

local folder = Instance.new("Folder")
folder.Name = "ToxicDressing"
folder.Parent = Debris

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { Debris:FindFirstChild("Environment") or Debris }

local function groundY(x, z)
	local hit = workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -200, 0), params)
	return hit and hit.Position.Y or 0
end

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = props.Parent or folder
	return p
end

local function fumes(parent, rate)
	local a = Instance.new("Attachment")
	a.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(TOXIC, Color3.fromRGB(60, 120, 30))
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(2.5, 4)
	e.Speed = NumberRange.new(2, 4)
	e.SpreadAngle = Vector2.new(15, 15)
	e.Rate = rate or 4
	e.Parent = a
end

local function barrel(model, pos, color, tilt)
	local cf = CFrame.new(pos + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, math.random() * 6, 0) * CFrame.Angles(0, 0, math.rad(90))
	if tilt then
		cf = CFrame.new(pos + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, math.random() * 6, 0)
	end
	local body = part({ Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.4, 3.2, 3.2), CFrame = cf, Color = color, Material = Enum.Material.Metal, Parent = model })
	for _, offset in ipairs({ -1.2, 1.2 }) do
		part({ Name = "Band", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 3.35, 3.35), CFrame = cf * CFrame.new(offset, 0, 0), Color = Color3.fromRGB(25, 25, 25), Material = Enum.Material.Metal, CanCollide = false, Parent = model })
	end
	if not tilt then
		local lid = part({ Name = "Goo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 2.6, 2.6), CFrame = cf * CFrame.new(2.25, 0, 0), Color = TOXIC, Material = Enum.Material.Neon, CanCollide = false, Parent = model })
		fumes(lid, 3)
	end
	return body
end

local function puddle(model, pos, size)
	part({ Name = "Slime", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, size, size * 0.8), CFrame = CFrame.new(pos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, math.random() * 6, math.rad(90)), Color = TOXIC, Material = Enum.Material.Neon, Transparency = 0.15, CanCollide = false, CanQuery = false, Parent = model })
end

local function sign(model, pos, facing, text)
	local post = part({ Name = "SignPost", Size = Vector3.new(0.6, 7, 0.6), CFrame = CFrame.new(pos + Vector3.new(0, 3.5, 0)), Color = Color3.fromRGB(40, 40, 40), Material = Enum.Material.Metal, Parent = model })
	local board = part({ Name = "Sign", Size = Vector3.new(6, 3.2, 0.3), CFrame = CFrame.lookAt(pos + Vector3.new(0, 6.4, 0), pos + Vector3.new(0, 6.4, 0) + facing), Color = Color3.fromRGB(240, 200, 20), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = model })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(300, 160)
	gui.LightInfluence = 0
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(20, 20, 20)
	label.Text = text
	label.Parent = gui
	local back = gui:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = board
	return post
end

for i, center in ipairs(CLUSTERS) do
	local model = Instance.new("Model")
	model.Name = "ToxicWaste" .. i
	model.Parent = folder
	local y = groundY(center.X, center.Z)
	local base = Vector3.new(center.X, y, center.Z)
	puddle(model, base, 14)
	local spots = { Vector3.new(-3, 0, -2), Vector3.new(2.5, 0, -2.5), Vector3.new(0, 0, 2.8), Vector3.new(5, 0, 2) }
	for k, offset in ipairs(spots) do
		barrel(model, base + offset, BARREL[(k + i) % #BARREL + 1], k == 4)
	end
	sign(model, base + Vector3.new(-6, 0, 5), (Vector3.new(0, 0, 0) - base) * Vector3.new(1, 0, 1), "☣ TOXIC\nWASTE")
	local glow = Instance.new("PointLight")
	glow.Color = TOXIC
	glow.Range = 18
	glow.Brightness = 2
	glow.Parent = model:FindFirstChild("Slime")
end

for _, angle in ipairs(POST_ANGLES) do
	local a = math.rad(angle)
	local x, z = math.cos(a) * POST_RADIUS, math.sin(a) * POST_RADIUS
	local y = groundY(x, z)
	local pole = part({ Name = "HazardPost", Size = Vector3.new(1, 5, 1), CFrame = CFrame.new(x, y + 2.5, z), Color = Color3.fromRGB(240, 200, 20), Material = Enum.Material.SmoothPlastic })
	part({ Name = "HazardStripe", Size = Vector3.new(1.05, 0.6, 1.05), CFrame = pole.CFrame * CFrame.new(0, 0.8, 0), Color = Color3.fromRGB(20, 20, 20), CanCollide = false })
	part({ Name = "HazardStripe", Size = Vector3.new(1.05, 0.6, 1.05), CFrame = pole.CFrame * CFrame.new(0, -0.8, 0), Color = Color3.fromRGB(20, 20, 20), CanCollide = false })
	local tip = part({ Name = "HazardLight", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = pole.CFrame * CFrame.new(0, 3.1, 0), Color = Color3.fromRGB(255, 40, 40), Material = Enum.Material.Neon, CanCollide = false })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 60, 40)
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = tip
end

-- Blinking hazard lights (server-side, cheap: one loop for all).
task.spawn(function()
	local on = true
	while folder.Parent do
		on = not on
		for _, p in ipairs(folder:GetChildren()) do
			if p.Name == "HazardLight" then
				p.Color = on and Color3.fromRGB(255, 40, 40) or Color3.fromRGB(90, 10, 10)
				local l = p:FindFirstChildOfClass("PointLight")
				if l then
					l.Enabled = on
				end
			end
		end
		task.wait(0.8)
	end
end)
