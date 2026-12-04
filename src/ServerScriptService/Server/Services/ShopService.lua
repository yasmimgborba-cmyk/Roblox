local Marketplace=game:GetService("MarketplaceService")
local Players=game:GetService("Players")
local Data=require(script.Parent.DataService)
local Products=require(game.ReplicatedStorage.Shared.ProductConfig)
local S={Busy={},Prices={},LastRefresh=0}
function S.Catalog()
 local out={}
 for key,item in pairs(Products) do
  local info=S.Prices[key]
  table.insert(out,{Key=key,Name=item.Name,Kind=item.Kind,Id=item.Id,Enabled=item.Id>0 and info~=nil,Price=info and info.PriceInRobux or nil})
 end
 table.sort(out,function(a,b) return a.Key<b.Key end) return out
end
function S.Refresh()
 for key,item in pairs(Products) do if item.Id>0 then local ok,info=pcall(Marketplace.GetProductInfo,Marketplace,item.Id,item.Kind=="Pass" and Enum.InfoType.GamePass or Enum.InfoType.Product) if ok then S.Prices[key]=info end end end
end
function S.Entitlements(p)
 local d=Data.WaitFor(p,30) if not d then return end
 for key,item in pairs(Products) do if item.Kind=="Pass" and item.Id>0 then local ok,owned=pcall(Marketplace.UserOwnsGamePassAsync,Marketplace,p.UserId,item.Id) if ok then d.Entitlements[key]=owned end end end
 for key,item in pairs(Products) do if item.Kind=="Pass" then p:SetAttribute("Pass"..key,d.Entitlements[key]==true) end end
 Data.Sync(p)
end
function S.Purchase(p,key)
 local item=Products[key] if not item or item.Id<=0 or not S.Prices[key] then return false,"This offer is not configured yet." end
 if not Data.Get(p) then return false,"Your progress is still loading." end
 if item.Kind=="Pass" then Marketplace:PromptGamePassPurchase(p,item.Id) else Marketplace:PromptProductPurchase(p,item.Id) end
 return true,"Purchase opened."
end
function S.ProcessReceipt(receipt)
 local p=Players:GetPlayerByUserId(receipt.PlayerId) local d=p and Data.Get(p)
 if not d or Data.Closing or S.Busy[p] then return Enum.ProductPurchaseDecision.NotProcessedYet end
 local product,productKey for key,def in pairs(Products) do if def.Kind=="Product" and def.Id>0 and def.Id==receipt.ProductId then product=def productKey=key break end end
 if not product then return Enum.ProductPurchaseDecision.NotProcessedYet end
 S.Busy[p]=true
 local id=tostring(receipt.PurchaseId)
 if not d.Receipts[id] then
  d.Receipts[id]={At=os.time(),ProductId=receipt.ProductId}
  for _,key in ipairs({"Gems","Hints","Restores"}) do local amount=product[key] if amount then d[key]+=amount if key=="Gems" then d.Stats.TotalGems+=amount end end end
  if product.Power or product.Troll or product.Restores then local ok,err=pcall(function() require(script.Parent.RobuxService).GrantEffect(p,productKey) end) if not ok then warn("Receipt effect failed: "..tostring(err)) end end
 end
 local saved=Data.Save(p,false) S.Busy[p]=nil Data.Sync(p)
 return saved and Enum.ProductPurchaseDecision.PurchaseGranted or Enum.ProductPurchaseDecision.NotProcessedYet
end
function S.Init()
 Marketplace.ProcessReceipt=S.ProcessReceipt
 Marketplace.PromptGamePassPurchaseFinished:Connect(function(p,id,purchased) if purchased then task.spawn(S.Entitlements,p) end end)
 Players.PlayerAdded:Connect(function(p) task.spawn(S.Entitlements,p) end)
end
function S.Start() task.spawn(S.Refresh) for _,p in ipairs(Players:GetPlayers()) do task.spawn(S.Entitlements,p) end end
return S
