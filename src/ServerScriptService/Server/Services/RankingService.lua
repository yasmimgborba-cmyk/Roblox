local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local LocalizationService = game:GetService("LocalizationService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Data = require(script.Parent.DataService)

local RankingService = {}

local BOARDS = {
	AllTimeWins = { Store = "SR_AllWins_v1", Weekly = false },
	WeeklyWins = { Store = "SR_WeekWins_", Weekly = true },
	WeeklyAnswers = { Store = "SR_WeekAnswers_", Weekly = true },
}

local SHOW = 50
local FETCH = 100

local countries = {}
local written = {}
local cache = {}
local names = {}
local lastCall = {}

local function week()
	return math.floor((os.time() - 345600) / 604800)
end

local function weekLeft()
	return math.max(0, (week() + 1) * 604800 + 345600 - os.time())
end

local function storeName(kind, country)
	local b = BOARDS[kind]
	local name = b.Weekly and (b.Store .. week()) or b.Store
	if country then
		name ..= "_" .. country
	end
	return name
end

local function getStore(name)
	local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, name)
	return ok and store or nil
end

local function countryOf(player)
	if countries[player] == nil then
		local ok, code = pcall(LocalizationService.GetCountryRegionForPlayerAsync, LocalizationService, player)
		countries[player] = ok and type(code) == "string" and code ~= "" and string.upper(code) or false
	end
	return countries[player] or nil
end

local function valueFor(d, kind)
	if kind == "AllTimeWins" then
		return d.Wins or 0
	end
	local w = d.Weekly or {}
	if w.Period ~= week() then
		return 0
	end
	return kind == "WeeklyWins" and (w.Wins or 0) or (w.Answers or 0)
end

local function nameOf(userId)
	if names[userId] then
		return names[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.DisplayName
		return names[userId]
	end
	local ok, result = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	names[userId] = ok and result or "Player"
	return names[userId]
end

local function fetch(kind, country)
	local key = kind .. "|" .. (country or "World")
	local c = cache[key]
	if c and os.clock() - c.At < 60 then
		return c.Rows, c.Live
	end
	local rows = {}
	local live = false
	local store = getStore(storeName(kind, country))
	local ok, page = false, nil
	if store then
		ok, page = pcall(function()
			return store:GetSortedAsync(false, FETCH):GetCurrentPage()
		end)
	end
	if ok and page then
		for _, item in ipairs(page) do
			local id = tonumber(item.key)
			if id then
				table.insert(rows, { UserId = id, Score = item.value })
			end
		end
	else
		live = true
		for _, player in ipairs(Players:GetPlayers()) do
			local d = Data.Get(player)
			if d and (not country or countryOf(player) == country) then
				table.insert(rows, { UserId = player.UserId, Score = valueFor(d, kind) })
			end
		 end
		table.sort(rows, function(a, b)
			return a.Score > b.Score
		end)
	end
	local pending = 0
	for i = 1, math.min(SHOW, #rows) do
		local row = rows[i]
		if names[row.UserId] then
			row.Name = names[row.UserId]
		else
			pending += 1
			task.spawn(function()
				row.Name = nameOf(row.UserId)
				pending -= 1
			end)
		end
	end
	local deadline = os.clock() + 5
	while pending > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
	cache[key] = { At = live and os.clock() - 50 or os.clock(), Rows = rows, Live = live }
	return rows, live
end

local function request(player, kind, scope)
	if not BOARDS[kind] then
		kind = "WeeklyWins"
	end
	local d = Data.Get(player)
	local country = countryOf(player)
	local useCountry = scope == "Country" and country or nil
	local rows, live = fetch(kind, useCountry)
	local out = {}
	local myRank
	for i, row in ipairs(rows) do
		if row.UserId == player.UserId then
			myRank = i
		end
		if i <= SHOW then
			table.insert(out, { Rank = i, UserId = row.UserId, Name = row.Name or names[row.UserId] or "Player", Score = row.Score })
		end
	end
	return {
		ok = true,
		Board = kind,
		Scope = useCountry and "Country" or "World",
		Country = country,
		Rows = out,
		Live = live,
		Me = { Rank = myRank, Name = player.DisplayName, UserId = player.UserId, Score = d and valueFor(d, kind) or 0 },
		WeekLeft = weekLeft(),
	}
end

local function flush()
	for _, player in ipairs(Players:GetPlayers()) do
		local d = Data.Get(player)
		local country = d and countryOf(player)
		if d and country and Data.Ready[player] ~= "Volatile" then
			written[player] = written[player] or {}
			for kind in pairs(BOARDS) do
				local value = valueFor(d, kind)
				local tag = kind .. week()
				if value > 0 and written[player][tag] ~= value then
					local store = getStore(storeName(kind, country))
					if store and DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync) > 5 then
						local ok = pcall(function()
							store:UpdateAsync(tostring(player.UserId), function(old)
								return math.max(old or 0, value)
							end)
						end)
						if ok then
							written[player][tag] = value
						end
					end
				end
			end
		end
	end
end

function RankingService.Init()
	Remotes.fn("RankingAction").OnServerInvoke = function(player, kind, scope)
		local now = os.clock()
		if lastCall[player] and now - lastCall[player] < 0.4 then
			return { ok = false, reason = "Slow down!" }
		end
		lastCall[player] = now
		local ok, result = pcall(request, player, kind, scope)
		if not ok then
			warn("RankingService: " .. tostring(result))
			return { ok = false, reason = "Rankings are unavailable right now." }
		end
		return result
	end
	Players.PlayerAdded:Connect(function(player)
		task.spawn(countryOf, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		countries[player] = nil
		written[player] = nil
		lastCall[player] = nil
	end)
end

function RankingService.Start()
	task.spawn(function()
		while not Data.Closing do
			task.wait(75)
			pcall(flush)
		end
	end)
end

return RankingService
