local Config=require(script.Parent:WaitForChild("PetConfig"))
local V={}
local assets=game:GetService("ReplicatedStorage"):WaitForChild("Assets",10)
local library=assets and assets:WaitForChild("Pets",10)

local function cloneModel(id,p)
    local source=library and p.Model and library:FindFirstChild(p.Model)
    if not source then return nil end
    local model=source:Clone()
    model.Name=p.Name or tostring(id)
    model:SetAttribute("Species",tostring(id))
    for _,d in ipairs(model:GetDescendants()) do
        if d:IsA("BasePart") then
            d.Anchored=true d.CanCollide=false d.CanTouch=false d.CanQuery=false d.CastShadow=false d.Massless=true
        elseif d:IsA("Script") or d:IsA("LocalScript") then
            d:Destroy()
        end
    end
    if not model.PrimaryPart then
        model.PrimaryPart=model:FindFirstChild("Body") or model:FindFirstChildWhichIsA("BasePart",true)
    end
    model:PivotTo(CFrame.identity)
    return model
end

function V.Icon(id)
    local p=Config.Pets[id]
    return p and p.Icon or nil
end
function V.Create(idOrDefinition)
    local id,p
    if type(idOrDefinition)=="table" then
        p=idOrDefinition
        for key,definition in pairs(Config.Pets) do if definition.Name==p.Name then id=key break end end
        id=id or p.Species or p.Id or "Sprout"
    else
        id=idOrDefinition
        p=Config.Pets[id]
    end
    if not p then return nil end
    return cloneModel(id,Config.Pets[id] or p)
end
return V
