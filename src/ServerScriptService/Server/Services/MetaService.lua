local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Data=require(script.Parent.DataService)
local Pet=require(script.Parent.PetService)
local Playtime=require(script.Parent.PlaytimeService)
local Daily=require(script.Parent.DailyRewardService)
local Shop=require(script.Parent.ShopService)
local Economy=require(RS.Shared.EconomyConfig)
local Rewards=require(RS.Shared.RewardConfig)
local Pets=require(RS.Shared.PetConfig)
local S={Last={},Busy={}}
local function remote(class,name)
 local folder=RS:FindFirstChild("Remotes") if not folder then folder=Instance.new("Folder") folder.Name="Remotes" folder.Parent=RS end
 local r=folder:FindFirstChild(name) if not r then r=Instance.new(class) r.Name=name r.Parent=folder end return r
end
function S.Snapshot(p)
 Playtime.Tick(p) local d=Data.Get(p) if not d then return nil end
 local out=Data.Copy(d) out.Receipts=nil out.RoundClaims=nil
 return out
end
function S.Push(p) if p.Parent and Data.Get(p) then S.Update:FireClient(p,S.Snapshot(p)) end end
function S.Request(p,action,payload)
 if type(action)~="string" or #action>32 then return {Ok=false,Message="Invalid request."} end
 local now=os.clock() local last=S.Last[p] or {At=now,Tokens=12}
 last.Tokens=math.min(12,last.Tokens+(now-last.At)*4) last.At=now S.Last[p]=last
 if last.Tokens<1 or S.Busy[p] then return {Ok=false,Message="Please wait a moment."} end last.Tokens-=1
 local d=Data.Get(p) if not d then return {Ok=false,Message="Progress is still loading."} end
 if Data.Closing then return {Ok=false,Message="The server is closing safely."} end
 payload=type(payload)=="table" and payload or {}
 if action=="Get" then return {Ok=true,Data=S.Snapshot(p),Config={Pets=Pets.Pets,Eggs=Pets.Eggs,Products=Shop.Catalog(),Playtime=Rewards.Playtime,Daily=Rewards.Daily},ServerTime=os.time()} end
 if action=="Leaderboards" then return {Ok=true,Data=require(script.Parent.LeaderboardService).Get()} end
 if action=="Shop" then return {Ok=true,Data=Shop.Catalog()} end
 if action=="Purchase" then
  if type(payload.Key)~="string" then return {Ok=false,Message="Choose an offer."} end
  S.Busy[p]=true local ok,result,message=pcall(Shop.Purchase,p,payload.Key) S.Busy[p]=nil
  return {Ok=ok and result or false,Message=ok and message or "Purchase is temporarily unavailable."}
 end
 local ok,msg,extra
 if action=="Daily" then ok,msg=Daily.Claim(p)
 elseif action=="Playtime" then ok,msg=Playtime.Claim(p,payload.Index)
 elseif action=="Hatch" then if type(payload.Egg)~="string" then return {Ok=false,Message="Choose an egg."} end ok,msg,extra=Pet.Hatch(p,payload.Egg)
 elseif action=="Equip" or action=="Unequip" then ok,msg=Pet.Equip(p,payload.Id,action=="Unequip")
 elseif action=="BuyHints" then
  if d.Gems<Economy.HintPackCost then ok,msg=false,"You need "..Economy.HintPackCost.." gems." else d.Gems-=Economy.HintPackCost d.Hints+=Economy.HintPackAmount Data.Sync(p) ok,msg=true,"+3 hints!" end
 elseif action=="Setting" then
  local key,value=payload.Key,payload.Value
  if key=="ReducedEffects" and type(value)=="boolean" then d.Settings[key]=value ok=true
  elseif table.find({"VoiceVolume","SfxVolume","MusicVolume"},key) and type(value)=="number" and value==value and value>=0 and value<=1 then d.Settings[key]=value ok=true
  else return {Ok=false,Message="Invalid setting."} end
  Data.Sync(p) msg="Settings saved."
 elseif action=="Quest" then
  local key=payload.Key local target=key=="Correct" and 25 or key=="Rounds" and 5 or nil
  if not target then return {Ok=false,Message="Invalid achievement."} end
  if d.Quest.Claimed[key] or d.Quest[key]<target then return {Ok=false,Message="This achievement is not ready."} end
  d.Quest.Claimed[key]=true d.Hints+=3 Data.AddGems(p,100) ok,msg=true,"Achievement claimed: +100 gems and +3 hints!"
 else return {Ok=false,Message="Unknown action."} end
 return {Ok=ok==true,Message=msg,Data=S.Snapshot(p),Pet=extra}
end
function S.Init()
 S.Update=remote("RemoteEvent","MetaUpdate") S.Notice=remote("RemoteEvent","MetaNotice") remote("RemoteEvent","PetHatched")
 local request=remote("RemoteFunction","MetaRequest") request.OnServerInvoke=S.Request
 Data.OnChanged=S.Push
 Players.PlayerRemoving:Connect(function(p) S.Last[p]=nil S.Busy[p]=nil end)
end
function S.Start()
 game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt,p)
  local action=prompt:GetAttribute("MetaAction") if type(action)~="string" then return end
  if not prompt:IsDescendantOf(workspace:FindFirstChild("Lobby")) then return end
  local hrp=p.Character and p.Character:FindFirstChild("HumanoidRootPart") local part=prompt.Parent
  if not hrp or not part:IsA("BasePart") or (hrp.Position-part.Position).Magnitude>prompt.MaxActivationDistance+4 then return end
  if action=="Daily" then local response=S.Request(p,"Daily",{}) S.Notice:FireClient(p,response.Message or "Daily rewards") else S.Notice:FireClient(p,{Open=action}) end
 end)
 task.spawn(function() while not Data.Closing do task.wait(15) for p in pairs(Data.Profiles) do S.Push(p) end end end)
end
return S
