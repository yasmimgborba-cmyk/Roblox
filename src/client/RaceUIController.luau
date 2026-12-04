-- Interface: Lobby (Play/kart/moedas), HUD da corrida (posição, volta, tempo,
-- velocímetro, item, drift, minimapa, classificação) e tela de resultados.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local KartConfig = require(ReplicatedStorage.Shared.Config.KartConfig)
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local Track = require(ReplicatedStorage.Shared.Modules.TrackDefinition)
local MathUtils = require(ReplicatedStorage.Shared.Modules.MathUtils)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RaceState = Remotes:WaitForChild("RaceState") :: RemoteEvent
local KartEvent = Remotes:WaitForChild("KartEvent") :: RemoteEvent
local ItemRemote = Remotes:WaitForChild("ItemRemote") :: RemoteEvent
local PlayerAction = Remotes:WaitForChild("PlayerAction") :: RemoteEvent

local player = Players.LocalPlayer

local RaceUIController = {}

local FONT = Enum.Font.FredokaOne
local PINK = Color3.fromRGB(255, 120, 170)
local DARK = Color3.fromRGB(35, 25, 45)
local DRIFT_COLORS = { Color3.fromRGB(110, 190, 255), Color3.fromRGB(255, 160, 40), Color3.fromRGB(200, 90, 255) }

local Kart
local ui = {}
local standings = {}
local raceStart: number? = nil
local myFinishTime: number? = nil
local currentLap = 1

local function make(className: string, props, parent: Instance?)
	local inst = Instance.new(className)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function corner(parent: Instance, radius: number?)
	make("UICorner", { CornerRadius = UDim.new(0, radius or 12) }, parent)
end

local function stroke(parent: Instance, thickness: number?)
	make("UIStroke", { Thickness = thickness or 2, Color = Color3.new(0, 0, 0), Transparency = 0.3 }, parent)
end

local function text(parent: Instance, props)
	local base = {
		BackgroundTransparency = 1,
		Font = FONT,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
	}
	for k, v in props do
		base[k] = v
	end
	local t = make("TextLabel", base, parent)
	stroke(t, 2)
	return t
end

local function panel(parent: Instance, props)
	local base = { BackgroundColor3 = DARK, BackgroundTransparency = 0.25, BorderSizePixel = 0 }
	for k, v in props do
		base[k] = v
	end
	local f = make("Frame", base, parent)
	corner(f)
	return f
end

---------------------------------------------------------------------------
-- Construção
---------------------------------------------------------------------------
local function buildLobby(gui: ScreenGui)
	local lobby = make("Frame", { Name = "Lobby", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	text(lobby, {
		Name = "Title",
		Size = UDim2.new(0.6, 0, 0, 80),
		Position = UDim2.new(0.5, 0, 0, 30),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "🥓 BACON KART",
		TextColor3 = PINK,
	})
	text(lobby, {
		Name = "Version",
		Size = UDim2.new(0.3, 0, 0, 26),
		Position = UDim2.new(0.5, 0, 0, 108),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = GameConfig.Version .. " • " .. Track.Name,
	})
	ui.LobbyStatus = text(panel(lobby, {
		Size = UDim2.new(0, 420, 0, 60),
		Position = UDim2.new(0.5, 0, 0, 145),
		AnchorPoint = Vector2.new(0.5, 0),
	}), { Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5), Text = "Conectando..." })

	-- Garagem simples: escolha do kart
	local garage = panel(lobby, {
		Name = "Garage",
		Size = UDim2.new(0, 460, 0, 170),
		Position = UDim2.new(0.5, 0, 1, -30),
		AnchorPoint = Vector2.new(0.5, 1),
	})
	text(garage, { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 6), Text = "GARAGEM" })
	local list = make("Frame", {
		Size = UDim2.new(1, -20, 1, -50),
		Position = UDim2.fromOffset(10, 42),
		BackgroundTransparency = 1,
	}, garage)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, list)
	ui.KartButtons = {}
	for id, stats in KartConfig.Classes do
		local btn = make("TextButton", {
			Name = id,
			LayoutOrder = stats.Order,
			Size = UDim2.new(0, 100, 1, 0),
			BackgroundColor3 = stats.Color,
			BackgroundTransparency = stats.Free and 0 or 0.6,
			Text = "",
			AutoButtonColor = stats.Free,
		}, list)
		corner(btn)
		make("UIStroke", { Name = "Sel", Thickness = 0, Color = Color3.new(1, 1, 1) }, btn)
		text(btn, { Size = UDim2.new(1, -8, 0.4, 0), Position = UDim2.new(0, 4, 0, 4), Text = stats.DisplayName })
		text(btn, {
			Size = UDim2.new(1, -8, 0.25, 0),
			Position = UDim2.new(0, 4, 0.42, 0),
			Text = stats.Class,
		})
		text(btn, {
			Size = UDim2.new(1, -8, 0.22, 0),
			Position = UDim2.new(0, 4, 0.72, 0),
			Text = stats.Free and "Grátis" or "🔒 Em breve",
		})
		if stats.Free then
			btn.MouseButton1Click:Connect(function()
				PlayerAction:FireServer("SelectKart", id)
			end)
		end
		ui.KartButtons[id] = btn
	end

	ui.Coins = text(panel(lobby, {
		Size = UDim2.new(0, 200, 0, 46),
		Position = UDim2.new(1, -20, 0, 20),
		AnchorPoint = Vector2.new(1, 0),
	}), { Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), Text = "🪙 0" })
	ui.Lobby = lobby
end

local function buildHUD(gui: ScreenGui)
	local hud = make("Frame", { Name = "HUD", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)

	ui.Position = text(hud, {
		Size = UDim2.new(0, 170, 0, 90),
		Position = UDim2.new(0, 20, 0, 20),
		Text = "8º",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(255, 230, 90),
	})
	ui.PositionOf = text(hud, {
		Size = UDim2.new(0, 60, 0, 30),
		Position = UDim2.new(0, 120, 0, 70),
		Text = "/8",
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	ui.Lap = text(hud, {
		Size = UDim2.new(0, 220, 0, 40),
		Position = UDim2.new(0, 20, 0, 110),
		Text = "Volta 1/3",
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	ui.Timer = text(hud, {
		Size = UDim2.new(0, 200, 0, 44),
		Position = UDim2.new(1, -20, 0, 20),
		AnchorPoint = Vector2.new(1, 0),
		Text = "0:00.00",
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- Item
	local itemBox = panel(hud, {
		Size = UDim2.fromOffset(90, 90),
		Position = UDim2.new(0.5, 0, 0, 16),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.6,
	})
	make("UIStroke", { Thickness = 3, Color = PINK }, itemBox)
	ui.ItemIcon = text(itemBox, { Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), Text = "" })
	ui.ItemName = text(hud, {
		Size = UDim2.fromOffset(200, 22),
		Position = UDim2.new(0.5, 0, 0, 110),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "",
	})

	-- Velocímetro + drift
	local speedPanel = panel(hud, {
		Size = UDim2.fromOffset(200, 90),
		Position = UDim2.new(1, -20, 1, -20),
		AnchorPoint = Vector2.new(1, 1),
	})
	ui.Speed = text(speedPanel, { Size = UDim2.new(1, -16, 0, 50), Position = UDim2.fromOffset(8, 4), Text = "0" })
	text(speedPanel, { Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 52), Text = "km/h" })
	local driftBg = panel(hud, {
		Size = UDim2.fromOffset(260, 16),
		Position = UDim2.new(0.5, 0, 1, -40),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.5,
		Visible = false,
	})
	ui.DriftBg = driftBg
	ui.DriftBar = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = DRIFT_COLORS[1], BorderSizePixel = 0 }, driftBg)
	corner(ui.DriftBar)
	ui.DriftLabel = text(driftBg, { Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, -26), Text = "DRIFT" })

	-- Minimapa
	local mm = panel(hud, {
		Name = "Minimap",
		Size = UDim2.fromOffset(190, 190),
		Position = UDim2.new(0, 20, 1, -20),
		AnchorPoint = Vector2.new(0, 1),
	})
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, s in Track.Samples do
		minX, maxX = math.min(minX, s.Position.X), math.max(maxX, s.Position.X)
		minZ, maxZ = math.min(minZ, s.Position.Z), math.max(maxZ, s.Position.Z)
	end
	local span = math.max(maxX - minX, maxZ - minZ)
	local cx, cz = (minX + maxX) / 2, (minZ + maxZ) / 2
	ui.ToMap = function(pos: Vector3): UDim2
		return UDim2.fromScale(0.5 + (pos.X - cx) / span * 0.88, 0.5 + (pos.Z - cz) / span * 0.88)
	end
	for i = 1, Track.SampleCount, 3 do
		local dot = make("Frame", {
			Size = UDim2.fromOffset(5, 5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = ui.ToMap(Track.Samples[i].Position),
			BackgroundColor3 = Color3.fromRGB(255, 200, 225),
			BorderSizePixel = 0,
		}, mm)
		corner(dot, 3)
	end
	ui.MapDots = {}
	for i = 1, GameConfig.RacersPerRace do
		local d = make("Frame", {
			Size = UDim2.fromOffset(9, 9),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 3,
		}, mm)
		corner(d, 5)
		ui.MapDots[i] = d
	end

	-- Classificação lateral
	local board = make("Frame", {
		Size = UDim2.fromOffset(190, 8 * 24),
		Position = UDim2.new(1, -20, 0, 80),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
	}, hud)
	make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, board)
	ui.BoardRows = {}
	for i = 1, GameConfig.RacersPerRace do
		local row = panel(board, { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = i, BackgroundTransparency = 0.5 })
		ui.BoardRows[i] = {
			Frame = row,
			Label = text(row, {
				Size = UDim2.new(1, -10, 1, -4),
				Position = UDim2.fromOffset(6, 2),
				Text = "",
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
		}
	end

	ui.HUD = hud
end

local function buildOverlay(gui: ScreenGui)
	ui.Center = text(gui, {
		Name = "Center",
		Size = UDim2.new(0.6, 0, 0, 140),
		Position = UDim2.fromScale(0.5, 0.35),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 230, 90),
		Visible = false,
		ZIndex = 5,
	})

	local results = panel(gui, {
		Name = "Results",
		Size = UDim2.fromOffset(460, 420),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		ZIndex = 10,
	})
	text(results, { Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 10), Text = "🏁 RESULTADO", ZIndex = 11 })
	local list = make("Frame", {
		Size = UDim2.new(1, -30, 1, -80),
		Position = UDim2.fromOffset(15, 66),
		BackgroundTransparency = 1,
		ZIndex = 11,
	}, results)
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	ui.ResultRows = {}
	for i = 1, GameConfig.RacersPerRace do
		local row = panel(list, { Size = UDim2.new(1, 0, 0, 38), LayoutOrder = i, BackgroundTransparency = 0.4, ZIndex = 11 })
		ui.ResultRows[i] = {
			Frame = row,
			Label = text(row, {
				Size = UDim2.new(1, -16, 1, -8),
				Position = UDim2.fromOffset(8, 4),
				Text = "",
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 12,
			}),
		}
	end
	ui.Results = results
end

---------------------------------------------------------------------------
-- Atualizações
---------------------------------------------------------------------------
local flashToken = 0
local function flash(message: string, duration: number?, color: Color3?)
	flashToken += 1
	local token = flashToken
	ui.Center.Text = message
	ui.Center.TextColor3 = color or Color3.fromRGB(255, 230, 90)
	ui.Center.Visible = true
	ui.Center.Size = UDim2.new(0.8, 0, 0, 180)
	TweenService:Create(ui.Center, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.new(0.6, 0, 0, 140) }):Play()
	task.delay(duration or 1.2, function()
		if flashToken == token then
			ui.Center.Visible = false
		end
	end)
end

local function setScreen(name: string)
	ui.Lobby.Visible = name == "Lobby"
	ui.HUD.Visible = name == "HUD"
	ui.Results.Visible = name == "Results"
end

local function refreshGarage()
	local selected = player:GetAttribute("SelectedKart") or KartConfig.Default
	for id, btn in ui.KartButtons do
		btn.Sel.Thickness = (id == selected) and 4 or 0
	end
	local ls = player:FindFirstChild("leaderstats")
	local coins = ls and ls:FindFirstChild("Moedas")
	ui.Coins.Text = "🪙 " .. (coins and coins.Value or 0)
end

local function setItem(id: string?)
	if not id then
		ui.ItemIcon.Text = ""
		ui.ItemName.Text = ""
		return
	end
	-- Roleta curta antes de revelar
	task.spawn(function()
		local icons = {}
		for _, cfg in ItemConfig.Items do
			if cfg.Enabled then
				table.insert(icons, cfg.Icon)
			end
		end
		for k = 1, 8 do
			ui.ItemIcon.Text = icons[(k % #icons) + 1]
			task.wait(0.07)
		end
		local cfg = ItemConfig.Items[id]
		ui.ItemIcon.Text = cfg and cfg.Icon or "?"
		ui.ItemName.Text = cfg and cfg.DisplayName or ""
	end)
end

local function updateStandings(list)
	standings = list
	local total = #list
	for i, row in ui.BoardRows do
		local e = list[i]
		row.Frame.Visible = e ~= nil
		if e then
			local me = e.UserId == player.UserId and e.UserId ~= 0
			row.Label.Text = ("%d. %s%s"):format(i, e.Name, e.Finished and " 🏁" or "")
			row.Frame.BackgroundColor3 = me and PINK or DARK
			if me then
				ui.Position.Text = MathUtils.ordinal(i)
				ui.PositionOf.Text = "/" .. total
				if e.Lap ~= currentLap and not e.Finished then
					currentLap = e.Lap
				end
				ui.Lap.Text = e.Finished and "Chegada!" or ("Volta %d/%d"):format(e.Lap, GameConfig.Laps)
			end
		end
	end
end

local function showResults(results)
	setScreen("Results")
	for i, row in ui.ResultRows do
		local r = results[i]
		row.Frame.Visible = r ~= nil
		if r then
			local me = r.UserId == player.UserId and r.UserId ~= 0
			local t = r.Finished and r.Time and MathUtils.formatTime(r.Time) or "--"
			local coins = me and ("   +🪙" .. r.Coins) or ""
			row.Label.Text = ("%s  %s  •  %s%s"):format(MathUtils.ordinal(r.Place), r.Name, t, coins)
			row.Frame.BackgroundColor3 = me and PINK or DARK
		end
	end
end

local function onRaceState(state: string, data)
	data = data or {}
	if state == "Lobby" then
		setScreen("Lobby")
		raceStart, myFinishTime = nil, nil
		setItem(nil)
		if data.Status == "Starting" then
			ui.LobbyStatus.Text = ("Próxima corrida em %ds"):format(data.TimeLeft or 0)
		else
			ui.LobbyStatus.Text = "Aguardando jogadores..."
		end
		refreshGarage()
	elseif state == "Setup" then
		setScreen("HUD")
		currentLap = 1
		flash("Preparando a largada...", 2, Color3.new(1, 1, 1))
	elseif state == "Countdown" then
		setScreen("HUD")
		if data.Standings then
			updateStandings(data.Standings)
		end
		flash(tostring(data.Count), 0.9)
	elseif state == "Racing" then
		setScreen("HUD")
		raceStart = data.StartTime
		flash("VAI! 🥓", 1, Color3.fromRGB(120, 255, 140))
	elseif state == "Standings" then
		updateStandings(data)
	elseif state == "Results" then
		showResults(data.Results or {})
	end
end

local function renderStep()
	if not ui.HUD.Visible then
		return
	end
	-- Tempo
	if raceStart then
		local t = myFinishTime or (workspace:GetServerTimeNow() - raceStart)
		ui.Timer.Text = MathUtils.formatTime(t)
	end
	-- Velocidade e drift
	local phys = Kart.Physics
	if phys then
		ui.Speed.Text = tostring(math.floor(math.abs(phys.Speed) * 1.2))
		local level = phys.DriftLevel
		ui.DriftBg.Visible = phys.Drifting
		if phys.Drifting then
			local th = { 0, table.unpack(KartConfig.Physics.DriftThresholds) }
			local lo, hi = th[level + 1], th[math.min(level + 2, 4)]
			local frac = level >= 3 and 1 or math.clamp((phys.DriftTime - lo) / (hi - lo), 0, 1)
			ui.DriftBar.Size = UDim2.fromScale(frac, 1)
			ui.DriftBar.BackgroundColor3 = DRIFT_COLORS[math.max(level, 1)]
			ui.DriftLabel.Text = level > 0 and ("TURBO NÍVEL " .. level) or "DRIFT"
		end
	end
	-- Minimapa
	for i, dot in ui.MapDots do
		local e = standings[i]
		local chassis = e and e.Kart and e.Kart.PrimaryPart
		dot.Visible = chassis ~= nil
		if chassis then
			local me = e.UserId == player.UserId and e.UserId ~= 0
			dot.Position = ui.ToMap(chassis.Position)
			dot.BackgroundColor3 = me and Color3.fromRGB(255, 230, 60) or (e.IsAI and Color3.new(1, 1, 1) or Color3.fromRGB(90, 170, 255))
			dot.Size = me and UDim2.fromOffset(13, 13) or UDim2.fromOffset(9, 9)
			dot.ZIndex = me and 4 or 3
		end
	end
end

function RaceUIController.Init(kartController)
	Kart = kartController
	local gui = make("ScreenGui", {
		Name = "BaconKartUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, nil)
	buildLobby(gui)
	buildHUD(gui)
	buildOverlay(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	setScreen("Lobby")

	RaceState.OnClientEvent:Connect(onRaceState)
	ItemRemote.OnClientEvent:Connect(function(kind, id)
		if kind == "Item" then
			setItem(id)
		end
	end)
	KartEvent.OnClientEvent:Connect(function(kind, a)
		if kind == "Lap" then
			if a == GameConfig.Laps then
				flash("VOLTA FINAL!", 1.5, Color3.fromRGB(255, 110, 110))
			else
				flash(("VOLTA %d/%d"):format(a, GameConfig.Laps), 1.2)
			end
		elseif kind == "Finished" then
			myFinishTime = a.Time
			flash(("CHEGADA! %s"):format(MathUtils.ordinal(a.Place)), 3, Color3.fromRGB(120, 255, 140))
		elseif kind == "Hit" then
			flash("💫", 0.8, Color3.new(1, 1, 1))
		end
	end)

	player:GetAttributeChangedSignal("SelectedKart"):Connect(refreshGarage)
	task.spawn(function()
		local ls = player:WaitForChild("leaderstats", 30)
		local coins = ls and ls:WaitForChild("Moedas", 10)
		if coins then
			coins.Changed:Connect(refreshGarage)
		end
		refreshGarage()
	end)

	RunService.RenderStepped:Connect(renderStep)
end

return RaceUIController
