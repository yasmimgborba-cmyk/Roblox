local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local HttpService=game:GetService("HttpService")
local RunService=game:GetService("RunService")
local localPlayer=Players.LocalPlayer
local M={}
local definitions={}
local records={}
local container
local started=false
local PetVisuals
local Config={}

local function build(id,index)
    local p=definitions[id]
    if not p then return nil end
    local model=PetVisuals.Create(id)
    if not model then return nil end
    pcall(function() model:ScaleTo(model:GetScale()*(Config.FollowScale or 1.6)) end)
    model:PivotTo(CFrame.new(0,-500-index*5,0))
    model.Parent=container
    return model
end
local function clearPets(record)
    for _,pet in ipairs(record.Models) do pet:Destroy() end
    record.Models={}
end
local function refresh(p)
    local record=records[p]
    if not record then return end
    clearPets(record)
    local raw=p:GetAttribute("EquippedPets")
    if type(raw)~="string" or #raw>2000 then return end
    local ok,ids=pcall(HttpService.JSONDecode,HttpService,raw)
    if not ok or type(ids)~="table" then return end
    for i,id in ipairs(ids) do
        if i>3 then break end
        if type(id)=="string" and definitions[id] then
            local model=build(id,i)
            if model then table.insert(record.Models,model) end
        end
    end
end
local function add(p)
    if records[p] then return end
    local record={Models={},Connection=nil,CompanionConnection=nil}
    records[p]=record
    record.Connection=p:GetAttributeChangedSignal("EquippedPets"):Connect(function() refresh(p) end)
    record.CompanionConnection=p:GetAttributeChangedSignal("CompanionPet"):Connect(function() refresh(p) end)
    refresh(p)
end
local function remove(p)
    local record=records[p]
    if not record then return end
    clearPets(record)
    if record.Connection then record.Connection:Disconnect() end
    if record.CompanionConnection then record.CompanionConnection:Disconnect() end
    records[p]=nil
end
function M:Init()
    if container then return end
    Config=require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PetConfig"))
    definitions=Config.Pets
    PetVisuals=require(ReplicatedStorage.Shared:WaitForChild("PetVisuals"))
    container=Instance.new("Folder")
    container.Name="LocalCompanions"
    container.Parent=workspace
end
function M:Start()
    if started then return end
    started=true
    if not container then self:Init() end
    for _,p in ipairs(Players:GetPlayers()) do add(p) end
    Players.PlayerAdded:Connect(add)
    Players.PlayerRemoving:Connect(remove)
    RunService.RenderStepped:Connect(function(dt)
        local camera=workspace.CurrentCamera
        if not camera then return end
        local reduced=localPlayer:GetAttribute("ReducedEffects")==true
        local now=os.clock()
        for p,record in pairs(records) do
            local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            local visible=root and (root.Position-camera.CFrame.Position).Magnitude<160
            for i,model in ipairs(record.Models) do
                if visible then
                    if not model.Parent then model.Parent=container end
                    local count=#record.Models
                    local x=(i-(count+1)/2)*3.6
                    local bob=reduced and 0 or math.sin(now*3.1+i*1.7)*.22
                    local def=definitions[model:GetAttribute("Species")]
                    local lift=def and def.Flying and 1.4 or 0
                    local target=root.CFrame*CFrame.new(x,-0.6+lift+bob,4.6+math.abs(x)*.2)
                    local current=model:GetPivot()
                    if (current.Position-target.Position).Magnitude>40 then current=target end
                    model:PivotTo(current:Lerp(target,1-math.exp(-dt*8)))
                elseif model.Parent then
                    model.Parent=nil
                end
            end
        end
    end)
end
return M
