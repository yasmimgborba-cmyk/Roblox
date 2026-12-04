local Match = {
	State = "WaitingForPlayers",
	StateEndsAt = 0,
	Active = false,
	RoundId = nil,
	RoundNumber = 0,
	Difficulty = nil,
	Solo = false,
	WordIndex = 0,
	Word = nil,
	OpenAt = 0,
	CloseAt = 0,
	Lava = 0,
	Participants = {},
	Order = {},
	Answers = {},
	CorrectOrder = {},
	EliminationStep = 0,
	LastPodium = nil,
	RoundEvent = nil,
	RoundEventEndsAt = 0,
	DuelActive = false,
	DuelParticipants = {},
	DuelWinner = nil,
	DuelLoser = nil,
}

function Match.now()
	return workspace:GetServerTimeNow()
end

function Match.get(player)
	return Match.Participants[player]
end

function Match.isAlive(player)
	local p = Match.Participants[player]
	return p ~= nil and p.Alive
end

function Match.aliveList()
	local list = {}
	for _, p in ipairs(Match.Order) do
		if p.Alive and p.Player.Parent then
			table.insert(list, p)
		end
	end
	return list
end

function Match.aliveCount()
	return #Match.aliveList()
end

function Match.reset()
	Match.Active = false
	Match.Difficulty = nil
	Match.Solo = false
	Match.WordIndex = 0
	Match.Word = nil
	Match.OpenAt = 0
	Match.CloseAt = 0
	Match.Lava = 0
	Match.Participants = {}
	Match.Order = {}
	Match.Answers = {}
	Match.CorrectOrder = {}
	Match.EliminationStep = 0
	Match.RoundEvent = nil
	Match.RoundEventEndsAt = 0
	Match.DuelActive = false
	Match.DuelParticipants = {}
	Match.DuelWinner = nil
	Match.DuelLoser = nil
end

return Match
