local TweenService = game:GetService("TweenService")

local Theme = {}

Theme.Font = Enum.Font.FredokaOne
Theme.BodyFont = Enum.Font.GothamBold

Theme.Colors = {
	Primary = Color3.fromRGB(46, 140, 255),
	PrimaryDark = Color3.fromRGB(18, 74, 170),
	Panel = Color3.fromRGB(32, 112, 230),
	PanelDark = Color3.fromRGB(14, 52, 128),
	Outline = Color3.fromRGB(10, 30, 70),
	White = Color3.fromRGB(255, 255, 255),
	Text = Color3.fromRGB(255, 255, 255),
	TextDark = Color3.fromRGB(30, 34, 52),
	Green = Color3.fromRGB(64, 214, 96),
	GreenDark = Color3.fromRGB(24, 140, 52),
	Red = Color3.fromRGB(255, 70, 70),
	RedDark = Color3.fromRGB(170, 20, 30),
	Yellow = Color3.fromRGB(255, 206, 46),
	YellowDark = Color3.fromRGB(206, 130, 0),
	Orange = Color3.fromRGB(255, 140, 30),
	Purple = Color3.fromRGB(160, 90, 255),
	PurpleDark = Color3.fromRGB(92, 40, 180),
	Gold = Color3.fromRGB(255, 200, 40),
	Silver = Color3.fromRGB(200, 210, 225),
	Bronze = Color3.fromRGB(214, 128, 64),
	Gray = Color3.fromRGB(120, 128, 146),
	Shadow = Color3.fromRGB(0, 0, 0),
}

function Theme.tween(object, time, props, style, direction)
	local tween = TweenService:Create(
		object,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		props
	)
	tween:Play()
	return tween
end

function Theme.pop(object, from)
	local scale = object:FindFirstChildOfClass("UIScale")
	if not scale then
		return nil
	end
	local base = scale:GetAttribute("Base") or 1
	scale.Scale = base * (from or 0.6)
	return Theme.tween(scale, 0.35, { Scale = base }, Enum.EasingStyle.Back)
end

function Theme.shake(object, strength)
	local origin = object.Position
	strength = strength or 8
	task.spawn(function()
		for i = 1, 6 do
			local dx = (i % 2 == 0 and 1 or -1) * strength * (1 - i / 7)
			object.Position = origin + UDim2.fromOffset(dx, 0)
			task.wait(0.035)
		end
		object.Position = origin
	end)
end

function Theme.formatTime(seconds)
	return string.format("%.2fs", seconds)
end

return Theme
