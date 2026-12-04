local Data=require(script.Parent.DataService)
local C=require(game.ReplicatedStorage.Shared.RewardConfig).Playtime
local S={Last={}}
function S.Tick(p)
 local d=Data.Get(p) if not d then return end
 local now=os.clock() local last=S.Last[p] or now S.Last[p]=now
 d.Playtime.Seconds+=math.max(0,math.min(60,now-last))
end
function S.Claim(p,index)
 S.Tick(p) local d=Data.Get(p)
 if not d or type(index)~="number" or index%1~=0 or not C[index] then return false,"Invalid reward." end
 local r=C[index] local key=tostring(index)
 if d.Playtime.Claimed[key] then return false,"Already claimed." end
 if d.Playtime.Seconds<r.Seconds then return false,"Keep playing to unlock this gift." end
 d.Playtime.Claimed[key]=true d.Hints+=r.Hints Data.AddGems(p,r.Gems)
 return true,"Playtime gift: +"..r.Gems.." gems!"
end
function S.Init() game.Players.PlayerRemoving:Connect(function(p) S.Last[p]=nil end) end
function S.Start() task.spawn(function() while not Data.Closing do task.wait(10) for p in pairs(Data.Profiles) do S.Tick(p) end end end) end
return S
