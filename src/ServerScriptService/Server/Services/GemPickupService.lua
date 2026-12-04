local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local GemPickupService = {}

local COUNT = 26
local RESPAWN = 40
local REWARD = 1
local INNER = 70
local OUTER = 142

local Data
local folder
local rng = Random.new()
local lastPickup = {}

local function clearSpot(position)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local hits = workspace:GetPartBoundsInBox(CFrame.new(position + Vector3.new(0, 3, 0)), Vector3.new(6, 4, 6), params)
	return #hits == 0
end

local function randomSpot()
	for _ = 1, 40 do
		local x = rng:NextNumber(-OUTER, OUTER)
		local z = rng:NextNumber(-OUTER, OUTER)
		if math.max(math.abs(x), math.abs(z)) > INNER then
			local position = Vector3.new(x, 0, z)
			if clearSpot(position) then
				return position
			end
		end
	end
	return nil
end

local function makeGem(position)
	local gem = game:GetService("ServerStorage"):WaitForChild("Assets"):WaitForChild("Gem"):Clone()
	gem.Name = "GemPickup"
	gem.CFrame = CFrame.new(position + Vector3.new(0, 2.2, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45))
	gem.Parent = folder
	local taken = false
	gem.Touched:Connect(function(hit)
		if taken then
			return
		end
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player or player:GetAttribute("InRound") then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		local now = os.clock()
		if lastPickup[player] and now - lastPickup[player] < 0.15 then
			return
		end
		if not Data.Get(player) then
			return
		end
		taken = true
		lastPickup[player] = now
		Remotes.event("GemCollected"):FireClient(player, { Amount = REWARD, Position = gem.Position })
		Data.AddGems(player, REWARD)
		gem:Destroy()
		task.delay(RESPAWN, function()
			local spot = randomSpot()
			if spot then
				makeGem(spot)
			end
		end)
	end)
end

function GemPickupService.Init()
	Data = require(script.Parent.DataService)
	Remotes.event("GemCollected")
	folder = workspace:WaitForChild("GemPickups")
	Players.PlayerRemoving:Connect(function(player)
		lastPickup[player] = nil
	end)
end

function GemPickupService.Start()
	task.wait(2)
	for _ = 1, COUNT do
		local spot = randomSpot()
		if spot then
			makeGem(spot)
		end
	end
end

return GemPickupService
