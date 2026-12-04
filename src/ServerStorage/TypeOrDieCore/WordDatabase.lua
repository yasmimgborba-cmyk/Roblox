local WordLists = require(script.Parent.WordLists)

local WordDatabase = {
	ByDifficulty = {},
	ById = {},
	Packs = {},
}

local function normalize(text)
	return string.lower((string.gsub(text, "^%s*(.-)%s*$", "%1")))
end

WordDatabase.normalize = normalize

local function capitalize(word)
	return string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
end

local function addEntry(difficulty, row, index, prefix)
	local word = row[1]
	local entry = {
		Id = string.format("%s_%03d", prefix, index),
		Word = capitalize(word),
		Difficulty = difficulty,
		Definition = row[2],
		Category = row[3] or "Words",
		Variants = row[4] or {},
		Speech = row[5] or capitalize(word),
		Example = row[6],
		AudioId = row[7],
		EstimatedDuration = 0.9 + #word * 0.06,
	}
	local accepted = { [normalize(word)] = true }
	for _, v in ipairs(entry.Variants) do
		accepted[normalize(v)] = true
	end
	entry.Accepted = accepted
	WordDatabase.ById[entry.Id] = entry
	table.insert(WordDatabase.ByDifficulty[difficulty], entry)
	return entry
end

function WordDatabase.addPack(packName, difficulty, rows)
	WordDatabase.ByDifficulty[difficulty] = WordDatabase.ByDifficulty[difficulty] or {}
	local list = {}
	local prefix = string.lower(packName) .. "_" .. string.lower(difficulty)
	for i, row in ipairs(rows) do
		table.insert(list, addEntry(difficulty, row, i, prefix))
	end
	WordDatabase.Packs[packName] = list
	return list
end

for _, difficulty in ipairs({ "Easy", "Medium", "Hard" }) do
	WordDatabase.ByDifficulty[difficulty] = {}
	for i, row in ipairs(WordLists[difficulty]) do
		addEntry(difficulty, row, i, string.lower(difficulty))
	end
end

local trollModule = script.Parent:FindFirstChild("TrollWords")
if trollModule then
	local trollWords = require(trollModule)
	for _, tier in ipairs({ "Insane", "Nightmare", "Impossible" }) do
		if trollWords[tier] then
			WordDatabase.addPack("Troll" .. tier, tier, trollWords[tier])
		end
	end
end

function WordDatabase.isCorrect(entry, answer)
	if type(answer) ~= "string" then
		return false
	end
	return entry.Accepted[normalize(answer)] == true
end

function WordDatabase.validate()
	local problems = {}
	local seen = {}
	for difficulty, list in pairs(WordDatabase.ByDifficulty) do
		for _, e in ipairs(list) do
			local key = normalize(e.Word)
			if seen[key] then
				table.insert(problems, "duplicate " .. e.Word .. " in " .. difficulty .. " and " .. seen[key])
			end
			seen[key] = difficulty
			if not string.match(key, "^[a-z]+$") then
				table.insert(problems, "bad characters " .. e.Word)
			end
			if #e.Definition < 4 then
				table.insert(problems, "missing definition " .. e.Word)
			end
			local def = string.lower(e.Definition)
			local stemLength = math.max(4, math.ceil(#key * 0.7))
			local stem = string.sub(key, 1, math.min(#key, stemLength))
			for accepted in pairs(e.Accepted) do
				if string.find(def, accepted, 1, true) then
					table.insert(problems, "definition reveals " .. e.Word)
				end
			end
			if #key >= 5 and string.find(def, stem, 1, true) then
				table.insert(problems, "definition contains stem of " .. e.Word)
			end
		end
	end
	return problems
end

return WordDatabase
