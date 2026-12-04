local Data=require(script.Parent.DataService)
local C=require(game.ReplicatedStorage.Shared.RewardConfig).Daily
local S={}
function S.Claim(p)
 local d=Data.Get(p) if not d then return false,"Progress is still loading." end
 local now=os.time() if now-d.Daily.LastClaim<C.Cooldown then return false,"Your next daily gift is not ready yet." end
 local streak=(now-d.Daily.LastClaim<2*C.Cooldown) and d.Daily.Streak+1 or 1
 d.Daily.LastClaim=now d.Daily.Streak=streak d.Hints+=1
 local amount=C.Gems[(streak-1)%#C.Gems+1]
 if streak%7==0 then d.SeenPets.Sprout=true local uid=game:GetService("HttpService"):GenerateGUID(false) d.Pets[uid]={Id=uid,Species="Sprout"} end
 Data.AddGems(p,amount)
 return true,"Daily gift: +"..amount.." gems and +1 hint!"
end
function S.Init() end
function S.Start() end
return S
