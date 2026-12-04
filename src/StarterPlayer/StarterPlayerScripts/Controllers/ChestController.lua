local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local ChestController = {}

local player = Players.LocalPlayer
local chest, lid, hinge, burst, sparkle, glow, gem
local lidParts = {}
local angle = 0
local burstUntil = 0
local nextPuff = 0

local function setLid(a)
	local pivot = hinge * CFrame.Angles(-a, 0, 0)
	for part, offset in pairs(lidParts) do
		part.CFrame = pivot * offset
	end
end

local function celebrate()
	burstUntil = os.clock() + 2.4
	if burst then
		burst:Emit(60)
	end
end

function ChestController.Init()
	local ok = pcall(function()
		chest = workspace:WaitForChild("Lobby", 10):WaitForChild("Environment", 10):WaitForChild("RewardsAndPets", 10):WaitForChild("TreasureChest", 10)
	end)
	if not ok or not chest then
		chest = nil
		return
	end
	lid = chest:WaitForChild("Lid")
	hinge = chest:GetAttribute("Hinge") or lid.PrimaryPart.CFrame
	for _, part in ipairs(lid:GetDescendants()) do
		if part:IsA("BasePart") then
			lidParts[part] = hinge:ToObjectSpace(part.CFrame)
		end
	end
	local fx = chest:FindFirstChild("FX")
	local attachment = fx and fx:FindFirstChild("Burst")
	burst = attachment and attachment:FindFirstChild("Coins")
	sparkle = attachment and attachment:FindFirstChild("Sparkle")
	local inner = chest:FindFirstChild("InnerGlow")
	glow = inner and inner:FindFirstChild("Glow")
	gem = lid:FindFirstChild("Gem")
end

function ChestController.Start()
	if not chest then
		return
	end
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:IsDescendantOf(chest) then
			celebrate()
		end
	end)
	local body = chest.PrimaryPart
	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera or (camera.CFrame.Position - body.Position).Magnitude > 160 then
			return
		end
		local now = os.clock()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local near = root and (root.Position - body.Position).Magnitude < 14
		local target
		if now < burstUntil then
			target = math.rad(105)
		elseif near then
			target = math.rad(28) + math.sin(now * 3) * math.rad(3)
		else
			target = math.max(0, math.sin(now * 1.4)) ^ 6 * math.rad(14)
		end
		angle += (target - angle) * (1 - math.exp(-dt * 7))
		setLid(angle)
		if glow then
			glow.Brightness = 0.4 + angle * 2.2
		end
		if gem then
			gem.Color = Color3.fromHSV((now * 0.08) % 1, 0.55, 1)
		end
		if now > nextPuff and angle > math.rad(8) and sparkle then
			nextPuff = now + 1.2
			sparkle:Emit(6)
		end
	end)
end

return ChestController
