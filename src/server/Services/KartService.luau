-- Monta os karts (geometria simples, estilizada) e cuida de posicionamento,
-- assento do jogador e dono da rede.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KartConfig = require(ReplicatedStorage.Shared.Config.KartConfig)

local KartService = {}

local kartsFolder: Folder

local function make(className: string, props, parent: Instance?)
	local inst = Instance.new(className)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function visual(chassis: BasePart, className: string, offset: CFrame, props, model: Model)
	local p = Instance.new(className) :: BasePart
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		p[k] = v
	end
	p.CFrame = chassis.CFrame * offset
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Anchored = false
	make("WeldConstraint", { Part0 = chassis, Part1 = p }, p)
	p.Parent = model
	return p
end

function KartService.Init()
	kartsFolder = workspace:FindFirstChild("Karts") or make("Folder", { Name = "Karts" }, workspace)
end

function KartService.GetFolder(): Folder
	return kartsFolder
end

function KartService.GetStats(classId: string)
	return KartConfig.Classes[classId] or KartConfig.Classes[KartConfig.Default]
end

-- opts: { Name, Color, IsAI, DriverColor }
function KartService.BuildKart(classId: string, cframe: CFrame, opts): Model
	local stats = KartService.GetStats(classId)
	local color = opts.Color or stats.Color

	local model = Instance.new("Model")
	model.Name = opts.Name .. "_Kart"
	model:SetAttribute("KartClass", classId)
	model:SetAttribute("RacerName", opts.Name)
	model:SetAttribute("IsAI", opts.IsAI == true)

	local chassis = make("Part", {
		Name = "Chassis",
		Size = Vector3.new(6, 1.6, 9),
		CFrame = cframe,
		Color = Color3.fromRGB(45, 40, 50),
		Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
		CustomPhysicalProperties = PhysicalProperties.new(stats.Density, 0, 0, 100, 100),
		RootPriority = 127,
		Anchored = true,
	}, model)
	model.PrimaryPart = chassis

	local att = make("Attachment", { Name = "RootAttachment" }, chassis)
	make("AlignOrientation", {
		Name = "KartAlign",
		Mode = Enum.OrientationAlignmentMode.OneAttachment,
		Attachment0 = att,
		MaxTorque = math.huge,
		Responsiveness = 45,
		CFrame = cframe.Rotation,
	}, chassis)

	-- Carroceria
	visual(chassis, "Part", CFrame.new(0, 1.2, 0.4), { Name = "Body", Size = Vector3.new(5.6, 1.2, 6.6), Color = color }, model)
	visual(chassis, "WedgePart", CFrame.new(0, 1.1, -4.2), { Name = "Nose", Size = Vector3.new(5.6, 1, 2.2), Color = color }, model)
	visual(chassis, "Part", CFrame.new(0, 0.2, -4.9), { Name = "Bumper", Size = Vector3.new(6.4, 0.8, 0.8), Color = Color3.fromRGB(240, 240, 240) }, model)
	visual(chassis, "Part", CFrame.new(0, 2.7, 4.3), { Name = "Spoiler", Size = Vector3.new(6.2, 0.3, 1.4), Color = color }, model)
	for _, x in { -2.2, 2.2 } do
		visual(chassis, "Part", CFrame.new(x, 2, 4.3), { Name = "SpoilerPost", Size = Vector3.new(0.3, 1.2, 0.5), Color = Color3.fromRGB(40, 40, 40) }, model)
	end
	visual(chassis, "Part", CFrame.new(0, 1.9, 2.6), { Name = "SeatBack", Size = Vector3.new(2.4, 2, 0.5), Color = Color3.fromRGB(30, 30, 35) }, model)

	-- Rodas (visuais)
	for _, x in { -3.3, 3.3 } do
		for _, z in { -3.2, 3.2 } do
			local wheelSize = z > 0 and 2.6 or 2.2
			visual(chassis, "Part", CFrame.new(x, wheelSize / 2 - 0.8, z), {
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.6, wheelSize, wheelSize),
				Color = Color3.fromRGB(25, 25, 28),
			}, model)
			visual(chassis, "Part", CFrame.new(x + math.sign(x) * 0.82, wheelSize / 2 - 0.8, z), {
				Name = "Hub",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.1, wheelSize * 0.5, wheelSize * 0.5),
				Color = color,
			}, model)
		end
	end

	-- Assento (jogador) ou piloto da IA
	local seat = visual(chassis, "Seat", CFrame.new(0, 1.3, 1.4), {
		Name = "DriverSeat",
		Size = Vector3.new(2, 0.6, 2),
		Color = Color3.fromRGB(30, 30, 35),
		Transparency = 1,
	}, model)
	seat.CanTouch = false
	if opts.IsAI then
		local dc = opts.DriverColor or Color3.fromRGB(240, 200, 160)
		visual(chassis, "Part", CFrame.new(0, 2.6, 1.4), { Name = "DriverBody", Size = Vector3.new(2, 2, 1.2), Color = dc }, model)
		visual(chassis, "Part", CFrame.new(0, 4.4, 1.4), {
			Name = "DriverHead",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.3, 2.3, 2.3),
			Color = Color3.fromRGB(255, 205, 170),
		}, model)
		visual(chassis, "Part", CFrame.new(0, 4.6, 1.4), {
			Name = "Helmet",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.6, 2.6, 2.6),
			Color = dc,
			Transparency = 0.15,
		}, model)
	end

	-- Efeitos: faíscas de drift e fogo do turbo
	for _, x in { -3.3, 3.3 } do
		local a = make("Attachment", { Name = "DriftAttachment", Position = Vector3.new(x, -0.7, 3.6) }, chassis)
		make("ParticleEmitter", {
			Name = "DriftSparks",
			Enabled = false,
			Rate = 60,
			Lifetime = NumberRange.new(0.15, 0.35),
			Speed = NumberRange.new(8, 16),
			SpreadAngle = Vector2.new(40, 40),
			Size = NumberSequence.new(0.5, 0),
			LightEmission = 1,
			Color = ColorSequence.new(Color3.fromRGB(120, 200, 255)),
			EmissionDirection = Enum.NormalId.Back,
		}, a)
	end
	for _, x in { -1.2, 1.2 } do
		local a = make("Attachment", { Name = "ExhaustAttachment", Position = Vector3.new(x, 0.6, 4.7) }, chassis)
		make("ParticleEmitter", {
			Name = "BoostFire",
			Enabled = false,
			Rate = 80,
			Lifetime = NumberRange.new(0.15, 0.3),
			Speed = NumberRange.new(10, 18),
			SpreadAngle = Vector2.new(10, 10),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }),
			LightEmission = 1,
			Color = ColorSequence.new(Color3.fromRGB(255, 220, 80), Color3.fromRGB(255, 60, 20)),
			EmissionDirection = Enum.NormalId.Back,
		}, a)
	end

	-- Nome
	local bb = make("BillboardGui", {
		Name = "NameTag",
		Size = UDim2.fromOffset(160, 30),
		StudsOffset = Vector3.new(0, 7, 0),
		AlwaysOnTop = false,
		MaxDistance = 160,
	}, chassis)
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = opts.Name,
		TextScaled = true,
		Font = Enum.Font.FredokaOne,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.3,
	}, bb)

	model.Parent = kartsFolder
	return model
end

function KartService.SetAnchored(kart: Model, anchored: boolean)
	local chassis = kart.PrimaryPart
	if chassis then
		chassis.Anchored = anchored
	end
end

function KartService.SetOwner(kart: Model, player: Player?)
	local chassis = kart.PrimaryPart
	if chassis and not chassis.Anchored and chassis:CanSetNetworkOwnership() then
		chassis:SetNetworkOwner(player)
	end
end

function KartService.SeatPlayer(kart: Model, player: Player): boolean
	local seat = kart:FindFirstChild("DriverSeat") :: Seat
	local char = player.Character
	if not seat or not char then
		return false
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or hum.Health <= 0 then
		return false
	end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
		end
	end
	hum.UseJumpPower = false
	hum.JumpHeight = 0
	char:PivotTo(seat.CFrame + Vector3.new(0, 2.5, 0))
	seat:Sit(hum)
	return true
end

function KartService.Teleport(kart: Model, cframe: CFrame)
	local chassis = kart.PrimaryPart
	if not chassis then
		return
	end
	kart:PivotTo(cframe)
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	local align = chassis:FindFirstChild("KartAlign") :: AlignOrientation
	if align then
		align.CFrame = cframe.Rotation
	end
end

return KartService
