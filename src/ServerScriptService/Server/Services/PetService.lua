local Data=require(script.Parent.DataService)
local C=require(game.ReplicatedStorage.Shared.PetConfig)
local E=require(game.ReplicatedStorage.Shared.EconomyConfig)
local Http=game:GetService("HttpService")
local S={Random=Random.new()}
function S.GetGemMultiplier(p)
 local d=Data.Get(p) if not d then return 1 end local bonus=0
 for _,id in ipairs(d.Equipped) do local pet=d.Pets[id] local def=pet and C.Pets[pet.Species] if def then bonus+=def.GemBonus end end
 return (1+math.min(.3,bonus))*(d.Entitlements.DoubleGems and 2 or 1)
end
function S.GetBlockBonusChance(p) return 0 end
-- Sum of the perks of every equipped pet (capped by PetConfig.PerkCaps).
function S.GetPerks(p)
 local out={Blocks=0,Dodge=0}
 local d=Data.Get(p) if not d then return out end
 for _,id in ipairs(d.Equipped) do local pet=d.Pets[id] local def=pet and C.Pets[pet.Species]
  if def then out.Blocks+=def.Blocks or 0 out.Dodge+=def.Dodge or 0 end end
 local caps=C.PerkCaps or {}
 out.Blocks=math.min(out.Blocks,caps.Blocks or 8) out.Dodge=math.min(out.Dodge,caps.Dodge or .45)
 return out
end
function S.GetBonusBlocks(p) return S.GetPerks(p).Blocks end
function S.GetDodgeChance(p) return S.GetPerks(p).Dodge end
function S.Hatch(p,eggName)
 local d=Data.Get(p) local egg=C.Eggs[eggName]
 if not d or not egg then return false,"Choose an egg." end
 local count=0 for _ in pairs(d.Pets) do count+=1 end
 if count>=E.MaxPets then return false,"Your collection is full." end
 if d.Gems<egg.Cost then return false,"You need "..egg.Cost.." gems." end
 d.Gems-=egg.Cost local total=0 for _,row in ipairs(egg.Pool) do total+=row.Weight end
 local roll=S.Random:NextNumber()*total local species=egg.Pool[#egg.Pool].Species
 for _,row in ipairs(egg.Pool) do roll-=row.Weight if roll<=0 then species=row.Species break end end
 local id=Http:GenerateGUID(false) d.Pets[id]={Id=id,Species=species} d.SeenPets[species]=true
 if #d.Equipped==0 then table.insert(d.Equipped,id) end
 S.Replicate(p) Data.Sync(p)
 local def=C.Pets[species] local payload={Id=id,Species=species,Name=def.Name,Rarity=def.Rarity,Color=def.Color,Egg=eggName}
 local event=game.ReplicatedStorage.Remotes:FindFirstChild("PetHatched") if event then event:FireClient(p,payload) end
 return true,"You hatched "..def.Name.."!",payload
end
function S.Grant(p,species)
 local d=Data.Get(p) local def=C.Pets[species]
 if not d or not def then return false,"Unknown pet." end
 local count=0 for _ in pairs(d.Pets) do count+=1 end
 if count>=E.MaxPets then return false,"Your collection is full." end
 local id=Http:GenerateGUID(false) d.Pets[id]={Id=id,Species=species} d.SeenPets[species]=true
 if #d.Equipped==0 then table.insert(d.Equipped,id) end
 S.Replicate(p) Data.Sync(p)
 local payload={Id=id,Species=species,Name=def.Name,Rarity=def.Rarity,Color=def.Color}
 local event=game.ReplicatedStorage.Remotes:FindFirstChild("PetHatched") if event then event:FireClient(p,payload) end
 return true,"You got "..def.Name.."!",payload
end
function S.Equip(p,id,unequip)
 local d=Data.Get(p) if not d or type(id)~="string" or not d.Pets[id] then return false,"You do not own that pet." end
 local found=table.find(d.Equipped,id)
 if unequip then if found then table.remove(d.Equipped,found) end
 elseif not found then
  local cap=d.Entitlements.ExtraEquip and E.ExtraEquip or E.MaxEquipped
  if #d.Equipped>=cap then return false,"Unequip a pet to free a slot." end table.insert(d.Equipped,id)
 end
 S.Replicate(p) Data.Sync(p) return true,unequip and "Pet unequipped." or "Pet equipped."
end
function S.Replicate(p)
 local d=Data.Get(p) if not d then return end local pets={}
 for _,id in ipairs(d.Equipped) do if d.Pets[id] then table.insert(pets,d.Pets[id].Species) end end
 p:SetAttribute("EquippedPets",Http:JSONEncode(pets))
 local perks=S.GetPerks(p) p:SetAttribute("PetBonusBlocks",perks.Blocks) p:SetAttribute("PetDodge",perks.Dodge)
end
function S.Init() game.Players.PlayerAdded:Connect(function(p) task.spawn(function() if Data.WaitFor(p,30) then S.Replicate(p) end end) end) end
function S.Start() for _,p in ipairs(game.Players:GetPlayers()) do task.spawn(function() if Data.WaitFor(p,30) then S.Replicate(p) end end) end end
return S
