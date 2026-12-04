-- Itens. Alpha 0.1 libera 4; os outros 4 já estão planejados.
local ItemConfig = {}

ItemConfig.Items = {
	Rocket = {
		DisplayName = "Foguete",
		Icon = "🚀",
		Enabled = true,
		Speed = 170,
		Lifetime = 7,
		HomingRange = 70,
	},
	SlipperyTrap = {
		DisplayName = "Casca Escorregadia",
		Icon = "🍌",
		Enabled = true,
		Lifetime = 45,
	},
	TurboBoost = {
		DisplayName = "Turbo",
		Icon = "🔥",
		Enabled = true,
		Power = 1.45,
		Duration = 1.6,
	},
	EnergyShield = {
		DisplayName = "Escudo",
		Icon = "🛡️",
		Enabled = true,
		Duration = 7,
	},
	-- Futuro
	Magnet = { DisplayName = "Ímã", Icon = "🧲", Enabled = false },
	Shockwave = { DisplayName = "Onda de Choque", Icon = "💥", Enabled = false },
	OilSplash = { DisplayName = "Calda", Icon = "🫗", Enabled = false },
	Phantom = { DisplayName = "Fantasma", Icon = "👻", Enabled = false },
}

-- Distribuição por posição: quem está atrás recebe itens melhores
ItemConfig.Weights = {
	Front = { SlipperyTrap = 45, EnergyShield = 35, TurboBoost = 15, Rocket = 5 },
	Mid = { SlipperyTrap = 25, EnergyShield = 20, TurboBoost = 30, Rocket = 25 },
	Back = { SlipperyTrap = 10, EnergyShield = 15, TurboBoost = 40, Rocket = 35 },
}

ItemConfig.BoxRespawn = 3
ItemConfig.PickupRadius = 8
ItemConfig.HitRadius = 6
ItemConfig.HitImmunity = 1.5
ItemConfig.UseCooldown = 0.4

return ItemConfig
