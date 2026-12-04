local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Match = require(ServerStorage.TypeOrDieCore.Match)
local WordService = require(script.Parent.WordService)

local AnswerService = {}

local SubmitAnswer = Remotes.event("SubmitAnswer")
local AnswerFeedback = Remotes.event("AnswerFeedback")
local LiveAnswer = Remotes.event("LiveAnswer")
local LongWordFx = Remotes.event("LongWordFx")
local DuelState = Remotes.event("DuelState")

local buckets = {}

local function allow(player)
	local now = os.clock()
	local bucket = buckets[player]
	if not bucket or now - bucket.Start > GameConfig.SubmitBurstWindow then
		bucket = { Start = now, Count = 0 }
		buckets[player] = bucket
	end
	bucket.Count += 1
	return bucket.Count <= GameConfig.SubmitBurstLimit
end

function AnswerService.entry(player)
	local answer = Match.Answers[player]
	if not answer then
		answer = { Attempts = 0, Correct = false, LockedUntil = 0, Hints = 0 }
		Match.Answers[player] = answer
	end
	return answer
end

local function feedback(player, payload)
	if typeof(player) ~= "Instance" then
		return
	end
	payload.Index = Match.WordIndex
	AnswerFeedback:FireClient(player, payload)
end

local function isDuelPlayer(player)
	return not Match.DuelActive or Match.DuelParticipants[player] == true
end

local function wordLength(text)
	local ok, length = pcall(utf8.len, text)
	return ok and length or #text
end

function AnswerService.submit(player, text)
	local receivedAt = Match.now()
	if not allow(player) then
		return
	end
	if type(text) ~= "string" or #text == 0 or #text > GameConfig.MaxAnswerLength * 4 then
		return
	end
	text = string.sub(text, 1, GameConfig.MaxAnswerLength)
	if string.find(text, "[%c]") then
		text = string.gsub(text, "[%c]", "")
	end
	if string.match(text, "^%s*$") then
		return
	end
	local record = Match.get(player)
	if not record or not record.Alive or not Match.Word then
		return feedback(player, { Status = "NotPlaying" })
	end
	if not isDuelPlayer(player) or Match.DuelWinner then
		return feedback(player, { Status = "DuelLocked" })
	end
	local open = Match.State == "AcceptingAnswers" or Match.State == "WordAnnouncement"
	if not open or receivedAt < Match.OpenAt or receivedAt > Match.CloseAt then
		return feedback(player, { Status = "Closed" })
	end
	local answer = AnswerService.entry(player)
	if answer.Correct then
		return feedback(player, { Status = "Already", Place = answer.Place, Time = answer.Time })
	end
	if receivedAt < answer.LockedUntil then
		return feedback(player, { Status = "Cooldown", Wait = answer.LockedUntil - receivedAt })
	end
	if answer.Attempts >= GameConfig.MaxAttemptsPerWord then
		return feedback(player, { Status = "NoAttempts" })
	end
	answer.Attempts += 1
	local correct
	if Match.RoundEvent == "ReverseTyping" then
		local reversed = {}
		for _, codepoint in utf8.codes(text) do
			table.insert(reversed, 1, utf8.char(codepoint))
		end
		correct = WordService.isCorrect(Match.Word, table.concat(reversed))
	else
		correct = WordService.isCorrect(Match.Word, text)
	end
	if correct then
		answer.Correct = true
		answer.Time = receivedAt - Match.OpenAt
		table.insert(Match.CorrectOrder, player)
		answer.Place = #Match.CorrectOrder
		if Match.DuelActive then
			record.DuelScore = (record.DuelScore or 0) + 1
			if not Match.DuelWinner and record.DuelScore >= GameConfig.DuelCorrectToWin then
				Match.DuelWinner = record
				for participant in pairs(Match.DuelParticipants) do
					if participant ~= player then Match.DuelLoser = Match.get(participant) end
				end
			end
			DuelState:FireAllClients({ Active = true, UserId = record.UserId, Name = record.Name, Score = record.DuelScore, Needed = GameConfig.DuelCorrectToWin, Winner = Match.DuelWinner and Match.DuelWinner.UserId or nil })
		end
		local length = wordLength(Match.Word.Word)
		if length > GameConfig.LongWordThreshold then
			LongWordFx:FireAllClients({ UserId = player.UserId, Name = player.DisplayName, Word = Match.Word.Word })
		end
		feedback(player, { Status = "Correct", Place = answer.Place, Time = answer.Time, DuelScore = record.DuelScore })
		LiveAnswer:FireAllClients({
			UserId = player.UserId,
			Name = player.DisplayName,
			Place = answer.Place,
			Time = answer.Time,
			Index = Match.WordIndex,
		})
	else
		record.Streak = 0
		answer.HadWrong = true
		local roundService = require(script.Parent.RoundService)
		roundService.damage(player, "Wrong answer")
		answer.LockedUntil = receivedAt + GameConfig.WrongCooldown
		feedback(player, {
			Status = "Wrong",
			AttemptsLeft = GameConfig.MaxAttemptsPerWord - answer.Attempts,
			Wait = GameConfig.WrongCooldown,
		})
	end
end

function AnswerService.allAnswered()
	if Match.DuelActive then
		if Match.DuelWinner then return true end
		for player in pairs(Match.DuelParticipants) do
			local record = Match.get(player)
			local answer = Match.Answers[player]
			if record and record.Alive and (not answer or not answer.Correct) then return false end
		end
		return true
	end
	local alive = Match.aliveList()
	if #alive == 0 then
		return true
	end
	for _, record in ipairs(alive) do
		local answer = Match.Answers[record.Player]
		if (not Match.DuelActive or Match.DuelParticipants[record.Player]) and (not answer or not answer.Correct) then
			return false
		end
	end
	return true
end

function AnswerService.Init()
	SubmitAnswer.OnServerEvent:Connect(AnswerService.submit)
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

function AnswerService.Start() end

return AnswerService
