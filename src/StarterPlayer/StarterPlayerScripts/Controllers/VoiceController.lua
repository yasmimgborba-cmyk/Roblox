local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local VoiceController = {}

local player = Players.LocalPlayer
local statusEvent = Instance.new("BindableEvent")
VoiceController.StatusChanged = statusEvent.Event

local LOAD_TIMEOUT = 4

local output
local source
local token = 0
local current = { Index = 0, Status = "Idle" }
local lastReplay = 0

local function voiceVolume()
	local v = player:GetAttribute("VoiceVolume")
	if type(v) ~= "number" then
		v = 1
	end
	return math.clamp(v, 0, 1) * 1.4
end

local function setStatus(status)
	current.Status = status
	statusEvent:Fire(status, current.Index)
end

function VoiceController.status()
	return current.Status, current.Index
end

local function clearSource()
	if source then
		pcall(function()
			source:Destroy()
		end)
		source = nil
	end
end

local function buildSource(data)
	clearSource()
	local s
	if data.AudioId then
		s = Instance.new("AudioPlayer")
		s.Asset = data.AudioId
	else
		s = Instance.new("AudioTextToSpeech")
		s.AutoLocalize = false
		s.VoiceId = GameConfig.VoiceId
		s.Speed = GameConfig.VoiceSpeed
		s.Text = "Spell " .. tostring(data.Speech) .. "."
	end
	s.Name = "TypeOrDieVoice"
	s.Volume = voiceVolume()
	local wire = Instance.new("Wire")
	wire.SourceInstance = s
	wire.TargetInstance = output
	wire.Parent = s
	s.Parent = SoundService
	source = s
	return s
end

local function loadSource(s)
	if s:IsA("AudioTextToSpeech") then
		local ok, status = pcall(function()
			return s:LoadAsync()
		end)
		return ok and status == Enum.AssetFetchStatus.Success
	end
	local deadline = os.clock() + LOAD_TIMEOUT
	while not s.IsReady and os.clock() < deadline and s.Parent do
		task.wait(0.05)
	end
	return s.IsReady
end

local function loadWithTimeout(s)
	local result
	local thread = task.spawn(function()
		result = loadSource(s)
	end)
	local deadline = os.clock() + LOAD_TIMEOUT
	while result == nil and os.clock() < deadline do
		task.wait(0.05)
	end
	if result == nil then
		pcall(task.cancel, thread)
		return false
	end
	return result
end

local function playNow()
	if not source or not source.Parent then
		return false
	end
	source.Volume = voiceVolume()
	source.TimePosition = 0
	source:Play()
	setStatus("Playing")
	local s = source
	local myToken = token
	local gap = GameConfig.VoiceRepeatGap or 0
	if gap > 0 then
		task.delay(math.max(s.TimeLength, 0.5) + gap, function()
			if myToken == token and source == s and s.Parent and not s.IsPlaying then
				s.TimePosition = 0
				s:Play()
			end
		end)
	end
	return true
end

function VoiceController.prepare(data)
	token += 1
	local myToken = token
	current = { Index = data.Index, Status = "Loading", Data = data, Ready = false, PlayRequested = false }
	setStatus("Loading")
	task.spawn(function()
		for _ = 1, 2 do
			if myToken ~= token then
				return
			end
			local s = buildSource(data)
			if loadWithTimeout(s) and myToken == token then
				current.Ready = true
				setStatus("Ready")
				if current.PlayRequested then
					playNow()
				end
				return
			end
		end
		if myToken == token then
			setStatus("Failed")
		end
	end)
end

function VoiceController.playAt(serverTime)
	local myToken = token
	task.spawn(function()
		local delay = serverTime - workspace:GetServerTimeNow()
		if delay > 0 then
			task.wait(delay)
		end
		if myToken ~= token then
			return
		end
		current.PlayRequested = true
		if current.Ready then
			playNow()
		end
	end)
end

function VoiceController.replay()
	local now = os.clock()
	if now - lastReplay < GameConfig.ReplayCooldown then
		return false, GameConfig.ReplayCooldown - (now - lastReplay)
	end
	lastReplay = now
	if current.Ready then
		return playNow()
	end
	if current.Data and current.Status == "Failed" then
		current.PlayRequested = true
		VoiceController.prepare(current.Data)
		current.PlayRequested = true
		return true
	end
	return false
end

function VoiceController.stop()
	token += 1
	if source then
		pcall(function()
			if source:IsA("AudioTextToSpeech") then
				source:Pause()
			else
				source:Stop()
			end
		end)
	end
	clearSource()
	current = { Index = 0, Status = "Idle" }
	setStatus("Idle")
end

function VoiceController.Init()
	output = Instance.new("AudioDeviceOutput")
	output.Name = "TypeOrDieVoiceOutput"
	output.Parent = SoundService
	player:GetAttributeChangedSignal("VoiceVolume"):Connect(function()
		if source then
			source.Volume = voiceVolume()
		end
	end)
end

function VoiceController.Start() end

return VoiceController
