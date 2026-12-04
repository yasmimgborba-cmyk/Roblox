local Art=require(game.ReplicatedStorage.Shared.RegionArt)
local Input=game:GetService("UserInputService")
local M={SelectedId=nil,IndexScroll=0,EggOpen=false}
local C=Color3.fromRGB
local White=C(255,255,255)
local Ink=C(0,0,0)
local Green=C(120,245,20)
local Blue=C(40,150,255)
local Gray=C(130,130,145)
local Rarity={Common=C(120,225,70),Rare=C(40,160,255),Epic=C(170,70,235),Legendary=C(255,210,40),Mythic=C(255,75,145),Secret=C(75,225,245)}
local templates
local function tpl()
 if not templates then templates=game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("TypeOrDieWindows"):WaitForChild("Templates"):WaitForChild("PetBrowser")end
 return templates
end
local function clone(name,props,parent)local o=tpl()[name]:Clone()for k,v in props do o[k]=v end if o:IsA("GuiObject")then o.Visible=true end o.Parent=parent return o end
local function txt(parent,value,size,pos,dim,color,align)
 local t=clone("Text",{Text=tostring(value),TextSize=size,TextColor3=color or White,TextXAlignment=align or Enum.TextXAlignment.Center,Position=pos or UDim2.new(),Size=dim or UDim2.fromScale(1,1),ZIndex=parent.ZIndex+3},parent)
 t.UIStroke.Thickness=size>=28 and 3 or 1.8 return t
end
local function fitted(parent,value,size,pos,dim,color,align)
 local t=clone("FittedText",{Text=tostring(value),TextSize=size,TextColor3=color or White,TextXAlignment=align or Enum.TextXAlignment.Center,Position=pos or UDim2.new(),Size=dim or UDim2.fromScale(1,1),ZIndex=parent.ZIndex+3},parent)
 t.UIStroke.Thickness=size>=28 and 3 or 1.8 t.UITextSizeConstraint.MaxTextSize=size return t
end
local function panel(parent,name,color,pos,dim,button)
 return clone(button and "PanelButton"or"Panel",{Name=name,BackgroundColor3=color or Blue,Position=pos or UDim2.new(),Size=dim or UDim2.fromScale(1,1),ZIndex=parent.ZIndex+1},parent)
end
local Visuals
local function image(parent,id,pos,dim,silhouette,species)
 local img=clone("PetImage",{Image=id or"",ImageColor3=silhouette and Ink or White,Position=pos or UDim2.new(),Size=dim or UDim2.fromScale(1,1),ZIndex=parent.ZIndex+2},parent)
 if (id==nil or id=="") and species then
  -- No uploaded icon (toxic pets): show the 3D model in a ViewportFrame instead.
  Visuals=Visuals or require(game.ReplicatedStorage.Shared.PetVisuals)
  local ok,model=pcall(Visuals.Create,species)
  if ok and model then
   local vp=Instance.new("ViewportFrame")vp.Name="PetViewport"vp.BackgroundTransparency=1 vp.Size=UDim2.fromScale(1,1)vp.ZIndex=img.ZIndex vp.Ambient=Color3.fromRGB(200,200,200)vp.LightColor=Color3.fromRGB(255,255,255)
   if silhouette then vp.ImageColor3=Ink end
   local cam=Instance.new("Camera")cam.FieldOfView=35 cam.Parent=vp vp.CurrentCamera=cam
   local cf,size=model:GetBoundingBox()model.Parent=vp
   local dist=math.max(size.X,size.Y,size.Z)*1.9+1
   cam.CFrame=CFrame.lookAt(cf.Position+Vector3.new(dist*.35,dist*.2,-dist),cf.Position)
   vp.Parent=img
  end
 end
 return img
end
local function landscape(parent,id)
 local d=Art[id]or Art.Meadow
 local img=clone("RegionLandscape",{Image=d.Image,ZIndex=parent.ZIndex+1},parent)
 clone("LandscapeShade",{ZIndex=parent.ZIndex+2},parent)
 return img
end
local function scroll(parent,name,pos,size)
 return clone("Scroll",{Name=name,Position=pos or UDim2.new(),Size=size or UDim2.fromScale(1,1),ZIndex=parent.ZIndex+1},parent)
end
local function listLayout(o,gap)
 clone("List",{Padding=UDim.new(0,gap or 10)},o)
 clone("ListPadding",{},o)
end
local function tap(tile,callback)
 local endedConnection,changedConnection
 tile.Selectable=not Input.TouchEnabled
 local function cleanup()
  if endedConnection then endedConnection:Disconnect()endedConnection=nil end
  if changedConnection then changedConnection:Disconnect()changedConnection=nil end
 end
 tile.InputBegan:Connect(function(input)
  if input.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
  cleanup()
  local origin=Vector2.new(input.Position.X,input.Position.Y)
  local moved=false
  changedConnection=Input.InputChanged:Connect(function(changed)
   if changed==input or changed.UserInputType==Enum.UserInputType.MouseMovement then
    if(Vector2.new(changed.Position.X,changed.Position.Y)-origin).Magnitude>=10 then moved=true end
   end
  end)
  endedConnection=Input.InputEnded:Connect(function(ended)
   if ended~=input and not(input.UserInputType==Enum.UserInputType.MouseButton1 and ended.UserInputType==Enum.UserInputType.MouseButton1)then return end
   cleanup()
   if not tile.Parent then return end
   local p=Vector2.new(ended.Position.X,ended.Position.Y)
   if not moved and(p-origin).Magnitude<10 then callback()end
  end)
 end)
 local keys=Input.InputBegan:Connect(function(i)
  if game:GetService("GuiService").SelectedObject==tile and(i.KeyCode==Enum.KeyCode.Return or i.KeyCode==Enum.KeyCode.Space or i.KeyCode==Enum.KeyCode.ButtonA)then callback()end
 end)
 tile.Destroying:Connect(function()cleanup()keys:Disconnect()end)
end
local function bar(parent,pos,size,n,total)
 local b=panel(parent,"CollectionProgress",C(40,50,48),pos,size)
 clone("Fill",{Size=UDim2.fromScale(total>0 and n/total or 0,1),ZIndex=b.ZIndex+1},b)
 txt(b,n.." / "..total,19)
 return b
end
local function eggs(config)
 local out={}for id,e in config.Eggs or{}do table.insert(out,{Id=id,Def=e,Name=Art[id]and Art[id].Name or id})end
 table.sort(out,function(a,b)return(a.Def.Order or 0)<(b.Def.Order or 0)end)return out
end
local function known(data)
 local out={}for id,v in data.SeenPets or{}do if v then out[id]=true end end
 for _,p in data.Pets or{}do if p.Species then out[p.Species]=true end end return out
end
local function regionList(config,data)
 local regions=eggs(config)local seen=known(data)
 for _,region in regions do region.Pets={}region.Found=0 for _,p in region.Def.Pool or{}do if(config.Pets or{})[p.Species]then table.insert(region.Pets,p.Species)if seen[p.Species]then region.Found+=1 end end end end
 local assigned={}for _,r in regions do for _,id in r.Pets do assigned[id]=true end end
 local other={}local otherFound=0 for id,p in config.Pets or{}do if not p.Legacy and not assigned[id]then table.insert(other,id)if seen[id]then otherFound+=1 end end end table.sort(other)
 if #other>0 then table.insert(regions,{Id="Special",Name="Special",Pets=other,Found=otherFound})end
 local legacy={}for id,p in config.Pets or{}do if p.Legacy and seen[id]then table.insert(legacy,id)end end table.sort(legacy)
 if #legacy>0 then table.insert(regions,{Id="Legacy",Name="Legacy",Pets=legacy,Found=#legacy})end
 return regions,seen
end
local function regionButton(parent,id,pos,size,selected,callback)
 local d=Art[id]or Art.Meadow
 local b=panel(parent,id.."Region",d.Color,pos,size,true)landscape(b,id)
 local s=b:FindFirstChildOfClass("UIStroke")s.Color=selected and Green or Ink s.Thickness=selected and 5 or 3
 fitted(b,d.Name,26,size.Y.Offset>=80 and UDim2.fromOffset(6,6)or UDim2.new(0,6,.5,-18),UDim2.new(1,-12,0,36))
 if selected and size.Y.Offset>=80 then fitted(b,"Selected",17,UDim2.new(0,6,1,-26),UDim2.new(1,-12,0,22),Green)end
 b.Activated:Connect(callback)return b
end
local function buildEggs(root,a)
 local regions=eggs(a.Config)local egg=a.Config.Eggs and a.Config.Eggs[a.Egg]
 if not egg then txt(root,"Eggs are loading...",28)return end
 if not M.EggOpen then
  local gap=14 local n=math.max(1,#regions) local cell=(a.Width-20-gap*(n-1))/n
  for i,r in regions do
   local b=panel(root,r.Id.."Region",Art[r.Id]and Art[r.Id].Color or Blue,UDim2.fromOffset(4+(i-1)*(cell+gap),4),UDim2.fromOffset(cell,a.Height-12),true)
   landscape(b,r.Id)
   fitted(b,r.Name,34,UDim2.fromOffset(8,12),UDim2.new(1,-16,0,46))
   local cost=panel(b,"EggPrice",Art[r.Id]and Art[r.Id].Color or Blue,UDim2.new(0,10,1,-78),UDim2.new(1,-20,0,64))
   fitted(cost,tostring(r.Def.Cost or 0).." Gems",23,UDim2.fromOffset(6,4),UDim2.new(1,-12,0,28))
   fitted(cost,"View Pets  >",20,UDim2.new(0,6,1,-27),UDim2.new(1,-12,0,24))
   b.Activated:Connect(function()M.EggOpen=true a.SelectEgg(r.Id)end)
  end
  return
 end
 local railWidth=a.Compact and 128 or 142 local gap=14
 local rail=clone("Container",{Name="RegionPicker",BackgroundTransparency=1,Size=UDim2.new(0,railWidth,1,0),ZIndex=root.ZIndex},root)
 local photo=panel(rail,a.Egg.."Region",Art[a.Egg]and Art[a.Egg].Color or Blue,UDim2.fromOffset(4,4),UDim2.new(1,-10,1,-54))landscape(photo,a.Egg)
 fitted(photo,Art[a.Egg]and Art[a.Egg].Name or a.Egg,26,UDim2.fromOffset(5,9),UDim2.new(1,-10,0,38))
 local back=panel(rail,"ChooseRegion",Blue,UDim2.new(0,4,1,-42),UDim2.new(1,-10,0,36),true)
 fitted(back,"< Regions",20,UDim2.fromOffset(4,3),UDim2.new(1,-8,1,-6))
 back.Activated:Connect(function()M.EggOpen=false a.SelectEgg(a.Egg)end)
 local body=clone("Container",{Name="SelectedRegion",BackgroundTransparency=1,Position=UDim2.fromOffset(railWidth+gap,0),Size=UDim2.new(1,-railWidth-gap,1,0),ZIndex=root.ZIndex},root)
 local color=Art[a.Egg]and Art[a.Egg].Color or Blue local header=panel(body,"EggHeader",color,UDim2.fromOffset(4,4),UDim2.new(1,-10,0,a.Compact and 70 or 86))
 fitted(header,egg.Name or a.Egg.." Egg",30,UDim2.fromOffset(14,6),UDim2.new(.5,-20,0,34),nil,Enum.TextXAlignment.Left)
 fitted(header,"Pets give + blocks & - damage",17,UDim2.fromOffset(14,44),UDim2.new(.5,-20,0,24),nil,Enum.TextXAlignment.Left)
 local hatch=panel(header,"Hatch",Green,UDim2.new(.51,4,.5,-25),UDim2.new(.49,-18,0,50),true)
 fitted(hatch,tostring(egg.Cost or 0).." Gems · Hatch",23,UDim2.fromOffset(8,5),UDim2.new(1,-16,1,-10))
 hatch.Activated:Connect(function()a.Action("Hatch",{Egg=a.Egg})end)
 local y=a.Compact and 86 or 102 local pool=scroll(body,"EggPets",UDim2.fromOffset(0,y),UDim2.new(1,0,1,-y))listLayout(pool,10)
 local cols=4 local available=a.Width-railWidth-gap-20 local cell=math.floor((available-30)/cols)local th=a.Compact and 116 or 144
 local total=0 for _,v in egg.Pool or{}do total+=v.Weight or 0 end
 for i=1,#(egg.Pool or{}),cols do
  local row=clone("Container",{Name="PoolRow",BackgroundTransparency=1,LayoutOrder=i,Size=UDim2.new(1,-10,0,th),ZIndex=pool.ZIndex},pool)
  for k=0,cols-1 do local entry=egg.Pool[i+k]if not entry then break end local p=a.Config.Pets[entry.Species]or{}local r=panel(row,entry.Species,Rarity[p.Rarity]or Gray,UDim2.fromOffset(k*(cell+10),0),UDim2.fromOffset(cell,th))
   image(r,p.Icon,UDim2.fromOffset(10,5),UDim2.new(1,-20,0,th-55),false,entry.Species)
   fitted(r,p.Name or entry.Species,18,UDim2.new(0,5,1,-51),UDim2.new(1,-10,0,23))
   local chance=entry.Chance and entry.Chance*100 or(total>0 and(entry.Weight or 0)/total*100 or 0)
   fitted(r,string.format(chance<1 and"%.2f%%"or"%.1f%%",chance),18,UDim2.new(0,5,1,-27),UDim2.new(1,-10,0,22),C(255,230,65))
  end
 end
end
local function buildIndex(root,a)
 local regions,seen=regionList(a.Config,a.Data)local lookup={}local total,found=0,0
 for _,r in regions do for _,id in r.Pets do lookup[id]=r if r.Id~="Legacy"then total+=1 if seen[id]then found+=1 end end end end
 if not M.SelectedId or not lookup[M.SelectedId]then M.SelectedId=nil for _,r in regions do for _,id in r.Pets do if seen[id]then M.SelectedId=id break end end if M.SelectedId then break end end M.SelectedId=M.SelectedId or regions[1]and regions[1].Pets[1]end
 local sideW=a.Compact and 252 or 284 local leftW=a.Width-sideW-18
 local scroller=scroll(root,"RegionIndex",UDim2.new(),UDim2.new(0,leftW,1,0))listLayout(scroller,16)
 local side=clone("Container",{Name="PetDetails",BackgroundTransparency=1,Position=UDim2.new(1,-sideW,0,0),Size=UDim2.new(0,sideW,1,0),ZIndex=root.ZIndex},root)
 local summaryH=math.max(108,math.floor(a.Height*.34))local detailH=a.Height-summaryH-22
 local detail=panel(side,"SelectedPet",Blue,UDim2.fromOffset(4,4),UDim2.new(1,-10,0,detailH))
 local regionName=fitted(detail,"",22,UDim2.fromOffset(8,5),UDim2.new(1,-16,0,31))
 local preview=image(detail,"",UDim2.new(.12,0,.18,0),UDim2.fromScale(.76,.47))preview.Name="DetailPetImage"
 local name=fitted(detail,"",30,UDim2.new(0,8,.66,0),UDim2.new(1,-16,.15,0))name.Name="DetailPetName"
 local rare=fitted(detail,"",21,UDim2.new(0,8,.82,0),UDim2.new(1,-16,.12,0))
 local bonus=panel(side,"CollectionSummary",C(102,200,55),UDim2.fromOffset(4,detailH+14),UDim2.new(1,-10,0,summaryH))
 local bonusText=fitted(bonus,"",22,UDim2.fromOffset(8,6),UDim2.new(1,-16,0,26),C(255,245,95))
 fitted(bonus,"Collection · "..found.." / "..total,20,UDim2.fromOffset(8,34),UDim2.new(1,-16,0,22))
 if summaryH>135 then bar(bonus,UDim2.fromOffset(12,66),UDim2.new(1,-24,0,22),found,total)end
 local open=panel(bonus,"ViewEgg",Blue,UDim2.new(0,10,1,-43),UDim2.new(1,-20,0,34),true)
 local openText=fitted(open,"View Egg",20,UDim2.fromOffset(5,3),UDim2.new(1,-10,1,-6))
 local selectedBorder=nil
 local tileBorders={}
 local function select(id)
  local p=a.Config.Pets[id]local r=lookup[id]if not p or not r then return end M.SelectedId=id
  preview.Image=p.Icon or""preview.ImageColor3=seen[id]and White or Ink
  name.Text=seen[id]and(p.Name or id)or"???"rare.Text=p.Rarity or"Common"regionName.Text=r.Id=="Special"and"Special Collection"or r.Id=="Legacy"and"Legacy Collection"or"Found in "..r.Name
  detail.BackgroundColor3=Rarity[p.Rarity]or Blue bonusText.Text="+"..(p.Blocks or 0).." blocks · -"..math.floor((p.Dodge or 0)*100).."% dmg · +"..string.format("%g",(p.GemBonus or 0)*100).."% gems"
  local b=tileBorders[id]if selectedBorder then selectedBorder.Color=Ink selectedBorder.Thickness=2 end if b then b.Color=C(255,255,255)b.Thickness=4 end selectedBorder=b
  openText.Text=Art[r.Id]and"View "..r.Name.." Egg"or"View Eggs"
 end
 open.Activated:Connect(function()local r=lookup[M.SelectedId]M.EggOpen=r~=nil and Art[r.Id]~=nil a.SelectEgg(r and Art[r.Id]and r.Id or"Meadow")end)
 for order,r in regions do
  local photoW=a.Compact and 100 or 112 local tileW=math.floor((leftW-photoW-56)/4)local tileH=a.Compact and 91 or 106 local rows=math.ceil(#r.Pets/4)local h=rows*(tileH+8)+30
  local section=clone("Container",{Name=r.Id.."Collection",BackgroundTransparency=1,Size=UDim2.new(1,-10,0,h),LayoutOrder=order,ZIndex=scroller.ZIndex},scroller)
  local photo=panel(section,"RegionCard",Art[r.Id]and Art[r.Id].Color or Gray,UDim2.new(),UDim2.new(0,photoW,1,-2))landscape(photo,r.Id)
  fitted(photo,r.Name,25,UDim2.fromOffset(4,8),UDim2.new(1,-8,0,36))
  fitted(photo,r.Found.." / "..#r.Pets,18,UDim2.new(0,4,1,-31),UDim2.new(1,-8,0,24))
  for i,id in r.Pets do
   local p=a.Config.Pets[id]local col=(i-1)%4 local row=math.floor((i-1)/4)
   local tile=panel(section,id,Rarity[p.Rarity]or Gray,UDim2.fromOffset(photoW+10+col*(tileW+8),row*(tileH+8)),UDim2.fromOffset(tileW,tileH))
   local b=tile:FindFirstChildOfClass("UIStroke")b.Thickness=2 tileBorders[id]=b
   fitted(tile,p.Rarity or"Common",16,UDim2.fromOffset(4,2),UDim2.new(1,-8,0,20),nil,Enum.TextXAlignment.Left)
   image(tile,p.Icon,UDim2.fromOffset(10,23),UDim2.new(1,-20,1,-46),not seen[id],id)
   fitted(tile,seen[id]and(p.Name or id)or"???",16,UDim2.new(0,4,1,-24),UDim2.new(1,-8,0,21))
   tap(tile,function()select(id)end)
  end
  bar(section,UDim2.fromOffset(photoW+10,rows*(tileH+8)),UDim2.new(1,-photoW-18,0,24),r.Found,#r.Pets)
 end
 if M.SelectedId then select(M.SelectedId)end
 local saved=M.IndexScroll task.defer(function()if scroller.Parent then scroller.CanvasPosition=Vector2.new(0,saved)end end)
 scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(function()M.IndexScroll=scroller.CanvasPosition.Y end)
end
function M.Build(parent,a)
 local root=clone("Container",{Name=a.Tab=="Index"and"PetIndexBrowser"or"EggRegionBrowser",BackgroundTransparency=1,Size=UDim2.fromOffset(a.Width,a.Height),LayoutOrder=2,ZIndex=parent.ZIndex+1},parent)
 if a.Tab=="Index"then buildIndex(root,a)else buildEggs(root,a)end return root
end
return M