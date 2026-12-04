-- PetShop slots 1-6: the pets on display are the pets you can WIN from the Toxic Egg.
-- Pressing "Buy" on a slot opens the Pets window on the Toxic Egg page (shop / hatch).
-- (The old free "companion" system was removed: pets now come from the egg/gem system.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local metaNotice = remotes:WaitForChild("MetaNotice", 30)
local ids = { "AcidGecko", "ToxicSlime", "GlowMoth", "GlowBat", "AcidScorpion", "SwampFrog" }

local petShop = workspace:WaitForChild("Lobby"):WaitForChild("Shops"):WaitForChild("PetShop")
for index, id in ipairs(ids) do
	local slot = petShop:WaitForChild("Slot" .. index)
	if slot:GetAttribute("PetId") == nil then
		slot:SetAttribute("PetId", id)
	end
	local stand = slot:WaitForChild("Pedestal")
	local prompt = stand:FindFirstChild("BuyPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BuyPrompt"
		prompt.Parent = stand
	end
	prompt.ActionText = "Buy"
	prompt.Enabled = true
	prompt.Triggered:Connect(function(player)
		if metaNotice and player.Parent == Players then
			metaNotice:FireClient(player, { Open = "Pets", Egg = "Toxic" })
		end
	end)
end
