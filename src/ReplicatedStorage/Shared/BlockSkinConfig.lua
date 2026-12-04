local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local BlockSkinConfig = {}

BlockSkinConfig.Default = "Classic"

-- TOXIC / HARDCORE block skins. Ids stay the same (they match the lobby stands
-- in Workspace.Lobby.Shops.BlockShop); only names, colours and materials changed.
local M = Enum.Material
BlockSkinConfig.List = {
	{ Id = "Classic", Name = "Classic Neon", Price = 0, Colors = nil }, -- keeps each player's own tower colour
	{ Id = "Gray", Name = "Hazmat Steel", Price = 200, Colors = { rgb(150, 156, 166), rgb(255, 200, 40) }, Material = M.DiamondPlate },
	{ Id = "Pink", Name = "Mutant Flesh", Price = 200, Colors = { rgb(230, 90, 140), rgb(170, 50, 95) }, Material = M.Slate },
	{ Id = "Blue", Name = "Coolant Leak", Price = 300, Colors = { rgb(40, 200, 255), rgb(20, 120, 200) }, Material = M.Glass, Transparency = 0.15 },
	{ Id = "Green", Name = "Toxic Waste", Price = 500, Colors = { rgb(120, 255, 30), rgb(60, 180, 20) }, Material = M.Neon },
	{ Id = "Yellow", Name = "Biohazard", Price = 1000, Colors = { rgb(255, 222, 30), rgb(25, 25, 25) }, Material = M.Metal },
	{ Id = "DarkBlue", Name = "Sewer Sludge", Price = 1000, Colors = { rgb(60, 80, 50), rgb(90, 110, 40) }, Material = M.Mud },
	{ Id = "Purple", Name = "Poison Crystal", Price = 1000, Colors = { rgb(170, 60, 255), rgb(110, 30, 200) }, Material = M.Glass, Transparency = 0.1 },
	{ Id = "Orange", Name = "Radioactive Rust", Price = 1000, Colors = { rgb(255, 120, 20), rgb(150, 70, 20) }, Material = M.CorrodedMetal },
	{ Id = "Red", Name = "Blood Lava", Price = 1250, Colors = { rgb(220, 20, 30), rgb(255, 90, 20) }, Material = M.CrackedLava },
	{ Id = "LightPink", Name = "Acid Bubblegum", Price = 2000, Colors = { rgb(255, 120, 220), rgb(160, 255, 60) }, Material = M.SmoothPlastic },
	{ Id = "Light", Name = "Bone Pile", Price = 2500, Colors = { rgb(236, 228, 206), rgb(200, 190, 165) }, Material = M.Limestone },
	{ Id = "Dark", Name = "Tar Pit", Price = 2500, Colors = { rgb(18, 18, 22), rgb(40, 255, 60) }, Material = M.Basalt },
	{ Id = "Ghost", Name = "Toxic Fumes", Price = 4000, Colors = { rgb(150, 255, 90), rgb(90, 220, 60) }, Transparency = 0.55, Material = M.Glass, Sparkle = rgb(170, 255, 90) },
	{ Id = "Rainbow", Name = "Chemical Spill", Price = 5000, Colors = { rgb(120, 255, 30), rgb(255, 230, 30), rgb(255, 90, 20), rgb(220, 30, 90), rgb(170, 60, 255), rgb(40, 200, 255) }, Material = M.Neon },
	{ Id = "Electric", Name = "Reactor Core", Price = 12500, Colors = { rgb(90, 255, 60), rgb(200, 255, 120) }, Material = M.ForceField, Sparkle = rgb(140, 255, 80) },
	{ Id = "Champion", Name = "Nuclear Gold", Price = 25000, Colors = { rgb(255, 220, 40), rgb(140, 255, 40) }, Material = M.Neon, Sparkle = rgb(200, 255, 80) },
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
