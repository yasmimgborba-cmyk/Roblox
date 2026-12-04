local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local H = require(ReplicatedStorage:WaitForChild("UIHelpers"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local equipRemote = remotes:WaitForChild("EquipCompanion")
local unequipRemote = remotes:WaitForChild("UnequipCompanion")
local noticeRemote = remotes:WaitForChild("CompanionNotice")

local function section(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if not ok then warn("UI section " .. name .. ": " .. err) end
end

-- Flat toxic containment: charcoal-blue instrument panels, crisp outlines and compact industrial labels.
-- Palette: blue-charcoal containment surfaces, pale steel text, hazard-amber actions, toxic-lime selected status and red warning.
local sheet = H.sheet("CompanionStyle", {
    Surface = Color3.fromRGB(25, 34, 48), SurfaceRaised = Color3.fromRGB(42, 54, 70),
    SurfaceSunken = Color3.fromRGB(17, 26, 38), Text = Color3.fromRGB(245, 247, 250),
    TextMuted = Color3.fromRGB(194, 205, 218), Accent = Color3.fromRGB(255, 197, 66),
    AccentStrong = Color3.fromRGB(211, 146, 24), OnAccent = Color3.fromRGB(30, 27, 18),
    Secondary = Color3.fromRGB(55, 69, 87), Positive = Color3.fromRGB(187, 240, 102),
    Danger = Color3.fromRGB(255, 119, 111), Highlight = Color3.fromRGB(255, 219, 126),
    Border = Color3.fromRGB(102, 121, 141), Radius = UDim.new(0, 8),
    PadSm = UDim.new(0, 8), PadMd = UDim.new(0, 12),
    FontDisplay = Font.new("rbxasset://fonts/families/Oswald.json"),
    FontBody = Font.new("rbxasset://fonts/families/RobotoCondensed.json")
})
local layoutRule = H.rule(sheet, ".Layout", {BackgroundTransparency = 1})
local rootRule = H.rule(sheet, ".Root", {BackgroundTransparency = 1})
H.pad(rootRule, "$PadMd")
local panelRule = H.rule(sheet, ".Panel", {BackgroundColor3 = "$Surface", BackgroundTransparency = 0, BorderSizePixel = 0})
H.pad(panelRule, "$PadMd")
H.rule(panelRule, "::UICorner", {CornerRadius = "$Radius"})
H.rule(panelRule, "::UIStroke", {Color = "$Border", Thickness = 1, BorderStrokePosition = Enum.BorderStrokePosition.Inner})
local scrollRule = H.rule(sheet, ".Scroll", {BackgroundTransparency = 1, ScrollBarImageColor3 = "$Border", BorderSizePixel = 0})
H.pad(scrollRule, "$PadSm")
H.rule(sheet, ".Word", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = "$FontBody", TextSize = 17})
H.rule(sheet, ".Title", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = "$FontDisplay", TextSize = 24})
H.rule(sheet, ".Muted", {BackgroundTransparency = 1, TextColor3 = "$TextMuted", FontFace = "$FontBody", TextSize = 16})
H.rule(sheet, ".Icon", {BackgroundTransparency = 1, TextColor3 = "$Text"})
local hintRule = H.rule(sheet, ".Hint", {BackgroundColor3 = "$SurfaceSunken", BackgroundTransparency = 0, TextColor3 = "$Text", FontFace = "$FontBody", TextSize = 14})
H.pad(hintRule, 4)
H.rule(hintRule, "::UICorner", {CornerRadius = UDim.new(0, 4)})
local buttonRule = H.rule(sheet, ".Button", {BackgroundColor3 = "$Secondary", BackgroundTransparency = 0, BorderSizePixel = 0, AutoButtonColor = false})
H.pad(buttonRule, "$PadMd")
H.rule(buttonRule, "::UICorner", {CornerRadius = "$Radius"})
H.rule(buttonRule, "::UIStroke", {Color = "$Border", Thickness = 1, BorderStrokePosition = Enum.BorderStrokePosition.Inner})
H.rule(buttonRule, "> .Word", {TextColor3 = "$Text", FontFace = "$FontBody", TextSize = 17}, 1)
H.rule(buttonRule, "> .Icon", {TextColor3 = "$Text"}, 1)
H.rule(buttonRule, "> .Hint", {TextColor3 = "$Text"}, 1)
H.rule(sheet, ".Button:Hover", {BackgroundColor3 = "$SurfaceRaised"}, 2)
H.rule(sheet, ".Button:Press", {BackgroundColor3 = "$SurfaceSunken"}, 2)
H.rule(sheet, ".Button.Selected", {BackgroundColor3 = "$Accent"}, 3)
H.rule(sheet, ".Button.Selected > .Word", {TextColor3 = "$OnAccent"}, 4)
H.rule(sheet, ".Button.Selected > .Icon", {TextColor3 = "$OnAccent"}, 4)
H.rule(sheet, ".Button.Selected:Hover", {BackgroundColor3 = "$AccentStrong"}, 5)
H.rule(sheet, ".Button.Selected:Press", {BackgroundColor3 = "$AccentStrong"}, 5)
local chipRule = H.rule(sheet, ".Chip", {BackgroundColor3 = "$Surface", BackgroundTransparency = 0, BorderSizePixel = 0})
H.pad(chipRule, "$PadSm")
H.rule(chipRule, "::UICorner", {CornerRadius = "$Radius"})
H.rule(chipRule, "::UIStroke", {Color = "$Border", Thickness = 1})
H.rule(sheet, ".Value", {BackgroundTransparency = 1, TextColor3 = "$Text", FontFace = "$FontBody", TextSize = 18})
H.rule(sheet, ".Scrim", {BackgroundColor3 = "$SurfaceSunken", BackgroundTransparency = 0.3, BorderSizePixel = 0, TextTransparency = 1, AutoButtonColor = false})

local dialog, openButton, toastLabel, toastFrame
local choices = {}
local petNames = {AcidGecko = "Acid Gecko", ToxicSlime = "Toxic Slime", GlowMoth = "Glow Moth", GlowBat = "Glow Bat", AcidScorpion = "Acid Scorpion", SwampFrog = "Swamp Frog"}
local function currentPet()
    local id = player:GetAttribute("CompanionPet")
    return type(id) == "string" and id or ""
end
local function refreshPets()
    local selected = currentPet()
    for id, entry in pairs(choices) do
        local equipped = selected == id
        entry.word.Text = entry.name .. (equipped and "  ·  Equipped" or "")
        if equipped then entry.button:AddTag("Selected") else entry.button:RemoveTag("Selected") end
    end
end
local function openPets()
    if dialog then dialog.toggle() end
end
local function closePets()
    if dialog then dialog.close() end
end

section("Companion HUD", function()
    local gui = H.screen("CompanionHUD", 5, nil, sheet)
    local root = H.new("Frame", "Root", gui, "Root", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local under = H.new("Frame", "UnderBar", root, "Layout", {Size = UDim2.new(0.45, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y})
    H.list(under, false, 12)
    local strip = H.topBar(sheet, under)
    openButton = H.button(strip.row, "Companions", {text = "Pets", icon = "heart", tag = "Button", height = 44, key = Enum.KeyCode.P, gamepad = Enum.KeyCode.DPadUp, onPress = openPets})
    openButton.LayoutOrder = 51
    local toast = H.new("Frame", "Notice", under, "Chip", {LayoutOrder = 1, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), Visible = false})
    toastFrame = toast
    toastLabel = H.label(toast, "Message", "", {tag = "Word", wrap = 220})
    H.keepClearOfTouch(toast, function(over) if over then toast.Visible = false end end)
end)

section("Companion menu", function()
    local scrimGui = H.screen("CompanionScrim", 19, Enum.ScreenInsets.None, sheet)
    local scrim = H.new("TextButton", "Scrim", scrimGui, "Scrim", {Size = UDim2.fromScale(1, 1), Text = "", Visible = false})
    local gui = H.screen("CompanionMenu", 20, nil, sheet)
    local root = H.new("Frame", "Root", gui, "Root", {Size = UDim2.fromScale(1, 1)})
    H.consoleScale(root)
    local panel = H.new("Frame", "CompanionPanel", root, "Panel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false})
    local header = H.new("Frame", "Header", panel, "Layout", {Size = UDim2.new(1, 0, 0, 48)})
    local headerList = H.list(header, true, 12)
    headerList.VerticalAlignment = Enum.VerticalAlignment.Center
    local title = H.label(header, "Title", "Companion Pets", {tag = "Title", order = 1})
    local flex = Instance.new("UIFlexItem")
    flex.FlexMode = Enum.UIFlexMode.Fill
    flex.Parent = title
    local close = H.button(header, "Close", {icon = "x", tag = "Button", height = 44, key = Enum.KeyCode.P, gamepad = Enum.KeyCode.ButtonB, onPress = closePets})
    close.LayoutOrder = 2
    local scroll = H.new("ScrollingFrame", "PetsList", panel, "Scroll", {Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 1, -116), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, ScrollBarThickness = 5})
    H.list(scroll, false, 12)
    H.label(scroll, "Intro", "Choose one free cosmetic companion.", {tag = "Muted", wrap = 310, order = 1})
    local first
    for index, id in ipairs({"AcidGecko", "ToxicSlime", "GlowMoth", "GlowBat", "AcidScorpion", "SwampFrog"}) do
        local name = tostring(index) .. "  ·  " .. petNames[id]
        local button, _, word = H.button(scroll, id, {text = name, tag = "Button", height = 48, onPress = function() equipRemote:FireServer(id) end})
        button.LayoutOrder = index + 1
        button.AutomaticSize = Enum.AutomaticSize.None
        button.Size = UDim2.new(1, 0, 0, 48)
        choices[id] = {button = button, word = word, name = name}
        if not first then first = button end
    end
    local footer = H.new("Frame", "Footer", panel, "Layout", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 48)})
    H.button(footer, "Unequip", {text = "Unequip", tag = "Button", height = 44, key = Enum.KeyCode.Return, onPress = function() unequipRemote:FireServer() end})
    local function fitPanel()
        local size = gui.AbsoluteSize
        local width = math.max(180, math.min(440, size.X - 24))
        local height = math.max(120, math.min(530, size.Y - 24))
        panel.Size = UDim2.fromOffset(width, height)
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPanel)
    fitPanel()
    dialog = H.dialog(panel, {scrim = scrim, first = first, freeze = true, onOpen = refreshPets})
    player:GetAttributeChangedSignal("CompanionPet"):Connect(refreshPets)
    refreshPets()
end)

section("Companion notices", function()
    local serial = 0
    noticeRemote.OnClientEvent:Connect(function(message)
        if type(message) ~= "string" or not toastLabel or not toastFrame then return end
        serial += 1
        local this = serial
        toastLabel.Text = string.sub(message, 1, 160)
        toastFrame.Visible = true
        task.delay(3, function()
            if serial == this and toastFrame then toastFrame.Visible = false end
        end)
    end)
end)
