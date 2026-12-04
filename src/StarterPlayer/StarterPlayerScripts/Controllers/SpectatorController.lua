local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.UITheme)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local SpectatorController = {}

local player = Players.LocalPlayer
local C = Theme.Colors

local gui, bar, nameLabel
local active = false
local targetIndex = 1
local targetPlayer
local changedEvent = Instance.new("BindableEvent")
SpectatorController.Changed = changedEvent.Event

local function targets()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p:GetAttribute("RoundAlive") == true then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

local function ownHumanoid()
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function focus()
	local list = targets()
	if #list == 0 then
		targetPlayer = nil
		nameLabel.Text = "NO ONE LEFT TO WATCH"
		local camera = workspace.CurrentCamera
		if camera then
			local origin = GameConfig.ArenaOrigin
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.lookAt(origin + Vector3.new(0, 70, GameConfig.ArenaHalfSize + 50), origin + Vector3.new(0, 12, 0))
		end
		return
	end
	targetIndex = ((targetIndex - 1) % #list) + 1
	targetPlayer = list[targetIndex]
	local char = targetPlayer.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if humanoid and camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = humanoid
	end
	nameLabel.Text = "WATCHING " .. string.upper(targetPlayer.DisplayName)
end

function SpectatorController.isActive()
	return active
end

function SpectatorController.start()
	if active then
		return
	end
	active = true
	bar.Visible = true
	Theme.pop(bar)
	focus()
	changedEvent:Fire(true)
end

function SpectatorController.stop()
	if not active then
		return
	end
	active = false
	bar.Visible = false
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = ownHumanoid()
	end
	changedEvent:Fire(false)
end

function SpectatorController.step(delta)
	targetIndex += delta
	focus()
end

function SpectatorController.Init()
	local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui", 10)
	gui = playerGui and (playerGui:FindFirstChild("SpectatorHUD") or playerGui:WaitForChild("SpectatorHUD", 5))
	if not gui then
		warn("SpectatorController: SpectatorHUD is missing; spectator controls disabled for this client.")
		return
	end
	bar = gui:FindFirstChild("SpectateBar")
	if not bar then
		warn("SpectatorController: SpectateBar is missing; spectator controls disabled for this client.")
		return
	end
	nameLabel = bar:WaitForChild("Target", 5)
	local uiScale = bar:WaitForChild("Fit", 5)
	if not nameLabel or not uiScale then return end
	local function fit()
		local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local s = math.clamp(math.min(v.X / 1280, v.Y / 720) * 1.1, 0.45, 1.1)
		uiScale:SetAttribute("Base", s)
		uiScale.Scale = s
	end
	local lastViewport
	game:GetService("RunService").Heartbeat:Connect(function()
		local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
		if v and v ~= lastViewport then
			lastViewport = v
			fit()
		end
	end)
	local function hover(button, onClick)
		local scale = button:FindFirstChildOfClass("UIScale")
		if scale then
			button.MouseEnter:Connect(function()
				Theme.tween(scale, 0.12, { Scale = 1.06 })
			end)
			button.MouseLeave:Connect(function()
				Theme.tween(scale, 0.12, { Scale = 1 })
			end)
			button.MouseButton1Down:Connect(function()
				Theme.tween(scale, 0.06, { Scale = 0.92 })
			end)
			button.MouseButton1Up:Connect(function()
				Theme.tween(scale, 0.12, { Scale = 1 }, Enum.EasingStyle.Back)
			end)
		end
		button.Activated:Connect(onClick)
	end
	hover(bar:WaitForChild("Prev"), function()
		SpectatorController.step(-1)
	end)
	hover(bar:WaitForChild("Next"), function()
		SpectatorController.step(1)
	end)
	hover(bar:WaitForChild("Exit"), function()
		SpectatorController.stop()
	end)

	Players.PlayerRemoving:Connect(function(p)
		if active and p == targetPlayer then
			focus()
		end
	end)
	player.CharacterAdded:Connect(function()
		if active then
			task.defer(focus)
		end
	end)
end

function SpectatorController.Start()
	task.spawn(function()
		while true do
			task.wait(0.5)
			if active then
				if not targetPlayer or targetPlayer:GetAttribute("RoundAlive") ~= true or not targetPlayer.Parent then
					focus()
				end
			end
		end
	end)
end

return SpectatorController
