local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Match = require(ServerStorage.TypeOrDieCore.Match)

local LavaService = {}

local arena

function LavaService.Init()
	arena = workspace:WaitForChild("Arena")
end

function LavaService.Start()
	LavaService.set(0, 0)
end

function LavaService.surfaceY(level)
	return GameConfig.ArenaOrigin.Y + level * GameConfig.BlockHeight
end

function LavaService.set(level, duration)
	Match.Lava = level
	arena:SetAttribute("LavaDuration", duration or 0)
	arena:SetAttribute("LavaLevel", level)
	arena:SetAttribute("LavaY", LavaService.surfaceY(level))
end

return LavaService
