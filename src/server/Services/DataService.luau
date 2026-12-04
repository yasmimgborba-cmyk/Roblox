-- Progresso persistente (moedas, corridas, vitórias, kart escolhido).
-- Simples para o Alpha; migrar para ProfileStore antes de lançar (session locking).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KartConfig = require(ReplicatedStorage.Shared.Config.KartConfig)

local DataService = {}

local STORE_NAME = "BaconKart_PlayerData_v1"
local store: DataStore? = nil
local profiles: { [Player]: any } = {}

local function defaultData()
	return {
		Coins = 0,
		Races = 0,
		Wins = 0,
		AvgPlace = 0,
		ItemsUsed = 0,
		SelectedKart = KartConfig.Default,
		OwnedKarts = {},
	}
end

local function reconcile(data)
	local base = defaultData()
	for k, v in base do
		if data[k] == nil then
			data[k] = v
		end
	end
	return data
end

local function setupLeaderstats(player: Player, data)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Moedas"
	coins.Value = data.Coins
	coins.Parent = ls
	local wins = Instance.new("IntValue")
	wins.Name = "Vitórias"
	wins.Value = data.Wins
	wins.Parent = ls
	ls.Parent = player
end

local function refreshLeaderstats(player: Player, data)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls["Moedas"].Value = data.Coins
		ls["Vitórias"].Value = data.Wins
	end
	player:SetAttribute("SelectedKart", data.SelectedKart)
	player:SetAttribute("Races", data.Races)
end

local function load(player: Player)
	local data
	local loadFailed = false
	if store then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return store:GetAsync("Player_" .. player.UserId)
			end)
			if ok then
				data = result
				break
			end
			warn(("[DataService] GetAsync falhou (%d/3): %s"):format(attempt, tostring(result)))
			if attempt == 3 then
				loadFailed = true
			end
			task.wait(1)
		end
	end
	data = reconcile(type(data) == "table" and data or defaultData())
	data._loadFailed = loadFailed -- nunca sobrescrever dados reais com padrão
	profiles[player] = data
	setupLeaderstats(player, data)
	refreshLeaderstats(player, data)
end

local function save(player: Player)
	local data = profiles[player]
	if not data or not store or data._loadFailed then
		return
	end
	local copy = table.clone(data)
	copy._loadFailed = nil
	local ok, err = pcall(function()
		store:UpdateAsync("Player_" .. player.UserId, function()
			return copy
		end)
	end)
	if not ok then
		warn("[DataService] Falha ao salvar: " .. tostring(err))
	end
end

function DataService.Init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStore indisponível (ative 'Studio Access to API Services'): " .. tostring(result))
	end

	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		task.spawn(load, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
	end)
	game:BindToClose(function()
		for _, p in Players:GetPlayers() do
			task.spawn(save, p)
		end
		task.wait(2)
	end)
end

function DataService.Get(player: Player)
	return profiles[player]
end

function DataService.OwnsKart(player: Player, classId: string): boolean
	local data = profiles[player]
	local stats = KartConfig.Classes[classId]
	if not data or not stats then
		return false
	end
	return stats.Free or data.OwnedKarts[classId] == true
end

function DataService.SelectKart(player: Player, classId: string): boolean
	if not DataService.OwnsKart(player, classId) then
		return false
	end
	profiles[player].SelectedKart = classId
	refreshLeaderstats(player, profiles[player])
	return true
end

function DataService.GetSelectedKart(player: Player): string
	local data = profiles[player]
	if data and DataService.OwnsKart(player, data.SelectedKart) then
		return data.SelectedKart
	end
	return KartConfig.Default
end

function DataService.RecordItemUse(player: Player)
	local data = profiles[player]
	if data then
		data.ItemsUsed += 1
	end
end

-- Recompensa só é dada pelo servidor, a partir do resultado calculado no servidor
function DataService.RecordRace(player: Player, place: number, coins: number)
	local data = profiles[player]
	if not data then
		return
	end
	data.Coins += coins
	data.Races += 1
	if place == 1 then
		data.Wins += 1
	end
	data.AvgPlace = ((data.AvgPlace * (data.Races - 1)) + place) / data.Races
	refreshLeaderstats(player, data)
	task.spawn(save, player)
end

return DataService
