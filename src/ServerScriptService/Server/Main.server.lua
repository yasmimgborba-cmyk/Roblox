local servicesFolder = script.Parent:WaitForChild("Services")

local FIRST = { "DataService" }

local modules = {}
local ordered = {}

for _, name in ipairs(FIRST) do
	local module = servicesFolder:FindFirstChild(name)
	if module then
		table.insert(ordered, module)
	end
end
for _, module in ipairs(servicesFolder:GetChildren()) do
	if module:IsA("ModuleScript") and not table.find(ordered, module) then
		table.insert(ordered, module)
	end
end

for _, module in ipairs(ordered) do
	local ok, result = pcall(require, module)
	if ok then
		table.insert(modules, { Name = module.Name, Service = result })
	else
		warn("Failed to load " .. module.Name .. ": " .. tostring(result))
	end
end

for _, entry in ipairs(modules) do
	if type(entry.Service) == "table" and type(entry.Service.Init) == "function" then
		local ok, err = pcall(entry.Service.Init, entry.Service)
		if not ok then
			warn("Init failed for " .. entry.Name .. ": " .. tostring(err))
		end
	end
end

for _, entry in ipairs(modules) do
	if type(entry.Service) == "table" and type(entry.Service.Start) == "function" then
		task.spawn(function()
			local ok, err = pcall(entry.Service.Start, entry.Service)
			if not ok then
				warn("Start failed for " .. entry.Name .. ": " .. tostring(err))
			end
		end)
	end
end
