-- YAS: paste YOUR game pass / developer product IDs here (Creator Dashboard).
-- Id = 0 means "not created yet": free in Studio, "not available yet" on live servers.
-- Upload the matching icon from the icons/ folder when you create each item.
return {
	VIP={Name="Toxic VIP",Kind="Pass",Id=0,Price=199,Group="Passes",Order=1,Description="+1 free hint every round"},
	DoubleGems={Name="Double Toxic Gems",Kind="Pass",Id=0,Price=299,Group="Passes",Order=2,Description="Earn 2x gems"},
	ExtraEquip={Name="Extra Pet Slots",Kind="Pass",Id=0,Price=149,Group="Passes",Order=3,Description="Equip 3 pets (3x pet blocks & protection)"},
	Gems1200={Name="1,200 Gems",Kind="Product",Id=0,Price=38,Gems=1200,Group="Gems",Order=1},
	Gems2500={Name="2,500 Gems",Kind="Product",Id=0,Price=60,Gems=2500,Group="Gems",Order=2},
	Gems5300={Name="5,300 Gems",Kind="Product",Id=0,Price=125,Gems=5300,Group="Gems",Order=3},
	Gems11000={Name="11,000 Gems",Kind="Product",Id=0,Price=249,Gems=11000,Group="Gems",Order=4,Best=true},
	Hints5={Name="5 Hints",Kind="Product",Id=0,Price=19,Hints=5,Group="Hints",Order=1},
	Hints20={Name="20 Hints",Kind="Product",Id=0,Price=59,Hints=20,Group="Hints",Order=2},
	Restore={Name="Revive Token",Kind="Product",Id=0,Price=25,Restores=1,Group="Power"},
	Blocks10={Name="+10 Blocks",Kind="Product",Id=0,Price=49,Power="Blocks10",Group="Power"},
	Nuke={Name="Toxic Nuke",Kind="Product",Id=0,Price=99,Power="Nuke",Group="Power"},
	TrollEasy={Name="Next Word: Easy",Kind="Product",Id=0,Price=29,Troll="Easy",Group="Troll",Order=1},
	TrollMedium={Name="Next Word: Medium",Kind="Product",Id=0,Price=39,Troll="Medium",Group="Troll",Order=2},
	TrollHard={Name="Next Word: Hard",Kind="Product",Id=0,Price=59,Troll="Hard",Group="Troll",Order=3},
	TrollInsane={Name="Next Word: Insane",Kind="Product",Id=0,Price=129,Troll="Insane",Group="Troll",Order=4},
	TrollNightmare={Name="Next Word: Nightmare",Kind="Product",Id=0,Price=199,Troll="Nightmare",Group="Troll",Order=5},
	TrollImpossible={Name="Next Word: Impossible",Kind="Product",Id=0,Price=399,Troll="Impossible",Group="Troll",Order=6},
}
