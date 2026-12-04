local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimationShopConfig = require(ReplicatedStorage.Shared.AnimationShopConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local VictoryAnimController = {}

local player = Players.LocalPlayer
local current
local token = 0

local function play(duration)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator or humanoid.RigType ~= Enum.HumanoidRigType.R15 or humanoid.Health <= 0 then
		return
	end
	local entry = AnimationShopConfig.ById[player:GetAttribute("VictoryAnim") or ""] or AnimationShopConfig.ById[AnimationShopConfig.Default]
	if current then
		current:Stop(0.1)
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = entry.AnimationId
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok or not track then
		return
	end
	token += 1
	local myToken = token
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true
	track:Play(0.15)
	current = track
	task.delay(duration, function()
		if myToken == token then
			track:Stop(0.25)
			current = nil
		end
	end)
end

function VictoryAnimController.Init() end

function VictoryAnimController.Start()
	Remotes.event("AnswerFeedback").OnClientEvent:Connect(function(data)
		if type(data) == "table" and data.Status == "Correct" then
			play(2.2)
		end
	end)
	Remotes.event("RoundOver").OnClientEvent:Connect(function(data)
		if type(data) == "table" and data.Winner and data.Winner.UserId == player.UserId and not data.Solo then
			play(4.5)
		end
	end)
end

return VictoryAnimController
