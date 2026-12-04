local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local PetConfig = require(ReplicatedStorage.Shared.PetConfig)
local PetVisuals = require(ReplicatedStorage.Shared.PetVisuals)

local EggHatchController = {}

local player = Players.LocalPlayer
local C = Color3.fromRGB
local RARITY = {
	Common = C(120, 225, 70),
	Rare = C(40, 160, 255),
	Epic = C(170, 70, 235),
	Legendary = C(255, 210, 40),
	Mythic = C(255, 75, 145),
	Secret = C(75, 225, 245),
}
local EGG_CAMERA = CFrame.lookAt(Vector3.new(0, 0.65, -6.6), Vector3.new(0, 0.25, 0))

local gui, overlay, eggView, petView, title, hint, rarityLabel, bonusLabel, flash, templates, blur
local busy = false
local queue = {}

local function color3(value)
	if typeof(value) == "Color3" then
		return value
	end
	if type(value) == "table" then
		return C(value[1] or 255, value[2] or 255, value[3] or 255)
	end
	return Color3.new(1, 1, 1)
end

local function camera(view)
	local cam = view:FindFirstChildOfClass("Camera")
	if not cam then
		cam = Instance.new("Camera")
		cam.Name = "Camera"
		cam.FieldOfView = 40
		cam.Parent = view
	end
	view.CurrentCamera = cam
	return cam
end

local function clearWorld(view)
	for _, child in ipairs(view.World:GetChildren()) do
		child:Destroy()
	end
end

local function sound(key)
	local module = script.Parent:FindFirstChild("SoundController")
	if module then
		pcall(function()
			require(module).play(key)
		end)
	end
end

local function placePet(model)
	model:PivotTo(CFrame.new())
	local center, size = model:GetBoundingBox()
	local base = CFrame.new(-center.Position)
	local distance = math.max(size.X, size.Y, size.Z) * 1.55 + 1
	camera(petView).CFrame = CFrame.lookAt(Vector3.new(0, size.Y * 0.12, -distance), Vector3.zero)
	return base
end

local function confetti()
	for i = 1, 28 do
		local piece = templates.Confetti:Clone()
		piece.Size = UDim2.fromOffset(7 + i % 4, 12)
		piece.Position = UDim2.fromScale(0.5, 0.4)
		piece.BackgroundColor3 = Color3.fromHSV(i / 28, 0.7, 1)
		piece.Rotation = i * 23
		piece.Visible = true
		piece.Parent = overlay
		TweenService:Create(piece, TweenInfo.new(1.1 + i % 3 * 0.1, Enum.EasingStyle.Quad), {
			Position = UDim2.fromScale((i % 9) / 8, 1.1),
			Rotation = i * 75,
			BackgroundTransparency = 1,
		}):Play()
		task.delay(1.6, function()
			piece:Destroy()
		end)
	end
end

local function play(eggId, petId)
	local egg = PetConfig.Eggs[eggId]
	local def = PetConfig.Pets[petId]
	local eggs = ReplicatedStorage.Assets:FindFirstChild("Eggs")
	local source = eggs and eggs:FindFirstChild(eggId)
	if not egg or not def or not source then
		return
	end
	local eggColor = color3(egg.Color)
	local connection
	local hidden = {}
	for _, name in ipairs({ "TypeOrDieWindows", "StoreWindows" }) do
		local other = player.PlayerGui:FindFirstChild(name)
		if other and other.Enabled then
			other.Enabled = false
			table.insert(hidden, other)
		end
	end
	local ok, err = xpcall(function()
		clearWorld(eggView)
		clearWorld(petView)
		eggView.Visible = true
		petView.Visible = false
		rarityLabel.Visible = false
		bonusLabel.Visible = false
		flash.Visible = false
		local eggCamera = camera(eggView)
		eggCamera.CFrame = EGG_CAMERA
		local shell = source:Clone()
		shell.Parent = eggView.World
		shell:PivotTo(CFrame.new())
		title.Text = egg.Name
		title.TextColor3 = eggColor
		hint.Text = "Click or tap to hatch"
		overlay.BackgroundTransparency = 1
		gui.Enabled = true
		TweenService:Create(overlay, TweenInfo.new(0.25), { BackgroundTransparency = 0.4 }):Play()
		if blur then
			TweenService:Create(blur, TweenInfo.new(0.25), { Size = 14 }):Play()
		end
		local clicks = 0
		connection = overlay.Activated:Connect(function()
			clicks += 1
		end)
		local start = os.clock()
		repeat
			local t = os.clock() - start
			local strength = math.min(1, t / 2 + clicks * 0.22)
			shell:PivotTo(CFrame.new(0, math.sin(t * 4) * 0.1, 0) * CFrame.Angles(0, math.sin(t * 3) * 0.12, math.sin(t * (10 + strength * 17)) * (0.05 + strength * 0.2)))
			RunService.RenderStepped:Wait()
		until clicks >= 3 or os.clock() - start >= 2.4 or not player.Character
		hint.Text = "..."
		sound("EggCrack")
		TweenService:Create(eggCamera, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.In), { CFrame = CFrame.lookAt(Vector3.new(0, 0.35, -3.5), Vector3.zero) }):Play()
		task.wait(0.22)
		eggView.Visible = false
		clearWorld(eggView)
		flash.BackgroundColor3 = eggColor
		flash.BackgroundTransparency = 0.12
		flash.Visible = true
		TweenService:Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
		sound("EggReveal")
		local pet = PetVisuals.Create(petId)
		local base = CFrame.new()
		if pet then
			pet.Parent = petView.World
			base = placePet(pet)
		end
		petView.Pop.Scale = 0.3
		petView.Visible = true
		TweenService:Create(petView.Pop, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local rarityColor = RARITY[def.Rarity] or eggColor
		title.Text = def.Name
		title.TextColor3 = rarityColor
		rarityLabel.Text = def.Rarity or ""
		rarityLabel.TextColor3 = rarityColor
		rarityLabel.Visible = true
		bonusLabel.Text = string.format("Gems +%d%%", math.floor((def.GemBonus or 0) * 100 + 0.5))
		bonusLabel.Visible = true
		confetti()
		hint.Text = "Click or tap to continue"
		local before = clicks
		local reveal = os.clock()
		repeat
			local t = os.clock() - reveal
			if pet and pet.Parent then
				pet:PivotTo(CFrame.new(0, math.sin(t * 3) * 0.08, 0) * CFrame.Angles(0, math.sin(t * 2) * 0.15, 0) * base)
			end
			RunService.RenderStepped:Wait()
		until (t > 0.65 and clicks > before) or t > 6 or not player.Character
	end, debug.traceback)
	if connection then
		connection:Disconnect()
	end
	gui.Enabled = false
	for _, other in ipairs(hidden) do
		other.Enabled = true
	end
	if blur then
		blur.Size = 0
	end
	clearWorld(eggView)
	clearWorld(petView)
	for _, child in ipairs(overlay:GetChildren()) do
		if child.Name == "Confetti" then
			child:Destroy()
		end
	end
	if not ok then
		warn("Egg hatch: " .. tostring(err))
	end
end

local function pump()
	if busy then
		return
	end
	busy = true
	while #queue > 0 do
		local item = table.remove(queue, 1)
		play(item.Egg, item.Species)
	end
	busy = false
end

function EggHatchController.Play(eggId, petId)
	table.insert(queue, { Egg = eggId, Species = petId })
	task.spawn(pump)
end

function EggHatchController.Init()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("EggHatch")
	overlay = gui:WaitForChild("Overlay")
	eggView = overlay:WaitForChild("EggView")
	petView = overlay:WaitForChild("PetView")
	title = overlay:WaitForChild("Title")
	hint = overlay:WaitForChild("Hint")
	rarityLabel = overlay:WaitForChild("Rarity")
	bonusLabel = overlay:WaitForChild("Bonus")
	flash = overlay:WaitForChild("Flash")
	templates = gui:WaitForChild("Templates")
	blur = Lighting:FindFirstChild("EggHatchBlur")
	camera(eggView)
	camera(petView)
	gui.Enabled = false
end

function EggHatchController.Start()
	local event = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PetHatched", 30)
	if event then
		event.OnClientEvent:Connect(function(data)
			if type(data) == "table" and data.Egg and data.Species then
				EggHatchController.Play(data.Egg, data.Species)
			end
		end)
	end
end

return EggHatchController
