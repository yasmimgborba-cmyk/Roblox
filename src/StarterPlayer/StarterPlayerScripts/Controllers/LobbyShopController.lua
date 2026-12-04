local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlockSkinConfig = require(ReplicatedStorage.Shared.BlockSkinConfig)
local AnimationShopConfig = require(ReplicatedStorage.Shared.AnimationShopConfig)

local LobbyShopController = {}

local player = Players.LocalPlayer
local shops
local spinning = {}

local RARITY_COLORS = {
	Common = Color3.fromRGB(70, 74, 86),
	Rare = Color3.fromRGB(40, 150, 70),
	Epic = Color3.fromRGB(140, 60, 220),
	Legendary = Color3.fromRGB(230, 160, 20),
	Mythic = Color3.fromRGB(230, 50, 120),
}

local function owned()
	local raw = player:GetAttribute("OwnedSkins")
	local set = { [BlockSkinConfig.Default] = true }
	if type(raw) == "string" then
		local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(list) == "table" then
			for _, id in ipairs(list) do
				set[id] = true
			end
		end
	end
	return set
end

local function refreshBlocks()
	local folder = shops and shops:FindFirstChild("BlockShop")
	if not folder then
		return
	end
	local have = owned()
	local equipped = player:GetAttribute("BlockSkin") or BlockSkinConfig.Default
	for _, stand in ipairs(folder:GetChildren()) do
		local base = stand:FindFirstChild("Pedestal")
		local action = base and base:FindFirstChild("Action", true)
		local prompt = base and base:FindFirstChild("BuyPrompt")
		local skin = BlockSkinConfig.ById[stand.Name]
		if skin and not stand:GetAttribute("ToxicStyled") then
			-- Paint the display blocks + label with the toxic skin.
			stand:SetAttribute("ToxicStyled", true)
			local i = 0
			for _, part in ipairs(stand:GetChildren()) do
				if part:IsA("BasePart") and part.Name == "Block" then
					i += 1
					local style = BlockSkinConfig.style(skin.Id, i)
					part.Color = style.Color
					part.Material = style.Material
					part.Transparency = style.Transparency
				end
			end
			local info = base and base:FindFirstChild("Info")
			if info then
				if info:FindFirstChild("Title") then
					info.Title.Text = skin.Name
				end
				if info:FindFirstChild("Price") then
					info.Price.Text = skin.Price > 0 and (skin.Price .. " Gems") or "FREE"
				end
			end
			if prompt then
				prompt.ObjectText = skin.Name .. " blocks"
			end
		end
		if action and skin then
			local text, color
			if equipped == stand.Name then
				text, color = "Equipped", Color3.fromRGB(110, 255, 140)
			elseif have[stand.Name] then
				text, color = "Equip", Color3.new(1, 1, 1)
			else
				text, color = "Buy", Color3.new(1, 1, 1)
			end
			action.Text = text
			action.TextColor3 = color
			if prompt then
				prompt.ActionText = text == "Equipped" and "Equipped" or text
				prompt.Enabled = text ~= "Equipped"
			end
		end
	end
end

local function refreshAnims()
	local folder = shops and shops:FindFirstChild("AnimShop")
	if not folder then
		return
	end
	local have = { [AnimationShopConfig.Default] = true }
	local raw = player:GetAttribute("OwnedAnims")
	if type(raw) == "string" then
		local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(list) == "table" then
			for _, id in ipairs(list) do
				have[id] = true
			end
		end
	end
	local equipped = player:GetAttribute("VictoryAnim") or AnimationShopConfig.Default
	for _, stand in ipairs(folder:GetChildren()) do
		local base = stand:FindFirstChild("Pedestal")
		local action = base and base:FindFirstChild("Action", true)
		local prompt = base and base:FindFirstChild("BuyPrompt")
		if action then
			local text = equipped == stand.Name and "Equipped" or (have[stand.Name] and "Equip" or "Buy")
			action.Text = text
			action.TextColor3 = text == "Equipped" and Color3.fromRGB(110, 255, 140) or Color3.new(1, 1, 1)
			if prompt then
				prompt.ActionText = text
				prompt.Enabled = text ~= "Equipped"
			end
		end
	end
end

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function refreshPets()
	local folder = shops and shops:FindFirstChild("PetShop")
	if not folder then
		return
	end
	local restockAt = folder:GetAttribute("RestockAt")
	local PetConfig = require(ReplicatedStorage.Shared.PetConfig)
	for _, slot in ipairs(folder:GetChildren()) do
		local stand = slot:FindFirstChild("Pedestal")
		local info = stand and stand:FindFirstChild("Info")
		local id = slot:GetAttribute("Species")
		local def = id and PetConfig.Pets[id]
		if info and def then
			local chance = (slot:GetAttribute("Chance") or 0) * 100
			local egg = PetConfig.Eggs[slot:GetAttribute("Egg") or ""]
			info.PetName.Text = def.Name
			info.Price.Text = (egg and egg.Name or "Egg") .. " · " .. string.format(chance < 1 and "%.2f%%" or "%.1f%%", chance)
			info.Timer.Text = type(restockAt) == "number" and ("New pets in " .. formatTime(restockAt - workspace:GetServerTimeNow())) or ""
			info.Tag.Rarity.Text = string.upper(def.Rarity or "COMMON")
			local prompt = stand:FindFirstChild("BuyPrompt")
			if prompt then
				prompt.ObjectText = def.Name
				prompt.ActionText = "Buy"
			end
		end
	end
end

local function trackDisplays()
	local folder = shops and shops:FindFirstChild("PetShop")
	if not folder then
		return
	end
	for _, slot in ipairs(folder:GetChildren()) do
		local display = slot:FindFirstChild("Display")
		if display then
			local function capture()
				task.defer(function()
					local model = display:FindFirstChildWhichIsA("Model")
					if model then
						spinning[slot] = { Model = model, Base = model:GetPivot(), Phase = math.random() * 6 }
					else
						spinning[slot] = nil
					end
				end)
			end
			display.ChildAdded:Connect(capture)
			display.ChildRemoved:Connect(capture)
			capture()
		end
	end
end

function LobbyShopController.Init()
	shops = workspace:WaitForChild("Lobby"):WaitForChild("Shops", 10)
end

function LobbyShopController.Start()
	if not shops then
		return
	end
	player:GetAttributeChangedSignal("OwnedSkins"):Connect(refreshBlocks)
	player:GetAttributeChangedSignal("BlockSkin"):Connect(refreshBlocks)
	refreshBlocks()
	player:GetAttributeChangedSignal("OwnedAnims"):Connect(refreshAnims)
	player:GetAttributeChangedSignal("VictoryAnim"):Connect(refreshAnims)
	refreshAnims()
	trackDisplays()
	local gems = workspace:WaitForChild("GemPickups", 10)
	local gemBase = {}
	local collected = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GemCollected", 10)
	if collected then
		collected.OnClientEvent:Connect(function()
			local sound = script.Parent:FindFirstChild("SoundController")
			if sound then
				pcall(function()
					require(sound).play("Gem")
				end)
			end
		end)
	end
	local last = 0
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		if gems then
			for _, gem in ipairs(gems:GetChildren()) do
				local base = gemBase[gem]
				if not base then
					base = gem.Position
					gemBase[gem] = base
					gem.Destroying:Once(function()
						gemBase[gem] = nil
					end)
				end
				gem.CFrame = CFrame.new(base + Vector3.new(0, math.sin(t * 2 + base.X) * 0.35, 0)) * CFrame.Angles(0, t * 1.5, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45))
			end
		end
		if t - last > 0.5 then
			last = t
			refreshPets()
		end
		local camera = workspace.CurrentCamera
		for slot, entry in pairs(spinning) do
			if entry.Model.Parent and camera and (entry.Base.Position - camera.CFrame.Position).Magnitude < 150 then
				local angle = math.sin(t * 0.8 + entry.Phase) * 0.6
				local bob = math.sin(t * 2 + entry.Phase) * 0.25
				entry.Model:PivotTo(entry.Base * CFrame.new(0, bob, 0) * CFrame.Angles(0, angle, 0))
			end
		end
	end)
end

return LobbyShopController
