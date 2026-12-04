-- HARDCORE HUD: segmented toxic HP bar (under the word card), shield indicator,
-- damage flash + screen shake, low-HP pulse, and the toxic slime SABOTAGE effect.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Layout = require(ReplicatedStorage.Shared.HUDLayout)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local Controller = {}

local player = Players.LocalPlayer
local C = Color3.fromRGB
local TOXIC = C(130, 255, 40)
local TOXIC_DARK = C(40, 90, 10)
local DANGER = C(255, 40, 50)
local SHIELD = C(80, 220, 255)
local INK = C(12, 14, 12)

local gui, holder, segmentsFrame, label, shieldBadge, vignette, slimeLayer
local segments = {}
local lastHp
local pulseConn

local function sfx(key)
	local module = script.Parent:FindFirstChild("SoundController")
	if module then
		pcall(function()
			require(module).play(key)
		end)
	end
end

local function shake(intensity, duration)
	local module = script.Parent:FindFirstChild("ArenaFxController")
	if module then
		pcall(function()
			require(module).shake(intensity, duration)
		end)
	end
end

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 6)
	c.Parent = parent
	return c
end

local function stroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or INK
	s.Thickness = thickness or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "HardcoreHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")

	holder = Instance.new("Frame")
	holder.Name = "HPBar"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.BackgroundColor3 = INK
	holder.BackgroundTransparency = 0.15
	holder.Visible = false
	holder.Parent = gui
	corner(holder, 10)
	local hs = stroke(holder, TOXIC, 2.5)
	hs.Name = "Glow"

	local skull = Instance.new("TextLabel")
	skull.Name = "Skull"
	skull.BackgroundTransparency = 1
	skull.Size = UDim2.new(0, 34, 1, 0)
	skull.Position = UDim2.fromOffset(6, 0)
	skull.Font = Enum.Font.GothamBlack
	skull.Text = "☠"
	skull.TextScaled = true
	skull.TextColor3 = TOXIC
	skull.Parent = holder

	segmentsFrame = Instance.new("Frame")
	segmentsFrame.Name = "Segments"
	segmentsFrame.BackgroundTransparency = 1
	segmentsFrame.Position = UDim2.new(0, 44, 0, 7)
	segmentsFrame.Size = UDim2.new(1, -150, 1, -14)
	segmentsFrame.Parent = holder
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = segmentsFrame

	label = Instance.new("TextLabel")
	label.Name = "HPText"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(1, 0)
	label.Position = UDim2.new(1, -46, 0, 0)
	label.Size = UDim2.new(0, 60, 1, 0)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = C(255, 255, 255)
	label.Text = "HP"
	label.Parent = holder
	stroke(label, INK, 1.5).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual

	shieldBadge = Instance.new("TextLabel")
	shieldBadge.Name = "Shield"
	shieldBadge.AnchorPoint = Vector2.new(1, 0.5)
	shieldBadge.Position = UDim2.new(1, -6, 0.5, 0)
	shieldBadge.Size = UDim2.new(0, 34, 0, 34)
	shieldBadge.BackgroundColor3 = SHIELD
	shieldBadge.Font = Enum.Font.GothamBlack
	shieldBadge.Text = "🛡"
	shieldBadge.TextScaled = true
	shieldBadge.Visible = false
	shieldBadge.Parent = holder
	corner(shieldBadge, 17)
	stroke(shieldBadge, C(255, 255, 255), 2)

	vignette = Instance.new("Frame")
	vignette.Name = "DamageFlash"
	vignette.Size = UDim2.fromScale(1, 1)
	vignette.BackgroundColor3 = DANGER
	vignette.BackgroundTransparency = 1
	vignette.BorderSizePixel = 0
	vignette.ZIndex = 50
	vignette.Active = false
	vignette.Parent = gui
	local grad = Instance.new("UIGradient")
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.85),
		NumberSequenceKeypoint.new(0.75, 0.85),
		NumberSequenceKeypoint.new(1, 0),
	})
	grad.Parent = vignette

	slimeLayer = Instance.new("Frame")
	slimeLayer.Name = "SabotageSlime"
	slimeLayer.Size = UDim2.fromScale(1, 1)
	slimeLayer.BackgroundTransparency = 1
	slimeLayer.ZIndex = 110
	slimeLayer.Active = false
	slimeLayer.ClipsDescendants = true
	slimeLayer.Parent = gui
end

local function layout()
	if not gui then
		return
	end
	local l = Layout.Compute(gui.AbsoluteSize)
	local width = math.clamp(l.Card.Width * 0.62, 230, 440)
	holder.Size = UDim2.fromOffset(width, l.Compact and 34 or 42)
	holder.Position = UDim2.fromOffset(l.Width / 2, l.Card.Y + l.Card.Height + 8)
end

local function setSegments(maxHp)
	if #segments == maxHp then
		return
	end
	for _, s in ipairs(segments) do
		s:Destroy()
	end
	segments = {}
	for i = 1, maxHp do
		local seg = Instance.new("Frame")
		seg.Name = "HP" .. i
		seg.LayoutOrder = i
		seg.Size = UDim2.new(1 / maxHp, -4, 1, 0)
		seg.BackgroundColor3 = TOXIC
		seg.Parent = segmentsFrame
		corner(seg, 4)
		stroke(seg, INK, 1.5)
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(C(255, 255, 255), C(150, 150, 150))
		g.Rotation = 90
		g.Parent = seg
		table.insert(segments, seg)
	end
end

local function colourFor(ratio)
	if ratio <= 0.34 then
		return DANGER
	elseif ratio <= 0.67 then
		return C(255, 190, 30)
	end
	return TOXIC
end

local function flash(color)
	vignette.BackgroundColor3 = color
	vignette.BackgroundTransparency = 0.25
	TweenService:Create(vignette, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
end

local function refresh()
	local hp = player:GetAttribute("HardcoreHP")
	local maxHp = player:GetAttribute("HardcoreMaxHP")
	local show = player:GetAttribute("InRound") == true and type(hp) == "number" and type(maxHp) == "number" and maxHp > 0
	holder.Visible = show
	if not show then
		lastHp = nil
		return
	end
	setSegments(maxHp)
	local ratio = hp / maxHp
	local color = colourFor(ratio)
	for i, seg in ipairs(segments) do
		local alive = i <= hp
		seg.BackgroundColor3 = alive and color or TOXIC_DARK
		seg.BackgroundTransparency = alive and 0 or 0.55
	end
	label.Text = hp .. "/" .. maxHp
	holder.Glow.Color = color
	shieldBadge.Visible = player:GetAttribute("HardcoreShield") == true
	if lastHp and hp < lastHp then
		flash(DANGER)
		shake(0.5, 0.35)
		local lost = segments[hp + 1]
		if lost then
			lost.Size = UDim2.new(1 / maxHp, 4, 1.4, 0)
			TweenService:Create(lost, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.new(1 / maxHp, -4, 1, 0) }):Play()
		end
	end
	lastHp = hp
	if pulseConn then
		pulseConn:Disconnect()
		pulseConn = nil
	end
	if hp == 1 then
		-- Last life: the bar pulses red.
		pulseConn = RunService.RenderStepped:Connect(function()
			local t = (math.sin(os.clock() * 8) + 1) / 2
			holder.Glow.Thickness = 2 + t * 3
			holder.BackgroundColor3 = INK:Lerp(C(90, 0, 0), t)
		end)
	else
		holder.Glow.Thickness = 2.5
		holder.BackgroundColor3 = INK
	end
end

-- Toxic slime splatter: blobs land on the screen and drip down.
local function slime(duration, from)
	duration = duration or GameConfig.InkDuration or 5
	sfx("Wrong")
	shake(0.6, 0.4)
	flash(TOXIC)
	local blobs = {}
	local rng = Random.new()
	for i = 1, 14 do
		local size = rng:NextInteger(110, 260)
		local blob = Instance.new("Frame")
		blob.Name = "Slime" .. i
		blob.AnchorPoint = Vector2.new(0.5, 0.5)
		blob.Position = UDim2.fromScale(rng:NextNumber(0.1, 0.9), rng:NextNumber(0.12, 0.85))
		blob.Size = UDim2.fromOffset(0, 0)
		blob.BackgroundColor3 = TOXIC:Lerp(TOXIC_DARK, rng:NextNumber(0, 0.6))
		blob.BackgroundTransparency = 0.08
		blob.ZIndex = 111
		blob.Parent = slimeLayer
		corner(blob, 999)
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(C(255, 255, 255), C(120, 160, 120))
		g.Rotation = rng:NextInteger(0, 360)
		g.Parent = blob
		-- drip
		local drip = Instance.new("Frame")
		drip.AnchorPoint = Vector2.new(0.5, 0)
		drip.Position = UDim2.fromScale(rng:NextNumber(0.3, 0.7), 0.6)
		drip.Size = UDim2.new(0.18, 0, 0.2, 0)
		drip.BackgroundColor3 = blob.BackgroundColor3
		drip.BackgroundTransparency = 0.08
		drip.ZIndex = 111
		drip.Parent = blob
		corner(drip, 999)
		TweenService:Create(blob, TweenInfo.new(0.18 + i * 0.02, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(size, size * rng:NextNumber(0.75, 1.1)) }):Play()
		TweenService:Create(drip, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0.18, 0, 1.2, 0) }):Play()
		table.insert(blobs, blob)
	end
	local tag = Instance.new("TextLabel")
	tag.BackgroundTransparency = 1
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.Position = UDim2.fromScale(0.5, 0.55)
	tag.Size = UDim2.fromScale(0.7, 0.08)
	tag.Font = Enum.Font.GothamBlack
	tag.TextScaled = true
	tag.TextColor3 = C(230, 255, 200)
	tag.Text = "☣ SLIMED BY " .. string.upper(tostring(from or "A PLAYER")) .. " ☣"
	tag.ZIndex = 112
	tag.Parent = slimeLayer
	stroke(tag, INK, 3).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	task.delay(duration, function()
		for _, blob in ipairs(blobs) do
			TweenService:Create(blob, TweenInfo.new(0.5), { BackgroundTransparency = 1, Position = blob.Position + UDim2.fromScale(0, 0.15) }):Play()
			for _, d in ipairs(blob:GetChildren()) do
				if d:IsA("Frame") then
					TweenService:Create(d, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
				end
			end
		end
		TweenService:Create(tag, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		task.delay(0.6, function()
			for _, blob in ipairs(blobs) do
				blob:Destroy()
			end
			tag:Destroy()
		end)
	end)
end

function Controller.Init() end

function Controller.Start()
	build()
	layout()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	for _, attribute in ipairs({ "InRound", "HardcoreHP", "HardcoreMaxHP", "HardcoreShield" }) do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			layout()
			refresh()
		end)
	end
	refresh()
	Remotes.event("HardcoreState").OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then
			return
		end
		if data.Shield == true and data.Reason == "StreakShield" then
			flash(SHIELD)
		elseif data.ShieldUsed then
			flash(SHIELD)
			shake(0.3, 0.25)
		end
		task.defer(refresh)
	end)
	Remotes.event("SabotageEffect").OnClientEvent:Connect(function(data)
		if type(data) == "table" and data.Kind == "Ink" then
			slime(data.Duration, data.From)
		end
	end)
end

return Controller
