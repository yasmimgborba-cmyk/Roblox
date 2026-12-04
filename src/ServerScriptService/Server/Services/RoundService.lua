local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DifficultyConfig = require(ReplicatedStorage.Shared.DifficultyConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Match = require(ServerStorage.TypeOrDieCore.Match)

local TowerService = require(script.Parent.TowerService)
local LavaService = require(script.Parent.LavaService)
local VotingService = require(script.Parent.VotingService)
local WordService = require(script.Parent.WordService)
local AnswerService = require(script.Parent.AnswerService)
local PodiumService = require(script.Parent.PodiumService)
local BotService = require(script.Parent.BotService)
local WordDatabase = require(ServerStorage.TypeOrDieCore.WordDatabase)

local RoundService = {}

local RoundState = Remotes.event("RoundState")
local WordStart = Remotes.event("WordStart")
local WordEnd = Remotes.event("WordEnd")
local Announce = Remotes.event("Announce")
local Eliminated = Remotes.event("Eliminated")
local RoundOver = Remotes.event("RoundOver")
local DuelState = Remotes.event("DuelState")
local HardcoreState = Remotes.event("HardcoreState")

local rng = Random.new()
local States = {}

local function optional(name)
	local module = script.Parent:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, result = pcall(require, module)
	return ok and result or nil
end

local function safeCall(moduleName, fnName, ...)
	local module = optional(moduleName)
	if module and module[fnName] then
		local ok, err = pcall(module[fnName], ...)
		if not ok then
			warn(string.format("%s.%s failed: %s", moduleName, fnName, tostring(err)))
		end
	end
end

local function now()
	return Match.now()
end

local function snapshot()
	local participants = {}
	for _, record in ipairs(Match.Order) do
		table.insert(participants, {
			UserId = record.UserId,
			Name = record.Name,
			Alive = record.Alive,
		})
	end
	return {
		State = Match.State,
		EndsAt = Match.StateEndsAt,
		Difficulty = Match.Difficulty,
		Active = Match.Active,
		Solo = Match.Solo,
		WordIndex = Match.WordIndex,
		MaxWords = GameConfig.MaxWordsPerRound,
		Alive = Match.aliveCount(),
		Total = #Match.Order,
		Participants = participants,
		RoundNumber = Match.RoundNumber,
		Event = Match.RoundEvent,
		EventEndsAt = Match.RoundEventEndsAt,
	}
end

function RoundService.snapshot()
	return snapshot()
end

local function setState(name, duration, extra)
	Match.State = name
	Match.StateEndsAt = duration and (now() + duration) or 0
	local payload = snapshot()
	if extra then
		for k, v in pairs(extra) do
			payload[k] = v
		end
	end
	ReplicatedStorage:SetAttribute("RoundState", name)
	ReplicatedStorage:SetAttribute("RoundEndsAt", Match.StateEndsAt)
	ReplicatedStorage:SetAttribute("RoundDifficulty", Match.Difficulty or "")
	ReplicatedStorage:SetAttribute("RoundEvent", Match.RoundEvent or "")
	ReplicatedStorage:SetAttribute("RoundEventEndsAt", Match.RoundEventEndsAt or 0)
	RoundState:FireAllClients(payload)
end

local function waitUntil(deadline, done)
	while now() < deadline do
		if done and done() then
			return true
		end
		task.wait(0.1)
	end
	return false
end

local function isEligible(player)
	if player:GetAttribute("InRound") then
		return false
	end
	if player:GetAttribute("DataReady") ~= true and optional("DataService") then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") ~= nil
end

local function eligiblePlayers()
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if isEligible(player) then
			table.insert(list, player)
		end
	end
	if #list > 0 then
		for _, bot in ipairs(BotService.list()) do
			table.insert(list, bot)
		end
	end
	return list
end

local function realPlayers()
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if isEligible(player) then
			table.insert(list, player)
		end
	end
	return list
end

local function fireClient(remote, player, payload)
	if typeof(player) == "Instance" and player.Parent then
		remote:FireClient(player, payload)
	end
end

local function rewardFor(place, count)
	local small = GameConfig.SmallLobbyBlocks[count]
	local table_ = small or GameConfig.PlacementBlocks
	return table_[place] or GameConfig.OtherCorrectBlocks
end

local function averageTime(record)
	return record.Correct > 0 and record.TotalTime / record.Correct or math.huge
end

local function ranking()
	local list = table.clone(Match.Order)
	table.sort(list, function(a, b)
		if a.Alive ~= b.Alive then
			return a.Alive
		end
		local sa = a.Alive and math.huge or (a.EliminatedStep or 0)
		local sb = b.Alive and math.huge or (b.EliminatedStep or 0)
		if sa ~= sb then
			return sa > sb
		end
		local ha = a.Alive and a.Tower.Height or (a.HeightAtElimination or 0)
		local hb = b.Alive and b.Tower.Height or (b.HeightAtElimination or 0)
		if ha ~= hb then
			return ha > hb
		end
		if a.Correct ~= b.Correct then
			return a.Correct > b.Correct
		end
		local ta, tb = averageTime(a), averageTime(b)
		if ta ~= tb then
			return ta < tb
		end
		return a.UserId < b.UserId
	end)
	return list
end

local function eliminationEffect(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root then
		return
	end
	local attachment = ReplicatedStorage.Assets.Effects.EliminationFire:Clone()
	attachment.Parent = root
	local fire = attachment.Fire
	fire:Emit(45)
	task.wait(0.25)
	if humanoid.Parent then
		humanoid.Health = 0
	end
end

function RoundService.eliminate(record, reason)
	if not record.Alive then
		return
	end
	record.Alive = false
	record.EliminatedStep = Match.EliminationStep
	record.EliminatedWord = Match.WordIndex
	record.HeightAtElimination = record.Tower.Height
	TowerService.setEliminated(record.Tower)
	local player = record.Player
	if player.Parent then
		player:SetAttribute("RoundAlive", false)
	end
	Eliminated:FireAllClients({
		UserId = record.UserId,
		Name = record.Name,
		Reason = reason,
		Remaining = Match.aliveCount(),
		WordIndex = Match.WordIndex,
	})
	if reason ~= "Died" and reason ~= "Left" and player.Parent then
		task.spawn(eliminationEffect, player)
	end
end

function RoundService.damage(player, reason)
	local record = Match.get(player)
	if not record or not record.Alive then return false end
	-- Pets reduce damage: each equipped pet adds a chance to dodge the hit.
	if typeof(player) == "Instance" and player:IsA("Player") then
		local pets = optional("PetService")
		if pets and pets.GetDodgeChance then
			local ok, chance = pcall(pets.GetDodgeChance, player)
			if ok and type(chance) == "number" and rng:NextNumber() < math.clamp(chance, 0, 0.45) then
				Announce:FireClient(player, { Text = "YOUR PET BLOCKED THE DAMAGE!", Kind = "Good" })
				return false
			end
		end
	end
	if record.Shield then
		record.Shield = false
		record.Streak = 0
		if typeof(player) == "Instance" and player:IsA("Player") then
			player:SetAttribute("HardcoreShield", false)
			HardcoreState:FireClient(player, { HP = record.HP, MaxHP = record.MaxHP, Shield = false, ShieldUsed = true, Reason = reason })
			Announce:FireClient(player, { Text = "SHIELD ABSORBED DAMAGE! (" .. tostring(reason or "mistake") .. ")", Kind = "Good" })
		end
		return false
	end
	record.HP = math.max(0, (record.HP or record.MaxHP or 3) - 1)
	if typeof(player) == "Instance" and player:IsA("Player") then
		player:SetAttribute("HardcoreHP", record.HP)
		HardcoreState:FireClient(player, { HP = record.HP, MaxHP = record.MaxHP, Shield = record.Shield == true, Reason = reason })
		Announce:FireClient(player, { Text = "-1 HP — " .. tostring(reason or "mistake"), Kind = "Danger" })
	end
	if record.HP <= 0 then
		local tower = record.Tower
		if tower and tower.Model.Parent then
			TowerService.setHeight(tower, math.max(GameConfig.StartBlocks, tower.Height - GameConfig.HardcoreDropBlocks))
			TowerService.placeCharacter(tower)
		end
		RoundService.eliminate(record, "Hardcore")
		return true
	end
	return false
end

local function lobbyCFrame()
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
	local base = spawn and spawn.Position + Vector3.new(0, 4, 0) or GameConfig.LobbySpawn
	return CFrame.new(base + Vector3.new(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8)))
end

local function sendToLobby(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		character:PivotTo(lobbyCFrame())
	end
end

local function votingArea()
	return workspace:FindFirstChild("VotingArea")
end

local function inVotingArea(position)
	local area = votingArea()
	local arrival = area and area:FindFirstChild("Arrival")
	if not arrival then
		return false
	end
	local offset = position - arrival.Position
	return math.abs(offset.X) < 140 and math.abs(offset.Z) < 180 and offset.Y > -30
end

local function sendToVoting(players)
	local area = votingArea()
	local arrival = area and area:FindFirstChild("Arrival")
	if not arrival then
		return
	end
	local count = #players
	for i, player in ipairs(players) do
		local character = player.Character
		if character and character:FindFirstChild("HumanoidRootPart") then
			local column = (i - 1) % 8
			local row = math.floor((i - 1) / 8)
			local x = (column - (math.min(count, 8) - 1) / 2) * 6
			local spot = arrival.Position + Vector3.new(x, 3, row * 5 - 4)
			character:PivotTo(CFrame.lookAt(spot, spot + Vector3.new(0, 0, -1)))
		end
	end
end

local function returnStrayVoters()
	for _, player in ipairs(Players:GetPlayers()) do
		if not Match.isAlive(player) then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and inVotingArea(root.Position) then
				sendToLobby(player)
			end
		end
	end
	for _, bot in ipairs(BotService.list()) do
		local root = bot.Character and bot.Character:FindFirstChild("HumanoidRootPart")
		if root and inVotingArea(root.Position) then
			sendToLobby(bot)
		end
	end
end

function States.WaitingForPlayers()
	returnStrayVoters()
	setState("WaitingForPlayers", nil, { Need = GameConfig.MinPlayers })
	local soloSince
	while true do
		local count = #realPlayers()
		if count >= GameConfig.MinPlayers then
			return "Intermission"
		end
		if count >= 1 and GameConfig.AllowSoloRounds then
			if not soloSince then
				soloSince = now()
				setState("WaitingForPlayers", GameConfig.SoloWaitTime, { Need = GameConfig.MinPlayers, SoloSoon = true })
			end
			if now() - soloSince >= GameConfig.SoloWaitTime then
				return "Intermission"
			end
		elseif soloSince then
			soloSince = nil
			setState("WaitingForPlayers", nil, { Need = GameConfig.MinPlayers })
		end
		task.wait(0.5)
	end
end

function States.Intermission()
	setState("Intermission", GameConfig.IntermissionTime)
	local emptied = waitUntil(Match.StateEndsAt, function()
		return #eligiblePlayers() == 0
	end)
	if emptied then
		return "WaitingForPlayers"
	end
	return "DifficultyVoting"
end

function States.DifficultyVoting()
	sendToVoting(eligiblePlayers())
	setState("DifficultyVoting", GameConfig.VotingTime)
	VotingService.begin(Match.StateEndsAt)
	waitUntil(Match.StateEndsAt)
	local difficulty, counts = VotingService.finish()
	if #eligiblePlayers() == 0 then
		return "WaitingForPlayers"
	end
	Match.PendingDifficulty = difficulty
	Announce:FireAllClients({
		Text = DifficultyConfig[difficulty].Label .. " MODE SELECTED!",
		Kind = "Mode",
		Difficulty = difficulty,
		Counts = counts,
	})
	task.wait(1.6)
	return "PreparingArena"
end

local EVENT_NAMES = {
	FastRise = "FAST RISING — tower rewards are doubled!",
	ReverseTyping = "REVERSE ROUND — type every answer backwards!",
	BlindCategory = "BLIND CATEGORY — memorize the category quickly!",
	MeteorStorm = "METEOR SHOWER — watch the sky & dodge!",
	WindGust = "WIND GUSTS — hold your position!",
	Blackout = "BLACKOUT — only your platform glows!",
	KeyboardGlitch = "KEYBOARD GLITCH — your input is scrambled!",
	ToxicFlood = "TOXIC FLOOD — 3× rise for 15 seconds!",
	DoubleTrouble = "DOUBLE TROUBLE — type two same-category words!",
	FloorIsLava = "FLOOR IS LAVA — jump for 5 seconds!",
}

local function applyFloorIsLavaVisuals()
	local topBlocks = {}
	for _, record in ipairs(Match.aliveList()) do
		local block = record.Tower and record.Tower.Blocks[record.Tower.Height]
		if block and block.Parent then
			table.insert(topBlocks, { Part = block, Color = block.Color, Material = block.Material })
			block.Color = Color3.fromRGB(255, 65, 35)
			block.Material = Enum.Material.Neon
		end
	end
	task.delay(GameConfig.FloorIsLavaDuration, function()
		for _, saved in ipairs(topBlocks) do
			if saved.Part and saved.Part.Parent then
				saved.Part.Color = saved.Color
				saved.Part.Material = saved.Material
			end
		end
	end)
end

local function triggerRandomEvent(announceNow)
	local events = GameConfig.RoundEvents or {}
	if #events == 0 then
		Match.RoundEvent = nil
		Match.RoundEventEndsAt = 0
		return
	end
	local pool = {}
	for _, ev in ipairs(events) do
		if ev ~= Match.RoundEvent or #events == 1 then
			table.insert(pool, ev)
		end
	end
	Match.RoundEvent = pool[rng:NextInteger(1, #pool)]
	local eventDuration = Match.RoundEvent == "ToxicFlood" and GameConfig.ToxicFloodDuration
		or Match.RoundEvent == "FloorIsLava" and GameConfig.FloorIsLavaDuration
		or Match.RoundEvent == "Blackout" and GameConfig.BlackoutDuration
		or Match.RoundEvent == "KeyboardGlitch" and GameConfig.KeyboardGlitchDuration
		or 0
	Match.RoundEventEndsAt = eventDuration > 0 and (now() + eventDuration) or 0
	ReplicatedStorage:SetAttribute("RoundEvent", Match.RoundEvent or "")
	ReplicatedStorage:SetAttribute("RoundEventEndsAt", Match.RoundEventEndsAt or 0)
	if Match.RoundEvent == "FloorIsLava" then
		applyFloorIsLavaVisuals()
	end
	if announceNow then
		Announce:FireAllClients({
			Text = EVENT_NAMES[Match.RoundEvent] or "RANDOM EVENT!",
			Kind = "Danger",
			Event = Match.RoundEvent,
			EndsAt = Match.RoundEventEndsAt,
		})
	end
end

function States.PreparingArena()
	local players = eligiblePlayers()
	if #players == 0 then
		return "WaitingForPlayers"
	end
	for i = #players, 2, -1 do
		local j = rng:NextInteger(1, i)
		players[i], players[j] = players[j], players[i]
	end
	local difficulty = Match.PendingDifficulty or GameConfig.DefaultDifficulty
	Match.reset()
	Match.Active = true
	Match.RoundNumber += 1
	Match.RoundId = HttpService:GenerateGUID(false)
	Match.Difficulty = difficulty
	Match.Solo = #players < GameConfig.MinPlayersForWin
	WordService.beginRound()
	TowerService.clearAll()
	LavaService.set(0, 0)
	for i, player in ipairs(players) do
		local tower = TowerService.create(player, i, #players)
		local lives = GameConfig.HardcoreLivesByDifficulty[difficulty] or 3
		local record = {
			Player = player,
			UserId = player.UserId,
			Name = player.DisplayName,
			Alive = true,
			Tower = tower,
			Correct = 0,
			TotalTime = 0,
			Fastest = nil,
			FreeHints = GameConfig.FreeHintsPerRound + (player:GetAttribute("PassVIP") == true and 1 or 0),
			Restores = 0,
			ExtraBlocks = 0,
			Streak = 0,
			Shield = false,
			Sabotages = {},
			DuelScore = 0,
			HP = lives,
			MaxHP = lives,
		}
		Match.Participants[player] = record
		table.insert(Match.Order, record)
		player:SetAttribute("InRound", true)
		player:SetAttribute("RoundAlive", true)
		player:SetAttribute("HardcoreHP", lives)
		player:SetAttribute("HardcoreMaxHP", lives)
		player:SetAttribute("HardcoreShield", false)
		if typeof(player) == "Instance" and player:IsA("Player") then
			HardcoreState:FireClient(player, { HP = lives, MaxHP = lives, Shield = false })
		end
		TowerService.placeCharacter(tower)
	end
	triggerRandomEvent(false)
	returnStrayVoters()
	setState("PreparingArena", GameConfig.PrepareTime)
	if Match.RoundEvent then
		Announce:FireAllClients({ Text = EVENT_NAMES[Match.RoundEvent] or "ROUND EVENT!", Kind = "Danger", Event = Match.RoundEvent, EndsAt = Match.RoundEventEndsAt })
	end
	waitUntil(Match.StateEndsAt)
	return "Countdown"
end

function States.Countdown()
	setState("Countdown", GameConfig.CountdownTime)
	waitUntil(Match.StateEndsAt)
	return "WordAnnouncement"
end

function States.WordAnnouncement()
	if Match.aliveCount() == 0 then
		return "RoundFinished"
	end
	Match.WordIndex += 1
	local interval = GameConfig.DynamicEventIntervalWords or 3
	local timedExpired = Match.RoundEventEndsAt and Match.RoundEventEndsAt > 0 and now() >= Match.RoundEventEndsAt
	if Match.WordIndex > 1 and (((Match.WordIndex - 1) % interval == 0) or timedExpired) then
		triggerRandomEvent(true)
	end
	local entry, picked
	local robux = optional("RobuxService")
	if robux and robux.nextWord then
		local ok, item = pcall(robux.nextWord)
		if ok and item and item.Entry then
			picked = item
			entry = item.Entry
		end
	end
	entry = entry or WordService.pick(Match.Difficulty)
	if Match.RoundEvent == "DoubleTrouble" then
		local pool = WordDatabase.ByDifficulty[entry.Difficulty or Match.Difficulty] or {}
		local matches = {}
		for _, candidate in ipairs(pool) do
			if candidate.Id ~= entry.Id and candidate.Category == entry.Category then table.insert(matches, candidate) end
		end
		if #matches > 0 then
			local second = matches[rng:NextInteger(1, #matches)]
			local first = entry
			local combined = table.clone(first)
			combined.Word = first.Word .. " " .. second.Word
			combined.Definition = first.Definition .. "  •  " .. second.Definition
			combined.Speech = first.Speech .. " ... " .. second.Speech
			combined.AudioId = nil
			combined.EstimatedDuration = first.EstimatedDuration + second.EstimatedDuration + 0.3
			combined.Accepted = {
				[WordDatabase.normalize(first.Word .. " " .. second.Word)] = true,
				[WordDatabase.normalize(second.Word .. " " .. first.Word)] = true,
			}
			entry = combined
		end
	end
	Match.Word = entry
	Match.Answers = {}
	Match.CorrectOrder = {}
	Match.AliveAtWordStart = Match.aliveCount()
	local lead = GameConfig.AnnounceLeadTime
	local answerTime = DifficultyConfig.answerTime(Match.Difficulty, entry.Word)
	if picked then
		answerTime = math.max(answerTime, math.min(40, 8 + #entry.Word * 0.5))
	end
	local difficultySettings = DifficultyConfig[Match.Difficulty]
	local startBudget = GameConfig.HardcoreStartSecondsByDifficulty[Match.Difficulty] or 10
	local pressure = math.clamp(Match.Lava / (difficultySettings.LavaCap or 10), 0, 1)
	local dynamicBudget = math.max(GameConfig.HardcoreMinAnswerSeconds, startBudget - (startBudget - GameConfig.HardcoreMinAnswerSeconds) * pressure)
	answerTime = math.min(answerTime, dynamicBudget)
	local gap = GameConfig.VoiceRepeatGap or 0
	local speech = entry.EstimatedDuration + 0.6 + (gap > 0 and entry.EstimatedDuration + gap or 0)
	Match.OpenAt = now() + lead
	Match.CloseAt = Match.OpenAt + speech + answerTime
	setState("WordAnnouncement", lead)
	WordStart:FireAllClients({
		Index = Match.WordIndex,
		MaxWords = GameConfig.MaxWordsPerRound,
		Difficulty = Match.Difficulty,
		Definition = entry.Definition,
		Category = entry.Category,
		RoundEvent = Match.RoundEvent,
		EventEndsAt = Match.RoundEventEndsAt,
		Speech = entry.AudioId == nil and entry.Speech or nil,
		AudioId = entry.AudioId,
		EstimatedDuration = entry.EstimatedDuration,
		Tier = picked and picked.Tier or nil,
		PickedBy = picked and picked.By or nil,
		OpenAt = Match.OpenAt,
		CloseAt = Match.CloseAt,
	})
	BotService.onWord(entry, Match.Difficulty, Match.OpenAt, Match.CloseAt, AnswerService.submit)
	waitUntil(Match.OpenAt)
	return "AcceptingAnswers"
end

function States.AcceptingAnswers()
	setState("AcceptingAnswers", Match.CloseAt - now())
	Match.StateEndsAt = Match.CloseAt
	local early = waitUntil(Match.CloseAt, AnswerService.allAnswered)
	if early then
		Match.CloseAt = now()
	end
	return "RevealingResults"
end

function States.RevealingResults()
	local entry = Match.Word
	local results = {}
	local count = math.max(1, Match.AliveAtWordStart or Match.aliveCount())
	local grows = {}
	for place, player in ipairs(Match.CorrectOrder) do
		local record = Match.get(player)
		local answer = Match.Answers[player]
		if record and answer and record.Alive then
			local lengthOk, wordBlocks = pcall(utf8.len, entry.Word)
			local blocks = math.max(1, lengthOk and wordBlocks or #entry.Word)
			if Match.RoundEvent == "FastRise" then
				blocks *= GameConfig.FastRiseMultiplier
			end
			local pets = optional("PetService")
			if pets and pets.GetBlockBonusChance then
				local ok, chance = pcall(pets.GetBlockBonusChance, player)
				if ok and type(chance) == "number" and rng:NextNumber() < math.clamp(chance, 0, 0.15) then
					blocks += 1
				end
			end
			if pets and pets.GetBonusBlocks and typeof(player) == "Instance" and player:IsA("Player") then
				local ok, extra = pcall(pets.GetBonusBlocks, player)
				if ok and type(extra) == "number" and extra > 0 then
					blocks += math.floor(extra)
				end
			end
			local nextStreak = (record.Streak or 0) + 1
			if nextStreak % GameConfig.StreakEvery == 0 then
				if not record.Shield then
					record.Shield = true
					if typeof(player) == "Instance" and player:IsA("Player") then
						player:SetAttribute("HardcoreShield", true)
						HardcoreState:FireClient(player, { HP = record.HP, MaxHP = record.MaxHP, Shield = true, Reason = "StreakShield" })
					end
					fireClient(Announce, player, { Text = "STREAK x" .. nextStreak .. "! SHIELD ACTIVATED!", Kind = "Good" })
				else
					blocks += GameConfig.StreakBonusBlocks
					fireClient(Announce, player, { Text = "STREAK! +" .. GameConfig.StreakBonusBlocks .. " BONUS BLOCKS!", Kind = "Good" })
				end
			end
			record.Streak = nextStreak
			blocks = math.min(blocks, math.max(0, GameConfig.MaxTowerHeight - record.Tower.Height))
			record.Correct += 1
			record.TotalTime += answer.Time
			record.Fastest = math.min(record.Fastest or math.huge, answer.Time)
			table.insert(results, {
				UserId = record.UserId,
				Name = record.Name,
				Correct = true,
				Time = answer.Time,
				Place = place,
				Blocks = blocks,
				Hints = answer.Hints,
			})
			table.insert(grows, { record.Tower, blocks })
			safeCall("ProgressionService", "OnCorrectAnswer", player, answer.Time, Match.Difficulty)
		end
	end
	for _, record in ipairs(Match.Order) do
		local answer = Match.Answers[record.Player]
		if record.Alive and not (Match.DuelActive and not Match.DuelParticipants[record.Player]) and not (answer and answer.Correct) then
			if not (answer and answer.HadWrong) then RoundService.damage(record.Player, "Timeout") end
			record.Streak = 0
			table.insert(results, {
				UserId = record.UserId,
				Name = record.Name,
				Correct = false,
				Attempts = answer and answer.Attempts or 0,
				Blocks = 0,
			})
		end
	end
	setState("RevealingResults", GameConfig.RevealTime)
	WordEnd:FireAllClients({
		Index = Match.WordIndex,
		Word = entry.Word,
		Definition = entry.Definition,
		Results = results,
	})
	for _, grow in ipairs(grows) do
		task.spawn(TowerService.grow, grow[1], grow[2], 0.14)
	end
	waitUntil(Match.StateEndsAt)
	return "RaisingLava"
end

function States.RaisingLava()
	local rise = DifficultyConfig.lavaRise(Match.Difficulty, Match.WordIndex)
	if Match.Solo then
		rise *= GameConfig.SoloLavaMultiplier
	end
	if Match.RoundEvent == "FastRise" then
		rise *= GameConfig.FastRiseMultiplier
	elseif Match.RoundEvent == "ToxicFlood" and now() < Match.RoundEventEndsAt then
		rise *= GameConfig.ToxicFloodMultiplier
	end
	local level = Match.Lava + rise
	setState("RaisingLava", GameConfig.LavaRiseTime, { LavaFrom = Match.Lava, LavaTo = level })
	LavaService.set(level, GameConfig.LavaRiseTime * 0.85)
	for _, record in ipairs(Match.aliveList()) do
		local margin = record.Tower.Height - level
		if margin > 0 and margin <= 2.5 then
			fireClient(Announce, record.Player, { Text = "GET HIGHER!", Kind = "Danger" })
		else
			fireClient(Announce, record.Player, { Text = "TOXIC WASTE IS RISING!", Kind = "Lava" })
		end
	end
	waitUntil(Match.StateEndsAt)
	for _, record in ipairs(Match.Order) do
		if record.Tower and record.Tower.Model.Parent then
			TowerService.collapse(record.Tower, level)
		end
	end
	return "CheckingSurvivors"
end

local function beginDuelIfReady()
	if Match.DuelActive or Match.DuelWinner then return end
	local candidates = {}
	for _, record in ipairs(Match.aliveList()) do
		if record.Tower and record.Tower.Height >= GameConfig.TopDuelHeight then
			table.insert(candidates, record)
		end
	end
	if #candidates < 2 then return end
	table.sort(candidates, function(a, b)
		if a.Tower.Height == b.Tower.Height then return a.UserId < b.UserId end
		return a.Tower.Height > b.Tower.Height
	end)
	local first, second = candidates[1], candidates[2]
	Match.DuelActive = true
	Match.DuelParticipants = { [first.Player] = true, [second.Player] = true }
	first.DuelScore, second.DuelScore = 0, 0
	local duelArena = workspace:FindFirstChild("Arena") and workspace.Arena:FindFirstChild("DuelArena")	
	for i, record in ipairs({ first, second }) do
		local marker = duelArena and duelArena:FindFirstChild(i == 1 and "SpawnA" or "SpawnB")
		local character = record.Player.Character
		if marker and character then character:PivotTo(CFrame.new(marker.Position + Vector3.new(0, 3.2, 0))) end
	end
	DuelState:FireAllClients({
		Active = true,
		Participants = { { UserId = first.UserId, Name = first.Name }, { UserId = second.UserId, Name = second.Name } },
		Scores = { [first.UserId] = 0, [second.UserId] = 0 },
		Needed = GameConfig.DuelCorrectToWin,
	})
	Announce:FireAllClients({ Text = "SUMMIT DUEL! First to " .. GameConfig.DuelCorrectToWin .. " correct words wins!", Kind = "Danger" })
end

function States.CheckingSurvivors()
	Match.EliminationStep += 1
	local before = Match.aliveCount()
	local doomed = {}
	for _, record in ipairs(Match.aliveList()) do
		if record.Tower.Height <= Match.Lava + 1e-6 then
			table.insert(doomed, record)
		end
	end
	for _, record in ipairs(doomed) do
		RoundService.eliminate(record, "Lava")
	end
	if Match.DuelWinner then
		local winner, loser = Match.DuelWinner, Match.DuelLoser
		if winner and not winner.Alive and loser and loser.Alive then winner, loser = loser, winner end
		if loser and loser.Alive then RoundService.eliminate(loser, "Duel") end
		if winner and winner.Alive then TowerService.placeCharacter(winner.Tower) end
		DuelState:FireAllClients({ Active = false, Winner = winner and { UserId = winner.UserId, Name = winner.Name } or nil, Loser = loser and { UserId = loser.UserId, Name = loser.Name } or nil })
		Match.DuelActive = false
		Match.DuelParticipants = {}
		Match.DuelWinner, Match.DuelLoser = nil, nil
	elseif Match.DuelActive then
		local activeDuelists = 0
		for participant in pairs(Match.DuelParticipants) do
			local record = Match.get(participant)
			if record and record.Alive then activeDuelists += 1 end
		end
		if activeDuelists < 2 then
			for participant in pairs(Match.DuelParticipants) do
				local record = Match.get(participant)
				if record and record.Alive then TowerService.placeCharacter(record.Tower) end
			end
			Match.DuelActive = false
			Match.DuelParticipants = {}
			DuelState:FireAllClients({ Active = false })
		end
	end
	local alive = Match.aliveCount()
	if alive > 1 then beginDuelIfReady() end
	setState("CheckingSurvivors", 0.8)
	if alive == 0 or (not Match.Solo and alive <= 1) or (Match.WordIndex >= GameConfig.MaxWordsPerRound and not Match.DuelActive) then
		task.wait(0.8)
		return "RoundFinished"
	end
	if alive < before and alive <= 3 and alive >= 2 then
		Announce:FireAllClients({ Text = "ONLY " .. alive .. " PLAYERS LEFT!", Kind = "Info" })
	end
	waitUntil(Match.StateEndsAt)
	return "WordAnnouncement"
end

function States.RoundFinished()
	local ranked = ranking()
	local humans = 0
	for _, record in ipairs(Match.Order) do
		if not BotService.isBot(record.Player) then
			humans += 1
		end
	end
	local countsForWin = humans >= GameConfig.MinPlayersForWin
	local winner = ranked[1]
	local rows, top, participants = {}, {}, {}
	for place, record in ipairs(ranked) do
		local height = record.Alive and record.Tower.Height or (record.HeightAtElimination or 0)
		table.insert(rows, {
			UserId = record.UserId,
			Name = record.Name,
			Place = place,
			Height = height,
			Correct = record.Correct,
			Fastest = record.Fastest,
			Average = record.Correct > 0 and record.TotalTime / record.Correct or nil,
			Survived = record.Alive,
		})
		if place <= 3 and not record.Left then
			table.insert(top, { UserId = record.UserId, Name = record.Name })
		end
		if record.Player.Parent and not record.Left and not BotService.isBot(record.Player) then
			table.insert(participants, {
				Player = record.Player,
				Place = place,
				Survived = countsForWin and (record.Alive or place == 1),
				Winner = countsForWin and place == 1,
				Correct = record.Correct,
				Fastest = record.Fastest,
				AvgTime = record.Correct > 0 and record.TotalTime / record.Correct or nil,
				TowerHeight = height,
				Restored = record.Restored == true,
			})
		end
	end
	setState("RoundFinished", GameConfig.WinnerTime, {
		Winner = winner and { UserId = winner.UserId, Name = winner.Name } or nil,
	})
	RoundOver:FireAllClients({
		RoundId = Match.RoundId,
		Difficulty = Match.Difficulty,
		Solo = Match.Solo,
		CountsForWin = countsForWin,
		Winner = winner and { UserId = winner.UserId, Name = winner.Name } or nil,
		Ranking = rows,
		Words = Match.WordIndex,
	})
	safeCall("ProgressionService", "OnRoundFinished", {
		RoundId = Match.RoundId,
		Difficulty = Match.Difficulty,
		Solo = Match.Solo or not countsForWin,
		Participants = participants,
	})
	if #Match.Order >= GameConfig.MinPlayersForWin then
		PodiumService.show(top)
	end
	waitUntil(Match.StateEndsAt)
	return "Results"
end

function States.Results()
	setState("Results", GameConfig.ResultsTime)
	waitUntil(Match.StateEndsAt)
	return "ReturningToLobby"
end

function States.ReturningToLobby()
	setState("ReturningToLobby", GameConfig.ReturnTime)
	for _, record in ipairs(Match.Order) do
		local player = record.Player
		if player.Parent then
			player:SetAttribute("InRound", nil)
			player:SetAttribute("RoundAlive", nil)
			player:SetAttribute("HardcoreHP", nil)
			player:SetAttribute("HardcoreMaxHP", nil)
			player:SetAttribute("HardcoreShield", nil)
			sendToLobby(player)
		end
	end
	Match.Active = false
	waitUntil(Match.StateEndsAt)
	TowerService.clearAll()
	LavaService.set(0, 0)
	Match.reset()
	setState("Idle", 0)
	if #eligiblePlayers() >= GameConfig.MinPlayers then
		return "Intermission"
	end
	return "WaitingForPlayers"
end

local function onCharacterAdded(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	local record = Match.get(player)
	if record and record.Alive and Match.Active then
		task.defer(function()
			if record.Alive and record.Tower.Model.Parent then
				TowerService.placeCharacter(record.Tower)
			end
		end)
	end
	humanoid.Died:Connect(function()
		local current = Match.get(player)
		if current and current.Alive and Match.Active and player.Character == character then
			RoundService.eliminate(current, "Died")
		end
	end)
end

local function inPit(position)
	local offset = position - GameConfig.ArenaOrigin
	return math.abs(offset.X) < GameConfig.ArenaHalfSize and math.abs(offset.Z) < GameConfig.ArenaHalfSize
end

local function guardSpectators()
	for _, player in ipairs(Players:GetPlayers()) do
		if not Match.isAlive(player) then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 and inPit(root.Position) then
				character:PivotTo(lobbyCFrame())
			end
		end
	end
end

local function guard()
	while true do
		task.wait(0.5)
		guardSpectators()
		if Match.Active then
			for _, record in ipairs(Match.aliveList()) do
				local character = record.Player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if Match.DuelActive and Match.DuelParticipants[record.Player] then
					continue
				end
				if root and record.Tower.Model.Parent then
					local top = TowerService.topY(record.Tower)
					local flat = Vector3.new(root.Position.X - record.Tower.Base.X, 0, root.Position.Z - record.Tower.Base.Z)
					if flat.Magnitude > GameConfig.BlockFootprint or root.Position.Y < top - GameConfig.BlockHeight then
						TowerService.placeCharacter(record.Tower)
					end
				end
			end
		end
	end
end

local function roundHazards()
	local lastWindAt = 0
	while true do
		task.wait(0.25)
		if not Match.Active then
			lastWindAt = 0
			continue
		end
		local currentTime = now()
		if Match.RoundEvent == "WindGust" and currentTime - lastWindAt >= (GameConfig.WindGustInterval or 3) then
			lastWindAt = currentTime
			for _, record in ipairs(Match.aliveList()) do
				local root = record.Player.Character and record.Player.Character:FindFirstChild("HumanoidRootPart")
				if root then root.AssemblyLinearVelocity += Vector3.new(rng:NextNumber(-14, 14), 0, rng:NextNumber(-14, 14)) end
			end
		elseif Match.RoundEvent == "MeteorStorm" and Match.State == "AcceptingAnswers" and currentTime >= Match.OpenAt + 2 then
			local meteorInterval = GameConfig.MeteorIntervalSeconds or 4
			local telegraphTime = GameConfig.MeteorTelegraphSeconds or 1.1
			for _, record in ipairs(Match.aliveList()) do
				local answer = Match.Answers[record.Player]
				if (not answer or not answer.Correct) and currentTime - (record.LastMeteorAt or 0) >= meteorInterval then
					record.LastMeteorAt = currentTime
					local root = record.Player.Character and record.Player.Character:FindFirstChild("HumanoidRootPart")
					if root and record.Tower and record.Tower.Model.Parent then
						local towerTopY = TowerService.topY(record.Tower)
						local destination = Vector3.new(
							record.Tower.Base.X + rng:NextNumber(-2.2, 2.2),
							towerTopY + 0.3,
							record.Tower.Base.Z + rng:NextNumber(-2.2, 2.2)
						)
						local targetRing = Instance.new("Part")
						targetRing.Name = "RoundMeteorTarget"
						targetRing.Shape = Enum.PartType.Cylinder
						targetRing.Size = Vector3.new(0.25, 5.2, 5.2)
						targetRing.Material = Enum.Material.Neon
						targetRing.Color = Color3.fromRGB(255, 45, 45)
						targetRing.Transparency = 0.25
						targetRing.Anchored = true
						targetRing.CanCollide = false
						targetRing.CanTouch = false
						targetRing.CFrame = CFrame.new(destination) * CFrame.Angles(0, 0, math.rad(90))
						targetRing.Parent = workspace
						Debris:AddItem(targetRing, telegraphTime + 0.3)

						local meteor = Instance.new("Part")
						meteor.Name = "RoundMeteor"
						meteor.Shape = Enum.PartType.Ball
						meteor.Size = Vector3.new(2.6, 2.6, 2.6)
						meteor.Material = Enum.Material.Neon
						meteor.Color = Color3.fromRGB(255, 105, 30)
						meteor.Anchored = true
						meteor.CanCollide = false
						meteor.CanTouch = false
						meteor.Position = destination + Vector3.new(rng:NextNumber(-4, 4), 28, rng:NextNumber(-4, 4))
						meteor.Parent = workspace
						local tween = TweenService:Create(meteor, TweenInfo.new(telegraphTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = destination + Vector3.new(0, 1.3, 0) })
						Debris:AddItem(meteor, telegraphTime + 0.4)
						tween:Play()
						tween.Completed:Connect(function()
							if record.Alive and root.Parent then
								local dist = (Vector3.new(root.Position.X, destination.Y, root.Position.Z) - destination).Magnitude
								if dist <= 4.5 and math.abs(root.Position.Y - (towerTopY + 3.4)) < 5 then
									root.AssemblyLinearVelocity += Vector3.new(rng:NextNumber(-14, 14), 18, rng:NextNumber(-14, 14))
									RoundService.damage(record.Player, "Meteor impact")
								end
							end
						end)
					end
				end
			end
		end
		if Match.RoundEvent == "FloorIsLava" and currentTime < Match.RoundEventEndsAt then
			for _, record in ipairs(Match.aliveList()) do
				local character = record.Player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local expectedY = TowerService.topY(record.Tower) + 3.4
				if root and humanoid and humanoid.FloorMaterial ~= Enum.Material.Air and math.abs(root.Position.Y - expectedY) < 2 then
					if currentTime - (record.LastFloorDamage or 0) >= GameConfig.FloorDamageCooldown then
						record.LastFloorDamage = currentTime
						RoundService.damage(record.Player, "Burning platform")
					end
				end
			end
		end
	end
end

function RoundService.Init()
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
		if player.Character then
			task.spawn(onCharacterAdded, player, player.Character)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		local record = Match.get(player)
		if record then
			record.Left = true
			if record.Alive then
				RoundService.eliminate(record, "Left")
			end
			TowerService.destroy(record.Tower)
		end
	end)
	Remotes.fn("GetRoundSnapshot").OnServerInvoke = function()
		return snapshot()
	end
end

function RoundService.Start()
	task.spawn(guard)
	task.spawn(roundHazards)
	task.spawn(function()
		local current = "WaitingForPlayers"
		while true do
			local handler = States[current]
			local ok, nextState = pcall(handler)
			if not ok then
				warn("RoundService state " .. current .. " failed: " .. tostring(nextState))
				pcall(TowerService.clearAll)
				for _, record in ipairs(Match.Order) do
					if record.Player.Parent then
						record.Player:SetAttribute("InRound", nil)
						record.Player:SetAttribute("RoundAlive", nil)
						pcall(sendToLobby, record.Player)
					end
				end
				Match.reset()
				task.wait(2)
				nextState = "WaitingForPlayers"
			end
			current = nextState or "WaitingForPlayers"
		end
	end)
end

return RoundService
