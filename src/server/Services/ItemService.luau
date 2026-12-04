-- Caixas de item, sorteio por posição, uso validado no servidor e projéteis.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local Track = require(ReplicatedStorage.Shared.Modules.TrackDefinition)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ItemRemote = Remotes:WaitForChild("ItemRemote") :: RemoteEvent
local KartEvent = Remotes:WaitForChild("KartEvent") :: RemoteEvent

local ItemService = {}

local Ctx
local itemsFolder: Folder
local boxes = {} -- { Part, Active, RespawnAt }
local traps = {} -- { Part, Owner, SpawnedAt, ExpiresAt }
local rockets = {} -- { Part, Owner, Target, Position, SampleIdx, ExpiresAt, SpawnedAt }
local shields = {} -- [racer] = Part

ItemService.HumanItemUses = 0

local function make(className: string, props, parent: Instance?)
	local inst = Instance.new(className)
	if inst:IsA("BasePart") then
		inst.Anchored = true
		inst.CanCollide = false
		inst.TopSurface = Enum.SurfaceType.Smooth
		inst.BottomSurface = Enum.SurfaceType.Smooth
	end
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function chassisOf(r): BasePart?
	return r.Kart and r.Kart.PrimaryPart
end

local function notifyItem(r)
	if r.Player and r.Player.Parent then
		ItemRemote:FireClient(r.Player, "Item", r.Item)
	end
end

---------------------------------------------------------------------------
-- Caixas
---------------------------------------------------------------------------
local function buildBoxes()
	for _, idx in Track.Features.ItemBoxes do
		local s = Track.Samples[idx]
		for k = -1.5, 1.5 do
			local pos = s.Position + s.Right * k * 9 + Vector3.new(0, 2.6, 0)
			local box = make("Part", {
				Name = "ItemBox",
				Size = Vector3.new(4, 4, 4),
				CFrame = CFrame.new(pos) * CFrame.Angles(math.rad(45), math.rad(45), 0),
				Color = Color3.fromRGB(120, 220, 255),
				Material = Enum.Material.Glass,
				Transparency = 0.25,
				CanQuery = false,
			}, itemsFolder)
			for _, face in Enum.NormalId:GetEnumItems() do
				local gui = make("SurfaceGui", { Face = face, PixelsPerStud = 25 }, box)
				make("TextLabel", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Text = "?",
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
					TextColor3 = Color3.new(1, 1, 1),
				}, gui)
			end
			table.insert(boxes, { Part = box, Active = true, RespawnAt = 0, BaseCFrame = box.CFrame })
		end
	end
end

local function setBoxActive(b, active: boolean)
	b.Active = active
	b.Part.Transparency = active and 0.25 or 1
	for _, gui in b.Part:GetChildren() do
		if gui:IsA("SurfaceGui") then
			gui.Enabled = active
		end
	end
end

local function rollItem(place: number): string
	local bucket
	if place <= 2 then
		bucket = ItemConfig.Weights.Front
	elseif place <= 5 then
		bucket = ItemConfig.Weights.Mid
	else
		bucket = ItemConfig.Weights.Back
	end
	local total = 0
	for id, w in bucket do
		if ItemConfig.Items[id].Enabled then
			total += w
		end
	end
	local roll = math.random() * total
	for id, w in bucket do
		if ItemConfig.Items[id].Enabled then
			roll -= w
			if roll <= 0 then
				return id
			end
		end
	end
	return "TurboBoost"
end

---------------------------------------------------------------------------
-- Efeitos
---------------------------------------------------------------------------
local function removeShield(r)
	local part = shields[r]
	if part then
		part:Destroy()
		shields[r] = nil
	end
	r.ShieldUntil = 0
end

function ItemService.Hit(r)
	if r.Finished then
		return
	end
	local now = os.clock()
	if now < r.ImmuneUntil then
		return
	end
	if now < r.ShieldUntil then
		removeShield(r) -- o escudo absorve um ataque
		r.ImmuneUntil = now + 0.5
		return
	end
	r.ImmuneUntil = now + ItemConfig.HitImmunity
	if r.IsAI then
		r.Physics:ApplyHit()
	elseif r.Player and r.Player.Parent then
		KartEvent:FireClient(r.Player, "Hit")
	end
end

local function boost(r, power: number, duration: number)
	if r.IsAI then
		r.Physics:ApplyBoost(power, duration)
	elseif r.Player then
		KartEvent:FireClient(r.Player, "Boost", power, duration)
	end
end

local function addShield(r, duration: number)
	local chassis = chassisOf(r)
	if not chassis then
		return
	end
	removeShield(r)
	r.ShieldUntil = os.clock() + duration
	local bubble = Instance.new("Part")
	bubble.Name = "ShieldBubble"
	bubble.Shape = Enum.PartType.Ball
	bubble.Size = Vector3.new(12, 12, 12)
	bubble.Color = Color3.fromRGB(120, 220, 255)
	bubble.Material = Enum.Material.ForceField
	bubble.Transparency = 0.2
	bubble.CanCollide = false
	bubble.CanQuery = false
	bubble.CanTouch = false
	bubble.Massless = true
	bubble.CFrame = chassis.CFrame
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = bubble
	weld.Parent = bubble
	bubble.Parent = r.Kart
	shields[r] = bubble
end

local function groundBelow(pos: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Map") }
	local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
	return hit and hit.Position or pos
end

local function dropTrap(r)
	local chassis = chassisOf(r)
	if not chassis then
		return
	end
	local pos = groundBelow(chassis.Position - chassis.CFrame.LookVector * 8)
	local peel = make("Part", {
		Name = "SlipperyTrap",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3, 3, 3),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.9, 0)),
		Color = Color3.fromRGB(255, 225, 60),
		Material = Enum.Material.SmoothPlastic,
		CanQuery = false,
	}, itemsFolder)
	for k = 0, 2 do
		local ang = k * math.pi * 2 / 3
		make("Part", {
			Name = "Peel",
			Size = Vector3.new(1.2, 0.3, 3),
			CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * 1.6, 0.2, math.sin(ang) * 1.6))
				* CFrame.Angles(0, -ang + math.pi / 2, 0),
			Color = Color3.fromRGB(250, 210, 40),
			CanQuery = false,
		}, peel)
	end
	local now = os.clock()
	table.insert(traps, {
		Part = peel,
		Owner = r,
		SpawnedAt = now,
		ExpiresAt = now + ItemConfig.Items.SlipperyTrap.Lifetime,
	})
end

local function fireRocket(r)
	local chassis = chassisOf(r)
	if not chassis then
		return
	end
	local target = r.Place > 1 and Ctx.Race.GetRacerAtPlace(r.Place - 1) or nil
	local pos = chassis.Position + chassis.CFrame.LookVector * 7 + Vector3.new(0, 1.5, 0)
	local part = make("Part", {
		Name = "Rocket",
		Size = Vector3.new(1.4, 1.4, 3.6),
		CFrame = CFrame.lookAt(pos, pos + chassis.CFrame.LookVector),
		Color = Color3.fromRGB(230, 50, 50),
		Material = Enum.Material.SmoothPlastic,
		CanQuery = false,
	}, itemsFolder)
	local a0 = make("Attachment", { Position = Vector3.new(0, 0, 1.8) }, part)
	make("ParticleEmitter", {
		Rate = 120,
		Lifetime = NumberRange.new(0.2, 0.4),
		Speed = NumberRange.new(2, 4),
		Size = NumberSequence.new(1.2, 0),
		LightEmission = 1,
		Color = ColorSequence.new(Color3.fromRGB(255, 210, 80), Color3.fromRGB(255, 70, 30)),
	}, a0)
	local now = os.clock()
	table.insert(rockets, {
		Part = part,
		Owner = r,
		Target = target,
		Position = pos,
		SampleIdx = Track.NearestIndex(pos),
		SpawnedAt = now,
		ExpiresAt = now + ItemConfig.Items.Rocket.Lifetime,
	})
end

function ItemService.Use(r): boolean
	local id = r.Item
	if not id or not Ctx.Race.IsRacing() or r.Finished then
		return false
	end
	r.Item = nil
	r.ItemsUsed += 1
	notifyItem(r)
	local cfg = ItemConfig.Items[id]
	if id == "TurboBoost" then
		boost(r, cfg.Power, cfg.Duration)
	elseif id == "EnergyShield" then
		addShield(r, cfg.Duration)
	elseif id == "SlipperyTrap" then
		dropTrap(r)
	elseif id == "Rocket" then
		fireRocket(r)
	end
	if not r.IsAI then
		ItemService.HumanItemUses += 1
		if r.Player then
			Ctx.Data.RecordItemUse(r.Player)
		end
	end
	return true
end

-- Usado pela IA para saber se há foguete vindo na direção dela
function ItemService.IsRocketIncoming(r, range: number): boolean
	local chassis = chassisOf(r)
	if not chassis then
		return false
	end
	for _, rk in rockets do
		if rk.Target == r and (rk.Position - chassis.Position).Magnitude < range then
			return true
		end
	end
	return false
end

function ItemService.GetTraps()
	return traps
end

---------------------------------------------------------------------------
-- Loop
---------------------------------------------------------------------------
local function step(dt: number)
	if not Ctx.Race.IsRacing() then
		return
	end
	local now = os.clock()
	local racers = Ctx.Race.GetRacers()

	-- Caixas
	for _, b in boxes do
		if not b.Active then
			if now >= b.RespawnAt then
				setBoxActive(b, true)
			end
		else
			b.Part.CFrame = b.BaseCFrame * CFrame.Angles(0, now * 2 % (math.pi * 2), 0)
			for _, r in racers do
				local chassis = chassisOf(r)
				if chassis and (chassis.Position - b.Part.Position).Magnitude < ItemConfig.PickupRadius then
					setBoxActive(b, false)
					b.RespawnAt = now + ItemConfig.BoxRespawn
					if not r.Item and not r.Finished then
						r.Item = rollItem(r.Place)
						r.ItemAt = now
						notifyItem(r)
					end
					break
				end
			end
		end
	end

	-- Cascas
	for i = #traps, 1, -1 do
		local t = traps[i]
		local removeIt = now > t.ExpiresAt
		if not removeIt then
			for _, r in racers do
				local chassis = chassisOf(r)
				local grace = (r == t.Owner) and 0.8 or 0
				if chassis and now - t.SpawnedAt > grace and (chassis.Position - t.Part.Position).Magnitude < ItemConfig.HitRadius then
					ItemService.Hit(r)
					removeIt = true
					break
				end
			end
		end
		if removeIt then
			t.Part:Destroy()
			table.remove(traps, i)
		end
	end

	-- Foguetes: seguem a pista e, perto do alvo, vão direto nele
	local rcfg = ItemConfig.Items.Rocket
	for i = #rockets, 1, -1 do
		local rk = rockets[i]
		local removeIt = now > rk.ExpiresAt
		if not removeIt then
			local targetChassis = rk.Target and chassisOf(rk.Target)
			local aim
			if targetChassis and (targetChassis.Position - rk.Position).Magnitude < rcfg.HomingRange then
				aim = targetChassis.Position
			else
				local s = Track.Samples[rk.SampleIdx]
				if (Vector3.new(s.Position.X, rk.Position.Y, s.Position.Z) - rk.Position).Magnitude < 18 then
					rk.SampleIdx = Track.Wrap(rk.SampleIdx + 1)
				end
				aim = Track.Samples[Track.Wrap(rk.SampleIdx + 1)].Position + Vector3.new(0, 1.5, 0)
			end
			local dir = aim - rk.Position
			if dir.Magnitude > 0.1 then
				rk.Position += dir.Unit * math.min(rcfg.Speed * dt, dir.Magnitude)
				rk.Part.CFrame = CFrame.lookAt(rk.Position, rk.Position + dir.Unit)
			end
			for _, r in racers do
				local chassis = chassisOf(r)
				local isOwner = r == rk.Owner
				if chassis and (not isOwner or now - rk.SpawnedAt > 1.5) then
					if (chassis.Position - rk.Position).Magnitude < ItemConfig.HitRadius then
						ItemService.Hit(r)
						removeIt = true
						break
					end
				end
			end
		end
		if removeIt then
			rk.Part:Destroy()
			table.remove(rockets, i)
		end
	end

	-- Escudos expirados
	for r, _ in shields do
		if now > r.ShieldUntil then
			removeShield(r)
		end
	end
end

function ItemService.Clear()
	for _, t in traps do
		t.Part:Destroy()
	end
	for _, rk in rockets do
		rk.Part:Destroy()
	end
	for r in shields do
		removeShield(r)
	end
	traps, rockets = {}, {}
	for _, b in boxes do
		setBoxActive(b, true)
	end
	ItemService.HumanItemUses = 0
end

function ItemService.Init(ctx)
	Ctx = ctx
	itemsFolder = workspace:FindFirstChild("Items") or make("Folder", { Name = "Items" }, workspace)
	buildBoxes()

	ItemRemote.OnServerEvent:Connect(function(player, action)
		if action ~= "Use" then
			return
		end
		if not Ctx.AntiExploit.RateLimit(player, "UseItem", ItemConfig.UseCooldown) then
			return
		end
		local r = Ctx.Race.GetRacerByPlayer(player)
		if r then
			ItemService.Use(r)
		end
	end)

	RunService.Heartbeat:Connect(step)
end

return ItemService
