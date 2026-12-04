local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Theme = require(ReplicatedStorage.Shared.UITheme)
local Layout = require(ReplicatedStorage.Shared.HUDLayout)
local WordIcons = require(ReplicatedStorage.Shared.WordIcons)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local DifficultyConfig = require(ReplicatedStorage.Shared.DifficultyConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Controllers = script.Parent
local VoiceController = require(Controllers.VoiceController)
local Spectator = require(Controllers.SpectatorController)

local HUD = {}

local player = Players.LocalPlayer
local C = Theme.Colors

local SubmitAnswer, RequestAction

local NAVY = Color3.fromRGB(40, 150, 255)
local INK = Color3.new(0, 0, 0)
local FIELD = Color3.fromRGB(40, 150, 255)
local CHECK = Color3.fromRGB(120, 245, 20)
local BADGE = Color3.fromRGB(46, 200, 84)

local CARD = {
	Easy = { Fill = Color3.fromRGB(40, 150, 255), Tag = Color3.fromRGB(150, 220, 255) },
	Medium = { Fill = Color3.fromRGB(255, 160, 40), Tag = Color3.fromRGB(255, 224, 40) },
	Hard = { Fill = Color3.fromRGB(255, 65, 95), Tag = Color3.fromRGB(255, 150, 150) },
}

local WORD_STATES = {
	WordAnnouncement = true,
	AcceptingAnswers = true,
	RevealingResults = true,
	RaisingLava = true,
	CheckingSurvivors = true,
}

local ROUND_STATES = {
	PreparingArena = true,
	Countdown = true,
	WordAnnouncement = true,
	AcceptingAnswers = true,
	RevealingResults = true,
	RaisingLava = true,
	CheckingSurvivors = true,
	RoundFinished = true,
	Results = true,
}



local BANNER_COLORS = {
	Mode = C.Yellow,
	Lava = C.Orange,
	Danger = C.Red,
	Info = C.Yellow,
	Locked = C.Gray,
	Good = C.Green,
	Win = C.Gold,
}

local gui, fit, templates
local ui = {}
local headTags = {}
local round = { State = "Idle", EndsAt = 0 }
local word
local answered = false
local freeHints = GameConfig.FreeHintsPerRound
local gemsAtStart
local lastCountdown
local lastRoundOver
local dancing
local summitDuel = false

local function sfx(key)
	local module = Controllers:FindFirstChild("SoundController")
	if module then
		pcall(function()
			require(module).play(key)
		end)
	end
end

local function now()
	return workspace:GetServerTimeNow()
end

local function inRound()
	return player:GetAttribute("InRound") == true
end

local function alive()
	return player:GetAttribute("RoundAlive") == true
end

local function headshot(userId)
	if userId <= 0 then
		return ""
	end
	return string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", userId)
end

local function reduced()
	return player:GetAttribute("ReducedEffects") == true
end

local function pressable(button)
	local scale = button:FindFirstChild("UIScale")
	if not scale then
		return
	end
	button.MouseEnter:Connect(function()
		Theme.tween(scale, 0.1, { Scale = 1.07 })
	end)
	button.MouseLeave:Connect(function()
		Theme.tween(scale, 0.1, { Scale = 1 })
	end)
	button.MouseButton1Down:Connect(function()
		Theme.tween(scale, 0.06, { Scale = 0.9 })
	end)
	button.MouseButton1Up:Connect(function()
		Theme.tween(scale, 0.12, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
end

local function openShop()
	local meta = Controllers:FindFirstChild("MetaController")
	if meta then
		pcall(function()
			require(meta):Open("Shop")
		end)
	end
end

local function toast(message, color)
	local item = templates.Toast:Clone()
	item.BackgroundColor3 = color or NAVY
	item.Label.Text = message
	item.Visible = true
	item.Parent = ui.Toasts
	Theme.pop(item, 0.7)
	task.delay(4, function()
		if item.Parent then
			Theme.tween(item, 0.3, { BackgroundTransparency = 1 })
			task.wait(0.3)
			item:Destroy()
		end
	end)
	local items = {}
	for _, child in ipairs(ui.Toasts:GetChildren()) do
		if child:IsA("Frame") then
			table.insert(items, child)
		end
	end
	if #items > 4 then
		items[1]:Destroy()
	end
end

local bannerToken = 0
local function banner(message, kind, duration)
	bannerToken += 1
	local myToken = bannerToken
	local label = ui.Banner
	label.Text = message
	label.TextColor3 = BANNER_COLORS[kind] or C.White
	label.Visible = true
	label.TextTransparency = 0
	label.UIStroke.Transparency = 0
	Theme.pop(label, 0.4)
	task.delay(duration or 1.8, function()
		if myToken ~= bannerToken then
			return
		end
		Theme.tween(label, 0.3, { TextTransparency = 1 })
		Theme.tween(label.UIStroke, 0.3, { Transparency = 1 })
		task.wait(0.3)
		if myToken == bannerToken then
			label.Visible = false
		end
	end)
end

local function setFeedback(message, color)
	ui.Feedback.Text = message
	ui.Feedback.TextColor3 = color
	ui.Feedback.Visible = message ~= ""
	if message ~= "" then
		Theme.pop(ui.Feedback, 0.8)
	end
end

local function setSub(message, color)
	ui.SubText.Text = message
	ui.SubText.TextColor3 = color or C.White
	ui.Sub.Visible = message ~= ""
end

local function characterFor(userId, name)
	local p = Players:GetPlayerByUserId(userId)
	if p then
		return p.Character
	end
	local bots = workspace:FindFirstChild("StudioBots")
	return bots and bots:FindFirstChild(name)
end

local function clearHeadTags()
	for _, tag in pairs(headTags) do
		tag:Destroy()
	end
	headTags = {}
end

local function headTag(userId, name, title, line, color)
	local character = characterFor(userId, name)
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	if headTags[userId] then
		headTags[userId]:Destroy()
	end
	local tag = templates.HeadTag:Clone()
	tag.Name = "SpellTag"
	tag.Adornee = head
	tag.Title.Text = title or ""
	tag.Title.Visible = title ~= nil and title ~= ""
	tag.Pill.Avatar.Image = headshot(userId)
	tag.Pill.Line.Text = line
	tag.Pill.Line.TextColor3 = color
	tag.Enabled = true
	tag.Parent = player:WaitForChild("PlayerGui")
	headTags[userId] = tag
	Theme.pop(tag.Pill, 0.5)
end

local function clearBoard(title)
	for _, child in ipairs(ui.BoardList:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	ui.BoardTitle.Text = title or ""
end

local function boardRow(order, data)
	local color = data.Correct and Color3.fromRGB(38, 160, 70) or Color3.fromRGB(190, 44, 44)
	if data.Correct and data.Place == 1 then
		color = Color3.fromRGB(214, 160, 20)
	end
	local right
	if data.Correct then
		right = Theme.formatTime(data.Time or 0) .. (data.Blocks and data.Blocks > 0 and (" +" .. data.Blocks) or "")
	else
		right = "MISSED"
	end
	local row = templates.BoardRow:Clone()
	row.Name = "Row"
	row.BackgroundColor3 = color
	row.LayoutOrder = order
	row.Place.Text = data.Correct and ("#" .. data.Place) or "✘"
	row.Avatar.Image = headshot(data.UserId)
	row.PlayerName.Text = data.Name
	row.Value.Text = right
	if data.UserId == player.UserId then
		row.UIStroke.Color = C.White
	end
	row.Visible = true
	row.Parent = ui.BoardList
	Theme.pop(row, 0.7)
	return row
end

local function setBadge(button, value)
	button.Badge.Count.Text = tostring(value)
	button.Badge.Visible = value ~= nil
end

local function itemCount(name)
	local v = player:GetAttribute(name)
	return type(v) == "number" and v or 0
end

local function updatePowers()
	local active = ROUND_STATES[round.State] == true
	local wordPhase = WORD_STATES[round.State] == true
	local playing = active and round.State ~= "RoundFinished" and round.State ~= "Results"
	ui.Hint.Visible = active and alive() and not GameConfig.HardcoreNoHints
	ui.Troll.Visible = playing and inRound()
	ui.Boost.Visible = playing and alive()
	ui.Nuke.Visible = playing and alive()
	ui.Restore.Visible = wordPhase and inRound() and not alive()
	local sabotageVisible = playing and alive() and not summitDuel
	ui.Ink.Visible = sabotageVisible
	ui.Push.Visible = sabotageVisible
	ui.Swap.Visible = sabotageVisible
	ui.Watch.Visible = wordPhase and not alive()
	setBadge(ui.Hint, freeHints + itemCount("Hints"))
	local blockTokens, nukeTokens = itemCount("Blocks10Tokens"), itemCount("NukeTokens")
	setBadge(ui.Boost, blockTokens > 0 and blockTokens or nil)
	setBadge(ui.Nuke, nukeTokens > 0 and nukeTokens or nil)
	setBadge(ui.Restore, itemCount("Restores"))
	ui.WatchCaption.Text = Spectator.isActive() and "Stop" or "Watch"
end

local function canAnswer()
	return word ~= nil
		and alive()
		and not answered
		and (round.State == "AcceptingAnswers" or round.State == "WordAnnouncement")
		and now() >= word.OpenAt
		and now() <= word.CloseAt
end

local function updateSubmit()
	local show = ui.Box.Text ~= "" and canAnswer()
	ui.Check.Visible = show
	ui.Box.Size = show and UDim2.new(1, -84, 1, -14) or UDim2.new(1, -14, 1, -14)
end

local function focusBox()
	if UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled and canAnswer() and not (player.PlayerGui:FindFirstChild("MetaHUD") and player.PlayerGui.MetaHUD:GetAttribute("ModalOpen")) then
		task.defer(function()
			if canAnswer() then
				ui.Box:CaptureFocus()
			end
		end)
	end
end

local function submit()
	local value = string.gsub(ui.Box.Text, "^%s*(.-)%s*$", "%1")
	if value == "" or not canAnswer() then
		return
	end
	SubmitAnswer:FireServer(value)
	sfx("Submit")
end

local function refreshVisibility()
	local state = round.State
	local watching = Spectator.isActive()
	local cardPhase = state == "WordAnnouncement" or state == "AcceptingAnswers" or state == "RevealingResults"
	local showWord = cardPhase and word ~= nil and (inRound() or watching)
	ui.Card.Visible = showWord == true
	ui.Sub.Visible = showWord == true and ui.SubText.Text ~= ""
	ui.Status.Visible = not showWord
	ui.Answer.Visible = WORD_STATES[state] == true and alive() and word ~= nil
	ui.Board.Visible = WORD_STATES[state] == true and (inRound() or watching) and #ui.BoardList:GetChildren() > 1 and not ui.Compact
	-- Voting happens on the current in-world platforms; the bottom HUD panel
	-- is the obsolete Easy/Medium presentation and should not be shown.
	ui.Vote.Visible = false
	if state ~= "RoundFinished" then
		ui.Winner.Visible = false
	end
	if state ~= "Results" then
		ui.Results.Visible = false
	end
	if not WORD_STATES[state] then
		ui.Eliminated.Visible = false
	end
	updatePowers()
	updateSubmit()
end

local function statusText()
	local state = round.State
	local remaining = math.max(0, math.ceil((round.EndsAt or 0) - now()))
	if state == "WaitingForPlayers" then
		if round.SoloSoon and round.EndsAt and round.EndsAt > 0 then
			return "Solo practice starts in " .. remaining
		end
		return string.format("Waiting for players... (%d/%d)", #Players:GetPlayers(), round.Need or GameConfig.MinPlayers)
	elseif state == "Intermission" then
		return "Game starts in " .. remaining
	elseif state == "DifficultyVoting" then
		return "Voting ends in " .. remaining
	elseif state == "PreparingArena" then
		return inRound() and "Get ready!" or "A round is starting..."
	elseif state == "Countdown" then
		return "Starting in " .. remaining
	elseif state == "WordAnnouncement" then
		return "Loading Word..."
	elseif state == "RaisingLava" then
		return "❗ Toxic waste is rising! ❗"
	elseif WORD_STATES[state] then
		return ""
	elseif state == "RoundFinished" then
		return "Round over!"
	elseif state == "Results" then
		return "Back to the lobby in " .. remaining
	elseif state == "ReturningToLobby" or state == "Idle" then
		return "Back to the lobby!"
	end
	return ""
end

local function counterText()
	local hp = player:GetAttribute("HardcoreHP")
	local maxHp = player:GetAttribute("HardcoreMaxHP")
	local hpLabel = type(hp) == "number" and type(maxHp) == "number" and string.format("  •  HP %d/%d", hp, maxHp) or ""
	if round.Solo then
		return string.format("WORD %d  •  SOLO", round.WordIndex or 0) .. hpLabel
	end
	return string.format("WORD %d  •  %d/%d ALIVE", round.WordIndex or 0, round.Alive or 0, round.Total or 0) .. hpLabel
end

local function onRoundState(data)
	local previous = round.State
	round = data
	if data.State == "PreparingArena" and previous ~= "PreparingArena" then
		summitDuel = false
		freeHints = GameConfig.FreeHintsPerRound + (player:GetAttribute("PassVIP") == true and 1 or 0)
		gemsAtStart = player:GetAttribute("Gems")
		word = nil
		clearBoard()
		clearHeadTags()
		ui.Eliminated.Visible = false
		Spectator.stop()
		if inRound() then
			banner("GET READY!", "Info", 1.5)
		end
	end
	if data.State == "Countdown" then
		lastCountdown = nil
	end
	if data.State == "DifficultyVoting" and previous ~= "DifficultyVoting" then
		sfx("WordReady")
	end
	if data.State == "Results" and lastRoundOver then
		HUD.showResults(lastRoundOver)
	end
	if data.State == "ReturningToLobby" or data.State == "Idle" or data.State == "Intermission" or data.State == "WaitingForPlayers" then
		word = nil
		VoiceController.stop()
		Spectator.stop()
		ui.Eliminated.Visible = false
		clearBoard()
		clearHeadTags()
	end
	if data.State == "AcceptingAnswers" then
		focusBox()
	end
	ui.Counter.Text = counterText()
	refreshVisibility()
end

local function onWordStart(data)
	word = data
	answered = false
	local card = CARD[data.Difficulty] or CARD.Easy
	local difficulty = DifficultyConfig[data.Difficulty] or DifficultyConfig.Easy
	ui.Card.BackgroundColor3 = card.Fill
	ui.Tag.Text = data.Tier and (string.upper(data.Tier) .. " - picked by " .. tostring(data.PickedBy)) or difficulty.Label
	ui.Tag.Size = UDim2.fromOffset(data.Tier and 420 or 280, 24)
	ui.Tag.TextColor3 = data.Tier and Color3.fromRGB(255, 120, 120) or C.White
	local eventName = data.RoundEvent or round.Event
	local eventEndsAt = data.EventEndsAt or round.EventEndsAt or 0
	local eventActive = eventEndsAt == 0 or now() < eventEndsAt
	ui.Box.TextDirection = eventName == "KeyboardGlitch" and eventActive and Enum.TextDirection.RightToLeft or Enum.TextDirection.Auto
	if eventName == "KeyboardGlitch" and eventActive and eventEndsAt > 0 then
		local thisWord = word
		task.delay(math.max(0, eventEndsAt - now()), function()
			if word == thisWord then ui.Box.TextDirection = Enum.TextDirection.Auto end
		end)
	end
	ui.Icon.Visible = true
	WordIcons.Apply(ui.Icon, data.Category)
	ui.Definition.Text = data.Definition
	round.WordIndex = data.Index
	ui.Counter.Text = counterText()
	ui.TimerFill.Size = UDim2.fromScale(1, 1)
	setSub("🔊 Listen carefully...", C.White)
	ui.Box.Text = ""
	ui.Box.TextEditable = true
	ui.Box.BackgroundColor3 = FIELD
	setFeedback("", C.White)
	clearBoard("ANSWERS")
	clearHeadTags()
	if inRound() or Spectator.isActive() then
		VoiceController.prepare(data)
		VoiceController.playAt(data.OpenAt)
		sfx("WordReady")
	end
	if eventName == "ReverseTyping" then
		banner("TYPE THE ANSWER BACKWARDS!", "Danger", 2)
	elseif eventName == "DoubleTrouble" then
		banner("DOUBLE TROUBLE: TYPE BOTH WORDS WITH A SPACE!", "Danger", 2.5)
	elseif eventName == "FloorIsLava" and eventActive then
		banner("JUMP TO AVOID THE BURNING PLATFORM!", "Danger", 2)
	elseif eventName == "KeyboardGlitch" and eventActive then
		banner("KEYBOARD GLITCH: INPUT RUNS RIGHT-TO-LEFT!", "Danger", 2)
	elseif eventName == "BlindCategory" then
		local thisWord = word
		task.delay(GameConfig.CategoryRevealSeconds, function()
			if word == thisWord and round.State ~= "RevealingResults" then ui.Icon.Visible = false end
		end)
	end
	refreshVisibility()
	ui.CardScale.Scale=ui.CardScale:GetAttribute("Base") or 1
	task.delay(math.max(0, data.OpenAt - now()), function()
		updateSubmit()
		focusBox()
	end)
end

local function onVoiceStatus(status)
	if not word or round.State == "RevealingResults" then
		return
	end
	if ui.SubText.Text ~= "" and string.find(ui.SubText.Text, "_", 1, true) then
		return
	end
	if status == "Loading" then
		setSub("🔊 Loading voice...", C.White)
	elseif status == "Ready" then
		setSub("🔊 Get ready...", C.White)
	elseif status == "Playing" then
		setSub("🔊 Listen!", C.White)
	elseif status == "Failed" then
		local mask = word.Speech and string.rep("_ ", #word.Speech) or ""
		setSub("⚠ No audio - press Repeat Word   " .. mask, C.Yellow)
	end
	refreshVisibility()
end

local function onFeedback(data)
	if not word or data.Index ~= word.Index then
		return
	end
	if data.Status == "Correct" then
		answered = true
		ui.Box.TextEditable = false
		ui.Box.BackgroundColor3 = Color3.fromRGB(40, 170, 80)
		ui.Box:ReleaseFocus()
		setFeedback(string.format("CORRECT!  #%d  •  %s", data.Place or 0, Theme.formatTime(data.Time or 0)), C.Green)
		sfx(data.Place == 1 and "FirstPlace" or "Correct")
		if data.Place == 1 then
			banner("FIRST!", "Win", 1)
		end
	elseif data.Status == "Wrong" then
		local tried = ui.Box.Text
		ui.Box.Text = ""
		Theme.shake(ui.Answer, 10)
		setFeedback(string.format('"%s" is not right - try again!', string.sub(tried, 1, 20)), C.Red)
		sfx("Wrong")
		ui.Box.BackgroundColor3 = Color3.fromRGB(200, 50, 60)
		task.delay(0.35, function()
			if not answered then
				ui.Box.BackgroundColor3 = FIELD
			end
		end)
		focusBox()
	elseif data.Status == "Cooldown" then
		setFeedback("Wait a moment...", C.Yellow)
		focusBox()
	elseif data.Status == "Closed" then
		setFeedback("Time is up!", C.Red)
	elseif data.Status == "NoAttempts" then
		setFeedback("No attempts left for this word.", C.Red)
		ui.Box.TextEditable = false
	elseif data.Status == "DuelLocked" then
		setFeedback("Only the summit duelists can answer this word.", C.Yellow)
	end
	updateSubmit()
end

local function onLiveAnswer(data)
	if not word or data.Index ~= word.Index then
		return
	end
	headTag(data.UserId, data.Name, nil, "✔ " .. Theme.formatTime(data.Time), C.Green)
	if not (inRound() or Spectator.isActive()) then
		return
	end
	boardRow(data.Place, {
		UserId = data.UserId,
		Name = data.Name,
		Correct = true,
		Place = data.Place,
		Time = data.Time,
	})
	refreshVisibility()
end

local function onWordEnd(data)
	if not word or data.Index ~= word.Index then
		return
	end
	setSub(string.upper(data.Word), C.Green)
	ui.Box.TextEditable = false
	ui.Box:ReleaseFocus()
	clearBoard("RESULTS")
	local mine
	for i, row in ipairs(data.Results) do
		if i <= 8 or row.UserId == player.UserId then
			boardRow(i, row)
		end
		if row.Correct then
			headTag(row.UserId, row.Name, data.Word, data.Word .. "  " .. Theme.formatTime(row.Time or 0), C.Green)
		else
			headTag(row.UserId, row.Name, nil, "✘ MISSED", C.Red)
		end
		if row.UserId == player.UserId then
			mine = row
		end
	end
	if mine then
		if mine.Correct and mine.Blocks > 0 then
			banner("+" .. mine.Blocks .. " BLOCKS!", "Good", 1.4)
			task.spawn(function()
				for _ = 1, mine.Blocks do
					sfx("Block")
					task.wait(0.14)
				end
			end)
		elseif not mine.Correct then
			setFeedback("Missed! The word was " .. string.upper(data.Word), C.Red)
		end
	end
	refreshVisibility()
end

local function onAnnounce(data)
	if data.Kind == "Mode" then
		if data.Event then
			banner(data.Text or "ROUND EVENT!", "Mode", 2.5)
			return
		end
		local difficulty = DifficultyConfig[data.Difficulty]
		banner((difficulty and difficulty.Name or "") .. " was selected!", "Mode", 2)
		local card = CARD[data.Difficulty]
		if card then
			ui.Banner.TextColor3 = card.Tag
		end
		sfx("Go")
	elseif data.Kind == "Danger" then
		banner(data.Text, "Danger", data.Event and 3 or 1.4)
		sfx("Warning")
	elseif data.Kind == "Lava" then
		sfx("LavaRise")
	elseif data.Kind == "Locked" then
		toast(data.Text, C.Gray)
	else
		banner(data.Text, data.Kind, 1.6)
	end
end

local function onEliminated(data)
	if data.UserId == player.UserId then
		VoiceController.stop()
		ui.Answer.Visible = false
		sfx("Eliminated")
		ui.ElimText.Text = data.Reason == "Lava" and "The toxic waste got you!" or (data.Reason == "Hardcore" and "Out of HP! Your tower dropped 3 blocks." or (data.Reason == "Duel" and "You lost the summit duel!" or "You are out of this round."))
		ui.Eliminated.Visible = true
		Theme.pop(ui.Eliminated, 0.6)
		banner("ELIMINATED!", "Danger", 1.6)
	else
		toast("🔥 " .. data.Name .. " was eliminated!", Color3.fromRGB(150, 30, 36))
	end
	round.Alive = data.Remaining
	ui.Counter.Text = counterText()
	refreshVisibility()
end

local function confetti(parent)
	if reduced() then
		return
	end
	local colors = { C.Red, C.Yellow, C.Green, C.Primary, C.Purple, C.Orange }
	for i = 1, 60 do
		local piece = templates.Confetti:Clone()
		piece.BackgroundColor3 = colors[(i % #colors) + 1]
		piece.Size = UDim2.fromOffset(math.random(8, 14), math.random(14, 22))
		piece.Position = UDim2.new(math.random(), 0, -0.05, 0)
		piece.Rotation = math.random(0, 360)
		piece.Visible = true
		piece.Parent = parent
		Theme.tween(piece, math.random(20, 35) / 10, {
			Position = UDim2.new(piece.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.05, 0),
			Rotation = piece.Rotation + math.random(-360, 360),
		}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(3.6, function()
			piece:Destroy()
		end)
	end
end

local function onRoundOver(data)
	lastRoundOver = data
	VoiceController.stop()
	Spectator.stop()
	ui.Answer.Visible = false
	ui.Card.Visible = false
	ui.Sub.Visible = false
	ui.Eliminated.Visible = false
	ui.Board.Visible = false
	local winner = data.Winner
	local me = winner and winner.UserId == player.UserId
	if data.Solo then
		local row = data.Ranking[1]
		ui.WinnerTitle.Text = "PRACTICE COMPLETE!"
		ui.WinnerSub.Text = row and string.format("%d correct  •  %d blocks high", row.Correct, row.Height) or ""
		ui.WinnerImage.Image = headshot(player.UserId)
	elseif winner then
		ui.WinnerTitle.Text = me and "YOU WIN!" or (string.upper(winner.Name) .. " WINS!")
		ui.WinnerSub.Text = me and "Last one standing!" or "Better luck next round!"
		ui.WinnerImage.Image = headshot(winner.UserId)
	else
		ui.WinnerTitle.Text = "ROUND OVER"
		ui.WinnerSub.Text = ""
	end
	ui.WinnerGems.Text = ""
	ui.Winner.Visible = true
	Theme.pop(ui.WinnerCard, 0.5)
	if me or data.Solo then
		confetti(ui.Winner)
	end
	sfx(me and "Victory" or "Go")
	task.delay(1.5, function()
		local gems = player:GetAttribute("Gems")
		if type(gems) == "number" and type(gemsAtStart) == "number" and gems > gemsAtStart and inRound() then
			ui.WinnerGems.Text = "+" .. (gems - gemsAtStart) .. " GEMS"
			Theme.pop(ui.WinnerGems, 0.5)
			sfx("Gem")
		end
	end)
end

function HUD.showResults(data)
	for _, child in ipairs(ui.ResultsList:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, row in ipairs(data.Ranking) do
		if i > 8 then
			break
		end
		local color = i == 1 and C.Gold or i == 2 and C.Silver or i == 3 and C.Bronze or Color3.fromRGB(46, 90, 190)
		local frame = templates.ResultRow:Clone()
		frame.Name = "Row"
		frame.BackgroundColor3 = color
		frame.LayoutOrder = i
		frame.Place.Text = "#" .. i
		frame.PlayerName.Text = row.Name .. (row.Survived and "  ★" or "")
		frame.Stats.Text = string.format("%d blocks  •  %d correct  •  %s", row.Height, row.Correct, row.Average and Theme.formatTime(row.Average) or "-")
		frame.Visible = true
		frame.Parent = ui.ResultsList
	end
	ui.Results.Visible = true
	Theme.pop(ui.Results, 0.7)
end

local function onVoteState(data)
	for _, difficulty in ipairs(GameConfig.DifficultyOrder) do
		local chip = ui.VoteChips[difficulty]
		chip.Count.Text = tostring(data.Counts and data.Counts[difficulty] or 0)
		local mine = data.MyVote == difficulty
		chip.Frame.UIStroke.Color = mine and C.White or INK
		chip.Frame.UIStroke.Thickness = mine and 4 or 3
	end
	if data.MyVote and data.MyVote ~= ui.LastVote then
		sfx("Click")
	end
	ui.LastVote = data.MyVote
	local selectedDifficulty = data.MyVote and DifficultyConfig[data.MyVote]
	ui.VoteHint.Text = selectedDifficulty and ("You voted " .. selectedDifficulty.Name .. "!") or "Stand on a platform to vote!"
end

local function setDanceText()
	ui.DanceText.Text = dancing and "Dance: ON" or "Dance: OFF"
	ui.Dance.BackgroundColor3 = dancing and Color3.fromRGB(120,245,20) or Color3.fromRGB(160,70,240)
end

local function toggleDance()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if dancing then
		dancing:Stop(0.2)
		dancing = nil
		setDanceText()
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = "rbxassetid://507771019"
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if ok and track then
		track.Looped = true
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0.2)
		dancing = track
		setDanceText()
		local moveConn
		moveConn = humanoid.Running:Connect(function(speed)
			if speed > 1 and dancing == track then
				track:Stop(0.2)
				dancing = nil
				setDanceText()
				moveConn:Disconnect()
			end
		end)
	end
end

local function action(name)
	local ok, result = pcall(function()
		return RequestAction:InvokeServer(name)
	end)
	if not ok or type(result) ~= "table" then
		toast("Could not reach the server.", Color3.fromRGB(150, 30, 36))
		return nil
	end
	if not result.ok then
		toast(result.reason or "Not available.", Color3.fromRGB(150, 30, 36))
		if result.NeedProduct == "Restores" then
			local module = Controllers:FindFirstChild("StoreWindows")
			if module then
				require(module).buy("Restore")
			end
		elseif result.NeedProduct then
			openShop()
		end
		return nil
	end
	return result
end

local function storeBuy(key)
	local module = Controllers:FindFirstChild("StoreWindows")
	if not module then
		return
	end
	require(module).buy(key, function(result)
		if result.used or result.test then
			sfx("Purchase")
		end
	end)
end

local KEYS = {
	"Status", "Card", "CardScale", "Tag", "Definition", "TimerFill", "Counter", "Sub", "SubText",
	"Answer", "Box", "Check", "Feedback", "Powers", "Hint", "Troll", "Boost", "Nuke", "Restore",
	"Ink", "Push", "Swap", "Watch", "WatchCaption", "Dance", "DanceText", "Board", "BoardTitle", "BoardList", "Banner",
	"Countdown", "Toasts", "Vote", "VoteHint", "Eliminated", "ElimText", "Results", "ResultsList",
}

local function onHint()
	if not canAnswer() then
		toast("Hints work while a word is open.", NAVY)
		return
	end
	local result = action("Hint")
	if result and word and result.Index == word.Index then
		setSub(result.Mask, C.Yellow)
		Theme.pop(ui.Sub, 0.6)
		freeHints = result.FreeLeft or freeHints
		sfx("Click")
		refreshVisibility()
	end
	focusBox()
end

local function onTroll()
	local module = Controllers:FindFirstChild("StoreWindows")
	if module then
		require(module).toggle("Troll")
	end
end

local function onRestore()
	if action("Restore") then
		ui.Eliminated.Visible = false
		Spectator.stop()
		banner("YOU'RE BACK!", "Good", 1.5)
		sfx("Purchase")
	end
end

local function onWatch()
	if Spectator.isActive() then
		Spectator.stop()
	else
		ui.Eliminated.Visible = false
		Spectator.start()
	end
	refreshVisibility()
end

local function bind()
	local playerGui = player:WaitForChild("PlayerGui")
	gui = playerGui:WaitForChild("GameHUD")
	local celebration = playerGui:WaitForChild("TypeOrDieCelebration")
	templates = gui:WaitForChild("Templates")
	for _, key in ipairs(KEYS) do
		ui[key] = gui:FindFirstChild(key, true)
	end
	ui.Icon = ui.Card:FindFirstChild("CategoryIcon", true)
	ui.Winner = celebration:WaitForChild("Winner")
	ui.WinnerCard = ui.Winner:WaitForChild("WinnerCard")
	ui.WinnerImage = ui.WinnerCard:FindFirstChild("WinnerImage", true)
	ui.WinnerTitle = ui.WinnerCard:FindFirstChild("WinnerTitle")
	ui.WinnerSub = ui.WinnerCard:FindFirstChild("WinnerSub")
	ui.WinnerGems = ui.WinnerCard:FindFirstChild("WinnerGems")
	ui.VoteChips = {}
	for _, difficulty in ipairs(GameConfig.DifficultyOrder) do
		local chip = ui.Vote:FindFirstChild("Vote" .. difficulty)
		ui.VoteChips[difficulty] = { Frame = chip, Count = chip:FindFirstChild("Count") }
	end

	local scales = {}
	for _, root in ipairs({ gui, celebration }) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("UIScale") and d.Name == "Fit" then
				table.insert(scales, d)
			end
		end
	end
	local powersLayout = ui.Powers:FindFirstChildOfClass("UIGridLayout")
	local replay = ui.Answer:FindFirstChild("Replay", true)
	local watchButton = ui.Eliminated:FindFirstChild("WatchButton")
	local okButton = ui.Eliminated:FindFirstChild("OkButton")

	for _, button in ipairs({ ui.Hint, ui.Troll, ui.Boost, ui.Nuke, ui.Restore, ui.Ink, ui.Push, ui.Swap, ui.Watch, ui.Dance, ui.Check, replay, watchButton, okButton }) do
		pressable(button)
	end
	ui.Hint.Activated:Connect(onHint)
	ui.Troll.Activated:Connect(onTroll)
	ui.Boost.Activated:Connect(function()
		storeBuy("Blocks10")
	end)
	ui.Nuke.Activated:Connect(function()
		storeBuy("Nuke")
	end)
	ui.Restore.Activated:Connect(onRestore)
	ui.Ink.Activated:Connect(function() action("Ink") end)
	ui.Push.Activated:Connect(function() action("Push") end)
	ui.Swap.Activated:Connect(function() action("Swap") end)
	ui.Watch.Activated:Connect(onWatch)
	ui.Dance.Activated:Connect(toggleDance)
	ui.Check.Activated:Connect(submit)
	replay.Activated:Connect(function()
		if VoiceController.replay() then
			sfx("Click")
		end
		focusBox()
	end)
	watchButton.Activated:Connect(function()
		ui.Eliminated.Visible = false
		Spectator.start()
		refreshVisibility()
	end)
	okButton.Activated:Connect(function()
		ui.Eliminated.Visible = false
	end)

	fit = function()
		local area = gui.AbsoluteSize
		if area.X < 1 or area.Y < 1 then
			area = workspace.CurrentCamera.ViewportSize
		end
		local d = Layout.Compute(area)
		ui.Layout = d
		ui.Compact = d.Compact
		local baseScale = d.Compact and 0.76 or math.clamp(area.Y / 650, 0.85, 1.15)
		for _, scale in ipairs(scales) do
			scale:SetAttribute("Base", baseScale)
			scale.Scale = baseScale
		end
		ui.Scale = baseScale
		local function place(obj, rect)
			obj.AnchorPoint = Vector2.zero
			obj.Position = UDim2.fromOffset(rect.X, rect.Y)
		end
		place(ui.Card, d.Card)
		ui.CardScale.Scale = d.Card.Width / 728
		ui.CardScale:SetAttribute("Base", d.Card.Width / 728)
		ui.Status.AnchorPoint = Vector2.new(0.5, 0)
		ui.Status.Position = UDim2.new(0.5, 0, 0, 12)
		ui.Status.Size = UDim2.fromOffset(math.min(650, area.X * 0.52) / baseScale, 38)
		local answerScale = d.Answer.Height / 70
		local answerFit = ui.Answer:FindFirstChild("Fit")
		answerFit.Scale = answerScale
		answerFit:SetAttribute("Base", answerScale)
		ui.Answer.Size = UDim2.fromOffset(d.Answer.Width / answerScale, 70)
		place(ui.Answer, d.Answer)
		if UserInputService.OnScreenKeyboardVisible then
			local top = UserInputService.OnScreenKeyboardPosition.Y - GuiService:GetGuiInset().Y
			local cardBottom = d.Card.Y + 112 * ui.CardScale.Scale
			local keyboardHeight = math.clamp(top - cardBottom - 16, 36, d.Answer.Height)
			local kscale = keyboardHeight / 70
			answerFit.Scale = kscale
			answerFit:SetAttribute("Base", kscale)
			ui.Answer.Size = UDim2.fromOffset(d.Answer.Width / kscale, 70)
			ui.Answer.Position = UDim2.fromOffset(d.Answer.X, math.max(0, top - keyboardHeight - 8))
			ui.Counter.Visible = false
			ui.Sub.Visible = false
		else
			ui.Counter.Visible = true
		end
		local powersFit = ui.Powers:FindFirstChild("Fit")
		powersFit.Scale = 1
		powersFit:SetAttribute("Base", 1)
		ui.Powers.Size = UDim2.fromOffset(d.Powers.Width, d.Powers.Height)
		place(ui.Powers, d.Powers)
		powersLayout.CellSize = UDim2.fromOffset(d.Powers.Cell, d.Powers.Cell)
		powersLayout.CellPadding = UDim2.fromOffset(d.Powers.Gap, d.Powers.Gap)
		powersLayout.FillDirectionMaxCells = d.Powers.Columns
		for _, button in ipairs({ ui.Hint, ui.Troll, ui.Boost, ui.Nuke, ui.Restore, ui.Ink, ui.Push, ui.Swap, ui.Watch }) do
			local badge = button:FindFirstChild("Badge")
			if badge then
				badge.Size = UDim2.fromOffset(d.Compact and 16 or 22, d.Compact and 16 or 22)
			end
		end
		ui.Dance.AnchorPoint = Vector2.zero
		ui.Dance.Position = UDim2.fromOffset(d.Dance.X, d.Dance.Y)
		ui.Dance.Size = UDim2.fromOffset(d.Dance.Width, d.Dance.Height)
		ui.Board.AnchorPoint = Vector2.zero
		ui.Board.Position = UDim2.fromOffset(d.Menu.X + d.Menu.Width + 18, d.Card.Y + d.Card.Height + 55)
		ui.Board.Visible = ui.Board.Visible and not d.Compact
		ui.Toasts.AnchorPoint = Vector2.new(0.5, 0)
		ui.Toasts.Position = UDim2.new(0.5, 0, 0, d.Card.Y + d.Card.Height + 55)
		ui.Vote.AnchorPoint = Vector2.new(0.5, 1)
		ui.Vote.Position = UDim2.new(0.5, 0, 1, -14)
	end
	fit()
end

function HUD.placeDance()
    if not gui or not ui.Dance then return end
    local d=Layout.Compute(gui.AbsoluteSize)
    ui.Dance.AnchorPoint=Vector2.zero
    ui.Dance.Position=UDim2.fromOffset(d.Dance.X,d.Dance.Y)
end

function HUD.Init()
	SubmitAnswer = Remotes.event("SubmitAnswer")
	RequestAction = Remotes.fn("RequestAction")
	bind()
	local lastViewport
	RunService.Heartbeat:Connect(function()
		local camera = workspace.CurrentCamera
		local v = gui.AbsoluteSize
		if v and v ~= lastViewport then
			lastViewport = v
			fit()
		end
	end)
	task.spawn(function()
		while gui.Parent do
			HUD.placeDance()
			task.wait(0.5)
		end
	end)
	UserInputService:GetPropertyChangedSignal("OnScreenKeyboardVisible"):Connect(fit)
 local meta=player.PlayerGui:FindFirstChild("MetaHUD") if meta then meta:GetAttributeChangedSignal("ModalOpen"):Connect(function() if meta:GetAttribute("ModalOpen") then ui.Box:ReleaseFocus(false) end end) end
 ui.Box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			submit()
		end
	end)
	ui.Box:GetPropertyChangedSignal("Text"):Connect(updateSubmit)
	Remotes.event("RoundState").OnClientEvent:Connect(onRoundState)
	Remotes.event("WordStart").OnClientEvent:Connect(onWordStart)
	Remotes.event("WordEnd").OnClientEvent:Connect(onWordEnd)
	Remotes.event("AnswerFeedback").OnClientEvent:Connect(onFeedback)
	Remotes.event("LiveAnswer").OnClientEvent:Connect(onLiveAnswer)
	Remotes.event("VoteState").OnClientEvent:Connect(onVoteState)
	Remotes.event("Announce").OnClientEvent:Connect(onAnnounce)
	Remotes.event("Eliminated").OnClientEvent:Connect(onEliminated)
	Remotes.event("HardcoreState").OnClientEvent:Connect(function(data)
		if type(data) == "table" then
			player:SetAttribute("HardcoreHP", data.HP)
			player:SetAttribute("HardcoreMaxHP", data.MaxHP)
			ui.Counter.Text = counterText()
		end
	end)
	local sabotageEvent = Remotes.event("SabotageEffect")
	local longWordEvent = Remotes.event("LongWordFx")
	local duelEvent = Remotes.event("DuelState")
	local inkOverlay = Instance.new("Frame")
	inkOverlay.Name = "InkScreenEffect"
	inkOverlay.Size = UDim2.fromScale(1, 1)
	inkOverlay.Position = UDim2.fromScale(0, 0)
	inkOverlay.BackgroundColor3 = Color3.fromRGB(30, 70, 10)
	inkOverlay.BackgroundTransparency = 0.45
	inkOverlay.BorderSizePixel = 0
	inkOverlay.Visible = false
	inkOverlay.Active = false
	inkOverlay.ZIndex = 100
	inkOverlay.Parent = gui
	local inkToken = 0
	sabotageEvent.OnClientEvent:Connect(function(data)
		if type(data) ~= "table" or data.Kind ~= "Ink" then return end
		inkToken += 1
		local token = inkToken
		inkOverlay.Visible = true
		banner("INKED BY " .. string.upper(tostring(data.From or "A PLAYER")) .. "!", "Danger", data.Duration or GameConfig.InkDuration)
		task.delay(data.Duration or GameConfig.InkDuration, function()
			if token == inkToken then inkOverlay.Visible = false end
		end)
	end)
	longWordEvent.OnClientEvent:Connect(function(data)
		banner("LIGHTNING WORD! " .. string.upper(tostring(data.Name or "A PLAYER")) .. " typed " .. string.upper(tostring(data.Word or "")) .. "!", "Win", 2)
		local fx = Controllers:FindFirstChild("ArenaFxController")
		if fx then pcall(function() require(fx).shake(0.4, 0.6) end) end
		sfx("Warning")
	end)
	duelEvent.OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then return end
		summitDuel = data.Active == true
		updatePowers()
		if data.Active and data.Participants then
			banner("SUMMIT DUEL! First to " .. tostring(data.Needed or 3) .. " correct answers!", "Danger", 3)
		elseif data.Active and data.UserId and data.Score then
			banner("SUMMIT DUEL: " .. tostring(data.Name) .. " " .. tostring(data.Score) .. "/" .. tostring(data.Needed), "Mode", 1.4)
		elseif not data.Active and data.Winner then
			banner(string.upper(data.Winner.Name) .. " WINS THE SUMMIT DUEL!", "Win", 3)
		end
	end)
	Remotes.event("RoundOver").OnClientEvent:Connect(onRoundOver)
	Remotes.event("PlayerRestored").OnClientEvent:Connect(function(data)
		if data.UserId ~= player.UserId then
			toast("❤ " .. data.Name .. " is back in the game!", Color3.fromRGB(30, 120, 50))
		elseif ui.Eliminated.Visible or Spectator.isActive() then
			ui.Eliminated.Visible = false
			Spectator.stop()
			banner("YOU'RE BACK!", "Good", 1.5)
		end
	end)
	VoiceController.StatusChanged:Connect(onVoiceStatus)
	Spectator.Changed:Connect(refreshVisibility)
	player:GetAttributeChangedSignal("InRound"):Connect(function()
		fit()
	end)
	for _, attribute in ipairs({ "InRound", "RoundAlive", "Hints", "Restores", "ExtraBlocks", "Blocks10Tokens", "NukeTokens", "HardcoreHP", "HardcoreMaxHP" }) do
		player:GetAttributeChangedSignal(attribute):Connect(refreshVisibility)
	end
end

function HUD.Start()
	task.spawn(function()
		local ok, snapshot = pcall(function()
			return Remotes.fn("GetRoundSnapshot"):InvokeServer()
		end)
		if ok and type(snapshot) == "table" then
			onRoundState(snapshot)
		end
	end)
	RunService.RenderStepped:Connect(function()
		ui.Status.Text = statusText()
		if word and ui.Card.Visible then
			local t = now()
			if round.State == "WordAnnouncement" or round.State == "AcceptingAnswers" then
				local total = math.max(0.1, word.CloseAt - word.OpenAt)
				local fraction = t < word.OpenAt and 1 or math.clamp((word.CloseAt - t) / total, 0, 1)
				ui.TimerFill.Size = UDim2.fromScale(fraction, 1)
				ui.TimerFill.BackgroundColor3 = fraction > 0.25 and Color3.fromRGB(255, 206, 30) or C.Red
			else
				ui.TimerFill.Size = UDim2.fromScale(0, 1)
			end
		end
		if round.State == "Countdown" then
			local remaining = math.ceil((round.EndsAt or 0) - now())
			local display = remaining > 0 and tostring(remaining) or "GO!"
			if display ~= lastCountdown and remaining <= GameConfig.CountdownTime then
				lastCountdown = display
				ui.Countdown.Text = display
				ui.Countdown.Visible = true
				Theme.pop(ui.Countdown, 1.8)
				sfx(remaining > 0 and "Countdown" or "Go")
				if display == "GO!" then
					task.delay(0.8, function()
						if ui.Countdown.Text == "GO!" then
							ui.Countdown.Visible = false
						end
					end)
				end
			end
		elseif ui.Countdown.Visible and lastCountdown ~= "GO!" then
			lastCountdown = "GO!"
			ui.Countdown.Text = "GO!"
			Theme.pop(ui.Countdown, 1.8)
			sfx("Go")
			task.delay(0.8, function()
				if ui.Countdown.Text == "GO!" then
					ui.Countdown.Visible = false
				end
			end)
		end
	end)
end

return HUD