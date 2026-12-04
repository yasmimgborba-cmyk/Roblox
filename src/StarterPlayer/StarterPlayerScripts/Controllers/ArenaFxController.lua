local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local ArenaFxController = {}

local player = Players.LocalPlayer
local arena, lava, surface, glow, effects
local toxicOverlay
local atmosphere, colorCorrection, sirenRotor
local industrialEnabled = false
local lightingDefaults, atmosphereDefaults, colorDefaults
local blackoutOriginal = {}
local currentY = GameConfig.ArenaOrigin.Y
local lavaTween = Instance.new("NumberValue")
local shakeUntil = 0
local shakeStrength = 0
local lavaShown
local original = {}

local HIDDEN_STATES = {
	WaitingForPlayers = true,
	Intermission = true,
	DifficultyVoting = true,
	ReturningToLobby = true,
	Idle = true,
}

local VISIBLE_TRANSPARENCY = {
	Surface = 0,
	Glow = 0.92,
}

local function reduced()
	return player:GetAttribute("ReducedEffects") == true
end

local function applyY(y)
	currentY = y
	if surface then
		surface.CFrame = CFrame.new(GameConfig.ArenaOrigin.X, y - surface.Size.Y / 2, GameConfig.ArenaOrigin.Z)
	end
	if glow then
		glow.CFrame = CFrame.new(GameConfig.ArenaOrigin.X, y + 0.25, GameConfig.ArenaOrigin.Z)
	end
	if effects then
		effects.CFrame = CFrame.new(GameConfig.ArenaOrigin.X, y + 0.6, GameConfig.ArenaOrigin.Z)
	end
end

function ArenaFxController.lavaY()
	return currentY
end

local function remember(object, property)
	if original[object] == nil then
		original[object] = object[property]
	end
	return original[object]
end

local function setLavaShown(shown)
	if shown == lavaShown or not lava then
		return
	end
	lavaShown = shown
	for _, d in ipairs(lava:GetDescendants()) do
		if d:IsA("BasePart") then
			local visible = VISIBLE_TRANSPARENCY[d.Name]
			if visible == nil then
				visible = remember(d, "Transparency")
			end
			d.Transparency = shown and visible or 1
		elseif (d:IsA("Texture") or d:IsA("Decal")) and d.Parent ~= surface then
			local visible = remember(d, "Transparency")
			d.Transparency = shown and visible or 1
		elseif d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Fire") then
			local visible = remember(d, "Enabled")
			d.Enabled = shown and visible or false
		end
	end
end

local function updateIndustrialEnvironment()
	local state = ReplicatedStorage:GetAttribute("RoundState") or "Idle"
	industrialEnabled = not HIDDEN_STATES[state]
	if not lightingDefaults then return end
	if industrialEnabled then
		Lighting.Brightness = 0.72
		Lighting.Ambient = Color3.fromRGB(38, 34, 48)
		Lighting.OutdoorAmbient = Color3.fromRGB(24, 22, 32)
		Lighting.FogColor = Color3.fromRGB(34, 30, 43)
		Lighting.FogStart = 0
		Lighting.FogEnd = 180
		if atmosphere then
			atmosphere.Color = Color3.fromRGB(110, 118, 130)
			atmosphere.Decay = Color3.fromRGB(46, 38, 58)
			atmosphere.Haze = 2.4
			atmosphere.Glare = 0.08
			atmosphere.Density = 0.34
		end
		if colorCorrection then
			colorCorrection.Brightness = -0.045
			colorCorrection.Contrast = 0.18
			colorCorrection.Saturation = -0.2
			colorCorrection.TintColor = Color3.fromRGB(220, 220, 238)
		end
	else
		for property, value in pairs(lightingDefaults) do Lighting[property] = value end
		if atmosphere and atmosphereDefaults then for property, value in pairs(atmosphereDefaults) do atmosphere[property] = value end end
		if colorCorrection and colorDefaults then for property, value in pairs(colorDefaults) do colorCorrection[property] = value end end
	end
	local event = ReplicatedStorage:GetAttribute("RoundEvent")
	local endsAt = ReplicatedStorage:GetAttribute("RoundEventEndsAt") or 0
	local blackout = industrialEnabled and event == "Blackout" and (endsAt == 0 or workspace:GetServerTimeNow() < endsAt)
	local towers = arena and arena:FindFirstChild("Towers")
	if towers then
		for _, tower in ipairs(towers:GetChildren()) do
			local owner = tower:GetAttribute("OwnerUserId")
			for _, part in ipairs(tower:GetDescendants()) do
				if part:IsA("BasePart") then
					if blackout then
						if blackoutOriginal[part] == nil then blackoutOriginal[part] = { LocalTransparencyModifier = part.LocalTransparencyModifier, Material = part.Material } end
						if owner == player.UserId then
							part.LocalTransparencyModifier = 0
							part.Material = Enum.Material.Neon
						else
						part.LocalTransparencyModifier = 1
						end
					elseif blackoutOriginal[part] then
						part.LocalTransparencyModifier = blackoutOriginal[part].LocalTransparencyModifier
						part.Material = blackoutOriginal[part].Material
						blackoutOriginal[part] = nil
					end
				end
			end
		end
	end
	if blackout then
		Lighting.Brightness = 0.035
		Lighting.Ambient = Color3.fromRGB(0, 0, 0)
		Lighting.OutdoorAmbient = Color3.fromRGB(0, 0, 0)
		Lighting.FogColor = Color3.fromRGB(0, 0, 0)
		Lighting.FogEnd = 14
		if atmosphere then atmosphere.Density = 0.75 end
	end
end

local function updateLavaVisibility()
	local state = ReplicatedStorage:GetAttribute("RoundState")
	local shown = not HIDDEN_STATES[state or "Idle"]
	setLavaShown(shown)
	updateIndustrialEnvironment()
end

function ArenaFxController.shake(strength, duration)
	if reduced() then
		return
	end
	shakeStrength = strength
	shakeUntil = os.clock() + duration
end

local function onLavaChanged()
	local target = arena:GetAttribute("LavaY")
	if type(target) ~= "number" then
		return
	end
	local duration = arena:GetAttribute("LavaDuration") or 0
	if duration <= 0 then
		lavaTween.Value = target
		applyY(target)
		return
	end
	lavaTween.Value = currentY
	TweenService:Create(lavaTween, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = target }):Play()
	if target > currentY + 0.01 then
		if player:GetAttribute("RoundAlive") == true then
			ArenaFxController.shake(0.25, duration)
		end
	end
end

local function popBlock(block)
	if not block:IsA("BasePart") or not string.match(block.Name, "^Block") then
		return
	end
	local full = block.Size
	local cframe = block.CFrame
	block.Size = full * Vector3.new(0.3, 0.3, 0.3)
	block.CFrame = cframe
	TweenService:Create(block, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = full }):Play()
	if reduced() then
		return
	end
	local attachment = game:GetService("ReplicatedStorage").Assets.Effects.BlockSparkle:Clone()
	attachment.Parent = block
	local sparkle = attachment.Sparkle
	sparkle.Color = ColorSequence.new(block.Color, Color3.new(1, 1, 1))
	sparkle:Emit(10)
	task.delay(1, function()
		attachment:Destroy()
	end)
end

function ArenaFxController.Init()
	arena = workspace:WaitForChild("Arena")
	lava = arena:WaitForChild("Lava")
	surface = lava:WaitForChild("Surface")
	glow = lava:WaitForChild("Glow")
	effects = lava:WaitForChild("Effects")
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	colorCorrection = Lighting:FindFirstChild("TypeOrDieColor")
	local environment = arena:FindFirstChild("Environment")
	sirenRotor = environment and environment:FindFirstChild("SirenRotor", true)
	lightingDefaults = {
		Brightness = Lighting.Brightness,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		FogColor = Lighting.FogColor,
		FogStart = Lighting.FogStart,
		FogEnd = Lighting.FogEnd,
	}
	if atmosphere then atmosphereDefaults = { Color = atmosphere.Color, Decay = atmosphere.Decay, Haze = atmosphere.Haze, Glare = atmosphere.Glare, Density = atmosphere.Density } end
	if colorCorrection then colorDefaults = { Brightness = colorCorrection.Brightness, Contrast = colorCorrection.Contrast, Saturation = colorCorrection.Saturation, TintColor = colorCorrection.TintColor } end
	lavaTween.Changed:Connect(applyY)
	arena:GetAttributeChangedSignal("LavaY"):Connect(onLavaChanged)
	local y = arena:GetAttribute("LavaY")
	if type(y) == "number" then
		applyY(y)
	end
	ReplicatedStorage:GetAttributeChangedSignal("RoundState"):Connect(updateLavaVisibility)
	ReplicatedStorage:GetAttributeChangedSignal("RoundEvent"):Connect(updateIndustrialEnvironment)
	ReplicatedStorage:GetAttributeChangedSignal("RoundEventEndsAt"):Connect(updateIndustrialEnvironment)
	lava.DescendantAdded:Connect(function()
		lavaShown = nil
		updateLavaVisibility()
	end)
	updateLavaVisibility()
	local towers = arena:WaitForChild("Towers")
	if surface then
		surface.Color = Color3.fromRGB(65, 235, 75)
		surface.Material = Enum.Material.Neon
	end
	if glow then glow.Color = Color3.fromRGB(130, 255, 70) end
	for _, d in ipairs(lava:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			d.Color = ColorSequence.new(Color3.fromRGB(70, 255, 55), Color3.fromRGB(180, 255, 90))
		elseif d:IsA("Light") then
			d.Color = Color3.fromRGB(95, 255, 75)
		end
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui then
		local screen = Instance.new("ScreenGui")
		screen.Name = "ToxicHaze"
		screen.IgnoreGuiInset = true
		screen.DisplayOrder = 90
		screen.ResetOnSpawn = false
		screen.Parent = playerGui
		toxicOverlay = Instance.new("Frame")
		toxicOverlay.Name = "Haze"
		toxicOverlay.Size = UDim2.fromScale(1, 1)
		toxicOverlay.BackgroundColor3 = Color3.fromRGB(95, 255, 80)
		toxicOverlay.BackgroundTransparency = 1
		toxicOverlay.BorderSizePixel = 0
		toxicOverlay.Parent = screen
	end
	towers.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and d.Parent and d.Parent.Name == "Blocks" then
			local tower = d.Parent.Parent
			local height = tower and tower:GetAttribute("Height") or 0
			local index = d:GetAttribute("Index") or 0
			if height > GameConfig.StartBlocks and index > GameConfig.StartBlocks then popBlock(d) end
			updateIndustrialEnvironment()
		end
	end)
end

function ArenaFxController.Start()
	RunService.RenderStepped:Connect(function(deltaTime)
		local char = player.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if toxicOverlay and arena then
			-- Follow the interpolated lava height so the haze starts clear and grows smoothly.
			local level = math.max(0, (currentY - GameConfig.ArenaOrigin.Y) / GameConfig.BlockHeight)
			local progress = industrialEnabled and math.clamp(level / (GameConfig.MaxTowerHeight or 40), 0, 1) or 0
			local globalOpacity = progress * 0.38
			local proximityOpacity = root and math.clamp((currentY - root.Position.Y + 10) / 25, 0, 0.32) * progress or 0
			local opacity = math.max(globalOpacity, proximityOpacity)
			if reduced() then opacity = math.min(opacity, 0.12) end
			toxicOverlay.BackgroundTransparency = 1 - opacity
		end
	if industrialEnabled and sirenRotor then
		sirenRotor.CFrame = sirenRotor.CFrame * CFrame.Angles(0, deltaTime * 2.5, 0)
		local light = sirenRotor:FindFirstChildOfClass("PointLight")
		if light then light.Color = (math.floor(os.clock() * 3) % 2 == 0) and Color3.fromRGB(255, 60, 30) or Color3.fromRGB(255, 210, 40) end
	end
	if industrialEnabled then
		local level = arena:GetAttribute("LavaLevel") or 0
		local fog = math.clamp(level / (GameConfig.MaxTowerHeight or 40), 0, 1)
		local isBlackout = ReplicatedStorage:GetAttribute("RoundEvent") == "Blackout" and workspace:GetServerTimeNow() < (ReplicatedStorage:GetAttribute("RoundEventEndsAt") or 0)
		if not isBlackout then
			Lighting.FogEnd = 180 - 95 * fog
			if atmosphere then atmosphere.Density = 0.34 + 0.28 * fog end
		end
	end
	if not humanoid then
		return
	end
		if os.clock() < shakeUntil then
			local s = shakeStrength
			humanoid.CameraOffset = Vector3.new((math.random() - 0.5) * s, (math.random() - 0.5) * s, 0)
		elseif humanoid.CameraOffset ~= Vector3.zero then
			humanoid.CameraOffset = Vector3.zero
		end
	end)
end

return ArenaFxController
