local BONUS = { Common = 0.02, Rare = 0.04, Epic = 0.06, Legendary = 0.08, Mythic = 0.1, Secret = 0.12 }

-- HARDCORE pet perks (per equipped pet, by rarity).
-- Speed = +WalkSpeed, Jump = +JumpPower, Blocks = extra tower blocks per correct word,
-- Dodge = chance (0-1) to ignore a hit of HP damage.
local PERKS = {
	Common = { Speed = 2, Jump = 4, Blocks = 1, Dodge = 0.05 },
	Rare = { Speed = 3, Jump = 6, Blocks = 1, Dodge = 0.08 },
	Epic = { Speed = 4, Jump = 8, Blocks = 2, Dodge = 0.12 },
	Legendary = { Speed = 6, Jump = 10, Blocks = 2, Dodge = 0.16 },
	Mythic = { Speed = 8, Jump = 13, Blocks = 3, Dodge = 0.2 },
	Secret = { Speed = 10, Jump = 16, Blocks = 4, Dodge = 0.25 },
}

local PetConfig = { Pets = {}, Eggs = {}, Perks = PERKS }
-- Caps for the sum of all equipped pets.
PetConfig.PerkCaps = { Speed = 18, Jump = 30, Blocks = 8, Dodge = 0.45 }
-- Pets follow the player at this scale (1 = original size).
PetConfig.FollowScale = 1.6

local function pet(id, name, rarity, color, model, icon, extra)
	local def = {
		Name = name,
		Rarity = rarity,
		Color = color,
		GemBonus = BONUS[rarity],
		Speed = PERKS[rarity].Speed,
		Jump = PERKS[rarity].Jump,
		Blocks = PERKS[rarity].Blocks,
		Dodge = PERKS[rarity].Dodge,
		Model = model or id,
		Icon = icon and ("rbxassetid://" .. icon) or nil,
	}
	if extra then
		for k, v in pairs(extra) do
			def[k] = v
		end
	end
	PetConfig.Pets[id] = def
end

pet("puppy", "Puppy", "Common", { 230, 190, 140 }, nil, "136511936037943")
pet("kitty", "Kitty", "Common", { 255, 200, 120 }, nil, "133028785170803")
pet("froggy", "Froggy", "Common", { 110, 220, 90 }, nil, "104884004813758")
pet("bunny", "Bunny", "Common", { 240, 240, 250 }, nil, "115465997539038")
pet("fox", "Fox", "Rare", { 255, 140, 50 }, nil, "125643671472713")
pet("owl", "Owl", "Rare", { 170, 120, 80 }, nil, "74560653345206")
pet("panda", "Panda", "Rare", { 250, 250, 250 }, nil, "126897399461544")
pet("crab", "Crab", "Rare", { 240, 92, 70 }, nil, "101911540474103")
pet("turtle", "Turtle", "Rare", { 120, 200, 110 }, nil, "101379738297617")
pet("penguin", "Penguin", "Rare", { 58, 66, 96 }, nil, "72871107855951")
pet("arcticfox", "Arctic Fox", "Rare", { 240, 245, 255 }, nil, "101670685730331")
pet("galaxypup", "Galaxy Pup", "Rare", { 96, 84, 210 }, nil, "104512053737124")
pet("unicorn", "Unicorn", "Epic", { 255, 170, 240 }, nil, "102677173171409")
pet("puffer", "Pufferfish", "Epic", { 255, 214, 80 }, nil, "101303430502033")
pet("dolphin", "Dolphin", "Epic", { 90, 170, 240 }, nil, "70406137617880")
pet("seal", "Snow Seal", "Epic", { 176, 190, 212 }, nil, "130298051373926")
pet("reindeer", "Reindeer", "Epic", { 176, 116, 74 }, nil, "111488230335566")
pet("nebulafox", "Nebula Fox", "Epic", { 200, 90, 255 }, nil, "76736973160769")
pet("cosmicowl", "Cosmic Owl", "Epic", { 60, 120, 255 }, nil, "138698754971958")
pet("dragon", "Dragon", "Legendary", { 90, 220, 120 }, nil, "78472499028741")
pet("octopus", "Octopus", "Legendary", { 230, 110, 200 }, nil, "76823245898500")
pet("shark", "Shark", "Legendary", { 130, 150, 175 }, nil, "86214819116904")
pet("parrot", "Parrot", "Legendary", { 235, 60, 60 }, nil, "82997843892496")
pet("polarbear", "Polar Bear", "Legendary", { 246, 246, 240 }, nil, "95987134337035")
pet("snowman", "Snowman", "Legendary", { 250, 252, 255 }, nil, "119687482371552")
pet("yeti", "Yeti", "Legendary", { 214, 230, 250 }, nil, "79235659098593")
pet("starlight", "Starlight Kitty", "Legendary", { 255, 170, 230 }, nil, "119532686242251")
pet("starunicorn", "Star Unicorn", "Legendary", { 255, 226, 120 }, nil, "135653030472986")
pet("kraken", "Kraken", "Mythic", { 110, 60, 190 }, nil, "129515600635202")
pet("captain", "Captain Kitty", "Mythic", { 255, 196, 120 }, nil, "133846286583117")
pet("icedragon", "Ice Dragon", "Mythic", { 140, 212, 255 }, nil, "81052598710451")
pet("phoenix", "Frost Phoenix", "Mythic", { 120, 230, 255 }, nil, "128071796344486")
pet("voiddragon", "Void Dragon", "Secret", { 70, 36, 110 }, nil, "117791099126047")

-- TOXIC companions (the six pets shown on the lobby PetShop slots 1-6).
-- Models live in ReplicatedStorage.Assets.Pets (moved from ServerStorage.AgentArt).
pet("AcidGecko", "Acid Gecko", "Common", { 150, 255, 60 }, "AcidGecko", nil, { Toxic = true })
pet("SwampFrog", "Swamp Frog", "Rare", { 90, 200, 70 }, "SwampFrog", nil, { Toxic = true })
pet("GlowMoth", "Glow Moth", "Epic", { 200, 255, 120 }, "GlowMoth", nil, { Toxic = true, Flying = true })
pet("ToxicSlime", "Toxic Slime", "Legendary", { 120, 255, 40 }, "ToxicSlime", nil, { Toxic = true })
pet("GlowBat", "Glow Bat", "Mythic", { 170, 90, 255 }, "GlowBat", nil, { Toxic = true, Flying = true })
pet("AcidScorpion", "Acid Scorpion", "Secret", { 255, 230, 40 }, "AcidScorpion", nil, { Toxic = true })

pet("Sprout", "Sprout Bunny", "Common", { 132, 238, 159 }, "bunny", "115465997539038", { Legacy = true })
pet("Ember", "Ember Fox", "Rare", { 255, 148, 88 }, "fox", "125643671472713", { Legacy = true })
pet("Nimbus", "Nimbus Owl", "Epic", { 156, 170, 255 }, "owl", "74560653345206", { Legacy = true })
pet("Solar", "Solar Kitty", "Legendary", { 255, 216, 91 }, "starlight", "119532686242251", { Legacy = true })
pet("Aurora", "Aurora Dragon", "Mythic", { 241, 137, 255 }, "dragon", "78472499028741", { Legacy = true })
pet("Nova", "Nova Dragon", "Secret", { 114, 246, 255 }, "voiddragon", "117791099126047", { Legacy = true })

local function egg(id, name, cost, order, color, pool, extra)
	local rows = {}
	for i = 1, #pool, 2 do
		table.insert(rows, { Species = pool[i], Weight = pool[i + 1] })
	end
	PetConfig.Eggs[id] = { Name = name, Cost = cost, Order = order, Color = color, Pool = rows }
	for k, v in pairs(extra or {}) do
		PetConfig.Eggs[id][k] = v
	end
end

-- TOXIC egg (gems) and GIANT TOXIC egg (Robux, ProductConfig key "GiantEgg").
-- The giant egg always gives one of the six toxic pets, with much better odds.
egg("Toxic", "Toxic Egg", 750, 0, { 140, 255, 40 }, { "AcidGecko", 40, "SwampFrog", 30, "GlowMoth", 18, "ToxicSlime", 8, "GlowBat", 3.5, "AcidScorpion", 0.5 })
egg("Giant", "GIANT Toxic Egg", 0, -1, { 255, 60, 60 }, { "AcidGecko", 22, "SwampFrog", 24, "GlowMoth", 22, "ToxicSlime", 17, "GlowBat", 11, "AcidScorpion", 4 }, { Robux = "GiantEgg", Giant = true })

egg("Meadow", "Meadow Egg", 100, 1, { 132, 238, 159 }, { "puppy", 30, "kitty", 25, "froggy", 20, "bunny", 12, "fox", 6, "owl", 4, "panda", 2.5, "unicorn", 0.5 })
egg("Ocean", "Ocean Egg", 350, 2, { 90, 170, 240 }, { "crab", 30, "turtle", 28, "puffer", 18, "dolphin", 14, "octopus", 6, "shark", 3, "parrot", 0.8, "kraken", 0.2 })
egg("Frost", "Frost Egg", 900, 3, { 180, 225, 255 }, { "penguin", 30, "arcticfox", 26, "seal", 18, "reindeer", 14, "polarbear", 6, "snowman", 3.5, "yeti", 2, "icedragon", 0.4, "phoenix", 0.1 })
egg("Galaxy", "Galaxy Egg", 2000, 4, { 120, 70, 230 }, { "galaxypup", 38, "nebulafox", 30, "cosmicowl", 20, "starlight", 8, "starunicorn", 3.5, "voiddragon", 0.5 })

for _, e in pairs(PetConfig.Eggs) do
	local total = 0
	for _, row in ipairs(e.Pool) do
		total += row.Weight
	end
	for _, row in ipairs(e.Pool) do
		row.Chance = row.Weight / total
		PetConfig.Pets[row.Species].Weight = PetConfig.Pets[row.Species].Weight or row.Weight
	end
end

return PetConfig
