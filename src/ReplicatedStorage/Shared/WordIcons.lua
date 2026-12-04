local M={Icons={}}
M.Icons["Shapes"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(47,66),Size=Vector2.new(188,198)}
M.Icons["Colors"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(279,71),Size=Vector2.new(214,192)}
M.Icons["Clothes"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(521,71),Size=Vector2.new(226,193)}
M.Icons["Places"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(778,57),Size=Vector2.new(224,215)}
M.Icons["Objects"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(32,301),Size=Vector2.new(207,190)}
M.Icons["People"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(265,318),Size=Vector2.new(244,171)}
M.Icons["Work"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(524,303),Size=Vector2.new(232,188)}
M.Icons["Health"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(784,297),Size=Vector2.new(214,201)}
M.Icons["Words"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(25,535),Size=Vector2.new(220,183)}
M.Icons["Describing"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(261,513),Size=Vector2.new(242,215)}
M.Icons["Fantasy"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(522,525),Size=Vector2.new(235,196)}
M.Icons["General"]={Image="rbxassetid://108167704057751",Offset=Vector2.new(789,516),Size=Vector2.new(210,209)}
M.Icons["Numbers"]={Image="rbxassetid://83545999304986",Offset=Vector2.new(106,111),Size=Vector2.new(819,853)}
M.Icons["Food"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(32,24),Size=Vector2.new(210,233)}
M.Icons["Animals"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(269,41),Size=Vector2.new(242,215)}
M.Icons["Nature"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(526,24),Size=Vector2.new(231,236)}
M.Icons["Home"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(772,41),Size=Vector2.new(235,212)}
M.Icons["Actions"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(17,295),Size=Vector2.new(238,206)}
M.Icons["Travel"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(262,291),Size=Vector2.new(249,212)}
M.Icons["Weather"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(515,280),Size=Vector2.new(240,227)}
M.Icons["School"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(772,279),Size=Vector2.new(239,231)}
M.Icons["Feelings"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(24,525),Size=Vector2.new(218,215)}
M.Icons["Body"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(271,535),Size=Vector2.new(237,200)}
M.Icons["Time"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(531,523),Size=Vector2.new(218,218)}
M.Icons["Art"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(768,523),Size=Vector2.new(235,213)}
M.Icons["Music"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(13,760),Size=Vector2.new(253,225)}
M.Icons["Sports"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(281,763),Size=Vector2.new(219,218)}
M.Icons["Fun"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(532,760),Size=Vector2.new(218,237)}
M.Icons["Science"]={Image="rbxassetid://122464311935162",Offset=Vector2.new(771,768),Size=Vector2.new(240,231)}
function M.Apply(label,category)
 local def=M.Icons[category] or M.Icons.General
 label.Image=def.Image label.ImageRectOffset=def.Offset label.ImageRectSize=def.Size label.ScaleType=Enum.ScaleType.Fit
 label:SetAttribute("Category",category or "General")
end
return M

