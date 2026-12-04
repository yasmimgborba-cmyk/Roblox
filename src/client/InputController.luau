-- Entrada unificada: teclado, controle (gamepad) e botões de toque no celular.
-- PC: W/↑ acelera, S/↓ freia, A/D direção, Shift drift, Espaço item.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local InputController = {}
InputController.Enabled = false

local itemEvent = Instance.new("BindableEvent")
InputController.ItemPressed = itemEvent.Event

local keys = { forward = false, back = false, left = false, right = false, drift = false }
local touch = { forward = false, back = false, left = false, right = false, drift = false }
local pad = { throttle = 0, brake = 0, steer = 0, drift = false }

local mobileGui: ScreenGui? = nil
local PRIORITY = Enum.ContextActionPriority.High.Value + 100
local SINK = Enum.ContextActionResult.Sink

local function setControlsModule(enabled: boolean)
	local ok, controls = pcall(function()
		local pm = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
		return pm:GetControls()
	end)
	if ok and controls then
		if enabled then
			controls:Enable()
		else
			controls:Disable()
		end
	end
end

local function keyHandler(field: string)
	return function(_, state)
		keys[field] = state == Enum.UserInputState.Begin
		return SINK
	end
end

local function bindAll()
	ContextActionService:BindActionAtPriority("BK_Forward", keyHandler("forward"), false, PRIORITY, Enum.KeyCode.W, Enum.KeyCode.Up)
	ContextActionService:BindActionAtPriority("BK_Back", keyHandler("back"), false, PRIORITY, Enum.KeyCode.S, Enum.KeyCode.Down)
	ContextActionService:BindActionAtPriority("BK_Left", keyHandler("left"), false, PRIORITY, Enum.KeyCode.A, Enum.KeyCode.Left)
	ContextActionService:BindActionAtPriority("BK_Right", keyHandler("right"), false, PRIORITY, Enum.KeyCode.D, Enum.KeyCode.Right)
	ContextActionService:BindActionAtPriority(
		"BK_Drift",
		keyHandler("drift"),
		false,
		PRIORITY,
		Enum.KeyCode.LeftShift,
		Enum.KeyCode.RightShift
	)
	ContextActionService:BindActionAtPriority("BK_Item", function(_, state)
		if state == Enum.UserInputState.Begin then
			itemEvent:Fire()
		end
		return SINK
	end, false, PRIORITY, Enum.KeyCode.Space, Enum.KeyCode.E, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonX)

	-- Controle
	ContextActionService:BindActionAtPriority("BK_PadThrottle", function(_, state, obj)
		pad.throttle = state == Enum.UserInputState.End and 0 or obj.Position.Z
		return SINK
	end, false, PRIORITY, Enum.KeyCode.ButtonR2)
	ContextActionService:BindActionAtPriority("BK_PadBrake", function(_, state, obj)
		pad.brake = state == Enum.UserInputState.End and 0 or obj.Position.Z
		return SINK
	end, false, PRIORITY, Enum.KeyCode.ButtonL2)
	ContextActionService:BindActionAtPriority("BK_PadSteer", function(_, state, obj)
		local x = state == Enum.UserInputState.End and 0 or obj.Position.X
		pad.steer = math.abs(x) > 0.15 and x or 0
		return SINK
	end, false, PRIORITY, Enum.KeyCode.Thumbstick1)
	ContextActionService:BindActionAtPriority("BK_PadDrift", function(_, state)
		pad.drift = state == Enum.UserInputState.Begin
		return SINK
	end, false, PRIORITY, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonB)
end

local function unbindAll()
	for _, name in { "BK_Forward", "BK_Back", "BK_Left", "BK_Right", "BK_Drift", "BK_Item", "BK_PadThrottle", "BK_PadBrake", "BK_PadSteer", "BK_PadDrift" } do
		ContextActionService:UnbindAction(name)
	end
	for k in keys do
		keys[k] = false
	end
	for k in touch do
		touch[k] = false
	end
	pad.throttle, pad.brake, pad.steer, pad.drift = 0, 0, 0, false
end

local function touchButton(parent: Instance, text: string, pos: UDim2, size: number, color: Color3, onDown, onUp)
	local b = Instance.new("TextButton")
	b.Text = text
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.25
	b.AutoButtonColor = false
	b.Size = UDim2.fromOffset(size, size)
	b.Position = pos
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = b
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			b.BackgroundTransparency = 0
			onDown()
		end
	end)
	b.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			b.BackgroundTransparency = 0.25
			if onUp then
				onUp()
			end
		end
	end)
	b.Parent = parent
	return b
end

local function buildMobileControls()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MobileControls"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local function hold(field)
		return function()
			touch[field] = true
		end, function()
			touch[field] = false
		end
	end
	local d, u
	d, u = hold("left")
	touchButton(gui, "◀", UDim2.new(0, 70, 1, -80), 90, Color3.fromRGB(80, 80, 110), d, u)
	d, u = hold("right")
	touchButton(gui, "▶", UDim2.new(0, 175, 1, -80), 90, Color3.fromRGB(80, 80, 110), d, u)
	d, u = hold("forward")
	touchButton(gui, "GO", UDim2.new(1, -80, 1, -90), 105, Color3.fromRGB(60, 190, 90), d, u)
	d, u = hold("back")
	touchButton(gui, "■", UDim2.new(1, -185, 1, -60), 70, Color3.fromRGB(200, 70, 70), d, u)
	d, u = hold("drift")
	touchButton(gui, "DRIFT", UDim2.new(1, -170, 1, -165), 80, Color3.fromRGB(240, 150, 40), d, u)
	touchButton(gui, "ITEM", UDim2.new(1, -75, 1, -210), 80, Color3.fromRGB(120, 120, 230), function()
		itemEvent:Fire()
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

function InputController.Init()
	if UserInputService.TouchEnabled then
		mobileGui = buildMobileControls()
	end
end

function InputController.SetEnabled(enabled: boolean)
	if InputController.Enabled == enabled then
		return
	end
	InputController.Enabled = enabled
	if enabled then
		bindAll()
	else
		unbindAll()
	end
	setControlsModule(not enabled)
	if mobileGui then
		mobileGui.Enabled = enabled
	end
end

function InputController.Get()
	local throttle = 0
	if keys.forward or touch.forward then
		throttle += 1
	end
	if keys.back or touch.back then
		throttle -= 1
	end
	throttle = math.clamp(throttle + pad.throttle - pad.brake, -1, 1)

	local steer = 0
	if keys.left or touch.left then
		steer -= 1
	end
	if keys.right or touch.right then
		steer += 1
	end
	steer = math.clamp(steer + pad.steer, -1, 1)

	return {
		Throttle = throttle,
		Steer = steer,
		Drift = keys.drift or touch.drift or pad.drift,
	}
end

return InputController
