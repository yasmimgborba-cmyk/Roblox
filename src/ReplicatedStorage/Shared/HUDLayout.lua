local Players=game:GetService("Players")
local L={}
function L.Compute(area)
 local lp=Players.LocalPlayer
 local inRound=lp~=nil and lp:GetAttribute("InRound")==true
 local w,h=math.max(320,area.X),math.max(220,area.Y)
 local compact=w<1000 or h<500
 local gap=compact and 6 or 8
 local cell=compact and (h>=360 and 52 or 40) or math.clamp(math.floor(h*.14),72,96)
 local mw,mh=cell*2+gap,cell*3+gap*2
 local walletW=compact and 154 or 208
 local walletH=compact and 38 or 44
 local pc=compact and (h>=360 and 52 or 40) or math.clamp(math.floor(h*.105),60,76)
 local cols=2
 local powerSlots=inRound and 7 or 5
 local pw,ph=cols*pc+(cols-1)*gap,math.ceil(powerSlots/cols)*pc+(math.ceil(powerSlots/cols)-1)*gap
 local sc=compact and (h>=360 and 46 or 38) or math.clamp(math.floor(h*.1),58,74)
 local sideY=8+(compact and 38 or 44)+(compact and 8 or 12)
 local gs=compact and 40 or 52
 local dw,dh=compact and 98 or 122,compact and 34 or 36
 local py=compact and 54 or math.max(74,math.floor((h-ph)*.5))
 local cw=math.min(compact and 460 or 780,w*(compact and .55 or .54),w-2*(walletW+24))
 cw=math.max(245,cw)
 local ch=compact and 66 or 112
 local aw=math.min(compact and 450 or 670,w*(compact and .59 or .47))
 local ah=compact and 52 or 68
 local panelW=math.min(760,w-28)
 local panelH=math.min(570,h-24)
 return {
  Compact=compact,Width=w,Height=h,
  Menu={X=12,Y=compact and 8 or math.max(80,math.floor((h-mh)*.48)),Cell=cell,Gap=gap,Width=mw,Height=mh},
  Wallet={X=w-walletW-12,Y=8,Width=walletW,Height=walletH},
  Card={X=(w-cw)/2,Y=8,Width=cw,Height=ch},
  InRound=inRound,
  Powers={X=12,Y=py,Cell=pc,Gap=gap,Columns=cols,Width=pw,Height=ph},
  Side={X=w-sc-12,Y=sideY,Cell=sc,Gap=gap},
  Gear={X=w-gs-12,Y=h-gs-12,Size=gs},
  Dance=inRound and {X=w-dw-12,Y=sideY+2*sc+gap+10,Width=dw,Height=dh} or {X=compact and w-pw-116 or w-134,Y=compact and py+50 or math.min(h-55,py+ph+10),Width=dw,Height=dh},
  Answer={X=(w-aw)/2,Y=h-ah-12,Width=aw,Height=ah},
  Panel={X=(w-panelW)/2,Y=(h-panelH)/2,Width=panelW,Height=panelH},
  Toast={X=(w-math.min(460,w*.6))/2,Y=math.floor(h*.66),Width=math.min(460,w*.6),Height=48},
 }
end
return L