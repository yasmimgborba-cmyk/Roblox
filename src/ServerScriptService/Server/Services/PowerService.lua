local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Match = require(ServerStorage.TypeOrDieCore.Match)
local TowerService = require(script.Parent.TowerService)
local AnswerService = require(script.Parent.AnswerService)

local PowerService = {}

local RequestAction = Remotes.fn("RequestAction")
local Announce = Remotes.event("Announce")
local PlayerRestored = Remotes.event("PlayerRestored")
local SabotageEffect = Remotes.event("SabotageEffect")
local HardcoreState = Remotes.event("HardcoreState")

local lastCall = {}
local busy = {}

local function dataService()
	local module = script.Parent:FindFirstChild("DataService")
	return module and require(module)
end

local function consume(player, key)
	local ds = dataService()
	if not ds then
		return false
	end
	local ok, result = pcall(ds.ConsumeItem, player, key, 1)
	return ok and result == true
end

local function mask(word, revealCount)
	local letters = {}
	local n = #word
	local reveal = { [1] = true }
	if revealCount >= 2 then
		reveal[n > 3 and n or 2] = true
	end
	for i = 1, n do
		local c = string.sub(word, i, i)
		table.insert(letters, reveal[i] and string.upper(c) or "_")
	end
	return table.concat(letters, " ")
end

function PowerService.hint(player)
	if GameConfig.HardcoreNoHints then
		return { ok = false, reason = "Hardcore rules disable hints and autocomplete." }
	end
	local record = Match.get(player)
	if not record or not record.Alive then
		return { ok = false, reason = "Only players in the round can use hints." }
	end
	if Match.State ~= "AcceptingAnswers" or not Match.Word then
		return { ok = false, reason = "Wait for the next word." }
	end
	local answer = AnswerService.entry(player)
	if answer.Correct then
		return { ok = false, reason = "You already got this one!" }
	end
	if answer.Hints >= GameConfig.MaxHintsPerWord then
		return { ok = false, reason = "No more hints for this word." }
	end
	if record.FreeHints > 0 then
		record.FreeHints -= 1
	elseif not consume(player, "Hints") then
		return { ok = false, reason = "You have no hints left.", NeedProduct = "Hints" }
	end
	answer.Hints += 1
	local word = string.lower(Match.Word.Word)
	return {
		ok = true,
		Mask = mask(word, answer.Hints),
		Length = #word,
		Index = Match.WordIndex,
		FreeLeft = record.FreeHints,
		HintsLeft = GameConfig.MaxHintsPerWord - answer.Hints,
	}
end

local BLOCKED_STATES = {
	RoundFinished = true,
	Results = true,
	ReturningToLobby = true,
	PreparingArena = true,
}

function PowerService.restore(player)
	local record = Match.get(player)
	if not Match.Active or not record then
		return { ok = false, reason = "You are not in this round." }
	end
	if record.Alive then
		return { ok = false, reason = "You are still alive!" }
	end
	if record.Left or BLOCKED_STATES[Match.State] then
		return { ok = false, reason = "Restore is not available right now." }
	end
	if Match.aliveCount() < GameConfig.RestoreMinAlive and not Match.Solo then
		return { ok = false, reason = "The round is about to end." }
	end
	if record.Restores >= GameConfig.MaxRestoresPerRound then
		return { ok = false, reason = "Only one restore per round." }
	end
	if not consume(player, "Restores") then
		return { ok = false, reason = "You have no restores.", NeedProduct = "Restores" }
	end
	record.Restores += 1
	record.Alive = true
	record.Restored = true
	record.EliminatedStep = nil
	record.HP = 1
	player:SetAttribute("HardcoreHP", 1)
	HardcoreState:FireClient(player, { HP = 1, MaxHP = record.MaxHP, Reason = "Restore" })
	local height = math.ceil(Match.Lava) + GameConfig.RestoreBlocksAboveLava
	TowerService.setHeight(record.Tower, height)
	TowerService.setAlive(record.Tower)
	player:SetAttribute("RoundAlive", true)
	task.spawn(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			player:LoadCharacter()
		end
		local deadline = os.clock() + 5
		repeat
			character = player.Character
			task.wait(0.1)
		until (character and character:FindFirstChild("HumanoidRootPart")) or os.clock() > deadline
		TowerService.placeCharacter(record.Tower)
	end)
	PlayerRestored:FireAllClients({ UserId = player.UserId, Name = player.DisplayName })
	return { ok = true }
end

function PowerService.extraBlocks(player)
	local record = Match.get(player)
	if not record or not record.Alive then
		return { ok = false, reason = "Only players in the round can do that." }
	end
	if BLOCKED_STATES[Match.State] then
		return { ok = false, reason = "Not available right now." }
	end
	if record.ExtraBlocks >= GameConfig.MaxExtraBlocksPerRound then
		return { ok = false, reason = "Only one boost per round." }
	end
	if not consume(player, "ExtraBlocks") then
		return { ok = false, reason = "You have no block boosts.", NeedProduct = "ExtraBlocks" }
	end
	record.ExtraBlocks += 1
	task.spawn(TowerService.grow, record.Tower, GameConfig.ExtraBlocksAmount, 0.12)
	Announce:FireClient(player, { Text = "+" .. GameConfig.ExtraBlocksAmount .. " BLOCKS!", Kind = "Good" })
	return { ok = true }
end

function PowerService.sabotage(player, action)
	local record = Match.get(player)
	if not Match.Active or not record or not record.Alive or Match.DuelActive then
		return { ok = false, reason = "Sabotage is unavailable right now." }
	end
	if not table.find({ "Ink", "Push", "Swap" }, action) then
		return { ok = false, reason = "Unknown sabotage." }
	end
	record.Sabotages = record.Sabotages or {}
	if (record.Sabotages[action] or 0) >= GameConfig.SabotagesPerRound then
		return { ok = false, reason = "You already used this item this round." }
	end
	local candidates = {}
	for _, other in ipairs(Match.aliveList()) do
		local targetTypeAllowed = action ~= "Ink" or (typeof(other.Player) == "Instance" and other.Player:IsA("Player"))
		if other ~= record and targetTypeAllowed and other.Tower and other.Tower.Model.Parent then
			table.insert(candidates, other)
		end
	end
	if #candidates == 0 then
		return { ok = false, reason = "There are no opponents to target." }
	end
	local above = {}
	for _, other in ipairs(candidates) do
		if other.Tower.Height > record.Tower.Height then table.insert(above, other) end
	end
	table.sort(above, function(a, b) return a.Tower.Height < b.Tower.Height end)
	local target = above[1]
	if action == "Swap" and not target then
		return { ok = false, reason = "There is no taller opponent to swap with." }
	end
	if not target then
		table.sort(candidates, function(a, b) return a.Tower.Height > b.Tower.Height end)
		target = candidates[1]
	end
	if action == "Ink" then
		if typeof(target.Player) == "Instance" and target.Player:IsA("Player") then
			SabotageEffect:FireClient(target.Player, { Kind = "Ink", Duration = GameConfig.InkDuration, From = player.DisplayName })
		end
	elseif action == "Push" then
		local newHeight = math.max(target.Tower.Height - 1, math.ceil(Match.Lava) + 2, GameConfig.StartBlocks)
		if newHeight == target.Tower.Height then
			return { ok = false, reason = "That opponent is already at the minimum safe height." }
		end
		TowerService.setHeight(target.Tower, newHeight)
		TowerService.placeCharacter(target.Tower)
	else
		local ownHeight, targetHeight = record.Tower.Height, target.Tower.Height
		TowerService.setHeight(record.Tower, targetHeight)
		TowerService.setHeight(target.Tower, ownHeight)
		TowerService.placeCharacter(record.Tower)
		TowerService.placeCharacter(target.Tower)
	end
	record.Sabotages[action] = (record.Sabotages[action] or 0) + 1
	Announce:FireAllClients({ Text = player.DisplayName .. " used " .. string.upper(action) .. " on " .. target.Name .. "!", Kind = "Danger" })
	return { ok = true }
end

local handlers = {
	Hint = PowerService.hint,
	Restore = PowerService.restore,
	ExtraBlocks = PowerService.extraBlocks,
	Ink = function(player) return PowerService.sabotage(player, "Ink") end,
	Push = function(player) return PowerService.sabotage(player, "Push") end,
	Swap = function(player) return PowerService.sabotage(player, "Swap") end,
}

function PowerService.Init()
	RequestAction.OnServerInvoke = function(player, action)
		if type(action) ~= "string" or not handlers[action] then
			return { ok = false, reason = "Unknown action." }
		end
		local now = os.clock()
		if busy[player] or (lastCall[player] and now - lastCall[player] < 0.35) then
			return { ok = false, reason = "Slow down!" }
		end
		lastCall[player] = now
		busy[player] = true
		local ok, result = pcall(handlers[action], player)
		busy[player] = nil
		if not ok then
			warn("PowerService " .. action .. ": " .. tostring(result))
			return { ok = false, reason = "Something went wrong." }
		end
		return result
	end
	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
		busy[player] = nil
	end)
end

function PowerService.Start() end

return PowerService
