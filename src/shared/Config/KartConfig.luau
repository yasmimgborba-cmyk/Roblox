-- Atributos dos karts. Karts premium NÃO podem ter vantagem competitiva exclusiva.
local KartConfig = {}

KartConfig.Default = "Crispy"

KartConfig.Classes = {
	-- Alpha 0.1: dois karts iniciais
	Crispy = {
		DisplayName = "Crispy",
		Class = "Balanced",
		Description = "Equilibrado",
		MaxSpeed = 96,
		Acceleration = 52,
		Brake = 110,
		ReverseSpeed = 28,
		Coast = 22,
		TurnSpeed = 2.0,
		DriftCharge = 1.0,
		BoostPower = 1.38,
		Density = 1.0,
		Color = Color3.fromRGB(232, 78, 70),
		Free = true,
		Order = 1,
	},
	Sizzle = {
		DisplayName = "Sizzle",
		Class = "Speed",
		Description = "Velocidade máxima alta",
		MaxSpeed = 102,
		Acceleration = 46,
		Brake = 105,
		ReverseSpeed = 28,
		Coast = 22,
		TurnSpeed = 1.85,
		DriftCharge = 0.92,
		BoostPower = 1.36,
		Density = 0.9,
		Color = Color3.fromRGB(255, 168, 40),
		Free = true,
		Order = 2,
	},
	-- Próximas versões (já balanceados, ainda bloqueados)
	Swirl = {
		DisplayName = "Swirl",
		Class = "Drift",
		Description = "Curvas e derrapagens melhores",
		MaxSpeed = 93,
		Acceleration = 54,
		Brake = 115,
		ReverseSpeed = 28,
		Coast = 22,
		TurnSpeed = 2.25,
		DriftCharge = 1.25,
		BoostPower = 1.38,
		Density = 0.95,
		Color = Color3.fromRGB(150, 110, 240),
		Free = false,
		Price = 1500,
		Order = 3,
	},
	Brick = {
		DisplayName = "Brick",
		Class = "Heavy",
		Description = "Resistente a impactos",
		MaxSpeed = 97,
		Acceleration = 42,
		Brake = 100,
		ReverseSpeed = 26,
		Coast = 20,
		TurnSpeed = 1.75,
		DriftCharge = 0.9,
		BoostPower = 1.36,
		Density = 1.7,
		Color = Color3.fromRGB(90, 170, 110),
		Free = false,
		Price = 1500,
		Order = 4,
	},
}

KartConfig.Physics = {
	RayLength = 3.6, -- raycast para detectar o chão
	SlipAngle = 0.32, -- ângulo de derrapagem (rad)
	DriftMinSpeedFrac = 0.4, -- precisa estar a 40% da vel. máxima para derrapar
	DriftThresholds = { 0.9, 1.8, 2.8 }, -- tempo de drift para turbo nível 1/2/3
	DriftBoostDuration = { 0.6, 1.0, 1.6 },
	OffroadMult = 0.6,
	GooMult = 0.45,
	BoostPadPower = 1.45,
	BoostPadDuration = 1.0,
	SpinDuration = 1.3,
	AirControl = 0.4,
}

-- Limite usado pelo anti-exploit (maior velocidade legítima possível + folga)
function KartConfig.GetMaxLegitSpeed(): number
	local maxSpeed = 0
	for _, stats in KartConfig.Classes do
		maxSpeed = math.max(maxSpeed, stats.MaxSpeed)
	end
	return maxSpeed * KartConfig.Physics.BoostPadPower * 1.3 + 25
end

return KartConfig
