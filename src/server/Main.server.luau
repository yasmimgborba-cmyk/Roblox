-- Bacon Kart — ponto de entrada do servidor
local Services = script.Parent:WaitForChild("Services")

local MapBuilder = require(Services.MapBuilder)
local DataService = require(Services.DataService)
local KartService = require(Services.KartService)
local AntiExploitService = require(Services.AntiExploitService)
local ItemService = require(Services.ItemService)
local AIService = require(Services.AIService)
local RaceService = require(Services.RaceService)

-- Contexto compartilhado (evita requires circulares entre serviços)
local Ctx = {
	Data = DataService,
	Karts = KartService,
	AntiExploit = AntiExploitService,
	Items = ItemService,
	AI = AIService,
	Race = RaceService,
}

local t0 = os.clock()
MapBuilder.Build()
print(("[BaconKart] Candy Kingdom construído em %.2fs"):format(os.clock() - t0))

DataService.Init()
KartService.Init()
ItemService.Init(Ctx)
AIService.Init(Ctx)
RaceService.Init(Ctx)
RaceService.Start()

print("[BaconKart] Servidor pronto")
