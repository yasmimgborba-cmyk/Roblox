local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DifficultyConfig = require(ReplicatedStorage.Shared.DifficultyConfig)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local VotingService = {}

local VoteState = Remotes.event("VoteState")
local Announce = Remotes.event("Announce")

local pads = {}
local votes = {}
local active = false
local endsAt = 0
local lastSignature = ""
local lockedNotice = {}

function VotingService.Init()
	local area = workspace:FindFirstChild("VotingArea")
	local folder = area and area:FindFirstChild("VotePads") or workspace:WaitForChild("Lobby"):WaitForChild("Gameplay"):WaitForChild("VotePads")
	for _, difficulty in ipairs(GameConfig.DifficultyOrder) do
		local model = folder:WaitForChild(difficulty)
		pads[difficulty] = {
			Pad = model:WaitForChild("Pad"),
			Count = model:FindFirstChild("Count", true),
			Model = model,
		}
	end
	Players.PlayerRemoving:Connect(function(player)
		votes[player] = nil
		lockedNotice[player] = nil
	end)
end

function VotingService.canVote(player, difficulty)
	if difficulty ~= "Hard" then
		return true
	end
	local unlocked = player:GetAttribute("HardUnlocked")
	if unlocked == nil then
		return RunService:IsStudio()
	end
	return unlocked == true
end

local function padUnder(root)
	for difficulty, info in pairs(pads) do
		local localPos = info.Pad.CFrame:PointToObjectSpace(root.Position)
		local size = info.Pad.Size
		if math.abs(localPos.X) <= size.X / 2 and math.abs(localPos.Z) <= size.Z / 2 and localPos.Y > -1 and localPos.Y < 10 then
			return difficulty
		end
	end
	return nil
end

function VotingService.counts()
	local counts = {}
	for _, difficulty in ipairs(GameConfig.DifficultyOrder) do
		counts[difficulty] = 0
	end
	for player, difficulty in pairs(votes) do
		if player.Parent then
			counts[difficulty] += 1
		end
	end
	return counts
end

local function render(force)
	local counts = VotingService.counts()
	local parts = {}
	for _, difficulty in ipairs(GameConfig.DifficultyOrder) do
		table.insert(parts, counts[difficulty])
		local label = pads[difficulty].Count
		if label then
			label.Text = active and tostring(counts[difficulty]) or "-"
		end
	end
	local signature = table.concat(parts, ",") .. tostring(active)
	if not force and signature == lastSignature then
		return
	end
	lastSignature = signature
	for _, player in ipairs(Players:GetPlayers()) do
		VoteState:FireClient(player, {
			Active = active,
			Counts = counts,
			EndsAt = endsAt,
			MyVote = votes[player],
		})
	end
end

local function poll()
	local changed = false
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local difficulty = root and padUnder(root)
		if difficulty and not VotingService.canVote(player, difficulty) then
			if not lockedNotice[player] then
				lockedNotice[player] = true
				Announce:FireClient(player, {
					Text = string.format("%s - %d WINS REQUIRED", DifficultyConfig[difficulty].Label, GameConfig.HardUnlockWins),
					Kind = "Locked",
				})
			end
			difficulty = nil
		elseif difficulty ~= "Hard" then
			lockedNotice[player] = nil
		end
		if difficulty and votes[player] ~= difficulty then
			votes[player] = difficulty
			changed = true
		end
	end
	if changed then
		render(true)
	else
		render(false)
	end
end

function VotingService.begin(deadline)
	votes = {}
	lockedNotice = {}
	active = true
	endsAt = deadline
	render(true)
	task.spawn(function()
		while active do
			poll()
			task.wait(0.2)
		end
	end)
end

function VotingService.finish()
	poll()
	active = false
	local counts = VotingService.counts()
	local best, tied = -1, {}
	for _, difficulty in ipairs(GameConfig.DifficultyOrder) do
		local c = counts[difficulty]
		if c > best then
			best = c
			tied = { difficulty }
		elseif c == best then
			table.insert(tied, difficulty)
		end
	end
	local chosen
	if best <= 0 then
		chosen = GameConfig.DefaultDifficulty
	else
		chosen = tied[Random.new():NextInteger(1, #tied)]
	end
	votes = {}
	render(true)
	return chosen, counts
end

function VotingService.Start()
	render(true)
end

return VotingService
