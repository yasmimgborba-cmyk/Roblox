local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local WordDatabase = require(ServerStorage.TypeOrDieCore.WordDatabase)

local WordService = {}

local rng = Random.new()
local recent = {}
local recentSet = {}
local usedThisRound = {}
local lastId

function WordService.Init()
	local problems = WordDatabase.validate()
	for _, problem in ipairs(problems) do
		warn("WordDatabase: " .. problem)
	end
end

function WordService.Start() end

function WordService.beginRound()
	usedThisRound = {}
end

local function remember(entry)
	usedThisRound[entry.Id] = true
	lastId = entry.Id
	table.insert(recent, entry.Id)
	recentSet[entry.Id] = (recentSet[entry.Id] or 0) + 1
	while #recent > GameConfig.RecentWordMemory do
		local old = table.remove(recent, 1)
		recentSet[old] -= 1
		if recentSet[old] <= 0 then
			recentSet[old] = nil
		end
	end
end

function WordService.pick(difficulty)
	local list = WordDatabase.ByDifficulty[difficulty] or WordDatabase.ByDifficulty[GameConfig.DefaultDifficulty]
	local fresh, unused = {}, {}
	for _, entry in ipairs(list) do
		if not usedThisRound[entry.Id] and entry.Id ~= lastId then
			table.insert(unused, entry)
			if not recentSet[entry.Id] then
				table.insert(fresh, entry)
			end
		end
	end
	local pool = #fresh > 0 and fresh or (#unused > 0 and unused or list)
	local entry = pool[rng:NextInteger(1, #pool)]
	remember(entry)
	return entry
end

function WordService.isCorrect(entry, answer)
	return WordDatabase.isCorrect(entry, answer)
end

function WordService.addPack(name, difficulty, rows)
	return WordDatabase.addPack(name, difficulty, rows)
end

return WordService
