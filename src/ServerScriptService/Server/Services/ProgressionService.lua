local Data=require(script.Parent.DataService)
local C=require(game.ReplicatedStorage.Shared.EconomyConfig)
local S={}
local function weekly(d)
 local period=math.floor((os.time()-345600)/604800)
 if d.Weekly.Period~=period then d.Weekly={Period=period,Wins=0,Answers=0} end
end
function S.OnCorrectAnswer(p,seconds,difficulty)
 local d=Data.Get(p) if not d or Data.Closing then return end
 if type(seconds)~="number" or seconds~=seconds or seconds<0 or seconds>120 then return end
 weekly(d) d.Stats.Correct+=1 d.Stats.TotalAnswers+=1 d.Stats.TotalTime+=seconds d.Quest.Correct+=1 d.Weekly.Answers+=1
 if d.Stats.Fastest==0 or seconds<d.Stats.Fastest then d.Stats.Fastest=seconds end
 local bonus=require(script.Parent.PetService).GetGemMultiplier(p)
 local mult=({Easy=1,Medium=1.25,Hard=1.5})[difficulty] or 1
 Data.AddGems(p,C.CorrectGems*bonus*mult)
end
function S.OnRoundFinished(result)
 if type(result)~="table" or type(result.Participants)~="table" then return end
 local roundId=tostring(result.RoundId or result.Id or result)
 for _,row in ipairs(result.Participants) do
  local p=row.Player local d=Data.Get(p)
  if d and not d.RoundClaims[roundId] then
   d.RoundClaims[roundId]=os.time() weekly(d) d.Stats.Rounds+=1 d.Quest.Rounds+=1
   d.Stats.HighestTower=math.max(d.Stats.HighestTower,tonumber(row.TowerHeight) or 0)
   if row.Place==1 and row.Survived then d.Wins+=1 d.Weekly.Wins+=1 d.Stats.Streak+=1 d.Stats.BestStreak=math.max(d.Stats.BestStreak,d.Stats.Streak) else d.Stats.Streak=0 end
   local count=0 for _ in pairs(d.RoundClaims) do count+=1 end
   if count>100 then local first,stamp for k,v in pairs(d.RoundClaims) do if not stamp or v<stamp then first,stamp=k,v end end if first then d.RoundClaims[first]=nil end end
   local mult=({Easy=1,Medium=1.25,Hard=1.5})[result.Difficulty] or 1
   local placement=result.Solo and 0 or (C.PlacementGems[row.Place] or 0)
   local participation=(tonumber(row.Correct) or 0)>=1 and C.ParticipationGems or 0
   Data.AddGems(p,(participation+placement)*mult*require(script.Parent.PetService).GetGemMultiplier(p))
   require(script.Parent.LeaderboardService).Queue(p)
  end
 end
end
function S.Init() end
function S.Start() end
return S
