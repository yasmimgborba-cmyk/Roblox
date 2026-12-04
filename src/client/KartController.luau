-- Kart do jogador: o cliente é dono da rede do kart e roda a física localmente
-- (resposta imediata). O servidor valida velocidade, checkpoints e itens.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KartConfig = require(ReplicatedStorage.Shared.Config.KartConfig)
local KartPhysics = require(ReplicatedStorage.Shared.Modules.KartPhysics)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local KartEvent = Remotes:WaitForChild("KartEvent") :: RemoteEvent
local RaceState = Remotes:WaitForChild("RaceState") :: RemoteEvent
local ItemRemote = Remotes:WaitForChild("ItemRemote") :: RemoteEvent

local player = Players.LocalPlayer

local KartController = {}
KartController.Kart = nil :: Model?
KartController.Physics = nil
KartController.Racing = false

local Input
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local DRIFT_COLORS = {
	Color3.fromRGB(110, 190, 255),
	Color3.fromRGB(255, 160, 40),
	Color3.fromRGB(200, 90, 255),
}

local function teardown()
	KartController.Kart = nil
	KartController.Physics = nil
	KartController.Racing = false
	Input.SetEnabled(false)
end

local function setup(kart: Model, classId: string)
	local chassis = kart:WaitForChild("Chassis", 10)
	if not chassis then
		return
	end
	kart.PrimaryPart = chassis :: BasePart
	rayParams.FilterDescendantsInstances = { workspace:WaitForChild("Map") }
	local stats = KartConfig.Classes[classId] or KartConfig.Classes[KartConfig.Default]
	KartController.Kart = kart
	KartController.Physics = KartPhysics.new(kart, stats, rayParams)
	Input.SetEnabled(true)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
end

local function updateEffects(phys)
	local chassis = phys.Root
	local level = phys.DriftLevel
	for _, a in chassis:GetChildren() do
		if a.Name == "DriftAttachment" then
			local e = a:FindFirstChild("DriftSparks") :: ParticleEmitter
			if e then
				e.Enabled = phys.Drifting and level > 0
				if level > 0 then
					e.Color = ColorSequence.new(DRIFT_COLORS[level])
				end
			end
		elseif a.Name == "ExhaustAttachment" then
			local e = a:FindFirstChild("BoostFire") :: ParticleEmitter
			if e then
				e.Enabled = phys:IsBoosting()
			end
		end
	end
end

function KartController.Init(inputController)
	Input = inputController

	KartEvent.OnClientEvent:Connect(function(kind, a, b)
		local phys = KartController.Physics
		if kind == "Assigned" then
			setup(a, b)
		elseif kind == "Hit" and phys then
			phys:ApplyHit()
		elseif kind == "Boost" and phys then
			phys:ApplyBoost(a, b)
		elseif kind == "Respawned" and phys then
			task.delay(0.15, function()
				if KartController.Physics == phys then
					phys:ResetFromCFrame()
				end
			end)
		end
	end)

	RaceState.OnClientEvent:Connect(function(state)
		if state == "Racing" then
			KartController.Racing = true
		elseif state == "Lobby" or state == "Results" or state == "Setup" then
			teardown()
		end
	end)

	Input.ItemPressed:Connect(function()
		if KartController.Racing then
			ItemRemote:FireServer("Use")
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		local phys = KartController.Physics
		local kart = KartController.Kart
		if not phys or not kart or not kart.Parent then
			return
		end
		if KartController.Racing then
			phys:Step(dt, Input.Get())
		end
		updateEffects(phys)
	end)

	-- Personagem renasceu durante a corrida: o servidor senta de novo, só
	-- precisamos bloquear o pulo outra vez
	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid") :: Humanoid
		if KartController.Kart then
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		end
	end)
end

return KartController
