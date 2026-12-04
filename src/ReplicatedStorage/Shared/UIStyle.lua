local S={}
S.Font=Enum.Font.FredokaOne
S.StudsImage="rbxassetid://134539123265964"
S.Colors={Panel=Color3.fromRGB(40,150,255),Inner=Color3.fromRGB(160,70,240),Ink=Color3.new(0,0,0),Text=Color3.new(1,1,1),Blue=Color3.fromRGB(70,170,255),Green=Color3.fromRGB(120,245,20),Yellow=Color3.fromRGB(255,214,40),Gold=Color3.fromRGB(255,190,30),Red=Color3.fromRGB(235,64,84),Purple=Color3.fromRGB(139,79,222),Orange=Color3.fromRGB(255,120,60),Muted=Color3.fromRGB(195,199,209)}
local function sheet(id,x,y,cell) return {Image="rbxassetid://"..id,Offset=Vector2.new(x*cell,y*cell),Size=Vector2.new(cell,cell)} end
S.Icons={Pets=sheet("125117202200369",1,1,341),Shop=sheet("125117202200369",0,0,341),Restore=sheet("125117202200369",2,0,341),Rankings={Image="rbxassetid://74962903996388"},Daily={Image="rbxassetid://136690161633233"},Playtime=sheet("101054772141805",1,1,512),Settings={Image="rbxasset://textures/ui/Settings/MenuBarIcons/GameSettingsTab.png"},Gems={Image="rbxassetid://92423754605231"},Hint={Image="rbxassetid://100862401615570"},Watch={Image="rbxassetid://74962903996388"}}
S.Icons.Gems={Image="rbxassetid://92791661154817",Offset=Vector2.new(31,52),Size=Vector2.new(290,257)}
S.Icons.Replay={Image="rbxassetid://92791661154817",Offset=Vector2.new(346,57),Size=Vector2.new(313,251)}
S.Icons.Hint={Image="rbxassetid://92791661154817",Offset=Vector2.new(44,362),Size=Vector2.new(298,275)}
S.Icons.Blocks={Image="rbxassetid://92791661154817",Offset=Vector2.new(371,376),Size=Vector2.new(277,268)}
S.Icons.Restore={Image="rbxassetid://92791661154817",Offset=Vector2.new(30,676),Size=Vector2.new(293,294)}
S.Icons.Watch={Image="rbxassetid://92791661154817",Offset=Vector2.new(346,729),Size=Vector2.new(317,221)}
S.Icons.VIP={Image="rbxassetid://85636132993256"}
S.Icons.DoubleGems={Image="rbxassetid://76184347988288"}
S.Icons.ExtraEquip={Image="rbxassetid://100724527267809"}
S.Icons.Troll={Image="rbxassetid://106017435680467"}
S.Icons.Nuke={Image="rbxassetid://75023374288051"}
return S