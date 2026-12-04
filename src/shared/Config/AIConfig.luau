-- IA tradicional: waypoints + steering + máquina de estados + adaptação.
-- A dificuldade muda por DECISÕES melhores, nunca por trapaça (sem teleporte,
-- sem velocidade acima do kart).
local AIConfig = {}

AIConfig.Difficulty = {
	Beginner = { Skill = 0.86, Precision = 0.6, MistakeChance = 0.25, ItemDelay = { 1.5, 4 }, DriftUse = 0.3 },
	Intermediate = { Skill = 0.93, Precision = 0.8, MistakeChance = 0.1, ItemDelay = { 0.6, 2 }, DriftUse = 0.7 },
	Advanced = { Skill = 0.985, Precision = 1.0, MistakeChance = 0.03, ItemDelay = { 0.2, 1 }, DriftUse = 1.0 },
}

AIConfig.Adaptive = {
	MinSkill = 0.8,
	MaxSkill = 1.0, -- nunca acima da velocidade real do kart
	AheadThreshold = 3, -- em checkpoints
	BehindThreshold = 3,
	AdjustRate = 0.015, -- por segundo
	HeavyItemUser = 4, -- se o jogador usa muitos itens, NPCs se defendem melhor
}

AIConfig.Personalities = {
	Aggressive = { Label = "Agressivo", ItemStyle = "Immediate", LaneRange = 6, OvertakeBias = 1.0, DriftBias = 0.9 },
	Strategic = { Label = "Estratégico", ItemStyle = "Smart", LaneRange = 5, OvertakeBias = 0.6, DriftBias = 0.8 },
	Defensive = { Label = "Defensivo", ItemStyle = "Defend", LaneRange = 3, OvertakeBias = 0.3, DriftBias = 0.7 },
	Unpredictable = { Label = "Imprevisível", ItemStyle = "Random", LaneRange = 12, OvertakeBias = 0.8, DriftBias = 1.0 },
	Professional = { Label = "Profissional", ItemStyle = "Smart", LaneRange = 2, OvertakeBias = 0.7, DriftBias = 1.0, PrecisionBonus = 0.1 },
}

-- Nomes provisórios (do documento)
AIConfig.Drivers = {
	{ Name = "Speedy", Personality = "Aggressive", Color = Color3.fromRGB(255, 120, 40) },
	{ Name = "Tactician", Personality = "Strategic", Color = Color3.fromRGB(90, 200, 90) },
	{ Name = "Guardian", Personality = "Defensive", Color = Color3.fromRGB(70, 130, 255) },
	{ Name = "Wildcard", Personality = "Unpredictable", Color = Color3.fromRGB(230, 80, 220) },
	{ Name = "Ace", Personality = "Professional", Color = Color3.fromRGB(40, 40, 50) },
	{ Name = "Pancake", Personality = "Aggressive", Color = Color3.fromRGB(240, 210, 120) },
	{ Name = "Waffles", Personality = "Strategic", Color = Color3.fromRGB(180, 120, 70) },
}

return AIConfig
