local DS=game:GetService("DataStoreService")
local Data=require(script.Parent.DataService)
local S={Pending={},Cache={AllTimeWins={},WeeklyWins={},WeeklyAnswers={}},Names={},LastFetch=0}
local function stores()
 local week=math.floor((os.time()-345600)/604800)
 local ok,result=pcall(function() return {AllTimeWins=DS:GetOrderedDataStore("SR_AllWins_v1"),WeeklyWins=DS:GetOrderedDataStore("SR_WeekWins_"..week),WeeklyAnswers=DS:GetOrderedDataStore("SR_WeekAnswers_"..week)} end)
 return ok and result or {}
end
function S.Queue(p)
 local d=Data.Get(p) if not d then return end
 local week=math.floor((os.time()-345600)/604800)
 S.Pending[p.UserId]={AllTimeWins=d.Wins,WeeklyWins=d.Weekly.Period==week and d.Weekly.Wins or 0,WeeklyAnswers=d.Weekly.Period==week and d.Weekly.Answers or 0,Period=week}
end
function S.Flush()
 local all=stores() local week=math.floor((os.time()-345600)/604800)
 for id,row in pairs(S.Pending) do
  local succeeded=true
  for kind,st in pairs(all) do
   if kind=="AllTimeWins" or row.Period==week then
    if DS:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.SetIncrementSortedAsync)<1 then succeeded=false break end
    local ok=pcall(function() st:UpdateAsync(tostring(id),function(old) return math.max(old or 0,row[kind]) end) end) if not ok then succeeded=false end
   end
  end
  if succeeded and S.Pending[id]==row then S.Pending[id]=nil end
 end
end
function S.Refresh()
 local all=stores()
 for kind,st in pairs(all) do
  local ok,page=pcall(function() return st:GetSortedAsync(false,10):GetCurrentPage() end)
  if ok then local rows={} for _,item in ipairs(page) do
   local id=tonumber(item.key) local name=S.Names[id]
   if not name then local good,result=pcall(game.Players.GetNameFromUserIdAsync,game.Players,id) name=good and result or "Player" S.Names[id]=name end
   table.insert(rows,{UserId=id,Name=name,Score=item.value})
  end S.Cache[kind]=rows end
 end
 S.LastFetch=os.time() S.Draw()
end
local function weekLeft()
 local week=math.floor((os.time()-345600)/604800)
 local left=math.max(0,(week+1)*604800+345600-os.time())
 return string.format("Week ends in: %dd %dh",math.floor(left/86400),math.floor(left%86400/3600))
end
local function short(n)
 n=tonumber(n) or 0
 if n>=1e6 then return string.format("%.1fM",n/1e6) elseif n>=1e4 then return string.format("%.1fK",n/1e3) end
 return tostring(math.floor(n))
end
function S.Draw()
 local lobby=workspace:FindFirstChild("Lobby") local boards=lobby and lobby:FindFirstChild("Leaderboards") if not boards then return end
 for kind,rows in pairs(S.Cache) do
  local board=boards:FindFirstChild(kind) local gui=board and board:FindFirstChild("BoardGui")
  if gui then
   local icon=board:GetAttribute("ValueIcon") or ""
   for i=1,10 do
    local row=gui:FindFirstChild("Row"..i,true) local r=rows[i]
    if row and row:IsA("Frame") then
     row.PlayerName.Text=r and r.Name or "---"
     row.Value.Text=r and (icon.." "..short(r.Score)) or ""
     row.Avatar.Image=r and r.UserId and r.UserId>0 and string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150",r.UserId) or ""
    elseif row then
     row.Text=r and (i.."   "..r.Name.."   •   "..r.Score) or (i.."   —")
    end
   end
   local footer=gui:FindFirstChild("Footer",true)
   if footer and kind~="AllTimeWins" then footer.Text=weekLeft() end
  end
 end
end
function S.Get() return S.Cache end
function S.Init() game.Players.PlayerRemoving:Connect(S.Queue) end
function S.Start()
 task.spawn(function() task.wait(8) S.Refresh() while not Data.Closing do task.wait(60) for p in pairs(Data.Profiles) do S.Queue(p) end S.Flush() if os.time()-S.LastFetch>=120 then S.Refresh() else S.Draw() end end end)
end
return S
