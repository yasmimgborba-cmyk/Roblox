-- Câmera em terceira pessoa atrás do kart, suave, com FOV dinâmico.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local CameraController = {}

local Kart
local camPos: Vector3? = nil
local camDir = Vector3.new(0, 0, -1)
local fov = 70

local function restoreDefault(camera: Camera)
	if camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			camera.CameraSubject = hum
		end
	end
	camPos = nil
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	local phys = Kart.Physics
	local kart = Kart.Kart
	local chassis = kart and kart.PrimaryPart
	if not phys or not chassis or not chassis.Parent then
		restoreDefault(camera)
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local yaw = (phys.SpinTime > 0) and phys.SpinBaseYaw or (phys.Yaw + phys.Slip * 0.5)
	local wantDir = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local a = 1 - math.exp(-6 * dt)
	camDir = camDir:Lerp(wantDir, a)
	if camDir.Magnitude < 1e-3 then
		camDir = wantDir
	end
	camDir = camDir.Unit

	local speed = math.max(phys.Speed, 0)
	local dist = 15 + speed * 0.035
	local height = 6.5
	local target = chassis.Position + Vector3.new(0, 2, 0)
	local desired = target - camDir * dist + Vector3.new(0, height, 0)
	if not camPos or (camPos - desired).Magnitude > 80 then
		camPos = desired
	end
	camPos = camPos:Lerp(desired, 1 - math.exp(-12 * dt))
	camera.CFrame = CFrame.lookAt(camPos, target + camDir * 8)

	local wantFov = 70 + speed * 0.12 + (phys:IsBoosting() and 10 or 0)
	fov += (wantFov - fov) * (1 - math.exp(-5 * dt))
	camera.FieldOfView = fov
end

function CameraController.Init(kartController)
	Kart = kartController
	RunService:BindToRenderStep("BaconKartCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraController
