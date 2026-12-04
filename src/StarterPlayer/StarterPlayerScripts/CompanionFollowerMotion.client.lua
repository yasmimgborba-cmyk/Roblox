local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local container = workspace:WaitForChild("CompanionFollowers")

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
    return CFrame.new(horizontal.X, ground - footOffset + hover, horizontal.Z) * root.CFrame.Rotation
end

RunService.RenderStepped:Connect(function(dt)
    for _, model in ipairs(container:GetChildren()) do
        if model:IsA("Model") then
            local ownerId = model:GetAttribute("OwnerUserId")
            local owner = type(ownerId) == "number" and Players:GetPlayerByUserId(ownerId)
            if owner then
                local target = targetFor(owner, model)
                if target then
                    local current = model:GetPivot()
                    if (current.Position - target.Position).Magnitude > 40 then current = target end
                    model:PivotTo(current:Lerp(target, 1 - math.exp(-8 * math.min(dt, 0.25))))
                end
            end
        end
    end
end)
