local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Match = require(ServerStorage.TypeOrDieCore.Match)

local BotService = {}

local NAMES = { "SpellBot", "WordWiz", "LetterLynx", "TypoTiger", "VowelViper", "QuillQuokka" }
local SKILL = {
	Easy = { Accuracy = 0.85, MinTime = 2.2, MaxTime = 7 },
	Medium = { Accuracy = 0.7, MinTime = 3, MaxTime = 9 },
	Hard = { Accuracy = 0.5, MinTime = 4, MaxTime = 12 },
}

local bots = {}
local rng = Random.new()
local folder

local Bot = {}
Bot.__index = Bot

function Bot:SetAttribute(name, value)
	self.Attributes[name] = value
	if self.Character then
		self.Character:SetAttribute(name, value)
	end
end

function Bot:GetAttribute(name)
	return self.Attributes[name]
end

function BotService.isBot(player)
	return type(player) == "table" and getmetatable(player) == Bot
end

local function spawnCharacter(bot)
	if bot.Character then
		bot.Character:Destroy()
	end
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = Color3.fromHSV(rng:NextNumber(), 0.35, 1)
	description.TorsoColor = Color3.fromHSV(rng:NextNumber(), 0.6, 0.9)
	description.LeftArmColor = description.HeadColor
	description.RightArmColor = description.HeadColor
	description.LeftLegColor = description.TorsoColor
	description.RightLegColor = description.TorsoColor
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		return
	end
	model.Name = bot.DisplayName
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayName = "[BOT] " .. bot.DisplayName
	model:PivotTo(CFrame.new(GameConfig.LobbySpawn + Vector3.new(rng:NextNumber(-12, 12), 1, rng:NextNumber(-6, 6))))
	model.Parent = folder
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part:SetNetworkOwner(nil)
		end
	end
	bot.Character = model
	humanoid.Died:Connect(function()
		task.wait(GameConfig.ReturnTime + 0.5)
		if bots[bot.UserId] == bot then
			spawnCharacter(bot)
		end
	end)
end

local function createBot(index)
	local bot = setmetatable({
		UserId = -index,
		Name = NAMES[(index - 1) % #NAMES + 1] .. index,
		DisplayName = NAMES[(index - 1) % #NAMES + 1],
		Parent = Players,
		Attributes = { DataReady = true },
	}, Bot)
	bots[bot.UserId] = bot
	spawnCharacter(bot)
	return bot
end

function BotService.wanted()
	if not RunService:IsStudio() then
		return 0
	end
	local n = game:GetAttribute("SR_StudioBots")
	return type(n) == "number" and math.clamp(math.floor(n), 0, 12) or 0
end

function BotService.sync()
	local wanted = BotService.wanted()
	local count = 0
	for id, bot in pairs(bots) do
		count += 1
		if -id > wanted and not Match.get(bot) then
			bots[id] = nil
			bot.Parent = nil
			if bot.Character then
				bot.Character:Destroy()
			end
		end
	end
	for i = 1, wanted do
		if not bots[-i] then
			createBot(i)
		end
	end
end

function BotService.list()
	local list = {}
	for _, bot in pairs(bots) do
		local humanoid = bot.Character and bot.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and not bot:GetAttribute("InRound") then
			table.insert(list, bot)
		end
	end
	return list
end

function BotService.onWord(entry, difficulty, openAt, closeAt, submit)
	local skill = SKILL[difficulty] or SKILL.Easy
	for _, bot in pairs(bots) do
		if Match.isAlive(bot) then
			task.spawn(function()
				local delay = rng:NextNumber(skill.MinTime, skill.MaxTime) + #entry.Word * 0.12
				task.wait(math.max(0, openAt - workspace:GetServerTimeNow()) + delay)
				if workspace:GetServerTimeNow() > closeAt or not Match.isAlive(bot) or Match.Word ~= entry then
					return
				end
				if rng:NextNumber() < skill.Accuracy then
					submit(bot, string.lower(entry.Word))
				else
					submit(bot, string.lower(entry.Word) .. "x")
				end
			end)
		end
	end
end

function BotService.Init()
	folder = workspace:FindFirstChild("StudioBots")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "StudioBots"
		folder.Parent = workspace
	end
end

function BotService.Start()
	if not RunService:IsStudio() then
		return
	end
	game:GetAttributeChangedSignal("SR_StudioBots"):Connect(BotService.sync)
	BotService.sync()
end

return BotService
