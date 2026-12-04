-- Controlador arcade próprio (não usa VehicleSeat).
-- Raycast para o chão + AlignOrientation para orientação + velocidade aplicada
-- diretamente. Roda no cliente (kart do jogador, dono da rede) e no servidor (IA).
local KartConfig = require(script.Parent.Parent.Config.KartConfig)
local MathUtils = require(script.Parent.MathUtils)

local P = KartConfig.Physics
local moveToward = MathUtils.moveToward

local KartPhysics = {}
KartPhysics.__index = KartPhysics

local NO_INPUT = { Throttle = 0, Steer = 0, Drift = false }

export type Input = { Throttle: number, Steer: number, Drift: boolean }

function KartPhysics.new(model: Model, stats, rayParams: RaycastParams)
	local self = setmetatable({}, KartPhysics)
	self.Model = model
	self.Root = model.PrimaryPart :: BasePart
	self.Align = self.Root:FindFirstChild("KartAlign") :: AlignOrientation
	self.Stats = stats
	self.RayParams = rayParams
	self.SkillMult = 1
	self:ResetFromCFrame()
	return self
end

function KartPhysics:ResetFromCFrame()
	local look = self.Root.CFrame.LookVector
	self.Yaw = math.atan2(-look.X, -look.Z)
	self.Speed = 0
	self.Steer = 0
	self.Slip = 0
	self.Drifting = false
	self.DriftDir = 0
	self.DriftTime = 0
	self.DriftLevel = 0
	self.BoostTime = 0
	self.BoostMult = 1
	self.PendingBoost = nil
	self.SpinTime = 0
	self.SpinBaseYaw = self.Yaw
	self.Grounded = false
	self.Normal = Vector3.yAxis
	self.Surface = "Air"
end

-- Turbo (drift, item ou boost pad). Aplicado no próximo Step.
function KartPhysics:ApplyBoost(mult: number, duration: number)
	local pending = self.PendingBoost
	if pending and pending.Mult >= mult and pending.Duration >= duration then
		return
	end
	self.PendingBoost = { Mult = mult, Duration = duration }
end

-- Atingido por item: rodopia e perde velocidade
function KartPhysics:ApplyHit()
	if self.SpinTime > 0 then
		return
	end
	self:EndDrift(false)
	self.SpinTime = P.SpinDuration
	self.SpinBaseYaw = self.Yaw
	self.BoostTime = 0
	self.PendingBoost = nil
end

function KartPhysics:IsBoosting(): boolean
	return self.BoostTime > 0
end

function KartPhysics:GetDriftLevel(): number
	if not self.Drifting then
		return 0
	end
	local t = P.DriftThresholds
	if self.DriftTime >= t[3] then
		return 3
	elseif self.DriftTime >= t[2] then
		return 2
	elseif self.DriftTime >= t[1] then
		return 1
	end
	return 0
end

function KartPhysics:EndDrift(giveBoost: boolean)
	if not self.Drifting then
		return
	end
	local level = self:GetDriftLevel()
	self.Drifting = false
	self.DriftDir = 0
	self.DriftTime = 0
	self.DriftLevel = 0
	if giveBoost and level > 0 then
		self:ApplyBoost(self.Stats.BoostPower, P.DriftBoostDuration[level])
	end
end

function KartPhysics:Step(dt: number, input: Input?)
	local root = self.Root
	if root.Anchored or not root.Parent then
		return
	end
	local st = self.Stats
	input = input or NO_INPUT

	-- 1) Chão
	local result = workspace:Raycast(root.Position, Vector3.new(0, -P.RayLength, 0), self.RayParams)
	local grounded = result ~= nil
	local surface = "Air"
	local groundNormal = Vector3.yAxis
	if result then
		surface = result.Instance.Name
		groundNormal = result.Normal
	end
	self.Grounded = grounded
	self.Surface = surface
	self.Normal = self.Normal:Lerp(groundNormal, math.min(1, dt * 10)).Unit
	local up = grounded and self.Normal or Vector3.yAxis

	-- 2) Colisões: se batemos (velocidade real caiu), a velocidade interna acompanha
	local vel = root.AssemblyLinearVelocity
	local planar = vel - up * vel:Dot(up)
	local actual = planar.Magnitude
	if math.abs(self.Speed) > actual + 15 then
		self.Speed = math.sign(self.Speed) * (actual + 15)
	end

	-- 3) Rodopio (atingido)
	local spinning = self.SpinTime > 0
	if spinning then
		self.SpinTime -= dt
		local t = math.max(self.SpinTime, 0) / P.SpinDuration
		self.Yaw = self.SpinBaseYaw + 4 * math.pi * t
		self.Speed *= math.max(0, 1 - 3.5 * dt)
		input = NO_INPUT
		if self.SpinTime <= 0 then
			self.Yaw = self.SpinBaseYaw
		end
	end

	-- 4) Turbo
	if surface == "BoostPad" then
		self:ApplyBoost(P.BoostPadPower, P.BoostPadDuration)
	end
	local baseMax = st.MaxSpeed * self.SkillMult
	if self.PendingBoost then
		local b = self.PendingBoost
		self.PendingBoost = nil
		self.BoostMult = math.max(b.Mult, self.BoostTime > 0 and self.BoostMult or 1)
		self.BoostTime = math.max(self.BoostTime, b.Duration)
		self.Speed = math.max(self.Speed, baseMax * self.BoostMult * 0.95)
	end
	local maxSpeed = baseMax
	if self.BoostTime > 0 then
		self.BoostTime -= dt
		maxSpeed *= self.BoostMult
	elseif grounded then
		if surface == "Goo" then
			maxSpeed *= P.GooMult
		elseif surface ~= "Road" then
			maxSpeed *= P.OffroadMult
		end
	end

	-- 5) Aceleração / freio
	local throttle = input.Throttle
	if grounded then
		if throttle > 0 then
			if self.Speed < maxSpeed then
				local accel = st.Acceleration * throttle * (self.Speed < 0 and 3 or 1)
				self.Speed = math.min(maxSpeed, self.Speed + accel * dt)
			end
		elseif throttle < 0 then
			if self.Speed > 0 then
				self.Speed = math.max(0, self.Speed - st.Brake * -throttle * dt)
			else
				self.Speed = math.max(-st.ReverseSpeed, self.Speed - st.Acceleration * 0.6 * dt)
			end
		else
			self.Speed = moveToward(self.Speed, 0, st.Coast * dt)
		end
		if self.Speed > maxSpeed then
			self.Speed = math.max(maxSpeed, self.Speed - 70 * dt)
		end
	else
		self.Speed *= (1 - 0.1 * dt)
	end

	-- 6) Direção e drift
	self.Steer = moveToward(self.Steer, input.Steer, dt * 6)
	local speedAbs = math.abs(self.Speed)
	local speedFrac = math.clamp(speedAbs / st.MaxSpeed, 0, 1)
	local steerFactor = math.clamp(speedAbs / 18, 0, 1) * (1 - 0.3 * speedFrac)
	local dirSign = self.Speed >= 0 and 1 or -1
	local control = grounded and 1 or P.AirControl

	if
		not spinning
		and input.Drift
		and not self.Drifting
		and grounded
		and math.abs(input.Steer) > 0.3
		and self.Speed > st.MaxSpeed * P.DriftMinSpeedFrac
	then
		self.Drifting = true
		self.DriftDir = math.sign(input.Steer)
		self.DriftTime = 0
	end

	if self.Drifting then
		if not input.Drift or self.Speed < st.MaxSpeed * 0.3 then
			self:EndDrift(true)
		else
			local s = input.Steer * self.DriftDir -- -1 (abre) .. 1 (fecha)
			local turn = self.DriftDir * (0.75 + 0.5 * s)
			self.Yaw -= turn * st.TurnSpeed * 1.05 * control * dt
			if grounded then
				self.DriftTime += dt * st.DriftCharge * (0.7 + 0.3 * math.max(s, 0))
			end
			self.DriftLevel = self:GetDriftLevel()
		end
	end
	if not self.Drifting and not spinning then
		self.Yaw -= self.Steer * st.TurnSpeed * steerFactor * dirSign * control * dt
	end
	self.Slip = moveToward(self.Slip, self.Drifting and self.DriftDir * P.SlipAngle or 0, dt * 2.5)

	-- 7) Orientação alvo (alinha com a normal do chão)
	local fwdFlat = Vector3.new(-math.sin(self.Yaw), 0, -math.cos(self.Yaw))
	local right = fwdFlat:Cross(up).Unit
	local fwd = up:Cross(right).Unit
	if self.Align then
		self.Align.CFrame = CFrame.fromMatrix(Vector3.zero, right, up, -fwd)
	end

	-- 8) Velocidade
	local moveYaw = (spinning and self.SpinBaseYaw or self.Yaw) + self.Slip
	local mFlat = Vector3.new(-math.sin(moveYaw), 0, -math.cos(moveYaw))
	if grounded then
		local mRight = mFlat:Cross(up).Unit
		local mDir = up:Cross(mRight).Unit
		local normalVel = vel:Dot(up)
		root.AssemblyLinearVelocity = mDir * self.Speed + up * math.min(normalVel, 0)
	else
		root.AssemblyLinearVelocity = Vector3.new(mFlat.X * self.Speed, vel.Y, mFlat.Z * self.Speed)
	end
end

return KartPhysics
