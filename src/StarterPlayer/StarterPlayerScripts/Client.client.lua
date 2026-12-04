local controllersFolder = script.Parent:WaitForChild("Controllers")

local FIRST = { "SoundController", "VoiceController", "ArenaFxController", "SpectatorController" }

local ordered = {}
for _, name in ipairs(FIRST) do
	local module = controllersFolder:FindFirstChild(name)
	if module then
		table.insert(ordered, module)
	end
end
for _, module in ipairs(controllersFolder:GetChildren()) do
	if module:IsA("ModuleScript") and not table.find(ordered, module) then
		table.insert(ordered, module)
	end
end

local loaded = {}
for _, module in ipairs(ordered) do
	local ok, result = pcall(require, module)
	if ok then
		table.insert(loaded, { Name = module.Name, Controller = result })
	else
		warn("Failed to load controller " .. module.Name .. ": " .. tostring(result))
	end
end

for _, entry in ipairs(loaded) do
	local controller = entry.Controller
	if type(controller) == "table" and type(controller.Init) == "function" then
		local ok, err = pcall(controller.Init, controller)
		if not ok then
			warn("Init failed for " .. entry.Name .. ": " .. tostring(err))
		end
	end
end

for _, entry in ipairs(loaded) do
	local controller = entry.Controller
	if type(controller) == "table" and type(controller.Start) == "function" then
		task.spawn(function()
			local ok, err = pcall(controller.Start, controller)
			if not ok then
				warn("Start failed for " .. entry.Name .. ": " .. tostring(err))
			end
		end)
	end
end
