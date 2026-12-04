local RaceTypes = {}

RaceTypes.State = {
	Lobby = "Lobby",
	Setup = "Setup",
	Countdown = "Countdown",
	Racing = "Racing",
	Results = "Results",
}

RaceTypes.AIState = {
	FollowingPath = "FollowingPath",
	Overtaking = "Overtaking",
	Avoiding = "Avoiding",
	UsingItem = "UsingItem",
	Recovering = "Recovering",
}

return RaceTypes
