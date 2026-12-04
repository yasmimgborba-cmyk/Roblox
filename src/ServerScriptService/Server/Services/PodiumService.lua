local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local PodiumService = {}

local STAND_NAMES = { "First", "Second", "Third" }
local ANIMATIONS = {
	"rbxassetid://507770677",
	"rbxassetid://507770239",
	"rbxassetid://507770239",
}
local BOARDS = { "AllTimeWins", "WeeklyWins", "WeeklyAnswers" }

local podium
local generations = {}
local boardSignatures = {}

local function avatarsOf(model)
	local folder = model:FindFirstChild("Avatars")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Avatars"
		folder.Parent = model
	end
	return folder
end

local function setNameplate(stand, text)
	local label = stand:FindFirstChild("Name", true)
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

local function buildAvatar(model, entry, rank, stand, myGeneration)
	local ok, avatar = pcall(function()
		if entry.UserId <= 0 then
			return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		end
		return Players:CreateHumanoidModelFromUserIdAsync(entry.UserId)
	end)
	if not ok or not avatar then
		return
	end
	if generations[model] ~= myGeneration then
		avatar:Destroy()
		return
	end
	avatar.Name = entry.Name
	local humanoid = avatar:FindFirstChildOfClass("Humanoid")
	local root = avatar:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then
		avatar:Destroy()
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	for _, d in ipairs(avatar:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	root.Anchored = true
	local height = humanoid.HipHeight + root.Size.Y / 2
	local top = stand.Position + Vector3.new(0, stand.Size.Y / 2, 0)
	local position = top + Vector3.new(0, height, 0)
	local facing = model:GetAttribute("Facing")
	local target
	if typeof(facing) == "Vector3" and facing.Magnitude > 0 then
		target = position + Vector3.new(facing.X, 0, facing.Z)
	else
		target = Vector3.new(GameConfig.ArenaOrigin.X, position.Y, GameConfig.ArenaOrigin.Z)
		if (target - position).Magnitude < 1 then
			target = position + Vector3.new(0, 0, 1)
		end
	end
	avatar:PivotTo(CFrame.lookAt(position, target))
	avatar:SetAttribute("Rank", rank)
	avatar.Parent = avatarsOf(model)
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
		local animation = Instance.new("Animation")
		animation.AnimationId = ANIMATIONS[rank]
		pcall(function()
			local track = animator:LoadAnimation(animation)
			track.Looped = true
			track:Play()
		end)
	end
end

function PodiumService.render(model, entries, confetti)
	generations[model] = (generations[model] or 0) + 1
	local myGeneration = generations[model]
	avatarsOf(model):ClearAllChildren()
	for rank, name in ipairs(STAND_NAMES) do
		local stand = model:FindFirstChild(name)
		if stand then
			setNameplate(stand, entries[rank] and entries[rank].Name or "")
		end
	end
	for rank, entry in ipairs(entries) do
		if rank > 3 then
			break
		end
		local stand = model:FindFirstChild(STAND_NAMES[rank])
		if stand then
			task.spawn(buildAvatar, model, entry, rank, stand, myGeneration)
		end
	end
	if confetti then
		for _, emitter in ipairs(model:GetDescendants()) do
			if emitter:IsA("ParticleEmitter") and emitter.Name == "Confetti" then
				emitter:Emit(80)
			end
		end
	end
	model:SetAttribute("Generation", myGeneration)
end

function PodiumService.show(entries)
	if podium then
		PodiumService.render(podium, entries, true)
	end
end

local function refreshBoards()
	local module = script.Parent:FindFirstChild("LeaderboardService")
	local boards = workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChild("Leaderboards")
	if not module or not boards then
		return
	end
	local ok, cache = pcall(function()
		return require(module).Get()
	end)
	if not ok or type(cache) ~= "table" then
		return
	end
	for _, kind in ipairs(BOARDS) do
		local model = boards:FindFirstChild(kind .. "Podium")
		local rows = cache[kind]
		if model and type(rows) == "table" then
			local top, ids = {}, {}
			for i = 1, math.min(3, #rows) do
				local row = rows[i]
				if type(row) == "table" and row.UserId then
					table.insert(top, { UserId = row.UserId, Name = row.Name or "Player" })
					table.insert(ids, tostring(row.UserId))
				end
			end
			local signature = table.concat(ids, ",")
			if signature ~= boardSignatures[kind] then
				boardSignatures[kind] = signature
				PodiumService.render(model, top, false)
			end
		end
	end
end

function PodiumService.Init()
	podium = workspace:WaitForChild("Lobby"):WaitForChild("Gameplay"):WaitForChild("Podium")
	avatarsOf(podium)
end

function PodiumService.Start()
	task.spawn(function()
		task.wait(10)
		while true do
			pcall(refreshBoards)
			task.wait(20)
		end
	end)
end

return PodiumService
