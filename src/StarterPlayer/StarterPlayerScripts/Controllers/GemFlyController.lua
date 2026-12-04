local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local GemFlyController = {}

local player = Players.LocalPlayer
local gui
local lastGems
local pendingSource
local pendingAt = 0
local shown
local countToken = 0

local function wallet()
	local meta = player.PlayerGui:FindFirstChild("MetaHUD")
	local frame = meta and meta:FindFirstChild("GemWallet")
	if not frame then
		return nil
	end
	return frame, frame:FindFirstChild("Icon"), frame:FindFirstChild("Balance")
end

local function sound()
	local module = script.Parent:FindFirstChild("SoundController")
	if module then
		pcall(function()
			require(module).play("Gem")
		end)
	end
end

local function bump(frame)
	local scale = frame:FindFirstChild("GemBump")
	if not scale then
		return
	end
	scale.Scale = 1.18
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function countUp(label, from, to, duration)
	countToken += 1
	local myToken = countToken
	local start = os.clock()
	shown = from
	task.spawn(function()
		while myToken == countToken do
			local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
			local value = math.floor(from + (to - from) * (1 - (1 - alpha) ^ 2) + 0.5)
			if label and label.Parent then
				label.Text = tostring(value)
			end
			shown = value
			if alpha >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
	end)
end

local function screenPoint(worldPosition)
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local point, visible = camera:WorldToViewportPoint(worldPosition)
	if not visible then
		return nil
	end
	local inset = GuiService:GetGuiInset()
	return Vector2.new(point.X, point.Y - inset.Y)
end

local function plusText(frame, amount)
	local label = gui.Templates.PlusText:Clone()
	local stroke = label:FindFirstChildOfClass("UIStroke")
	label.Text = "+" .. amount
	label.Position = UDim2.fromOffset(frame.AbsolutePosition.X - 6, frame.AbsolutePosition.Y + frame.AbsoluteSize.Y / 2)
	label.Visible = true
	label.Parent = gui
	local up = label.Position - UDim2.fromOffset(0, 26)
	TweenService:Create(label, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Position = up, TextTransparency = 1 }):Play()
	if stroke then
		TweenService:Create(stroke, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
	end
	task.delay(1, function()
		label:Destroy()
	end)
end

local function fly(amount, from, to)
	local frame, icon, balance = wallet()
	if not frame then
		return
	end
	local target = icon or frame
	local goal = target.AbsolutePosition + target.AbsoluteSize / 2
	local area = gui.AbsoluteSize
	local origin = pendingSource and os.clock() - pendingAt < 0.8 and pendingSource or Vector2.new(area.X / 2, area.Y * 0.55)
	pendingSource = nil
	local count = math.clamp(amount, 1, 10)
	local arrived = 0
	local size = math.clamp(target.AbsoluteSize.Y, 26, 44)
	for i = 1, count do
		local gem = gui.Templates.FlyingGem:Clone()
		gem.Size = UDim2.fromOffset(size, size)
		local scatter = Vector2.new(math.random(-70, 70), math.random(-55, 35))
		gem.Position = UDim2.fromOffset(origin.X, origin.Y)
		gem.Rotation = math.random(-25, 25)
		gem.Visible = true
		gem.Parent = gui
		local scale = gem.Pop
		scale.Scale = 0.2
		task.delay((i - 1) * 0.045, function()
			TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1.15 }):Play()
			local burst = origin + scatter
			local pop = TweenService:Create(gem, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(burst.X, burst.Y) })
			pop:Play()
			pop.Completed:Wait()
			task.wait(0.08)
			local flight = TweenService:Create(gem, TweenInfo.new(0.5 + math.random() * 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(goal.X, goal.Y), Rotation = 0 })
			TweenService:Create(scale, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.7 }):Play()
			flight:Play()
			flight.Completed:Wait()
			gem:Destroy()
			arrived += 1
			bump(frame)
			if arrived == 1 then
				sound()
				if balance then
					countUp(balance, from, to, 0.45 + count * 0.04)
				end
				plusText(frame, amount)
			end
		end)
	end
end

function GemFlyController.Init()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("GemFly")
end

function GemFlyController.Start()
	lastGems = player:GetAttribute("Gems")
	local collected = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GemCollected", 10)
	if collected then
		collected.OnClientEvent:Connect(function(data)
			if type(data) == "table" and typeof(data.Position) == "Vector3" then
				pendingSource = screenPoint(data.Position)
				pendingAt = os.clock()
			end
		end)
	end
	player:GetAttributeChangedSignal("Gems"):Connect(function()
		local gems = player:GetAttribute("Gems")
		if type(gems) ~= "number" then
			return
		end
		local previous = lastGems
		lastGems = gems
		if type(previous) == "number" and gems > previous then
			task.defer(fly, gems - previous, shown and shown > previous and shown or previous, gems)
		end
	end)
end

return GemFlyController
