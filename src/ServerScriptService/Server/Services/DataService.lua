local Players=game:GetService("Players")
local DS=game:GetService("DataStoreService")
local Http=game:GetService("HttpService")
local Run=game:GetService("RunService")
local C=require(game.ReplicatedStorage.Shared.EconomyConfig)
local S={Profiles={},Ready={},Saving={},Closing=false}
local owner=game.JobId~="" and game.JobId or Http:GenerateGUID(false)
local storeOk,store=pcall(function() return DS:GetDataStore(C.DataStoreName) end)
if not storeOk then warn("Type or Die: DataStore unavailable ("..tostring(store)..")") store=nil end
local function copy(t) local r={} for k,v in pairs(t) do r[k]=type(v)=="table" and copy(v) or v end return r end
local function defaults()
 return {Version=1,Gems=C.StartingGems,Wins=0,Hints=C.StartingHints,Restores=1,ExtraBlocks=1,Pets={},Equipped={},SeenPets={},Settings={VoiceVolume=1,SfxVolume=.65,MusicVolume=.25,ReducedEffects=false},Stats={Rounds=0,Correct=0,TotalAnswers=0,TotalTime=0,Fastest=0,HighestTower=0,TotalGems=0,Streak=0,BestStreak=0},Weekly={Period=math.floor((os.time()-345600)/604800),Wins=0,Answers=0},Daily={LastClaim=0,Streak=0},Playtime={Seconds=0,Claimed={}},Quest={Correct=0,Rounds=0,Claimed={}},Receipts={},Entitlements={},RoundClaims={},OwnedSkins={Classic=true},EquippedSkin="Classic",OwnedAnims={Cheer=true},EquippedAnim="Cheer",ShopPetBuys={},PowerTokens={Nuke=0,Blocks10=0}}
end
local function reconcile(d,t) for k,v in pairs(t) do if d[k]==nil then d[k]=copy({v})[1] elseif type(v)=="table" and type(d[k])=="table" then reconcile(d[k],v) end end end
function S.Get(p) return S.Profiles[p] end
function S.WaitFor(p,timeout) local untilTime=os.clock()+(timeout or 15) repeat if S.Profiles[p] then return S.Profiles[p] end task.wait(.1) until not p.Parent or os.clock()>untilTime return nil end
function S.Sync(p)
 local d=S.Get(p) if not d then return end
 for _,k in ipairs({"Gems","Wins","Hints","Restores","ExtraBlocks"}) do p:SetAttribute(k,d[k]) end
 p:SetAttribute("HardUnlocked",d.Wins>=C.HardUnlockWins)
 for k,v in pairs(d.Settings) do p:SetAttribute(k,v) end
 local ls=p:FindFirstChild("leaderstats") if ls then ls.Wins.Value=d.Wins ls.Gems.Value=d.Gems end
 if S.OnChanged then S.OnChanged(p) end
end
function S.ConsumeItem(p,key,n)
 if not table.find({"Hints","Restores","ExtraBlocks"},key) or type(n)~="number" or n%1~=0 or n<1 then return false end
 local d=S.Get(p) if not d or d[key]<n or S.Closing then return false end d[key]-=n S.Sync(p) return true
end
function S.AddGems(p,n)
 local d=S.Get(p) if not d then return false end n=math.max(0,math.floor(n)) d.Gems+=n d.Stats.TotalGems+=n S.Sync(p) return true
end
function S.Load(p)
 local loaded,err
 if not store then
  if Run:IsStudio() then loaded=defaults() S.Ready[p]="Volatile" warn("Type or Die: unpublished Studio file, using a temporary profile that will not save")
  else if p.Parent then p:Kick("Data is unavailable right now. Please rejoin.") end return end
 end
 for attempt=1,loaded and 0 or 4 do
  local ok,result=pcall(function() return store:UpdateAsync("u_"..p.UserId,function(old)
   local now=os.time()
   if old and old.Lock and old.Lock.Owner~=owner and old.Lock.Until>now then return nil end
   local data=old and old.Data or defaults()
   if type(data)~="table" or (data.Version or 1)>1 then error("Unsupported profile schema") end
   reconcile(data,defaults())
   return {Data=data,Lock={Owner=owner,Until=now+C.LeaseSeconds}}
  end) end)
  if ok and result and result.Lock and result.Lock.Owner==owner then loaded=result.Data break end
  err=ok and "Profile is active in another server" or tostring(result)
  if attempt<4 then task.wait(attempt) end
 end
 if not loaded then
  if Run:IsStudio() and game:GetAttribute("SR_AllowVolatileStudio")==true then loaded=defaults() S.Ready[p]="Volatile" warn("Type or Die: explicit volatile Studio profile; progress will not save")
  else if p.Parent then p:Kick("Your progress could not be safely loaded. Please rejoin. "..tostring(err)) end return end
 end
 if not p.Parent then S.Profiles[p]=loaded S.Save(p,true) return end
 S.Profiles[p]=loaded S.Ready[p]=S.Ready[p] or "Persistent"
 p:SetAttribute("DataMode",S.Ready[p])
 local ls=Instance.new("Folder") ls.Name="leaderstats" ls.Parent=p
 for _,k in ipairs({"Wins","Gems"}) do local v=Instance.new("IntValue") v.Name=k v.Parent=ls end
 S.Sync(p) p:SetAttribute("DataReady",true)
end
function S.Save(p,release)
 local d=S.Get(p) if not d then return true end
 local deadline=os.clock()+20 while S.Saving[p] and os.clock()<deadline do task.wait(.1) end
 if S.Saving[p] then return false end
 d=S.Get(p) if not d then return true end
 if S.Ready[p]=="Volatile" then if release then S.Profiles[p]=nil S.Ready[p]=nil end return true end
 S.Saving[p]=true local snapshot=copy(d) local saved=false
 for attempt=1,3 do
  local ok,result=pcall(function() return store:UpdateAsync("u_"..p.UserId,function(old)
   if not old or not old.Lock or old.Lock.Owner~=owner then return nil end
   return {Data=snapshot,Lock=not release and {Owner=owner,Until=os.time()+C.LeaseSeconds} or nil}
  end) end)
  if ok and result and result.Data then saved=true break end
  if attempt<3 then task.wait(attempt) end
 end
 S.Saving[p]=nil
 if saved and release then S.Profiles[p]=nil S.Ready[p]=nil end
 if not saved then warn("Type or Die: profile save failed for "..p.UserId) end
 return saved
end
function S.Init()
 Players.PlayerAdded:Connect(function(p) task.spawn(S.Load,p) end)
 Players.PlayerRemoving:Connect(function(p) S.Save(p,true) end)
 for _,p in ipairs(Players:GetPlayers()) do task.spawn(S.Load,p) end
 game:BindToClose(function()
  S.Closing=true local left=0
  for p in pairs(S.Profiles) do left+=1 task.spawn(function() S.Save(p,true) left-=1 end) end
  local endAt=os.clock()+27 while left>0 and os.clock()<endAt do task.wait(.1) end
 end)
end
function S.Start()
 task.spawn(function() while not S.Closing do task.wait(C.Autosave) for p in pairs(S.Profiles) do task.spawn(S.Save,p,false) end end end)
end
S.Defaults=defaults
S.Copy=copy
return S
