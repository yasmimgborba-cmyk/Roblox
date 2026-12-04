-- Regras gerais da corrida (Bacon Kart — Alpha 0.1)
local GameConfig = {
	GameName = "Bacon Kart",
	Version = "Alpha 0.1",

	RacersPerRace = 8, -- 1 a 8 jogadores reais, IA preenche o resto
	Laps = 3,
	MinPlayersToStart = 1,

	IntermissionTime = 10, -- segundos no lobby antes da corrida
	CountdownTime = 3,
	ResultsTime = 10,
	FinishTimeout = 25, -- após o 1º terminar, tempo máximo para os demais
	HumanFinishGrace = 6, -- após todos os humanos terminarem
	MaxRaceTime = 360,

	TickRate = 0.1, -- frequência da lógica de corrida no servidor
	FallY = -40, -- abaixo disso o kart é recolocado na pista

	-- Moedas por posição final
	Rewards = { 100, 80, 65, 50, 40, 30, 25, 20 },
	FinishBonus = 10,
}

return GameConfig
