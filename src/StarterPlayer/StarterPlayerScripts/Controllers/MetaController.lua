local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local Input=game:GetService("UserInputService")
local Prompts=game:GetService("ProximityPromptService")
local Run=game:GetService("RunService")
local Layout=require(RS.Shared.HUDLayout)
local Style=require(RS.Shared.UIStyle)
local player=Players.LocalPlayer
local M={}
local PetBrowser=require(script.Parent.PetBrowser)
local windowLayout
local gui,modal,shell,contents,heading,pageIcon,dimmer,wallet,notice,scale,safeRoot
local page,tab,eggTab=nil,"Inventory","Meadow"
local data,config,counters={},{},{}
local request,busy,snapAt=nil,false,0
local preloaded=false
local compact=false
local canvasOrder=0
local renderVersion=0
local C=Color3.fromRGB
local P={Blue=C(46,120,28),Cyan=C(28,78,40),Green=C(120,245,20),Red=C(255,45,65),Orange=C(255,140,20),Purple=C(120,40,190),Gold=C(255,210,40),Ink=C(0,0,0),Gray=C(130,130,145),White=C(255,255,255)}
local titles={Pets="Toxic Pets",Rankings="Hall of Hardcore",Shop="Toxic Shop",Daily="Daily Toxic Supply",Playtime="Hazard Gifts",Settings="Settings"}
local rarity={Common=C(160,180,195),Rare=P.Blue,Epic=P.Purple,Legendary=P.Gold,Mythic=C(255,90,170),Secret=P.Cyan}
local menuArt=Style.Icons
local render
local STORE={Shop=true,Rankings=true}
local function store() local m=script.Parent:FindFirstChild("StoreWindows") return m and require(m) end
local templates
local function clone(name,parent,props)
 local o=templates[name]:Clone() for k,v in props do o[k]=v end o.Visible=true o.Parent=parent return o
end
local function paint(o,color,r)
 o.BackgroundColor3=color
 local studs=o:FindFirstChild("StudPattern") if studs then studs.ImageColor3=color==P.White and C(175,175,175) or P.White end
 if r then
  local c=o:FindFirstChildOfClass("UICorner") if c then c.CornerRadius=UDim.new(0,r) end
  local sc=studs and studs:FindFirstChildOfClass("UICorner") if sc then sc.CornerRadius=UDim.new(0,r) end
 end
 return o
end
local function label(parent,value,size,pos,dim,color,align)
 local t=clone("Label",parent,{Text=tostring(value),TextSize=size,TextColor3=color or P.White,TextXAlignment=align or Enum.TextXAlignment.Center,Position=pos or UDim2.new(),Size=dim or UDim2.fromScale(1,1),ZIndex=parent.ZIndex+2})
 local stroke=t:FindFirstChildOfClass("UIStroke") if stroke then stroke.Thickness=size>=30 and 3.5 or 2 end return t
end
local function icon(parent,key,size,pos)
 local d=menuArt[key] or menuArt.Gems
 return clone("Image",parent,{Name=key.."Icon",Image=d.Image,ImageRectOffset=d.Offset or Vector2.zero,ImageRectSize=d.Size or Vector2.zero,Size=size,Position=pos or UDim2.new(),ZIndex=parent.ZIndex+2})
end
local function motion(b,callback)
 local s=b:FindFirstChild("Motion")
 if s then
  b.MouseEnter:Connect(function()Tween:Create(s,TweenInfo.new(.12),{Scale=1.025}):Play()end)
  b.MouseLeave:Connect(function()Tween:Create(s,TweenInfo.new(.12),{Scale=1}):Play()end)
 end
 b.Activated:Connect(function()if callback then callback()end end)
 return b
end
local function btn(parent,value,color,pos,size,callback)
 local b=clone("Button",parent,{Position=pos or UDim2.new(),Size=size or UDim2.new(1,0,0,48),ZIndex=(parent:IsA("GuiObject")and parent.ZIndex or 1)+1})
 paint(b,color,12) b.Caption.Text=value
 return motion(b,callback)
end
local function setButton(b,value,color) b.Caption.Text=value if color then b.BackgroundColor3=color end end
local noticeId=0
local function notify(message,color)
 if not notice then return end noticeId+=1 local id=noticeId notice.Caption.Text=tostring(message) notice.BackgroundColor3=color or P.Blue notice.Visible=true
 task.delay(3.5,function()if noticeId==id then notice.Visible=false end end)
end
local function update(s)
 if type(s)~="table" then return end data=s.Data or s if s.Config then config=s.Config end snapAt=os.clock()
 if wallet then wallet.Text=tostring(data.Gems or 0) end
 if not preloaded and config.Pets then preloaded=true task.spawn(function()local images={}for _,r in require(RS.Shared.RegionArt)do table.insert(images,r.Image)end for _,p in config.Pets do if p.Icon then table.insert(images,p.Icon)end end pcall(function()game:GetService("ContentProvider"):PreloadAsync(images)end)end)end
end
local function call(name,payload,quiet)
 local ok,r=pcall(function()return request:InvokeServer(name,payload or {})end)
 if not ok or type(r)~="table" then if not quiet then notify("Please try again in a moment.",P.Red)end return end
 if r.Data and (name=="Get" or r.Data.Gems~=nil)then update(r)end if r.Config then config=r.Config end
 if not quiet and r.Message then notify(r.Message,r.Ok==false and P.Red or P.Blue)end
 if r.Ok==false then return end return r
end
local function action(name,payload)
 if busy then return end busy=true local r=call(name,payload) busy=false if r and page then render(page)end return r
end
local function block(height)
 canvasOrder+=1 return clone("Section",contents,{Size=UDim2.new(1,-12,0,height),LayoutOrder=canvasOrder,ZIndex=contents.ZIndex+1})
end
local function card(parent,color,pos,size)
 return paint(clone("Card",parent,{Position=pos or UDim2.new(),Size=size or UDim2.fromScale(1,1),ZIndex=parent.ZIndex+1}),color or P.Blue,14)
end
local function textLine(value,color)
 local f=block(34) label(f,value,20,nil,nil,color or P.White,Enum.TextXAlignment.Left) return f
end
local function tabs(options,selected,callback)
 local f=block(46) local n=#options
 for i,o in options do btn(f,o.Label or o.Id,o.Id==selected and P.Blue or P.Gray,UDim2.new((i-1)/n,3,0,0),UDim2.new(1/n,-8,1,0),function()callback(o.Id)end)end
end
local function grid(items,columns,height,build)
 local lines=math.ceil(#items/columns) local f=block(lines*(height+12))
 for i,item in items do local x=(i-1)%columns local y=math.floor((i-1)/columns) local r=card(f,item.Color or P.Blue,UDim2.new(x/columns,4,0,y*(height+12)),UDim2.new(1/columns,-12,0,height))build(r,item,i)end
 return f
end
local function petImage(parent,p,size,pos,species)
 local img=clone("Image",parent,{Name="PetImage",Image=p.Icon or "",Size=size,Position=pos or UDim2.new(),ZIndex=parent.ZIndex+2})
 if not p.Icon and species then
  local ok,model=pcall(require(RS.Shared.PetVisuals).Create,species)
  if ok and model then
   local vp=Instance.new("ViewportFrame")vp.BackgroundTransparency=1 vp.Size=UDim2.fromScale(1,1)vp.ZIndex=img.ZIndex vp.Ambient=C(200,200,200)
   local cam=Instance.new("Camera")cam.FieldOfView=35 cam.Parent=vp vp.CurrentCamera=cam
   local cf,sz=model:GetBoundingBox()model.Parent=vp local d=math.max(sz.X,sz.Y,sz.Z)*1.9+1
   cam.CFrame=CFrame.lookAt(cf.Position+Vector3.new(d*.35,d*.2,-d),cf.Position) vp.Parent=img
  end
 end
 return img
end
local function pet(id)return(config.Pets or {})[id]or{Name=tostring(id),Rarity="Common"}end
local function empty(message)
 local f=block(160) local r=card(f,P.Cyan) label(r,message,25,UDim2.fromOffset(25,20),UDim2.new(1,-50,1,-40))
end
local function pets()
 tabs({{Id="Inventory"},{Id="Eggs"},{Id="Index"}},tab,function(v)tab=v render("Pets")end)
 local owned={} local equipped={}
 for _,r in data.Pets or {} do owned[r.Species]=true end for _,uid in data.Equipped or {} do equipped[uid]=true end
 if tab=="Eggs" or tab=="Index"then
  PetBrowser.Build(contents,{Data=data,Config=config,Compact=compact,Tab=tab,Egg=eggTab,Width=shell.Size.X.Offset-56,Height=shell.Size.Y.Offset-140,Action=action,SelectEgg=function(id)eggTab=id tab="Eggs"render("Pets")end})
  return
 end
 local list={}
 if tab=="Index"then
  for id,p in config.Pets or {}do if not p.Legacy or owned[id]then table.insert(list,{Id=id,Def=p,Owned=owned[id],Color=rarity[p.Rarity]})end end
  table.sort(list,function(a,b)return a.Def.Name<b.Def.Name end)
  local n=0 for _ in owned do n+=1 end textLine("Collection · "..n.." discovered",P.Gold)
 else
  for uid,r in data.Pets or {}do local p=pet(r.Species or r.Id)table.insert(list,{Id=uid,Species=r.Species,Def=p,Equipped=equipped[uid],Color=rarity[p.Rarity]})end
  table.sort(list,function(a,b)if a.Equipped~=b.Equipped then return a.Equipped==true end return a.Def.Name<b.Def.Name end)
  if not compact then textLine("Your companions · "..#list.." owned",P.Gold)end
 end
 if #list==0 then empty("No mutant pets yet!\nOpen Eggs to hatch one: pets give + blocks & - damage.")return end
 grid(list,compact and 2 or 3,compact and 180 or 214,function(r,item)
  local p=item.Def
  local species=item.Species or item.Id
  petImage(r,p,UDim2.new(1,-70,0,compact and 76 or 102),UDim2.fromOffset(35,8),species)
  label(r,p.Name or item.Id,23,UDim2.fromOffset(8,compact and 85 or 112),UDim2.new(1,-16,0,30))
  label(r,(p.Rarity or "Common").." · +"..(p.Blocks or 0).." blocks · -"..math.floor((p.Dodge or 0)*100).."% dmg",17,UDim2.fromOffset(8,compact and 115 or 143),UDim2.new(1,-16,0,22))
  if tab=="Index"then label(r,item.Owned and "Discovered"or"Undiscovered",18,UDim2.new(0,8,1,-38),UDim2.new(1,-16,0,30),item.Owned and P.Green or P.White)
  else btn(r,item.Equipped and "Unequip"or"Equip",item.Equipped and P.Red or P.Green,UDim2.new(0,12,1,-43),UDim2.new(1,-24,0,34),function()action(item.Equipped and "Unequip"or"Equip",{Id=item.Id})end)end
 end)
end
local function daily()
 local d=data.Daily or{}local nextDay=(d.Streak or 0)%7+1 local remaining=math.max(0,86400-(os.time()-(d.LastClaim or 0)))
 local f=block(116)local r=card(f,P.Purple)icon(r,"Daily",UDim2.fromOffset(92,92),UDim2.fromOffset(14,10))
 label(r,"Day "..nextDay.." Supply Drop",32,UDim2.fromOffset(124,8),UDim2.new(1,-142,0,40),nil,Enum.TextXAlignment.Left)
 local b=btn(r,"",remaining==0 and P.Green or P.Gray,UDim2.new(0,124,1,-57),UDim2.new(1,-142,0,44),function()if os.time()-(data.Daily and data.Daily.LastClaim or 0)>=86400 then action("Daily")end end)counters.Daily=b
 local list={}for day=1,7 do local rewards=config.Daily local amount=type(rewards)=="table"and type(rewards.Gems)=="table"and rewards.Gems[day]or 50+(day-1)*25 table.insert(list,{Day=day,Amount=amount,Color=day==nextDay and P.Gold or P.Blue})end
 grid(list,compact and 3 or 4,128,function(rr,v)label(rr,"Day "..v.Day,21,UDim2.fromOffset(6,7),UDim2.new(1,-12,0,28));icon(rr,"Gems",UDim2.fromOffset(48,48),UDim2.new(.5,-24,0,37));label(rr,v.Amount.." Gems",22,UDim2.new(0,6,1,-37),UDim2.new(1,-12,0,28))end)
 textLine("☣ Hardcore Challenges",P.Green)
 local q=data.Quest or{}local s=data.Stats or{}
 for _,v in {{Key="Correct",Name="Survive 25 words",Goal=25,Progress=q.Correct or s.CorrectAnswers or s.Correct or 0},{Key="Rounds",Name="Finish 5 deadly rounds",Goal=5,Progress=q.Rounds or s.TotalRounds or s.Rounds or 0}}do
  local ff=block(102)local rr=card(ff,P.Cyan)local claimed=q.Claimed and q.Claimed[v.Key]
  label(rr,v.Name,24,UDim2.fromOffset(16,8),UDim2.new(.6,-20,0,34),nil,Enum.TextXAlignment.Left)
  local back=card(rr,C(35,65,100),UDim2.new(0,16,1,-46),UDim2.new(.55,-22,0,28))
  local fill=clone("Fill",back,{Name="Progress",BackgroundColor3=P.Green,Size=UDim2.fromScale(math.clamp(v.Progress/v.Goal,0,1),1),ZIndex=back.ZIndex+1})
  label(back,math.min(v.Progress,v.Goal).." / "..v.Goal,18)
  btn(rr,claimed and "Claimed"or v.Progress>=v.Goal and "Claim"or"In Progress",claimed and P.Gray or v.Progress>=v.Goal and P.Green or P.Blue,UDim2.new(.6,6,.5,-24),UDim2.new(.4,-22,0,48),function()if not claimed and v.Progress>=v.Goal then action("Quest",{Key=v.Key})end end)
 end
end
local function playtime()
 textLine("☢ Stay alive in the toxic zone to unlock hazard gifts!",P.Green)
 local list={}for i,seconds in {300,600,900,1800,2700,3600}do local r=(config.Playtime or{})[i]or{} table.insert(list,{Index=i,Seconds=r.Seconds or seconds,Gems=r.Gems or 25*i,Hints=r.Hints or 0,Color=i%2==0 and P.Purple or P.Blue})end
 grid(list,compact and 2 or 3,186,function(r,v)
  icon(r,"Playtime",UDim2.fromOffset(70,70),UDim2.new(.5,-35,0,7))
  label(r,tostring(v.Seconds/60).." Minutes",23,UDim2.fromOffset(8,77),UDim2.new(1,-16,0,29))
  label(r,v.Gems.." Gems"..(v.Hints>0 and " + "..v.Hints.." Hints"or""),18,UDim2.fromOffset(8,108),UDim2.new(1,-16,0,26),P.Gold)
  local b=btn(r,"",P.Green,UDim2.new(0,12,1,-44),UDim2.new(1,-24,0,34),function()action("Playtime",{Index=v.Index})end)counters[v.Index]={Button=b,Seconds=v.Seconds}
 end)
end
local function settings()
 for _,v in {{Key="VoiceVolume",Name="Spoken Words",Color=P.Blue},{Key="SfxVolume",Name="Sound Effects",Color=P.Purple},{Key="MusicVolume",Name="Music",Color=P.Cyan}}do
  local f=block(108)local r=card(f,v.Color)local value=(data.Settings or{})[v.Key]if type(value)~="number"then value=1 end
  label(r,v.Name,26,UDim2.fromOffset(16,8),UDim2.new(.7,-16,0,32),nil,Enum.TextXAlignment.Left)
  label(r,math.floor(value*100).."%",26,UDim2.new(.7,0,0,8),UDim2.new(.3,-16,0,32),P.Gold,Enum.TextXAlignment.Right)
  for i=0,4 do btn(r,i==0 and "Off"or i*25 .."%",math.abs(value-i/4)<.01 and P.Green or P.Gray,UDim2.new(i*.2,12,1,-52),UDim2.new(.2,-20,0,40),function()action("Setting",{Key=v.Key,Value=i/4})end)end
 end
 local f=block(104)local r=card(f,P.Orange)local enabled=(data.Settings or{}).ReducedEffects==true
 label(r,"Reduced Effects",26,UDim2.fromOffset(16,10),UDim2.new(.7,-16,0,36),nil,Enum.TextXAlignment.Left)
 label(r,"Less motion and fewer particles",18,UDim2.fromOffset(16,53),UDim2.new(.7,-16,0,30),nil,Enum.TextXAlignment.Left)
 btn(r,enabled and "On"or"Off",enabled and P.Green or P.Red,UDim2.new(.74,0,.5,-24),UDim2.new(.26,-16,0,48),function()action("Setting",{Key="ReducedEffects",Value=not enabled})end)
end
local function tickCounters()
 if counters.Daily then local left=math.max(0,86400-(os.time()-(data.Daily and data.Daily.LastClaim or 0)))setButton(counters.Daily,left==0 and "Claim Reward"or string.format("Ready in %02dh %02dm",math.floor(left/3600),math.floor(left/60)%60),left==0 and P.Green or P.Gray)end
 if page=="Playtime"then local s=(data.Playtime and data.Playtime.Seconds or 0)+(os.clock()-snapAt)local claimed=data.Playtime and data.Playtime.Claimed or{}for i,v in counters do if type(v)=="table"and v.Button.Parent then local left=math.max(0,v.Seconds-s)local done=claimed[tostring(i)]or claimed[i]setButton(v.Button,done and "Claimed"or left==0 and "Claim Gift"or string.format("%02d:%02d",math.floor(left/60),math.floor(left)%60),done and P.Gray or left==0 and P.Green or P.Blue)end end end
end
render=function(name)
 renderVersion+=1
 if name and STORE[name] then local s=store() if s then render(nil) s.open(name) return end end
 if name then local s=store() if s then s.close(true) end end
 local changed=page~=name page=name if not shell then return end if windowLayout then windowLayout()end shell.Visible=name~=nil dimmer.Visible=name~=nil gui:SetAttribute("ModalOpen",name~=nil)
 local hud=player.PlayerGui:FindFirstChild("GameHUD")if hud then hud.Enabled=name==nil end
 if not name then return end
 local focus=Input:GetFocusedTextBox()if focus then focus:ReleaseFocus(false)end
 heading.Text=name=="Pets"and tab=="Index"and"Pet Index"or titles[name]or name local d=name=="Pets"and tab=="Index"and{Image="rbxassetid://125117202200369",Offset=Vector2.new(341,0),Size=Vector2.new(341,341)}or menuArt[name]if d then pageIcon.Image=d.Image pageIcon.ImageRectOffset=d.Offset or Vector2.zero pageIcon.ImageRectSize=d.Size or Vector2.zero end
 contents.ScrollingEnabled=not(name=="Pets"and(tab=="Eggs"or tab=="Index"))
 for _,v in contents:GetChildren()do if v:IsA("GuiObject")then v:Destroy()end end counters={}canvasOrder=0 contents.CanvasPosition=Vector2.zero
 if name=="Pets"then pets()elseif name=="Daily"then daily()elseif name=="Playtime"then playtime()elseif name=="Settings"then settings()end
 tickCounters()
 if changed then scale.Scale=scale:GetAttribute("Base")*.94 Tween:Create(scale,TweenInfo.new(.2,Enum.EasingStyle.Back),{Scale=scale:GetAttribute("Base")}):Play()end
end
function M:Open(name)if titles[name]then render(name)end end
function M:Close()if page then render(nil)end end
function M:Init()
 if gui then return end
 local pg=player:WaitForChild("PlayerGui")local remotes=RS:WaitForChild("Remotes")request=remotes:WaitForChild("MetaRequest")
 gui=pg:WaitForChild("MetaHUD") modal=pg:WaitForChild("TypeOrDieWindows") templates=modal:WaitForChild("Templates")
 dimmer=modal:WaitForChild("FullScreenBackdrop")
 dimmer.Activated:Connect(function()render(nil)end)
 safeRoot=modal:WaitForChild("SafeWindowArea") shell=safeRoot:WaitForChild("Window") scale=shell:WaitForChild("ResponsiveScale")
 pageIcon=shell:WaitForChild("PageIcon") heading=shell:WaitForChild("Title") contents=shell:WaitForChild("Contents")
 motion(shell:WaitForChild("Close"),function()render(nil)end)
 local menu=gui:WaitForChild("Menu")local buttons={}
 for _,name in {"Shop","Pets","Rankings","Daily","Playtime","Settings"}do
  local b=menu:WaitForChild(name)
  motion(b,function()if STORE[name]then local s=store()if s then render(nil)s.toggle(name)end elseif page==name then render(nil)else render(name)end end)
  table.insert(buttons,b)
 end
 local gems=gui:WaitForChild("GemWallet")
 wallet=gems:WaitForChild("Balance")
 motion(gems:WaitForChild("AddGems"),function()local s=store()if s then render(nil)s.toggle("Shop")end end)
 notice=modal:WaitForChild("Toast")
 local function layout()
  local a=gui.AbsoluteSize local l=Layout.Compute(a)local was=compact compact=l.Compact
  if player:GetAttribute("InRound")==true then
   local sd=l.Side menu.Position=UDim2.fromOffset(sd.X,sd.Y)menu.Size=UDim2.fromOffset(sd.Cell,sd.Cell*2+sd.Gap)
   for _,b in buttons do local n=b.Name b.Visible=n=="Rankings"or n=="Pets"or n=="Settings"
    if n=="Rankings"then b.Size=UDim2.fromOffset(sd.Cell,sd.Cell)b.Position=UDim2.fromOffset(0,0)
    elseif n=="Pets"then b.Size=UDim2.fromOffset(sd.Cell,sd.Cell)b.Position=UDim2.fromOffset(0,sd.Cell+sd.Gap)
    elseif n=="Settings"then b.Size=UDim2.fromOffset(l.Gear.Size,l.Gear.Size)b.Position=UDim2.fromOffset(l.Gear.X-sd.X,l.Gear.Y-sd.Y)end
   end
  else
   menu.Position=UDim2.fromOffset(l.Menu.X,l.Menu.Y)menu.Size=UDim2.fromOffset(l.Menu.Width,l.Menu.Height)
   for i,b in buttons do b.Visible=true b.Size=UDim2.fromOffset(l.Menu.Cell,l.Menu.Cell)b.Position=UDim2.fromOffset((i-1)%2*(l.Menu.Cell+l.Menu.Gap),math.floor((i-1)/2)*(l.Menu.Cell+l.Menu.Gap))end
  end
  gems.Position=UDim2.fromOffset(l.Wallet.X,l.Wallet.Y)gems.Size=UDim2.fromOffset(l.Wallet.Width,l.Wallet.Height)wallet.TextSize=compact and 26 or 34
  local a2=modal.AbsoluteSize local petPage=page=="Pets" local w,h=petPage and(compact and 940 or 1040)or(compact and 700 or 820),petPage and(compact and 390 or 620)or(compact and 330 or 570)
  safeRoot.Position=UDim2.fromOffset(gui.AbsolutePosition.X-modal.AbsolutePosition.X,gui.AbsolutePosition.Y-modal.AbsolutePosition.Y)safeRoot.Size=UDim2.fromOffset(a.X,a.Y)
  local s=math.min(1.1,(a.X-40)/(w+20),(a.Y-16)/(h+50))s=math.max(.25,s)
  shell.Size=UDim2.fromOffset(w,h)shell.Position=UDim2.new(.5,0,.5,21*s)scale:SetAttribute("Base",s)scale.Scale=s
  notice.Size=UDim2.fromOffset(math.min(440,a2.X-32),52)notice.Position=UDim2.new(.5,-math.min(440,a2.X-32)/2,.72,0)
  if was~=compact and page then render(page)end
 end
 windowLayout=layout
 layout()player:GetAttributeChangedSignal("InRound"):Connect(layout)gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(layout)modal:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
 Input.InputBegan:Connect(function(i,processed)if not processed and(i.KeyCode==Enum.KeyCode.Escape or i.KeyCode==Enum.KeyCode.ButtonB)and page then render(nil)end end)
 remotes.MetaUpdate.OnClientEvent:Connect(function(s)update(s)if page and not busy then local old=contents.CanvasPosition render(page)task.defer(function()if contents.Parent then contents.CanvasPosition=old end end)end end)
 remotes.MetaNotice.OnClientEvent:Connect(function(v)if type(v)=="table"and v.Open and titles[v.Open]then if v.Open=="Pets"and type(v.Egg)=="string"and config.Eggs and config.Eggs[v.Egg]then tab="Eggs" eggTab=v.Egg PetBrowser.EggOpen=true end render(v.Open)else notify(type(v)=="table"and(v.Text or v.Message)or v)end end)
 remotes.PetHatched.OnClientEvent:Connect(function(v)if v.Egg then return end local p=pet(v.Species or v.Id)notify("Hatched "..(v.Name or p.Name or"a new pet").."!",rarity[v.Rarity or p.Rarity])end)
 Prompts.PromptTriggered:Connect(function(p)local n=p:GetAttribute("MetaAction")or p.Name:match("^Meta(.+)$")if titles[n]then render(n)end end)
 local last=0 Run.Heartbeat:Connect(function()if os.clock()-last>.25 then last=os.clock()tickCounters()end end)
end
function M:Start()
 if not gui then self:Init()end task.spawn(function()for _=1,12 do local r=call("Get",{},true)if r and r.Data then return end task.wait(1)end notify("Your profile is still loading. Please try again.")end)
end
return M