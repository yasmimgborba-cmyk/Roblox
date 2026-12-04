-- IA dos adversários em 3 camadas:
--  1) Navegação: waypoints (samples da spline), linha de corrida, antecipação de curva,
--     steering pela diferença angular, controle proporcional de velocidade.
--  2) Decisão: máquina de estados (FollowingPath, Overtaking, Avoiding, UsingItem,
--     Recovering) + estilo de item por personalidade.
--  3) Adaptação: ajusta skill (≤ velocidade real do kart) conforme o jogador.
-- A IA usa a MESMA física dos jogadores. Nada de teleporte ou velocidade impossível.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AIConfig = require(ReplicatedStorage.Shared.Config.AIConfig)
local Track = require(ReplicatedStorage.Shared.Modules.TrackDefinition)
local KartPhysics = require(ReplicatedStorage.Shared.Modules.KartPhysics)
local MathUtils = require(ReplicatedStorage.Shared.Modules.MathUtils)
local RaceTypes = require(ReplicatedStorage.Shared.Modules.RaceTypes)

local AIState = RaceTypes.AIState
local moveToward = MathUtils.moveToward
local signedAngle = MathUtils.signedAngle

local AIService = {}

local Ctx
local aiRacers = {}
local rayParams: RaycastParams
local adaptTimer = 0
local MAX_LANE = Track.Width / 2 - 6

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

function AIService.AddRacer(r, driver, difficultyName: string, stats)
	local diff = AIConfig.Difficulty[difficultyName] or AIConfig.Difficulty.Intermediate
	local pers = AIConfig.Personalities[driver.Personality]
	r.Physics = KartPhysics.new(r.Kart, stats, rayParams)
	r.Physics.SkillMult = diff.Skill
	r.Brain = {
		Driver = driver,
		Personality = pers,
		Difficulty = diff,
		BaseSkill = diff.Skill,
		Skill = diff.Skill,
		Precision = math.min(1, diff.Precision + (pers.PrecisionBonus or 0)),
		State = AIState.FollowingPath,
		StateTime = 0,
		SampleIdx = Track.NearestIndex(r.Kart.PrimaryPart.Position),
		Lane = 0,
		TargetLane = 0,
		LaneTimer = rand(1, 3),
		StuckTime = 0,
		ReverseTime = 0,
		WrongWayTime = 0,
		MistakeTime = 0,
		MistakeSteer = 0,
		ItemDelay = 0,
		Aggro = 1,
		DefendBias = 0,
		Drifting = false,
	}
	table.insert(aiRacers, r)
end

function AIService.Clear()
	aiRacers = {}
end

local function setState(brain, state: string)
	if brain.State ~= state then
		brain.State = state
		brain.StateTime = 0
	end
end

-- Curvatura à frente (ângulo entre a tangente atual e a de `ahead` samples)
local function curvatureAhead(idx: number, ahead: number): number
	local a = Track.Samples[idx].Flat
	local b = Track.Samples[Track.Wrap(idx + ahead)].Flat
	return math.acos(math.clamp(a:Dot(b), -1, 1))
end

local function lateralOf(pos: Vector3, idx: number): number
	local s = Track.Samples[idx]
	return (pos - s.Position):Dot(s.Right)
end

---------------------------------------------------------------------------
-- Camada 2: itens por personalidade
---------------------------------------------------------------------------
local function distanceTo(r, other): number
	local a = r.Kart.PrimaryPart
	local b = other and other.Kart and other.Kart.PrimaryPart
	if not a or not b then
		return math.huge
	end
	return (a.Position - b.Position).Magnitude
end

local function shouldUseItem(r, brain, curve: number): boolean
	local item = r.Item
	if not item then
		return false
	end
	local held = os.clock() - r.ItemAt
	if held < brain.ItemDelay then
		return false
	end
	local style = brain.Personality.ItemStyle
	local ahead = r.Place > 1 and Ctx.Race.GetRacerAtPlace(r.Place - 1) or nil
	local behind = Ctx.Race.GetRacerAtPlace(r.Place + 1)
	local distAhead = distanceTo(r, ahead)
	local distBehind = distanceTo(r, behind)
	local rocketComing = Ctx.Items.IsRocketIncoming(r, 90)
	local defend = brain.DefendBias

	if style == "Random" then
		return math.random() < 0.02 * brain.Aggro
	end

	if item == "EnergyShield" then
		if rocketComing then
			return true
		end
		if style == "Defend" or defend > 0 then
			return distBehind < 22 + defend * 15
		end
		return held > 8
	elseif item == "TurboBoost" then
		if style == "Immediate" then
			return true
		end
		return curve < 0.25 -- guarda para uma reta
	elseif item == "Rocket" then
		if not ahead then
			return held > 15 and math.random() < 0.01
		end
		if style == "Immediate" then
			return brain.Aggro > 0.5 or distAhead < 60
		end
		return distAhead < 80 * brain.Aggro + 20
	elseif item == "SlipperyTrap" then
		if style == "Immediate" then
			return true
		end
		return distBehind < 30 or held > 20
	end
	return false
end

---------------------------------------------------------------------------
-- Camada 1 + decisões de pista
---------------------------------------------------------------------------
local function stepRacer(r, dt: number)
	local phys = r.Physics
	local brain = r.Brain
	local chassis = r.Kart and r.Kart.PrimaryPart
	if not chassis or chassis.Anchored then
		return
	end
	local pos = chassis.Position
	local pers = brain.Personality
	brain.StateTime += dt

	brain.SampleIdx = Track.AdvanceIndex(pos, brain.SampleIdx)
	if (Track.Samples[brain.SampleIdx].Position - pos).Magnitude > 60 then
		brain.SampleIdx = Track.NearestIndex(pos) -- foi recolocado na pista
	end
	local idx = brain.SampleIdx
	local speed = phys.Speed
	local maxSpeed = phys.Stats.MaxSpeed * phys.SkillMult
	local segLen = Track.SegmentLength

	-- Antecipação de curva
	local aheadSamples = math.max(2, math.floor((15 + math.max(speed, 0) * 0.9) / segLen))
	local curve = curvatureAhead(idx, aheadSamples)

	-- Faixa: personalidade, ultrapassagem e desvio
	brain.LaneTimer -= dt
	if brain.State == AIState.FollowingPath and brain.LaneTimer <= 0 then
		brain.LaneTimer = rand(2, 5)
		brain.TargetLane = rand(-pers.LaneRange, pers.LaneRange)
	end

	local fwd = chassis.CFrame.LookVector
	local myLat = lateralOf(pos, idx)

	-- Ultrapassagem: alguém logo à frente na mesma faixa
	if brain.State ~= AIState.Recovering then
		for _, other in Ctx.Race.GetRacers() do
			local oc = other ~= r and other.Kart and other.Kart.PrimaryPart
			if oc then
				local rel = oc.Position - pos
				local dist = rel.Magnitude
				if dist < 24 and dist > 0.1 and fwd:Dot(rel.Unit) > 0.8 then
					local otherLat = lateralOf(oc.Position, idx)
					if math.abs(otherLat - myLat) < 6 and math.random() < pers.OvertakeBias * 0.25 + 0.05 then
						local side = (otherLat > 0) and -1 or 1
						brain.TargetLane = math.clamp(otherLat + side * 10, -MAX_LANE, MAX_LANE)
						setState(brain, AIState.Overtaking)
					end
				end
			end
		end
		-- Desvio de cascas
		for _, t in Ctx.Items.GetTraps() do
			local rel = t.Part.Position - pos
			if rel.Magnitude < 45 and fwd:Dot(rel.Unit) > 0.6 then
				local trapLat = lateralOf(t.Part.Position, idx)
				if math.abs(trapLat - brain.Lane) < 6 and math.random() < brain.Precision then
					local side = (trapLat > 0) and -1 or 1
					brain.TargetLane = math.clamp(trapLat + side * 10, -MAX_LANE, MAX_LANE)
					setState(brain, AIState.Avoiding)
				end
			end
		end
	end
	if (brain.State == AIState.Overtaking or brain.State == AIState.Avoiding) and brain.StateTime > 1.6 then
		setState(brain, AIState.FollowingPath)
	end
	brain.Lane = moveToward(brain.Lane, brain.TargetLane, dt * 9)

	-- Ponto alvo e direção
	local look = math.max(3, math.floor((22 + math.max(speed, 0) * 0.45) / segLen))
	local ts = Track.Samples[Track.Wrap(idx + look)]
	local target = ts.Position + ts.Right * brain.Lane
	local angle = signedAngle(fwd, target - pos)
	local steer = math.clamp(angle * 2.4, -1, 1)

	-- Erros (iniciante comete mais erros)
	if brain.MistakeTime > 0 then
		brain.MistakeTime -= dt
		steer = math.clamp(steer + brain.MistakeSteer, -1, 1)
	elseif curve > 0.5 and math.random() < brain.Difficulty.MistakeChance * dt then
		brain.MistakeTime = rand(0.3, 0.6)
		brain.MistakeSteer = rand(-0.8, 0.8)
	end

	-- Controle proporcional de velocidade
	local brakeFactor = math.clamp((curve - 0.35) * (0.75 - 0.25 * brain.Precision), 0, 0.45)
	local targetSpeed = maxSpeed * (1 - brakeFactor)
	local throttle = 1
	if speed > targetSpeed + 6 then
		throttle = -0.4
	elseif speed > targetSpeed then
		throttle = 0
	end

	-- Drift nas curvas fortes
	local wantDrift = curve > 0.7 and speed > maxSpeed * 0.55 and brain.Difficulty.DriftUse * pers.DriftBias > 0.4
	if brain.Drifting then
		if curve < 0.3 then
			brain.Drifting = false
		end
	elseif wantDrift and math.abs(steer) > 0.35 then
		brain.Drifting = true
	end

	-- Recuperação: preso na parede ou na contramão
	local actual = MathUtils.flat(chassis.AssemblyLinearVelocity).Magnitude
	if brain.ReverseTime > 0 then
		brain.ReverseTime -= dt
		throttle = -1
		steer = -math.sign(angle)
		brain.Drifting = false
		if brain.ReverseTime <= 0 then
			setState(brain, AIState.FollowingPath)
		end
	elseif actual < 4 and throttle > 0 then
		brain.StuckTime += dt
		if brain.StuckTime > 1.2 then
			brain.ReverseTime = 1.0
			setState(brain, AIState.Recovering)
		end
	else
		brain.StuckTime = math.max(0, brain.StuckTime - dt * 2)
	end
	if fwd:Dot(Track.Samples[idx].Flat) < -0.3 then
		brain.WrongWayTime += dt
	else
		brain.WrongWayTime = 0
	end
	if brain.StuckTime > 5 or brain.WrongWayTime > 3 then
		brain.StuckTime, brain.WrongWayTime, brain.ReverseTime = 0, 0, 0
		Ctx.Race.Respawn(r)
		brain.SampleIdx = Track.NearestIndex(r.Kart.PrimaryPart.Position)
		return
	end

	-- Itens
	if r.Item then
		if brain.LastItemAt ~= r.ItemAt then
			brain.LastItemAt = r.ItemAt
			local d = brain.Difficulty.ItemDelay
			brain.ItemDelay = rand(d[1], d[2])
		end
		if shouldUseItem(r, brain, curve) then
			setState(brain, AIState.UsingItem)
			Ctx.Items.Use(r)
		end
	elseif brain.State == AIState.UsingItem then
		setState(brain, AIState.FollowingPath)
	end

	phys:Step(dt, { Throttle = throttle, Steer = steer, Drift = brain.Drifting })

	-- Efeitos visuais (servidor -> replicam para todos)
	local level = phys.DriftLevel
	for _, a in chassis:GetChildren() do
		if a.Name == "DriftAttachment" then
			local e = a:FindFirstChild("DriftSparks") :: ParticleEmitter
			if e then
				e.Enabled = phys.Drifting and level > 0
			end
		elseif a.Name == "ExhaustAttachment" then
			local e = a:FindFirstChild("BoostFire") :: ParticleEmitter
			if e then
				e.Enabled = phys:IsBoosting()
			end
		end
	end
end

---------------------------------------------------------------------------
-- Camada 3: adaptação ao jogador
---------------------------------------------------------------------------
local function adapt(dt: number)
	local A = AIConfig.Adaptive
	local bestHuman = nil
	for _, r in Ctx.Race.GetRacers() do
		if not r.IsAI and not r.Finished then
			bestHuman = math.max(bestHuman or -math.huge, r.Progress)
		end
	end
	local heavyItems = Ctx.Items.HumanItemUses >= A.HeavyItemUser
	for _, r in aiRacers do
		local brain = r.Brain
		if bestHuman then
			local diff = r.Progress - bestHuman
			if diff > A.AheadThreshold then
				-- jogador muito atrás: menos pressão
				brain.Skill -= A.AdjustRate * dt
				brain.Aggro = moveToward(brain.Aggro, 0.4, dt * 0.2)
			elseif diff < -A.BehindThreshold then
				-- jogador muito à frente: mais competitividade
				brain.Skill += A.AdjustRate * dt
				brain.Aggro = moveToward(brain.Aggro, 1.2, dt * 0.2)
			else
				brain.Skill = moveToward(brain.Skill, brain.BaseSkill, A.AdjustRate * 0.5 * dt)
				brain.Aggro = moveToward(brain.Aggro, 1, dt * 0.2)
			end
		end
		brain.Skill = math.clamp(brain.Skill, A.MinSkill, A.MaxSkill)
		brain.DefendBias = heavyItems and 1 or 0
		r.Physics.SkillMult = brain.Skill
	end
end

function AIService.Init(ctx)
	Ctx = ctx
	rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { workspace:WaitForChild("Map") }

	RunService.Heartbeat:Connect(function(dt)
		if not Ctx.Race.IsRacing() then
			return
		end
		for _, r in aiRacers do
			local ok, err = pcall(stepRacer, r, dt)
			if not ok then
				warn("[AIService] " .. tostring(err))
			end
		end
		adaptTimer += dt
		if adaptTimer >= 0.5 then
			adapt(adaptTimer)
			adaptTimer = 0
		end
	end)
end

return AIService
