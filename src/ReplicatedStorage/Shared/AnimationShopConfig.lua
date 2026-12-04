local AnimationShopConfig = {}

AnimationShopConfig.Default = "Cheer"

AnimationShopConfig.List = {
	{ Id = "Cheer", Name = "Cheer", Price = 0, AnimationId = "rbxassetid://507770677", Shirt = Color3.fromRGB(60, 150, 255) },
	{ Id = "Wave", Name = "Wave", Price = 100, AnimationId = "rbxassetid://507770239", Shirt = Color3.fromRGB(70, 210, 120) },
	{ Id = "Point", Name = "Point", Price = 200, AnimationId = "rbxassetid://507770453", Shirt = Color3.fromRGB(255, 190, 50) },
	{ Id = "Laugh", Name = "Laugh", Price = 300, AnimationId = "rbxassetid://507770818", Shirt = Color3.fromRGB(255, 120, 60) },
	{ Id = "Dance", Name = "Dance", Price = 400, AnimationId = "rbxassetid://507771019", Shirt = Color3.fromRGB(230, 70, 160) },
	{ Id = "Groove", Name = "Groove", Price = 1000, AnimationId = "rbxassetid://507776043", Shirt = Color3.fromRGB(150, 80, 255) },
	{ Id = "Party", Name = "Party", Price = 2500, AnimationId = "rbxassetid://507777268", Shirt = Color3.fromRGB(240, 50, 60) },
}

AnimationShopConfig.ById = {}
for i, entry in ipairs(AnimationShopConfig.List) do
	entry.Order = i
	AnimationShopConfig.ById[entry.Id] = entry
end

return AnimationShopConfig
