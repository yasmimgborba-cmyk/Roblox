local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local BlockSkinConfig = require(ReplicatedStorage.Shared.BlockSkinConfig)
local AnimationShopConfig = require(ReplicatedStorage.Shared.AnimationShopConfig)
local PetConfig = require(ReplicatedStorage.Shared.PetConfig)
local PetVisuals = require(ReplicatedStorage.Shared.PetVisuals)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local LobbyShopService = {}

local RESTOCK_SECONDS = 300
local PET_PRICES = { Common = 500, Rare = 1000, Epic = 2500, Legendary = 6000, Mythic = 15000 }
local PET_WEIGHTS = { Common = 40, Rare = 30, Epic = 18, Legendary = 9, Mythic = 3 }

local Data, Pets
local shops
local busy = {}
local currentWindow

local function notify(player, text, good)
	local notice = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("MetaNotice")
	if notice then
		notice:FireClient(player, { Text = text, Good = good })
	end
end

local function profile(player)
	return Data and Data.Get(player)
end

local function ownedSkins(d)
	d.OwnedSkins = type(d.OwnedSkins) == "table" and d.OwnedSkins or {}
	d.OwnedSkins[BlockSkinConfig.Default] = true
	return d.OwnedSkins
end

local function syncSkins(player)
	local d = profile(player)
	if not d then
		return
	end
	local owned = ownedSkins(d)
	if not BlockSkinConfig.ById[d.EquippedSkin or ""] or not owned[d.EquippedSkin] then
		d.EquippedSkin = BlockSkinConfig.Default
	end
	local list = {}
	for id in pairs(owned) do
		table.insert(list, id)
	end
	player:SetAttribute("OwnedSkins", HttpService:JSONEncode(list))
	player:SetAttribute("BlockSkin", d.EquippedSkin)
end

function LobbyShopService.skinAction(player, skinId)
	local skin = BlockSkinConfig.ById[skinId]
	local d = profile(player)
	if not skin or not d then
		return false
	end
	local owned = ownedSkins(d)
	if owned[skin.Id] then
		d.EquippedSkin = skin.Id
		syncSkins(player)
		notify(player, skin.Name .. " blocks equipped!", true)
		return true
	end
	if (d.Gems or 0) < skin.Price then
		notify(player, "You need " .. skin.Price .. " gems for " .. skin.Name .. " blocks.")
		return false
	end
	d.Gems -= skin.Price
	owned[skin.Id] = true
	d.EquippedSkin = skin.Id
	Data.Sync(player)
	syncSkins(player)
	notify(player, "Bought " .. skin.Name .. " blocks!", true)
	return true
end

local function ownedAnims(d)
	d.OwnedAnims = type(d.OwnedAnims) == "table" and d.OwnedAnims or {}
	d.OwnedAnims[AnimationShopConfig.Default] = true
	return d.OwnedAnims
end

local function syncAnims(player)
	local d = profile(player)
	if not d then
		return
	end
	local owned = ownedAnims(d)
	if not AnimationShopConfig.ById[d.EquippedAnim or ""] or not owned[d.EquippedAnim] then
		d.EquippedAnim = AnimationShopConfig.Default
	end
	local list = {}
	for id in pairs(owned) do
		table.insert(list, id)
	end
	player:SetAttribute("OwnedAnims", HttpService:JSONEncode(list))
	player:SetAttribute("VictoryAnim", d.EquippedAnim)
end

function LobbyShopService.animAction(player, animId)
	local entry = AnimationShopConfig.ById[animId]
	local d = profile(player)
	if not entry or not d then
		return false
	end
	local owned = ownedAnims(d)
	if owned[entry.Id] then
		d.EquippedAnim = entry.Id
		syncAnims(player)
		notify(player, entry.Name .. " animation equipped!", true)
		return true
	end
	if (d.Gems or 0) < entry.Price then
		notify(player, "You need " .. entry.Price .. " gems for the " .. entry.Name .. " animation.")
		return false
	end
	d.Gems -= entry.Price
	owned[entry.Id] = true
	d.EquippedAnim = entry.Id
	Data.Sync(player)
	syncAnims(player)
	notify(player, "Bought the " .. entry.Name .. " animation!", true)
	return true
end

local function spawnDummies()
	local folder = shops and shops:FindFirstChild("AnimShop")
	if not folder then
		return
	end
	for _, stand in ipairs(folder:GetChildren()) do
		local entry = AnimationShopConfig.ById[stand.Name]
		local base = stand:FindFirstChild("Pedestal")
		local display = stand:FindFirstChild("Display")
		if entry and base and display then
			display:ClearAllChildren()
			local description = Instance.new("HumanoidDescription")
			local skin = Color3.fromRGB(255, 214, 170)
			description.HeadColor = skin
			description.LeftArmColor = skin
			description.RightArmColor = skin
			description.TorsoColor = entry.Shirt
			description.LeftLegColor = Color3.fromRGB(50, 60, 90)
			description.RightLegColor = Color3.fromRGB(50, 60, 90)
			local ok, dummy = pcall(function()
				return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
			end)
			if ok and dummy then
				dummy.Name = entry.Name
				local humanoid = dummy:FindFirstChildOfClass("Humanoid")
				local root = dummy:FindFirstChild("HumanoidRootPart")
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				for _, d in ipairs(dummy:GetDescendants()) do
					if d:IsA("BasePart") then
						d.CanCollide = false
						d.CanQuery = false
						d.CanTouch = false
					end
				end
				root.Anchored = true
				local top = base.Position.Y + base.Size.Y / 2 + 0.4
				local height = humanoid.HipHeight + root.Size.Y / 2
				local facing = (base.CFrame - base.Position) * CFrame.Angles(0, math.pi, 0)
				dummy:PivotTo(CFrame.new(base.Position.X, top + height, base.Position.Z) * facing)
				dummy.Parent = display
				local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
				local animation = Instance.new("Animation")
				animation.AnimationId = entry.AnimationId
				pcall(function()
					local track = animator:LoadAnimation(animation)
					track.Looped = true
					track:Play()
				end)
			end
		end
	end
end

local function windowNow()
	return math.floor(os.time() / RESTOCK_SECONDS)
end

local function stockFor(window, slots)
	local rng = Random.new(window * 7919 + 17)
	local byRarity = {}
	for id, def in pairs(PetConfig.Pets) do
		if not def.Legacy and PET_WEIGHTS[def.Rarity] then
			byRarity[def.Rarity] = byRarity[def.Rarity] or {}
			table.insert(byRarity[def.Rarity], id)
		end
	end
	for _, list in pairs(byRarity) do
		table.sort(list)
	end
	local total = 0
	for _, w in pairs(PET_WEIGHTS) do
		total += w
	end
	local order = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
	local stock, used = {}, {}
	for slot = 1, slots do
		local species
		for _ = 1, 12 do
			local roll = rng:NextNumber() * total
			local rarity = "Common"
			for _, r in ipairs(order) do
				roll -= PET_WEIGHTS[r]
				if roll <= 0 then
					rarity = r
					break
				end
			end
			local list = byRarity[rarity]
			species = list[rng:NextInteger(1, #list)]
			if not used[species] then
				break
			end
		end
		used[species] = true
		local def = PetConfig.Pets[species]
		local eggId, chance
		for id, e in pairs(PetConfig.Eggs) do
			for _, row in ipairs(e.Pool) do
				if row.Species == species then
					eggId, chance = id, row.Chance
				end
			end
		end
		stock[slot] = { Species = species, Rarity = def.Rarity, Price = PET_PRICES[def.Rarity], Name = def.Name, Egg = eggId, Chance = chance }
	end
	return stock
end

local function petSlots()
	local folder = shops and shops:FindFirstChild("PetShop")
	if not folder then
		return {}, nil
	end
	local slots = {}
	for _, slot in ipairs(folder:GetChildren()) do
		local index = tonumber(string.match(slot.Name, "^Slot(%d+)$"))
		if index then
			slots[index] = slot
		end
	end
	return slots, folder
end

local function restock()
	local slots, folder = petSlots()
	if not folder then
		return
	end
	local window = windowNow()
	currentWindow = window
	local stock = stockFor(window, #slots)
	folder:SetAttribute("Window", window)
	folder:SetAttribute("RestockAt", (window + 1) * RESTOCK_SECONDS)
	for index, slot in pairs(slots) do
		local item = stock[index]
		slot:SetAttribute("Species", item.Species)
		slot:SetAttribute("PetName", item.Name)
		slot:SetAttribute("Rarity", item.Rarity)
		slot:SetAttribute("Price", item.Price)
		slot:SetAttribute("Egg", item.Egg)
		slot:SetAttribute("Chance", item.Chance)
		local display = slot:FindFirstChild("Display")
		local stand = slot:FindFirstChild("Pedestal")
		if display and stand then
			display:ClearAllChildren()
			local model = PetVisuals.Create(item.Species)
			if model then
				model:ScaleTo(1.6)
				local _, size = model:GetBoundingBox()
				local top = stand.Position.Y + stand.Size.Y / 2
				local facing = (stand.CFrame - stand.Position) * CFrame.Angles(0, math.pi, 0)
				model:PivotTo(CFrame.new(stand.Position.X, top + size.Y / 2 + 0.2, stand.Position.Z) * facing)
				model.Parent = display
			end
		end
	end
end

function LobbyShopService.buyPet(player, slot)
	local d = profile(player)
	local species = slot:GetAttribute("Species")
	local price = slot:GetAttribute("Price")
	if not d or not species or type(price) ~= "number" then
		return false
	end
	d.ShopPetBuys = type(d.ShopPetBuys) == "table" and d.ShopPetBuys or {}
	local key = tostring(currentWindow) .. ":" .. slot.Name
	if d.ShopPetBuys[key] then
		notify(player, "You already bought this pet. New pets arrive soon!")
		return false
	end
	if (d.Gems or 0) < price then
		notify(player, "You need " .. price .. " gems for " .. tostring(slot:GetAttribute("PetName")) .. ".")
		return false
	end
	d.Gems -= price
	local ok, message = Pets.Grant(player, species)
	if not ok then
		d.Gems += price
		Data.Sync(player)
		notify(player, message or "Could not add the pet.")
		return false
	end
	d.ShopPetBuys[key] = os.time()
	for k, stamp in pairs(d.ShopPetBuys) do
		if type(stamp) ~= "number" or os.time() - stamp > 3600 then
			d.ShopPetBuys[k] = nil
		end
	end
	Data.Sync(player)
	return true
end

local function guarded(player, fn, ...)
	if busy[player] then
		return
	end
	busy[player] = true
	local ok, err = pcall(fn, player, ...)
	busy[player] = nil
	if not ok then
		warn("LobbyShopService: " .. tostring(err))
	end
end

local function bindPrompts()
	local block = shops:FindFirstChild("BlockShop")
	if block then
		for _, stand in ipairs(block:GetChildren()) do
			local prompt = stand:FindFirstChild("BuyPrompt", true)
			if prompt then
				prompt.Triggered:Connect(function(player)
					guarded(player, LobbyShopService.skinAction, stand.Name)
				end)
			end
		end
	end
	local anims = shops:FindFirstChild("AnimShop")
	if anims then
		for _, stand in ipairs(anims:GetChildren()) do
			local prompt = stand:FindFirstChild("BuyPrompt", true)
			if prompt then
				prompt.Triggered:Connect(function(player)
					guarded(player, LobbyShopService.animAction, stand.Name)
				end)
			end
		end
	end
	-- PetShop slots show pets you can WIN from the eggs; "Buy" opens the Pets window on that egg.
	local petShop = shops:FindFirstChild("PetShop")
	if petShop then
		for _, slot in ipairs(petShop:GetChildren()) do
			local prompt = slot:FindFirstChild("BuyPrompt", true)
			if prompt then
				prompt.ActionText = "Buy"
				prompt.Enabled = true
				prompt.Triggered:Connect(function(player)
					local notice = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("MetaNotice")
					if notice then
						notice:FireClient(player, { Open = "Pets", Egg = slot:GetAttribute("Egg") })
					end
				end)
			end
		end
	end
end

function LobbyShopService.Init()
	Data = require(script.Parent.DataService)
	Pets = require(script.Parent.PetService)
	shops = workspace:WaitForChild("Lobby"):FindFirstChild("Shops")
	Remotes.fn("SkinAction").OnServerInvoke = function(player, skinId)
		if type(skinId) ~= "string" then
			return false
		end
		local result = false
		guarded(player, function(p)
			result = LobbyShopService.skinAction(p, skinId)
		end)
		return result
	end
	Remotes.fn("AnimAction").OnServerInvoke = function(player, animId)
		if type(animId) ~= "string" then
			return false
		end
		local result = false
		guarded(player, function(p)
			result = LobbyShopService.animAction(p, animId)
		end)
		return result
	end
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

function LobbyShopService.Start()
	local function ready(player)
		if Data.WaitFor(player, 30) then
			syncSkins(player)
			syncAnims(player)
		end
	end
	Players.PlayerAdded:Connect(function(player)
		task.spawn(ready, player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(ready, player)
	end
	if not shops then
		return
	end
	bindPrompts()
	task.spawn(spawnDummies)
	task.spawn(function()
		while true do
			pcall(restock)
			task.wait(math.max(1, (windowNow() + 1) * RESTOCK_SECONDS - os.time()))
		end
	end)

end

return LobbyShopService
