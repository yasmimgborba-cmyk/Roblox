-- Constrói o Candy Kingdom proceduralmente (método A do documento).
-- Pastas: Map/Track (pista, funcional), Map/Decor (cenário), Map/Lobby.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Track = require(ReplicatedStorage.Shared.Modules.TrackDefinition)

local MapBuilder = {}

local W = Track.Width
local S = Track.Samples
local N = Track.SampleCount

local COLORS = {
	Road = Color3.fromRGB(118, 88, 132), -- alcaçuz roxo
	Cookie = Color3.fromRGB(214, 160, 92),
	CookieDark = Color3.fromRGB(160, 105, 55),
	Chocolate = Color3.fromRGB(92, 52, 30),
	Frosting = Color3.fromRGB(255, 170, 205),
	CaneRed = Color3.fromRGB(230, 50, 70),
	CaneWhite = Color3.fromRGB(250, 248, 245),
	Grass = Color3.fromRGB(176, 232, 176),
	Syrup = Color3.fromRGB(255, 110, 160),
	Caramel = Color3.fromRGB(205, 130, 40),
}

local CANDY_PALETTE = {
	Color3.fromRGB(255, 120, 170),
	Color3.fromRGB(130, 200, 255),
	Color3.fromRGB(255, 220, 90),
	Color3.fromRGB(170, 130, 255),
	Color3.fromRGB(120, 230, 170),
	Color3.fromRGB(255, 150, 90),
}

local function make(className: string, props, parent: Instance?)
	local inst = Instance.new(className)
	if inst:IsA("BasePart") then
		inst.Anchored = true
		inst.TopSurface = Enum.SurfaceType.Smooth
		inst.BottomSurface = Enum.SurfaceType.Smooth
		inst.Material = Enum.Material.SmoothPlastic
	end
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

-- Cilindro em pé (o eixo do cilindro no Roblox é X)
local function verticalCylinder(parent, name, pos: Vector3, height: number, diameter: number, color: Color3, props)
	local p = make("Part", {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
	}, parent)
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	return p
end

local function label(part: BasePart, face: Enum.NormalId, text: string, color: Color3, bg: Color3?)
	local gui = make("SurfaceGui", { Face = face, PixelsPerStud = 20, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud }, part)
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = bg and 0 or 1,
		BackgroundColor3 = bg or Color3.new(),
		Text = text,
		TextScaled = true,
		Font = Enum.Font.FredokaOne,
		TextColor3 = color,
	}, gui)
end

local function buildRoad(folder: Folder)
	for i = 1, N do
		local a = S[i]
		local b = S[Track.Wrap(i + 1)]
		local pa, pb = a.Position, b.Position
		local len = (pb - pa).Magnitude
		local mid = (pa + pb) / 2
		local bridge = a.IsBridge or b.IsBridge

		make("Part", {
			Name = "Road",
			Size = Vector3.new(W, 2, len + 0.6),
			CFrame = CFrame.lookAt(mid, pb) * CFrame.new(0, -1, 0),
			Color = bridge and COLORS.Cookie or COLORS.Road,
			Material = bridge and Enum.Material.Sand or Enum.Material.SmoothPlastic,
		}, folder)

		-- Disco na junção para fechar frestas nas curvas
		make("Part", {
			Name = "Road",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2, W, W),
			CFrame = CFrame.new(pa - Vector3.new(0, 1.02, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color = bridge and COLORS.Cookie or COLORS.Road,
			Material = bridge and Enum.Material.Sand or Enum.Material.SmoothPlastic,
		}, folder)

		-- Bordas bengala de doce
		for _, side in { -1, 1 } do
			local ea = pa + a.Right * side * (W / 2 + 1)
			local eb = pb + b.Right * side * (W / 2 + 1)
			local wlen = (eb - ea).Magnitude
			local lift = Vector3.new(0, 1.5, 0)
			make("Part", {
				Name = "Wall",
				Size = Vector3.new(1.6, 4, wlen + 0.4),
				CFrame = CFrame.lookAt((ea + eb) / 2 + lift, eb + lift),
				Color = (i % 2 == 0) and COLORS.CaneRed or COLORS.CaneWhite,
			}, folder)
			verticalCylinder(folder, "Post", ea + Vector3.new(0, 2, 0), 5, 2.6, (i % 2 == 0) and COLORS.CaneWhite or COLORS.CaneRed)
			if i % 4 == 0 then
				make("Part", {
					Name = "Gumdrop",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(3, 3, 3),
					CFrame = CFrame.new(ea + Vector3.new(0, 5, 0)),
					Color = CANDY_PALETTE[(i // 4) % #CANDY_PALETTE + 1],
					Material = Enum.Material.Glass,
					Transparency = 0.1,
					CanCollide = false,
				}, folder)
			end
		end

		-- Pilares de biscoito sob a ponte
		if pa.Y > 4 and i % 3 == 0 then
			for _, side in { -1, 1 } do
				local base = pa + a.Right * side * (W / 2 - 4)
				local h = pa.Y - 2 + 0.2
				verticalCylinder(folder, "Pillar", Vector3.new(base.X, -0.2 + h / 2, base.Z), h, 5, COLORS.CookieDark)
			end
		end
	end
end

local function buildStartLine(folder: Folder)
	local s = S[1]
	local base = CFrame.lookAt(s.Position, s.Position + s.Flat)
	local cols = 11
	local size = W / cols
	for row = 0, 1 do
		for col = 0, cols - 1 do
			local x = -W / 2 + size / 2 + col * size
			make("Part", {
				Name = "Road",
				Size = Vector3.new(size, 0.1, 2),
				CFrame = base * CFrame.new(x, 0.05, (row - 0.5) * 2),
				Color = ((row + col) % 2 == 0) and Color3.new(1, 1, 1) or Color3.new(0.1, 0.1, 0.1),
				CanCollide = false,
			}, folder)
		end
	end
	-- Arco de largada (listrado de bacon)
	for _, side in { -1, 1 } do
		for k = 0, 5 do
			make("Part", {
				Name = "ArchPillar",
				Size = Vector3.new(4, 4, 4),
				CFrame = base * CFrame.new(side * (W / 2 + 4), 2 + k * 4, 0),
				Color = (k % 2 == 0) and Color3.fromRGB(205, 70, 70) or Color3.fromRGB(250, 190, 170),
			}, folder)
		end
	end
	local beam = make("Part", {
		Name = "ArchBeam",
		Size = Vector3.new(W + 12, 6, 3),
		CFrame = base * CFrame.new(0, 25, 0),
		Color = Color3.fromRGB(205, 70, 70),
	}, folder)
	label(beam, Enum.NormalId.Front, "🥓 BACON KART 🥓", Color3.new(1, 1, 1))
	label(beam, Enum.NormalId.Back, "🏁 START 🏁", Color3.new(1, 1, 1))
end

local function buildFeatures(folder: Folder)
	local F = Track.Features
	for _, bp in F.BoostPads do
		local s = S[bp.Index]
		local pos = s.Position + s.Right * bp.Offset + Vector3.new(0, 0.06, 0)
		local pad = make("Part", {
			Name = "BoostPad",
			Size = Vector3.new(12, 0.12, 10),
			CFrame = CFrame.lookAt(pos, pos + s.Flat),
			Color = Color3.fromRGB(255, 150, 30),
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, folder)
		label(pad, Enum.NormalId.Top, "▲▲", Color3.fromRGB(255, 255, 200))
	end
	for _, g in F.Goo do
		local s = S[g.Index]
		local pos = s.Position + s.Right * g.Offset + Vector3.new(0, 0.08, 0)
		make("Part", {
			Name = "Goo",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.15, 16, 16),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2),
			Color = COLORS.Caramel,
			Material = Enum.Material.Glass,
			Transparency = 0.15,
			CanCollide = false,
		}, folder)
	end
end

local function buildTunnel(folder: Folder)
	local t = Track.Features.Tunnel
	for i = t.First, t.Last do
		local a = S[i]
		local b = S[Track.Wrap(i + 1)]
		local pa, pb = a.Position, b.Position
		local len = (pb - pa).Magnitude + 1
		local mid = (pa + pb) / 2
		local cf = CFrame.lookAt(mid, pb)
		for _, side in { -1, 1 } do
			make("Part", {
				Name = "TunnelWall",
				Size = Vector3.new(3, 18, len),
				CFrame = cf * CFrame.new(side * (W / 2 + 4), 9, 0),
				Color = COLORS.Chocolate,
			}, folder)
		end
		local roof = make("Part", {
			Name = "TunnelRoof",
			Size = Vector3.new(W + 12, 3, len),
			CFrame = cf * CFrame.new(0, 18, 0),
			Color = COLORS.Chocolate,
		}, folder)
		make("Part", {
			Name = "Drizzle",
			Size = Vector3.new(W + 13, 0.6, len * 0.4),
			CFrame = cf * CFrame.new(0, 19.6, 0),
			Color = COLORS.CaneWhite,
		}, folder)
		if i % 2 == 0 then
			make("PointLight", { Range = 30, Brightness = 2, Color = Color3.fromRGB(255, 210, 150) }, roof)
		end
	end
end

local function buildRiver(folder: Folder)
	local s = S[Track.Features.RiverIndex]
	local p = Vector3.new(s.Position.X, 0, s.Position.Z)
	local dir = s.Right
	if dir:Dot(p - Track.Centroid) < 0 then
		dir = -dir
	end
	local startP = p - dir * 60
	local endP = p + dir * 260
	make("Part", {
		Name = "Syrup",
		Size = Vector3.new(34, 0.6, (endP - startP).Magnitude),
		CFrame = CFrame.lookAt((startP + endP) / 2, endP),
		Color = COLORS.Syrup,
		Material = Enum.Material.Glass,
		Transparency = 0.1,
		CanCollide = false,
	}, folder)
	verticalCylinder(folder, "SyrupPond", startP, 0.6, 70, COLORS.Syrup, { Material = Enum.Material.Glass, CanCollide = false })
	-- Penhasco de chocolate + cachoeira de calda
	local cliffPos = endP + dir * 20
	make("Part", {
		Name = "ChocolateCliff",
		Size = Vector3.new(80, 50, 30),
		CFrame = CFrame.lookAt(cliffPos + Vector3.new(0, 25, 0), cliffPos + Vector3.new(0, 25, 0) - dir),
		Color = COLORS.Chocolate,
	}, folder)
	local fall = make("Part", {
		Name = "Waterfall",
		Size = Vector3.new(30, 48, 1),
		CFrame = CFrame.lookAt(endP + dir * 4 + Vector3.new(0, 24, 0), endP + Vector3.new(0, 24, 0) - dir * 10),
		Color = COLORS.Syrup,
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
	}, folder)
	local att = make("Attachment", { Position = Vector3.new(0, -22, -2) }, fall)
	make("ParticleEmitter", {
		Rate = 40,
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(6, 12),
		SpreadAngle = Vector2.new(60, 60),
		Size = NumberSequence.new(3, 6),
		Transparency = NumberSequence.new(0.4, 1),
		Color = ColorSequence.new(Color3.fromRGB(255, 200, 225)),
	}, att)
end

local function buildCastle(folder: Folder)
	local c = Track.Features.Castle
	local base = CFrame.new(c)
	make("Part", { Name = "CastleBase", Size = Vector3.new(90, 30, 70), CFrame = base * CFrame.new(0, 15, 0), Color = COLORS.Chocolate }, folder)
	make("Part", { Name = "Frosting", Size = Vector3.new(93, 4, 73), CFrame = base * CFrame.new(0, 31, 0), Color = COLORS.Frosting }, folder)
	make("Part", { Name = "Keep", Size = Vector3.new(40, 30, 34), CFrame = base * CFrame.new(0, 48, 0), Color = COLORS.Chocolate }, folder)
	make("Part", {
		Name = "Dome",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(34, 34, 34),
		CFrame = base * CFrame.new(0, 63, 0),
		Color = COLORS.Frosting,
	}, folder)
	for _, corner in { Vector3.new(-45, 0, -35), Vector3.new(45, 0, -35), Vector3.new(-45, 0, 35), Vector3.new(45, 0, 35) } do
		local p = c + corner
		verticalCylinder(folder, "Tower", p + Vector3.new(0, 27.5, 0), 55, 16, COLORS.Chocolate)
		verticalCylinder(folder, "TowerRing", p + Vector3.new(0, 55.5, 0), 2, 18, COLORS.Frosting)
		make("Part", {
			Name = "TowerTop",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(18, 18, 18),
			CFrame = CFrame.new(p + Vector3.new(0, 60, 0)),
			Color = CANDY_PALETTE[math.random(1, #CANDY_PALETTE)],
		}, folder)
	end
	-- Janelas
	for k = -2, 2 do
		make("Part", {
			Name = "Window",
			Size = Vector3.new(5, 7, 0.5),
			CFrame = base * CFrame.new(k * 16, 18, 35.3),
			Color = Color3.fromRGB(255, 230, 120),
			Material = Enum.Material.Neon,
		}, folder)
	end
	make("Part", { Name = "Gate", Size = Vector3.new(16, 18, 1), CFrame = base * CFrame.new(0, 9, 35.4), Color = COLORS.CookieDark }, folder)
end

local function isFree(pos: Vector3, clearance: number): boolean
	if Track.DistanceToTrack(pos) < W / 2 + clearance then
		return false
	end
	local F = Track.Features
	if (pos - F.Castle).Magnitude < 75 then
		return false
	end
	if (Vector3.new(pos.X, 0, pos.Z) - F.Lobby).Magnitude < 60 then
		return false
	end
	return true
end

local function buildScenery(folder: Folder)
	local rng = Random.new(42)
	local center = Track.Centroid

	-- Árvores de pirulito
	local placed = 0
	for _ = 1, 400 do
		if placed >= 75 then
			break
		end
		local pos = center + Vector3.new(rng:NextNumber(-650, 650), 0, rng:NextNumber(-500, 500))
		if isFree(pos, 20) then
			placed += 1
			local h = rng:NextNumber(12, 22)
			verticalCylinder(folder, "LollipopStick", pos + Vector3.new(0, h / 2 - 0.2, 0), h, 1.2, COLORS.CaneWhite)
			local d = rng:NextNumber(8, 13)
			local yaw = rng:NextNumber(0, math.pi * 2)
			local headCf = CFrame.new(pos + Vector3.new(0, h + d / 2 - 1, 0)) * CFrame.Angles(0, yaw, 0)
			make("Part", {
				Name = "LollipopHead",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.6, d, d),
				CFrame = headCf,
				Color = CANDY_PALETTE[rng:NextInteger(1, #CANDY_PALETTE)],
			}, folder)
			make("Part", {
				Name = "LollipopSwirl",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.8, d * 0.5, d * 0.5),
				CFrame = headCf,
				Color = COLORS.CaneWhite,
			}, folder)
		end
	end

	-- Montanhas de doces (gumdrops gigantes)
	for k = 1, 24 do
		local ang = (k / 24) * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		local r = rng:NextNumber(760, 1000)
		local size = rng:NextNumber(140, 240)
		local pos = center + Vector3.new(math.cos(ang) * r, -size * 0.3, math.sin(ang) * r)
		make("Part", {
			Name = "CandyMountain",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(pos),
			Color = CANDY_PALETTE[rng:NextInteger(1, #CANDY_PALETTE)],
			Material = Enum.Material.Glass,
			Transparency = 0.05,
			CanCollide = false,
			CastShadow = false,
		}, folder)
	end
end

local function buildLobby(folder: Folder)
	local p = Track.Features.Lobby
	make("Part", {
		Name = "LobbyPlatform",
		Size = Vector3.new(80, 2, 50),
		CFrame = CFrame.new(p + Vector3.new(0, -0.9, 0)),
		Color = COLORS.Frosting,
	}, folder)
	make("SpawnLocation", {
		Name = "LobbySpawn",
		Size = Vector3.new(14, 1, 14),
		CFrame = CFrame.new(p + Vector3.new(0, 0.6, 0)),
		Color = Color3.fromRGB(255, 220, 90),
		Neutral = true,
		Duration = 0,
	}, folder)
	local sign = make("Part", {
		Name = "LobbySign",
		Size = Vector3.new(40, 12, 1),
		CFrame = CFrame.lookAt(p + Vector3.new(0, 10, 24), p + Vector3.new(0, 10, 0)),
		Color = Color3.fromRGB(205, 70, 70),
	}, folder)
	label(sign, Enum.NormalId.Front, "🥓 BACON KART\nAlpha 0.1", Color3.new(1, 1, 1))
end

local function setupLighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(120, 110, 130)
	Lighting.OutdoorAmbient = Color3.fromRGB(190, 170, 200)
	Lighting.GlobalShadows = true
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		make("Atmosphere", {
			Density = 0.25,
			Offset = 0.1,
			Color = Color3.fromRGB(255, 220, 235),
			Decay = Color3.fromRGB(200, 150, 220),
			Glare = 0.2,
			Haze = 1.2,
		}, Lighting)
	end
	if not Lighting:FindFirstChild("BaconBloom") then
		make("BloomEffect", { Name = "BaconBloom", Intensity = 0.4, Size = 24, Threshold = 1.6 }, Lighting)
		make("ColorCorrectionEffect", { Name = "BaconColor", Saturation = 0.2, Contrast = 0.05 }, Lighting)
	end
end

function MapBuilder.Build(): Folder
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	-- Baseplate padrão ficaria na mesma altura da pista: apenas esconde (não apaga)
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Transparency = 1
		baseplate.CanCollide = false
		baseplate.CanQuery = false
	end

	local map = make("Folder", { Name = "Map" }, nil)
	local trackFolder = make("Folder", { Name = "Track" }, map)
	local decor = make("Folder", { Name = "Decor" }, map)
	local lobby = make("Folder", { Name = "Lobby" }, map)

	-- Chão em 4 blocos (limite de tamanho de Part no Roblox é 2048)
	for _, ox in { -1000, 1000 } do
		for _, oz in { -1000, 1000 } do
			make("Part", {
				Name = "Ground",
				Size = Vector3.new(2000, 2, 2000),
				CFrame = CFrame.new(Track.Centroid + Vector3.new(ox, -1.2, oz)),
				Color = COLORS.Grass,
				Material = Enum.Material.Grass,
			}, trackFolder)
		end
	end

	buildRoad(trackFolder)
	buildStartLine(trackFolder)
	buildFeatures(trackFolder)
	buildTunnel(decor)
	buildRiver(decor)
	buildCastle(decor)
	buildScenery(decor)
	buildLobby(lobby)
	setupLighting()

	map.Parent = workspace
	return map
end

return MapBuilder
