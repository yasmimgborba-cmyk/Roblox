local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local BlockSkinConfig = require(ReplicatedStorage.Shared.BlockSkinConfig)

local TowerService = {}

local COLORS = {
	Color3.fromRGB(255, 55, 45),
	Color3.fromRGB(175, 70, 255),
	Color3.fromRGB(95, 255, 70),
	Color3.fromRGB(225, 35, 70),
	Color3.fromRGB(130, 60, 210),
	Color3.fromRGB(55, 235, 110),
	Color3.fromRGB(255, 130, 35),
	Color3.fromRGB(80, 225, 210),
	Color3.fromRGB(240, 45, 125),
	Color3.fromRGB(205, 210, 220),
	Color3.fromRGB(150, 90, 50),
	Color3.fromRGB(55, 120, 225),
}

local BH = GameConfig.BlockHeight
local FP = GameConfig.BlockFootprint
local CAGE_HEIGHT = 14

local towersFolder

local function asset(name)
	return ServerStorage:WaitForChild("Assets"):WaitForChild(name):Clone()
end

function TowerService.Init()
	local arena = workspace:WaitForChild("Arena")
	towersFolder = arena:WaitForChild("Towers")
end

function TowerService.Start() end

function TowerService.slotPosition(index, count)
	local cols = math.min(count, GameConfig.TowersPerRow)
	local rows = math.ceil(count / cols)
	local row = math.floor((index - 1) / cols)
	local inRow = row == rows - 1 and (count - row * cols) or cols
	local col = (index - 1) % cols
	local x = (col - (inRow - 1) / 2) * GameConfig.TowerSpacing
	local z = (row - (rows - 1) / 2) * GameConfig.TowerSpacing
	return GameConfig.ArenaOrigin + Vector3.new(x, 0, z)
end

local function shade(color, i)
	if i % 2 == 0 then
		return color:Lerp(Color3.new(1, 1, 1), 0.18)
	end
	return color
end

local function topY(tower)
	return tower.Base.Y + tower.Height * BH
end

function TowerService.topY(tower)
	return topY(tower)
end

function TowerService.standCFrame(tower)
	return CFrame.new(tower.Base + Vector3.new(0, tower.Height * BH + 3.4, 0)) * CFrame.Angles(0, math.pi, 0)
end

local function updateFixtures(tower)
	local y = topY(tower)
	for _, wall in ipairs(tower.Cage) do
		local offset = wall:GetAttribute("Offset")
		wall.CFrame = CFrame.new(tower.Base + Vector3.new(offset.X, y + CAGE_HEIGHT / 2, offset.Z))
	end
	tower.Marker.CFrame = CFrame.new(tower.Base + Vector3.new(0, y + 0.5, 0))
	tower.Model:SetAttribute("Height", tower.Height)
	tower.Model:SetAttribute("TopY", y)
end

local function rebuildPillar(tower)
	if tower.Collapsed <= 0 then
		tower.Pillar.Transparency = 1
		tower.Pillar.Size = Vector3.new(FP, 0.2, FP)
		tower.Pillar.CFrame = CFrame.new(tower.Base)
		return
	end
	local h = tower.Collapsed * BH
	tower.Pillar.Transparency = 0
	tower.Pillar.Size = Vector3.new(FP, h, FP)
	tower.Pillar.CFrame = CFrame.new(tower.Base + Vector3.new(0, h / 2, 0))
end

local function applyStyle(tower, block, index)
	local style = BlockSkinConfig.style(tower.Skin, index, tower.Color)
	block.Color = style.Color
	block.Material = style.Material
	block.Transparency = style.Transparency
end

local function makeBlock(tower, index)
	local block = asset("Block")
	block.Name = "Block" .. index
	block.Size = Vector3.new(FP, BH, FP)
	block.CFrame = CFrame.new(tower.Base + Vector3.new(0, (index - 0.5) * BH, 0))
	applyStyle(tower, block, index)
	block:SetAttribute("Index", index)
	block.Parent = tower.BlocksFolder
	tower.Blocks[index] = block
	return block
end

function TowerService.create(player, index, count)
	local base = TowerService.slotPosition(index, count)
	local color = COLORS[(index - 1) % #COLORS + 1]
	local skinId = player.GetAttribute and player:GetAttribute("BlockSkin") or nil
	local skin = BlockSkinConfig.ById[skinId or ""]
	if skin and skin.Colors then
		color = skin.Colors[1]
	end
	local model = asset("Tower")
	model.Name = tostring(player.UserId)
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("OwnerName", player.DisplayName)
	model:SetAttribute("Color", color)
	model:SetAttribute("Alive", true)

	local blocksFolder = model:WaitForChild("Blocks")

	local pillar = model:WaitForChild("Pillar")
	pillar.Size = Vector3.new(FP, 0.2, FP)
	pillar.CFrame = CFrame.new(base)
	pillar.Color = color:Lerp(Color3.new(0, 0, 0), 0.25)

	local cage = {}
	for _, wall in ipairs(model:GetChildren()) do
		if wall.Name == "Cage" then
			table.insert(cage, wall)
		end
	end

	local marker = model:WaitForChild("Marker")

	local tower = {
		Player = player,
		Model = model,
		Base = base,
		Color = color,
		Height = 0,
		Collapsed = 0,
		Skin = skinId,
		Blocks = {},
		BlocksFolder = blocksFolder,
		Pillar = pillar,
		Cage = cage,
		Marker = marker,
	}
	local sparkle = marker:FindFirstChild("Sparkle", true)
	if sparkle then
		sparkle.Enabled = skin ~= nil and skin.Sparkle ~= nil
		if skin and skin.Sparkle then
			sparkle.Color = ColorSequence.new(skin.Sparkle)
		end
	end
	for i = 1, GameConfig.StartBlocks do
		tower.Height = i
		makeBlock(tower, i)
	end
	updateFixtures(tower)
	model.PrimaryPart = marker
	model.Parent = towersFolder
	return tower
end

local function characterRoot(player)
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end
	return character, root
end

function TowerService.placeCharacter(tower)
	local character = characterRoot(tower.Player)
	if character then
		character:PivotTo(TowerService.standCFrame(tower))
	end
end

local function liftCharacter(tower)
	local character, root = characterRoot(tower.Player)
	if not character then
		return
	end
	local flat = Vector3.new(root.Position.X - tower.Base.X, 0, root.Position.Z - tower.Base.Z)
	local expectedY = topY(tower) + 3.4
	if flat.Magnitude > FP or root.Position.Y < topY(tower) - BH or root.Position.Y > expectedY + 12 then
		character:PivotTo(TowerService.standCFrame(tower))
		return
	end
	local pivot = character:GetPivot()
	local lift = math.max(BH, expectedY + BH - pivot.Position.Y)
	character:PivotTo(pivot + Vector3.new(0, lift, 0))
end

function TowerService.grow(tower, amount, stepDelay)
	local maxHeight = GameConfig.MaxTowerHeight or math.huge
	amount = math.min(math.max(0, math.floor(amount)), math.max(0, maxHeight - tower.Height))
	for _ = 1, amount do
		if not tower.Model.Parent then
			return
		end
		liftCharacter(tower)
		tower.Height += 1
		makeBlock(tower, tower.Height)
		updateFixtures(tower)
		if stepDelay and stepDelay > 0 then
			task.wait(stepDelay)
		end
	end
end

function TowerService.collapse(tower, lavaLevel)
	local target = math.floor(lavaLevel) - GameConfig.CollapseBelowLava
	target = math.min(target, tower.Height - 2)
	if target <= tower.Collapsed then
		return
	end
	for i = tower.Collapsed + 1, target do
		local block = tower.Blocks[i]
		if block then
			block:Destroy()
			tower.Blocks[i] = nil
		end
	end
	tower.Collapsed = target
	rebuildPillar(tower)
end

function TowerService.setHeight(tower, height)
	height = math.clamp(math.floor(height), GameConfig.StartBlocks, GameConfig.MaxTowerHeight or math.huge)
	for i, block in pairs(tower.Blocks) do
		block:Destroy()
		tower.Blocks[i] = nil
	end
	tower.Height = height
	tower.Collapsed = math.max(0, height - 3)
	rebuildPillar(tower)
	for i = tower.Collapsed + 1, height do
		makeBlock(tower, i)
	end
	updateFixtures(tower)
end

function TowerService.setEliminated(tower)
	tower.Model:SetAttribute("Alive", false)
	for _, wall in ipairs(tower.Cage) do
		wall.CanCollide = false
	end
	for _, block in pairs(tower.Blocks) do
		block.Color = block.Color:Lerp(Color3.fromRGB(40, 40, 46), 0.65)
	end
	tower.Pillar.Color = Color3.fromRGB(40, 40, 46)
end

function TowerService.setAlive(tower)
	tower.Model:SetAttribute("Alive", true)
	for _, wall in ipairs(tower.Cage) do
		wall.CanCollide = true
	end
	for i, block in pairs(tower.Blocks) do
		applyStyle(tower, block, i)
	end
	tower.Pillar.Color = tower.Color:Lerp(Color3.new(0, 0, 0), 0.25)
end

function TowerService.destroy(tower)
	if tower and tower.Model then
		tower.Model:Destroy()
	end
end

function TowerService.clearAll()
	if towersFolder then
		towersFolder:ClearAllChildren()
	end
end

return TowerService
