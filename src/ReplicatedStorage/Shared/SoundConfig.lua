local S = "rbxasset://sounds/"
local A = "rbxassetid://"

return {
	Effects = {
		Click = { Id = A .. "139719503904449", Volume = 0.6 },
		VotePad = { Id = A .. "127420585104486", Volume = 0.8 },
		Countdown = { Id = S .. "electronicpingshort.wav", Volume = 0.6, Pitch = 0.8 },
		Go = { Id = S .. "electronicpingshort.wav", Volume = 0.7, Pitch = 1.5 },
		WordReady = { Id = S .. "switch.wav", Volume = 0.5, Pitch = 1.2 },
		Submit = { Id = S .. "button.wav", Volume = 0.35 },
		Correct = { Id = S .. "electronicpingshort.wav", Volume = 0.8, Pitch = 1.25 },
		FirstPlace = { Id = S .. "victory.wav", Volume = 0.6, Pitch = 1.35 },
		Wrong = { Id = S .. "Kerplunk.wav", Volume = 0.8, Pitch = 0.8 },
		Block = { Id = S .. "snap.mp3", Volume = 0.55, Pitch = 1, PitchStep = 0.07 },
		LavaRise = { Id = A .. "318794788", Volume = 0.7, Start = 6, Duration = 2.4, Fade = 0.7 },
		Warning = { Id = S .. "unsheath.wav", Volume = 0.6, Pitch = 0.7 },
		Eliminated = { Id = S .. "impact_explosion_03.mp3", Volume = 0.35, Pitch = 1.2 },
		Victory = { Id = S .. "victory.wav", Volume = 0.8 },
		Gem = { Id = A .. "1169806635", Volume = 0.6 },
		EggCrack = { Id = A .. "9113959332", Volume = 0.8 },
		EggReveal = { Id = A .. "99608180022223", Volume = 0.7 },
		Purchase = { Id = S .. "short spring sound.wav", Volume = 0.6, Pitch = 1.2 },
		Hatch = { Id = S .. "glassbreak.wav", Volume = 0.45, Pitch = 1.3 },
	},
	Music = {
		Lobby = A .. "1840684529",
		Round = A .. "1840684529",
	},
}
