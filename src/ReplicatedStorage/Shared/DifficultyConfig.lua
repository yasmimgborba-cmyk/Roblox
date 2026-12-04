local DifficultyConfig = {
	Easy = {
		Name = "Hard",
		Label = "HARD",
		Color = Color3.fromRGB(64, 156, 255),
		Dark = Color3.fromRGB(28, 92, 196),
		BaseAnswerTime = 8,
		AnswerTimePerLetter = 0.35,
		MaxAnswerTime = 12,
		LavaBase = 1.5,
		LavaGrowth = 0.35,
		LavaCap = 9,
		RewardMultiplier = 1,
		Order = 1,
	},
	Medium = {
		Name = "Hardcore",
		Label = "HARDCORE",
		Color = Color3.fromRGB(255, 184, 28),
		Dark = Color3.fromRGB(204, 120, 0),
		BaseAnswerTime = 9,
		AnswerTimePerLetter = 0.4,
		MaxAnswerTime = 14,
		LavaBase = 1.6,
		LavaGrowth = 0.4,
		LavaCap = 9.5,
		RewardMultiplier = 1.5,
		Order = 2,
	},
	Hard = {
		Name = "Extra Hardcore",
		Label = "EXTRA HARDCORE",
		Color = Color3.fromRGB(255, 72, 72),
		Dark = Color3.fromRGB(176, 24, 36),
		BaseAnswerTime = 10,
		AnswerTimePerLetter = 0.45,
		MaxAnswerTime = 17,
		LavaBase = 1.8,
		LavaGrowth = 0.45,
		LavaCap = 10,
		RewardMultiplier = 2,
		Order = 3,
	},
}

function DifficultyConfig.answerTime(difficulty, word)
	local d = DifficultyConfig[difficulty]
	return math.min(d.MaxAnswerTime, d.BaseAnswerTime + #word * d.AnswerTimePerLetter)
end

function DifficultyConfig.lavaRise(difficulty, wordIndex)
	local d = DifficultyConfig[difficulty]
	return math.min(d.LavaCap, d.LavaBase + (wordIndex - 1) * d.LavaGrowth)
end

return DifficultyConfig
