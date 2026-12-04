local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SoundConfig = require(ReplicatedStorage.Shared.SoundConfig)

local SoundController = {}

local player = Players.LocalPlayer
local folder
local templates = {}
local lastPlayed = {}
local stepCount = {}
local music
local musicId
local currentPad

local IN_ROUND = {
	PreparingArena = true,
	Countdown = true,
	WordAnnouncement = true,
	AcceptingAnswers = true,
	RevealingResults = true,
	RaisingLava = true,
	CheckingSurvivors = true,
}

local function volume(name, fallback)
	local v = player:GetAttribute(name)
	if type(v) ~= "number" then
		return fallback
	end
	return math.clamp(v, 0, 1)
end

function SoundController.play(key, options)
	local template = templates[key]
	if not template then
		return
	end
	local now = os.clock()
	if lastPlayed[key] and now - lastPlayed[key] < 0.04 then
		return
	end
	local config = SoundConfig.Effects[key]
	local pitch = config.Pitch or 1
	if config.PitchStep then
		if not lastPlayed[key] or now - lastPlayed[key] > 0.6 then
			stepCount[key] = 0
		end
		stepCount[key] = (stepCount[key] or 0) + 1
		pitch += (stepCount[key] - 1) * config.PitchStep
	end
	lastPlayed[key] = now
	local sound = template:Clone()
	sound.Volume = (config.Volume or 0.5) * volume("SfxVolume", 0.65) * 1.5 * ((options and options.Volume) or 1)
	sound.PlaybackSpeed = pitch * ((options and options.Pitch) or 1)
	sound.Parent = folder
	if config.Start then
		sound.TimePosition = config.Start
	end
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	if config.Duration then
		local fade = config.Fade or 0
		task.delay(math.max(0, config.Duration - fade), function()
			if sound.Parent then
				TweenService:Create(sound, TweenInfo.new(fade), { Volume = 0 }):Play()
			end
		end)
		task.delay(config.Duration, function()
			if sound.Parent then
				sound:Destroy()
			end
		end)
	end
	task.delay(8, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local function musicVolume()
	return 0.8 * volume("MusicVolume", 0.25)
end

function SoundController.setMusic(key)
	local id = key and SoundConfig.Music[key]
	if id == musicId then
		return
	end
	musicId = id
	if music then
		music:Stop()
		music:Destroy()
		music = nil
	end
	if not id then
		return
	end
	music = Instance.new("Sound")
	music.Name = "Music"
	music.SoundId = id
	music.Looped = true
	music.Volume = musicVolume()
	music.Parent = folder
	music:Play()
end

local function updateMusic()
	local state = ReplicatedStorage:GetAttribute("RoundState")
	if player:GetAttribute("InRound") and IN_ROUND[state] then
		SoundController.setMusic("Round")
	else
		SoundController.setMusic("Lobby")
	end
end

function SoundController.Init()
	folder = Instance.new("Folder")
	folder.Name = "TypeOrDieSounds"
	folder.Parent = SoundService
	local preload = {}
	for key, config in pairs(SoundConfig.Effects) do
		local sound = Instance.new("Sound")
		sound.Name = key
		sound.SoundId = config.Id
		templates[key] = sound
		table.insert(preload, sound)
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(preload)
		end)
	end)
end

local function hookButton(button)
	if button:IsA("GuiButton") and not button:GetAttribute("Silent") then
		button.Activated:Connect(function()
			SoundController.play("Click")
		end)
	end
end

local function padUnder(position)
	local area = workspace:FindFirstChild("VotingArea")
	local pads = area and area:FindFirstChild("VotePads")
	if not pads then
		return nil
	end
	for _, model in ipairs(pads:GetChildren()) do
		local pad = model:FindFirstChild("Pad")
		if pad and pad:IsA("BasePart") then
			local rel = pad.CFrame:PointToObjectSpace(position)
			if math.abs(rel.X) <= pad.Size.X / 2 and math.abs(rel.Z) <= pad.Size.Z / 2 and rel.Y > 0 and rel.Y < 8 then
				return model
			end
		end
	end
	return nil
end

function SoundController.Start()
	local gui = player:WaitForChild("PlayerGui")
	for _, d in ipairs(gui:GetDescendants()) do
		hookButton(d)
	end
	gui.DescendantAdded:Connect(hookButton)
	local lastCheck = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - lastCheck < 0.12 then
			return
		end
		lastCheck = now
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local pad = root and padUnder(root.Position) or nil
		if pad ~= currentPad then
			currentPad = pad
			if pad then
				SoundController.play("VotePad")
			end
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("RoundState"):Connect(updateMusic)
	player:GetAttributeChangedSignal("InRound"):Connect(updateMusic)
	player:GetAttributeChangedSignal("MusicVolume"):Connect(function()
		if music then
			music.Volume = musicVolume()
		end
	end)
	updateMusic()
end

return SoundController
