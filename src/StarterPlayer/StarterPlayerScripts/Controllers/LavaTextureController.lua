local S={}
local Run=game:GetService("RunService")
local Players=game:GetService("Players")
function S.Init()
 S.Surface=workspace:WaitForChild("Arena"):WaitForChild("Lava"):WaitForChild("Surface")
 S.Textures={}
 for _,v in ipairs(S.Surface:GetChildren()) do if v:IsA("Texture") then table.insert(S.Textures,v) end end
 local function visibility() for _,v in ipairs(S.Textures) do v.Transparency=S.Surface.Transparency>=.99 and 1 or 0 end end
 S.Surface:GetPropertyChangedSignal("Transparency"):Connect(visibility)
 visibility()
end
function S.Start()
 local elapsed=0 local tickAt=0
 Run.Heartbeat:Connect(function(dt)
  elapsed+=dt if elapsed<tickAt then return end tickAt=elapsed+.06
  if S.Surface.Transparency>=.99 then return end
  local reduced=Players.LocalPlayer:GetAttribute("ReducedEffects")==true
  for _,v in ipairs(S.Textures) do v.OffsetStudsU=reduced and 0 or elapsed*.18%64 v.OffsetStudsV=reduced and 0 or elapsed*.11%64 end
 end)
end
return S

