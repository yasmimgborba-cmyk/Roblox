local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local equip = remotes:WaitForChild("EquipCompanion")
local unequip = remotes:WaitForChild("UnequipCompanion")
local notice = remotes:WaitForChild("CompanionNotice")
local defaults = ReplicatedStorage:WaitForChild("GameState"):WaitForChild("PlayerDefaults")
local templates = ServerStorage:WaitForChild("AgentArt")
local container = workspace:WaitForChild("CompanionFollowers")
local allowed = { AcidGecko = true, ToxicSlime = true, GlowMoth = true, GlowBat = true, AcidScorpion = true, SwampFrog = true }
local sessions = {}

local function removeModel(session)
    if session.model then
        session.model:Destroy()
        session.model = nil
    end
end

local function createModel(player, session)
    removeModel(session)
    local id = player:GetAttribute("CompanionPet")
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not allowed[id] or not root then return end
    local source = templates:FindFirstChild(id)
    if not source or not source:IsA("Model") then
        notice:FireClient(player, "That companion is unavailable. Please choose another.")
        return
    end
    local model = source:Clone()
    model.Name = "Companion_" .. player.UserId
    model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
    model:SetAttribute("OwnerUserId", player.UserId)
    model:SetAttribute("PetId", id)
    model:SetAttribute("Role", nil)
    model:SetAttribute("Handoff", nil)
    for _, item in ipairs(model:GetDescendants()) do
        if item:IsA("BasePart") then
            item.Anchored = true
            item.CanCollide = false
            item.CanTouch = false
            item.CanQuery = false
            item.Massless = true
        elseif item:IsA("Script") or item:IsA("LocalScript") then
            item:Destroy()
        end
    end
    model:PivotTo(root.CFrame * CFrame.new(3, -1, 4))
    session.model = model
    model.Parent = container
end

local function setup(player)
    if sessions[player] then return end
    local session = {model = nil, connections = {}}
    sessions[player] = session
    for name, value in pairs(defaults:GetAttributes()) do player:SetAttribute(name, value) end
    table.insert(session.connections, player.CharacterAdded:Connect(function(character)
        removeModel(session)
        task.spawn(function()
            local root = character:WaitForChild("HumanoidRootPart", 15)
            if root and sessions[player] == session and player.Character == character then createModel(player, session) end
        end)
    end))
    table.insert(session.connections, player.CharacterRemoving:Connect(function() removeModel(session) end))
    if player.Character then
        task.spawn(function()
            local character = player.Character
            local root = character:WaitForChild("HumanoidRootPart", 15)
            if root and sessions[player] == session and player.Character == character then createModel(player, session) end
        end)
    end
end

Players.PlayerAdded:Connect(setup)
Players.PlayerRemoving:Connect(function(player)
    local session = sessions[player]
    if not session then return end
    removeModel(session)
    for _, connection in ipairs(session.connections) do connection:Disconnect() end
    sessions[player] = nil
end)
for _, player in ipairs(Players:GetPlayers()) do setup(player) end

local function chooseCompanion(player, id)
    local session = sessions[player]
    if not session then return end
    if type(id) ~= "string" or not allowed[id] then
        notice:FireClient(player, "Choose one of the six available companions.")
        return
    end
    local template = templates:FindFirstChild(id)
    if not template or not template:IsA("Model") then
        notice:FireClient(player, "That companion is unavailable. Please choose another.")
        return
    end
    if player:GetAttribute("CompanionPet") == id and session.model then return end
    player:SetAttribute("CompanionPet", id)
    createModel(player, session)
end
equip.OnServerEvent:Connect(chooseCompanion)

-- Each physical slot selects the same free companion as the matching UI slot.
task.spawn(function()
    local lobby = workspace:WaitForChild("Lobby")
    local shops = lobby:WaitForChild("Shops")
    local petShop = shops:WaitForChild("PetShop")
    local ids = {"AcidGecko", "ToxicSlime", "GlowMoth", "GlowBat", "AcidScorpion", "SwampFrog"}
    local names = {"Acid Gecko", "Toxic Slime", "Glow Moth", "Glow Bat", "Acid Scorpion", "Swamp Frog"}
    for index, id in ipairs(ids) do
        local slot = petShop:WaitForChild("Slot" .. index)
        local stand = slot:WaitForChild("Pedestal")
        local prompt = stand:FindFirstChild("BuyPrompt")
        if not prompt or not prompt:IsA("ProximityPrompt") then
            prompt = Instance.new("ProximityPrompt")
            prompt.Name = "CompanionPrompt"
            prompt.Parent = stand
        end
        prompt.ActionText = "Equip"
        prompt.ObjectText = names[index]
        prompt.Enabled = true
        prompt.Triggered:Connect(function(player)
            if slot:GetAttribute("PetId") == id then chooseCompanion(player, id) end
        end)
    end
end)

unequip.OnServerEvent:Connect(function(player)
    local session = sessions[player]
    if not session then return end
    player:SetAttribute("CompanionPet", "")
    removeModel(session)
end)

local function targetFor(player, model)
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not root or not humanoid then return nil end
    local horizontal = root.CFrame:PointToWorldSpace(Vector3.new(3, 0, 4))
    local feet = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
    local excluded = {container}
    for _, other in ipairs(Players:GetPlayers()) do if other.Character then table.insert(excluded, other.Character) end end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = excluded
    params.RespectCanCollide = true
    local hit = workspace:Raycast(Vector3.new(horizontal.X, feet + 4, horizontal.Z), Vector3.new(0, -16, 0), params)
    local ground = hit and hit.Position.Y or feet
    local box, size = model:GetBoundingBox()
    local pivot = model:GetPivot()
    local footOffset = box.Position.Y - size.Y / 2 - pivot.Position.Y
    local petId = model:GetAttribute("PetId")
    local hover = (petId == "GlowMoth" or petId == "GlowBat") and 1.2 or 0.12
    local position = Vector3.new(horizontal.X, ground - footOffset + hover, horizontal.Z)
    return CFrame.new(position) * root.CFrame.Rotation
end

RunService.Heartbeat:Connect(function(dt)
    for player, session in pairs(sessions) do
        local model = session.model
        if model and model.Parent then
            local target = targetFor(player, model)
            if target then
                local current = model:GetPivot()
                if (current.Position - target.Position).Magnitude > 40 then current = target end
                model:PivotTo(current:Lerp(target, 1 - math.exp(-8 * math.min(dt, 0.25))))
            end
        end
    end
end)
