local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Products = require(ReplicatedStorage.Shared.ProductConfig)
local Match = require(ServerStorage.TypeOrDieCore.Match)
local WordDatabase = require(ServerStorage.TypeOrDieCore.WordDatabase)
local TowerService = require(script.Parent.TowerService)
local Data = require(script.Parent.DataService)

local RobuxService = {}

local TIERS = { "Easy", "Medium", "Hard", "Insane", "Nightmare", "Impossible" }
local TIER_KEY = {}
for key, def in pairs(Products) do
	if def.Troll then
		TIER_KEY[def.Troll] = key
	end
end

local BLOCKED = {
	RoundFinished = true,
	Results = true,
	ReturningToLobby = true,
	PreparingArena = true,
}

local Announce = Remotes.event("Announce")
local StoreNotice = Remotes.event("StoreNotice")
local StoreAction = Remotes.fn("StoreAction")

local rng = Random.new()
local offers = {}
local queue = {}
local lastCall = {}
local nuked = {}

local function price(key)
	local ok, shop = pcall(require, script.Parent.ShopService)
	local info = ok and shop.Prices and shop.Prices[key]
	return info and info.PriceInRobux or Products[key].Price
end

local function tokens(d)
	d.PowerTokens = type(d.PowerTokens) == "table" and d.PowerTokens or {}
	return d.PowerTokens
end

local function syncTokens(player, d)
	local t = tokens(d)
	player:SetAttribute("NukeTokens", t.Nuke or 0)
	player:SetAttribute("Blocks10Tokens", t.Blocks10 or 0)
end

local function playing(player)
	local record = Match.get(player)
	if Match.Active and record and record.Alive and record.Tower and not BLOCKED[Match.State] then
		return true, record
	end
	return false
end

local function boom(tower)
	local ok, y = pcall(TowerService.topY, tower)
	local pivot = tower.Model:GetPivot().Position
	local e = Instance.new("Explosion")
	e.BlastPressure = 0
	e.DestroyJointRadiusPercent = 0
	e.BlastRadius = 6
	e.ExplosionType = Enum.ExplosionType.NoCraters
	e.Position = Vector3.new(pivot.X, ok and y or pivot.Y, pivot.Z)
	e.Parent = workspace
end

local function applyBlocks(player)
	local ok, record = playing(player)
	if not ok then
		return false
	end
	task.spawn(TowerService.grow, record.Tower, GameConfig.BuyBlocksAmount, 0.08)
	Announce:FireAllClients({ Text = player.DisplayName .. " bought +" .. GameConfig.BuyBlocksAmount .. " BLOCKS!", Kind = "Good" })
	return true
end

local function nukeCheck(player)
	local ok, record = playing(player)
	if not ok then
		return false, "Only players still in the round can nuke."
	end
	if nuked[player] == Match.RoundId then
		return false, "Only one nuke per round!"
	end
	for _, r in ipairs(Match.aliveList()) do
		if r ~= record then
			return true, record
		end
	end
	return false, "There is nobody else to nuke."
end

local function applyNuke(player)
	local ok, record = nukeCheck(player)
	if not ok then
		return false
	end
	nuked[player] = Match.RoundId
	local floor = math.ceil(Match.Lava) + 1
	for _, r in ipairs(Match.aliveList()) do
		local tower = r.Tower
		if r ~= record and tower and tower.Model and tower.Model.Parent then
			local target = math.max(tower.Height - GameConfig.NukeBlocks, floor)
			if target < tower.Height then
				boom(tower)
				TowerService.setHeight(tower, target)
			end
		end
	end
	Announce:FireAllClients({ Text = "NUKE! " .. player.DisplayName .. " blew up " .. GameConfig.NukeBlocks .. " blocks!", Kind = "Danger" })
	return true
end

local function newOffers(player)
	local words = {}
	for _, tier in ipairs(TIERS) do
		local pool = WordDatabase.ByDifficulty[tier]
		if pool and #pool > 0 then
			words[tier] = pool[rng:NextInteger(1, #pool)]
		end
	end
	offers[player] = { At = os.clock(), Words = words }
	return offers[player]
end

local function offerList(player, refresh)
	local o = offers[player]
	if refresh or not o or os.clock() - o.At > 60 then
		o = newOffers(player)
	end
	local out = {}
	for i, tier in ipairs(TIERS) do
		local e = o.Words[tier]
		local key = TIER_KEY[tier]
		if e and key then
			table.insert(out, { Tier = tier, Key = key, Word = e.Word, Category = e.Category, Price = price(key), Order = i })
		end
	end
	return out
end

local function applyTroll(player, tier)
	local o = offers[player]
	local entry = o and o.Words[tier]
	if not entry then
		local pool = WordDatabase.ByDifficulty[tier]
		entry = pool and #pool > 0 and pool[rng:NextInteger(1, #pool)]
	end
	if not entry then
		return false
	end
	table.insert(queue, { Entry = entry, Tier = tier, By = player.DisplayName, UserId = player.UserId })
	offers[player] = nil
	Announce:FireAllClients({ Text = player.DisplayName .. " picked a " .. string.upper(tier) .. " word!", Kind = "Danger" })
	return true
end

function RobuxService.nextWord()
	return table.remove(queue, 1)
end

function RobuxService.GrantEffect(player, key)
	local def = Products[key]
	local d = Data.Get(player)
	if not def or not d then
		return false
	end
	if def.Power then
		local applied = (def.Power == "Nuke" and applyNuke(player)) or (def.Power == "Blocks10" and applyBlocks(player))
		if not applied then
			local t = tokens(d)
			t[def.Power] = (t[def.Power] or 0) + 1
			StoreNotice:FireClient(player, { Text = def.Name .. " saved for your next round!" })
		end
		syncTokens(player, d)
	end
	if def.Troll then
		applyTroll(player, def.Troll)
	end
	if def.Restores then
		task.defer(function()
			pcall(require(script.Parent.PowerService).restore, player)
		end)
	end
	return true
end

function RobuxService.Grant(player, key)
	local def = Products[key]
	local d = Data.Get(player)
	if not def or not d then
		return false
	end
	if def.Gems then
		d.Gems += def.Gems
		d.Stats.TotalGems += def.Gems
	end
	if def.Hints then
		d.Hints += def.Hints
	end
	if def.Restores then
		d.Restores += def.Restores
	end
	RobuxService.GrantEffect(player, key)
	Data.Sync(player)
	return true
end

local function catalog(player)
	local d = Data.Get(player)
	local out = {}
	for key, def in pairs(Products) do
		if def.Group then
			local owned = def.Kind == "Pass" and d and d.Entitlements and d.Entitlements[key] == true or nil
			table.insert(out, { Key = key, Name = def.Name, Kind = def.Kind, Description = def.Description, Owned = owned, Group = def.Group, Order = def.Order or 0, Price = price(key), Gems = def.Gems, Hints = def.Hints, Best = def.Best, Ready = def.Id > 0 or RunService:IsStudio() })
		end
	end
	table.sort(out, function(a, b)
		if a.Group ~= b.Group then
			return a.Group < b.Group
		end
		return a.Order < b.Order
	end)
	return out
end

local function buy(player, key)
	local def = type(key) == "string" and Products[key]
	if not def or not def.Group then
		return { ok = false, reason = "Unknown offer." }
	end
	local d = Data.Get(player)
	if not d then
		return { ok = false, reason = "Your progress is still loading." }
	end
	if def.Kind == "Pass" then
		if d.Entitlements[key] then
			return { ok = false, reason = "You already own " .. def.Name .. "!" }
		end
		if def.Id > 0 then
			MarketplaceService:PromptGamePassPurchase(player, def.Id)
			return { ok = true, prompted = true }
		end
		if RunService:IsStudio() then
			d.Entitlements[key] = true
			player:SetAttribute("Pass" .. key, true)
			Data.Sync(player)
			return { ok = true, test = true }
		end
		return { ok = false, reason = "This pass is not available yet." }
	end
	if def.Power == "Nuke" then
		local ok, why = nukeCheck(player)
		if not ok then
			return { ok = false, reason = why }
		end
	elseif def.Power == "Blocks10" then
		if not playing(player) then
			return { ok = false, reason = "Only players still in the round can add blocks." }
		end
	end
	if def.Power then
		local t = tokens(d)
		if (t[def.Power] or 0) > 0 then
			local applied = (def.Power == "Nuke" and applyNuke(player)) or (def.Power == "Blocks10" and applyBlocks(player))
			if applied then
				t[def.Power] -= 1
				syncTokens(player, d)
				return { ok = true, used = true }
			end
		end
	end
	if def.Troll then
		if not Match.Active or not Match.get(player) or BLOCKED[Match.State] then
			return { ok = false, reason = "You can pick a word during a round." }
		end
		if #queue >= 3 then
			return { ok = false, reason = "The next words are already picked. Try again soon." }
		end
	end
	if def.Id > 0 then
		MarketplaceService:PromptProductPurchase(player, def.Id)
		return { ok = true, prompted = true }
	end
	if RunService:IsStudio() then
		RobuxService.Grant(player, key)
		return { ok = true, test = true }
	end
	return { ok = false, reason = "This offer is not available yet." }
end

function RobuxService.Init()
	StoreAction.OnServerInvoke = function(player, op, arg)
		local now = os.clock()
		local last = lastCall[player] or {}
		lastCall[player] = last
		if last[op] and now - last[op] < 0.3 then
			return { ok = false, reason = "Slow down!" }
		end
		last[op] = now
		if op == "Catalog" then
			return { ok = true, Items = catalog(player) }
		elseif op == "TrollOffers" then
			return { ok = true, Offers = offerList(player, arg == true), Queued = #queue }
		elseif op == "Buy" then
			local ok, result = pcall(buy, player, arg)
			if not ok then
				warn("RobuxService buy: " .. tostring(result))
				return { ok = false, reason = "Something went wrong." }
			end
			return result
		end
		return { ok = false, reason = "Unknown action." }
	end
	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
		offers[player] = nil
		nuked[player] = nil
	end)
end

function RobuxService.Start()
	task.spawn(function()
		while true do
			for _, player in ipairs(Players:GetPlayers()) do
				local d = Data.Get(player)
				if d and player:GetAttribute("NukeTokens") == nil then
					syncTokens(player, d)
				end
			end
			task.wait(2)
		end
	end)
end

return RobuxService
