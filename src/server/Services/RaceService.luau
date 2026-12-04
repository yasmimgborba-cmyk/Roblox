-- Ciclo da corrida: Lobby -> Setup -> Countdown -> Racing -> Results.
-- Tudo que decide resultado (checkpoints, voltas, posições, recompensas) é do servidor.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local KartConfig = require(ReplicatedStorage.Shared.Config.KartConfig)
local AIConfig = require(ReplicatedStorage.Shared.Config.AIConfig)
local Track = require(ReplicatedStorage.Shared.Modules.TrackDefinition)
local RaceTypes = require(ReplicatedStorage.Shared.Modules.RaceTypes)

local State = RaceTypes.State
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RaceStateRemote = Remotes:WaitForChild("RaceState") :: RemoteEvent
local KartEvent = Remotes:WaitForChild("KartEvent") :: RemoteEvent
local PlayerAction = Remotes:WaitForChild("PlayerAction") :: RemoteEvent

local RaceService = {}
RaceService.State = State.Lobby
RaceService.Racers = {} :: { any }
RaceService.Standings = {} :: { any }
RaceService.StartTime = 0

local Ctx
local lastBroadcast = { State.Lobby, { Status = "Waiting" } }
local raceClockStart = 0
local firstFinishAt: number? = nil
local allHumansDoneAt: number? = nil
local finishCount = 0
local nextRacerId = 0

local function broadcast(stateName: string, payload)
	RaceService.State = stateName
	lastBroadcast = { stateName, payload }
	RaceStateRemote:FireAllClients(stateName, payload)
end

local function shuffle(t)
	for i = #t, 2, -1 do
		local j = math.random(1, i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

local function newRacer(name: string, isAI: boolean, player: Player?)
	nextRacerId += 1
	return {
		Id = nextRacerId,
		Name = name,
		IsAI = isAI,
		Player = player,
		Kart = nil,
		Lap = 1,
		CpPassed = 1,
		NextCp = 2,
		LastCp = 1,
		Progress = 1,
		Finished = false,
		FinishTime = nil,
		FinishPlace = nil,
		Place = 1,
		Item = nil,
		ItemAt = 0,
		ShieldUntil = 0,
		ImmuneUntil = 0,
		ItemsUsed = 0,
	}
end

local function chooseDifficulty(players: { Player }): string
	local minRaces = math.huge
	local sum, count = 0, 0
	for _, p in players do
		local data = Ctx.Data.Get(p)
		if data then
			minRaces = math.min(minRaces, data.Races)
			if data.Races > 0 then
				sum += data.AvgPlace
				count += 1
			end
		end
	end
	if minRaces < 3 then
		return "Beginner" -- jogador aprendendo: IA menos agressiva
	end
	local avg = count > 0 and sum / count or 4
	if avg <= 2.5 and minRaces >= 5 then
		return "Advanced"
	end
	return "Intermediate"
end

---------------------------------------------------------------------------
-- API usada por outros serviços
---------------------------------------------------------------------------
function RaceService.IsRacing(): boolean
	return RaceService.State == State.Racing
end

function RaceService.GetRacers()
	return RaceService.Racers
end

function RaceService.GetRacerByPlayer(player: Player)
	for _, r in RaceService.Racers do
		if r.Player == player then
			return r
		end
	end
	return nil
end

function RaceService.GetRacerAtPlace(place: number)
	return RaceService.Standings[place]
end

function RaceService.Respawn(r)
	local kart = r.Kart
	if not kart or not kart.Parent then
		return
	end
	local cp = Track.Checkpoints[r.LastCp] or Track.Checkpoints[1]
	local pos = cp.Position + cp.Right * ((r.Id % 3) - 1) * 8 + Vector3.new(0, 3, 0)
	local cf = CFrame.lookAt(pos, pos + cp.Flat)
	r.IgnoreMoveUntil = os.clock() + 1.5
	r.LastPos = nil
	if r.IsAI then
		Ctx.Karts.Teleport(kart, cf)
		r.Physics:ResetFromCFrame()
	else
		Ctx.Karts.SetOwner(kart, nil)
		Ctx.Karts.Teleport(kart, cf)
		if r.Player and r.Player.Parent then
			KartEvent:FireClient(r.Player, "Respawned")
		end
		task.delay(0.4, function()
			if kart.Parent and r.Player and r.Player.Parent then
				Ctx.Karts.SetOwner(kart, r.Player)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Progresso
---------------------------------------------------------------------------
local function finishRacer(r)
	r.Finished = true
	finishCount += 1
	r.FinishPlace = finishCount
	r.FinishTime = workspace:GetServerTimeNow() - RaceService.StartTime
	if not firstFinishAt then
		firstFinishAt = os.clock()
	end
	if r.Player then
		KartEvent:FireClient(r.Player, "Finished", { Place = finishCount, Time = r.FinishTime })
	end
end

local function passCheckpoint(r)
	local cps = Track.Checkpoints
	local passed = r.NextCp
	r.LastCp = passed
	if passed == 1 then
		r.Lap += 1
		r.CpPassed = 1
		if r.Lap > GameConfig.Laps then
			finishRacer(r)
		elseif r.Player then
			KartEvent:FireClient(r.Player, "Lap", r.Lap)
		end
	else
		r.CpPassed = passed
	end
	r.NextCp = passed % #cps + 1
end

local function ensureSeated(r)
	local kart = r.Kart
	local seat = kart and kart:FindFirstChild("DriverSeat") :: Seat
	if not seat or seat.Occupant then
		return
	end
	local now = os.clock()
	if now < (r.NextSeatTry or 0) then
		return
	end
	r.NextSeatTry = now + 1
	if r.Player and Ctx.Karts.SeatPlayer(kart, r.Player) then
		task.delay(0.2, function()
			if kart.Parent and r.Player.Parent then
				Ctx.Karts.SetOwner(kart, r.Player)
			end
		end)
	end
end

local function updateRacer(r, dt: number)
	local chassis = r.Kart and r.Kart.PrimaryPart
	if not chassis then
		return
	end
	local pos = chassis.Position
	if pos.Y < GameConfig.FallY then
		RaceService.Respawn(r)
		return
	end
	if not r.IsAI then
		if Ctx.AntiExploit.CheckMovement(r, dt) then
			RaceService.Respawn(r)
			return
		end
		ensureSeated(r)
	end
	if r.Finished then
		return
	end

	local cps = Track.Checkpoints
	local cp = cps[r.NextCp]
	local rel = pos - cp.Position
	local along = rel:Dot(cp.Flat)
	local lateral = math.abs(rel:Dot(cp.Right))
	if along > 0 and along < 70 and lateral < Track.Width * 0.8 and math.abs(rel.Y) < 30 then
		passCheckpoint(r)
		if r.Finished then
			r.Progress = GameConfig.Laps * #cps + 100 - r.FinishPlace
			return
		end
	end

	local nextCp = cps[r.NextCp]
	local prevCp = cps[r.LastCp]
	local seg = math.max((nextCp.Position - prevCp.Position).Magnitude, 1)
	local frac = 1 - math.clamp((pos - nextCp.Position).Magnitude / seg, 0, 1)
	r.Progress = (r.Lap - 1) * #cps + r.CpPassed + frac
end

local function computeStandings()
	local list = table.clone(RaceService.Racers)
	table.sort(list, function(a, b)
		if a.Finished and b.Finished then
			return a.FinishPlace < b.FinishPlace
		elseif a.Finished ~= b.Finished then
			return a.Finished
		end
		return a.Progress > b.Progress
	end)
	for i, r in list do
		r.Place = i
	end
	RaceService.Standings = list
end

local function standingsPayload()
	local out = {}
	for i, r in RaceService.Standings do
		out[i] = {
			Place = i,
			Name = r.Name,
			IsAI = r.IsAI,
			UserId = r.Player and r.Player.UserId or 0,
			Kart = r.Kart,
			Lap = math.min(r.Lap, GameConfig.Laps),
			Finished = r.Finished,
		}
	end
	return out
end

local function shouldEnd(): boolean
	local humans, humansDone, allDone = 0, 0, true
	for _, r in RaceService.Racers do
		if not r.IsAI then
			humans += 1
			if r.Finished then
				humansDone += 1
			end
		end
		if not r.Finished then
			allDone = false
		end
	end
	if humans == 0 or allDone then
		return true
	end
	local now = os.clock()
	if humansDone == humans then
		allHumansDoneAt = allHumansDoneAt or now
		if now - allHumansDoneAt > GameConfig.HumanFinishGrace then
			return true
		end
	end
	if firstFinishAt and now - firstFinishAt > GameConfig.FinishTimeout then
		return true
	end
	return now - raceClockStart > GameConfig.MaxRaceTime
end

---------------------------------------------------------------------------
-- Fases
---------------------------------------------------------------------------
local function runLobby()
	while #Players:GetPlayers() < GameConfig.MinPlayersToStart do
		broadcast(State.Lobby, { Status = "Waiting" })
		task.wait(1)
	end
	for t = GameConfig.IntermissionTime, 1, -1 do
		broadcast(State.Lobby, { Status = "Starting", TimeLeft = t })
		task.wait(1)
	end
end

local function setupRace(): boolean
	local players = shuffle(Players:GetPlayers())
	if #players == 0 then
		return false
	end
	while #players > GameConfig.RacersPerRace do
		table.remove(players)
	end
	broadcast(State.Setup, {})

	RaceService.Racers = {}
	finishCount = 0
	firstFinishAt = nil
	allHumansDoneAt = nil

	local grid = Track.GetGridCFrames(GameConfig.RacersPerRace)
	local difficulty = chooseDifficulty(players)
	local total = GameConfig.RacersPerRace

	-- Jogadores largam do fundo do grid; IA preenche as vagas da frente
	for i, player in players do
		local slot = total - i + 1
		local r = newRacer(player.DisplayName, false, player)
		r.ClassId = Ctx.Data.GetSelectedKart(player)
		r.Kart = Ctx.Karts.BuildKart(r.ClassId, grid[slot], { Name = player.DisplayName, IsAI = false })
		table.insert(RaceService.Racers, r)
		if not player.Character then
			player:LoadCharacter()
		end
		Ctx.Karts.SeatPlayer(r.Kart, player)
	end

	local drivers = shuffle(table.clone(AIConfig.Drivers))
	local aiClasses = { "Crispy", "Sizzle" }
	for slot = 1, total - #players do
		local driver = drivers[(slot - 1) % #drivers + 1]
		local r = newRacer(driver.Name, true, nil)
		r.ClassId = aiClasses[slot % 2 + 1]
		local stats = KartConfig.Classes[r.ClassId]
		r.Kart = Ctx.Karts.BuildKart(r.ClassId, grid[slot], {
			Name = driver.Name,
			IsAI = true,
			Color = driver.Color,
			DriverColor = driver.Color,
		})
		Ctx.AI.AddRacer(r, driver, difficulty, stats)
		table.insert(RaceService.Racers, r)
	end

	for _, r in RaceService.Racers do
		if r.Player then
			KartEvent:FireClient(r.Player, "Assigned", r.Kart, r.ClassId)
		end
	end
	computeStandings()
	return true
end

local function runCountdown()
	task.wait(1.5) -- tempo para o assento/câmera replicarem
	for n = GameConfig.CountdownTime, 1, -1 do
		broadcast(State.Countdown, { Count = n, Standings = standingsPayload() })
		task.wait(1)
	end
	RaceService.StartTime = workspace:GetServerTimeNow()
	raceClockStart = os.clock()
	for _, r in RaceService.Racers do
		Ctx.Karts.SetAnchored(r.Kart, false)
		if r.Player then
			Ctx.Karts.SetOwner(r.Kart, r.Player)
		else
			Ctx.Karts.SetOwner(r.Kart, nil)
		end
	end
	broadcast(State.Racing, { StartTime = RaceService.StartTime, Laps = GameConfig.Laps })
end

local function runRacing()
	local last = os.clock()
	while true do
		task.wait(GameConfig.TickRate)
		local now = os.clock()
		local dt = now - last
		last = now
		for _, r in RaceService.Racers do
			updateRacer(r, dt)
		end
		computeStandings()
		RaceStateRemote:FireAllClients("Standings", standingsPayload())
		if shouldEnd() then
			break
		end
	end
end

local function runResults()
	computeStandings()
	local results = {}
	for i, r in RaceService.Standings do
		local coins = 0
		if r.Player and r.Player.Parent then
			coins = GameConfig.Rewards[i] or 0
			if r.Finished then
				coins += GameConfig.FinishBonus
			end
			Ctx.Data.RecordRace(r.Player, i, coins)
		end
		results[i] = {
			Place = i,
			Name = r.Name,
			IsAI = r.IsAI,
			UserId = r.Player and r.Player.UserId or 0,
			Finished = r.Finished,
			Time = r.FinishTime,
			Coins = coins,
		}
	end
	broadcast(State.Results, { Results = results })
	task.wait(GameConfig.ResultsTime)
end

local function cleanup()
	Ctx.Items.Clear()
	Ctx.AI.Clear()
	for _, r in RaceService.Racers do
		if r.Kart then
			r.Kart:Destroy()
		end
	end
	RaceService.Racers = {}
	RaceService.Standings = {}
	for _, p in Players:GetPlayers() do
		task.spawn(function()
			p:LoadCharacter()
		end)
	end
end

function RaceService.Init(ctx)
	Ctx = ctx

	Players.PlayerAdded:Connect(function(player)
		task.wait(2)
		if player.Parent then
			RaceStateRemote:FireClient(player, lastBroadcast[1], lastBroadcast[2])
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		Ctx.AntiExploit.ForgetPlayer(player)
		for i, r in RaceService.Racers do
			if r.Player == player then
				if r.Kart then
					r.Kart:Destroy()
				end
				table.remove(RaceService.Racers, i)
				break
			end
		end
	end)

	PlayerAction.OnServerEvent:Connect(function(player, action, arg)
		if not Ctx.AntiExploit.RateLimit(player, "PlayerAction", 0.3) then
			return
		end
		if action == "SelectKart" and type(arg) == "string" then
			Ctx.Data.SelectKart(player, arg)
		end
	end)
end

function RaceService.Start()
	task.spawn(function()
		while true do
			local ok, err = pcall(function()
				runLobby()
				if setupRace() then
					runCountdown()
					runRacing()
					runResults()
				end
			end)
			if not ok then
				warn("[RaceService] Erro no ciclo da corrida: " .. tostring(err))
			end
			pcall(cleanup)
			task.wait(1)
		end
	end)
end

return RaceService
