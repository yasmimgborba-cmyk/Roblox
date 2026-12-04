local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local BlockSkinConfig = {}

BlockSkinConfig.Default = "Classic"

BlockSkinConfig.List = {
	{ Id = "Classic", Name = "Classic", Price = 0, Colors = nil },
	{ Id = "Gray", Name = "Gray", Price = 200, Colors = { rgb(150, 156, 166), rgb(120, 126, 136) } },
	{ Id = "Pink", Name = "Pink", Price = 200, Colors = { rgb(255, 92, 170), rgb(235, 60, 145) } },
	{ Id = "Blue", Name = "Blue", Price = 300, Colors = { rgb(90, 170, 255), rgb(60, 140, 235) } },
	{ Id = "Green", Name = "Green", Price = 500, Colors = { rgb(60, 220, 120), rgb(36, 186, 96) } },
	{ Id = "Yellow", Name = "Yellow", Price = 1000, Colors = { rgb(255, 222, 50), rgb(240, 196, 20) } },
	{ Id = "DarkBlue", Name = "Dark Blue", Price = 1000, Colors = { rgb(40, 110, 230), rgb(24, 80, 200) } },
	{ Id = "Purple", Name = "Purple", Price = 1000, Colors = { rgb(160, 70, 255), rgb(128, 44, 220) } },
	{ Id = "Orange", Name = "Orange", Price = 1000, Colors = { rgb(255, 170, 40), rgb(240, 140, 20) } },
	{ Id = "Red", Name = "Red", Price = 1250, Colors = { rgb(225, 40, 50), rgb(190, 24, 36) } },
	{ Id = "LightPink", Name = "Light Pink", Price = 2000, Colors = { rgb(255, 196, 230), rgb(240, 170, 214) } },
	{ Id = "Light", Name = "Light", Price = 2500, Colors = { rgb(240, 242, 246), rgb(214, 218, 226) } },
	{ Id = "Dark", Name = "Dark", Price = 2500, Colors = { rgb(44, 54, 60), rgb(28, 36, 42) } },
	{ Id = "Ghost", Name = "Ghost", Price = 4000, Colors = { rgb(120, 170, 255), rgb(90, 140, 230) }, Transparency = 0.55, Material = Enum.Material.Glass },
	{ Id = "Rainbow", Name = "Rainbow", Price = 5000, Colors = { rgb(255, 70, 70), rgb(255, 160, 40), rgb(255, 230, 50), rgb(70, 220, 100), rgb(60, 160, 255), rgb(170, 90, 255) } },
	{ Id = "Electric", Name = "Electric", Price = 12500, Colors = { rgb(90, 240, 255), rgb(150, 250, 255) }, Material = Enum.Material.Neon, Sparkle = rgb(140, 245, 255) },
	{ Id = "Champion", Name = "Champion", Price = 25000, Colors = { rgb(255, 220, 60), rgb(255, 245, 160) }, Material = Enum.Material.Neon, Sparkle = rgb(255, 230, 120) },
}

BlockSkinConfig.ById = {}
for i, skin in ipairs(BlockSkinConfig.List) do
	skin.Order = i
	BlockSkinConfig.ById[skin.Id] = skin
end

function BlockSkinConfig.style(skinId, index, fallback)
	local skin = BlockSkinConfig.ById[skinId or ""]
	if not skin or not skin.Colors then
		local base = fallback or rgb(150, 156, 166)
		return {
			Color = index % 2 == 0 and base:Lerp(Color3.new(1, 1, 1), 0.18) or base,
			Material = Enum.Material.Neon,
			Transparency = 0,
		}
	end
	local colors = skin.Colors
	return {
		Color = colors[(index - 1) % #colors + 1],
		Material = skin.Material or Enum.Material.Neon,
		Transparency = skin.Transparency or 0,
		Sparkle = skin.Sparkle,
	}
end

return BlockSkinConfig
