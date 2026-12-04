local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local folder

local function getFolder()
	if folder then
		return folder
	end
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild("Remotes")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "Remotes"
			folder.Parent = ReplicatedStorage
		end
	else
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return folder
end

local function get(name, className)
	local f = getFolder()
	local remote = f:FindFirstChild(name)
	if remote then
		return remote
	end
	if RunService:IsServer() then
		remote = Instance.new(className)
		remote.Name = name
		remote.Parent = f
		return remote
	end
	return f:WaitForChild(name)
end

function Remotes.event(name)
	return get(name, "RemoteEvent")
end

function Remotes.unreliable(name)
	return get(name, "UnreliableRemoteEvent")
end

function Remotes.fn(name)
	return get(name, "RemoteFunction")
end

return Remotes
