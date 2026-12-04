local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local WordIcons = require(ReplicatedStorage.Shared.WordIcons)

local StoreWindows = {}

local player = Players.LocalPlayer
local C = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local BLUE = C(46, 120, 28) -- toxic theme
local GREEN = C(90, 220, 40)
local GRAY = C(130, 130, 145)
local ROBUX = utf8.char(0xE002)

local BOARDS = {
	{ Id = "WeeklyWins", Title = "Weekly Survivors", Icon = "☠", Weekly = true },
	{ Id = "WeeklyAnswers", Title = "Weekly Typing Toxins", Icon = "☣", Weekly = true },
	{ Id = "AllTimeWins", Title = "Hall of Hardcore", Icon = "☢" },
}

local MEDALS = { C(255, 205, 40), C(205, 215, 230), C(225, 140, 80) }

local PAGES = {
	Troll = { Page = "TrollPage", Size = Vector2.new(820, 500), Title = "Troll: Pick Next Word", Color = WHITE, Studs = C(175, 175, 175) },
	Shop = { Page = "ShopPage", Size = Vector2.new(820, 690), Title = "Toxic Shop", Color = WHITE, Studs = C(175, 175, 175) },
	Rankings = { Page = "RankingsPage", Size = Vector2.new(620, 600), Title = "", Color = BLUE, Studs = WHITE, Center = true },
}

local gui, dimmer, window, scale, studs, title, body, message, leftArrow, rightArrow, pill, notice, templates
local pages = {}
local storeAction, rankingAction
local current
local version = 0
local rankIndex = 1
local rankScope = "World"
local noticeId = 0
local sizeX, sizeY = 820, 520
local trollOffers = {}
local catalogItems = {}

local function short(n)
	n = tonumber(n) or 0
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(math.floor(n))
end

local function notify(text, color)
	if not notice then
		return
	end
	noticeId += 1
	local id = noticeId
	notice.Caption.Text = tostring(text)
	notice.BackgroundColor3 = color or BLUE
	notice.Visible = true
	task.delay(3, function()
		if noticeId == id then
			notice.Visible = false
		end
	end)
end

local function setModal(open)
	local meta = player.PlayerGui:FindFirstChild("MetaHUD")
	if meta then
		meta:SetAttribute("ModalOpen", open)
	end
	if open then
		local focus = UserInputService:GetFocusedTextBox()
		if focus then
			focus:ReleaseFocus(false)
		end
	end
end

local function fit()
	if not gui then
		return
	end
	local area = gui.AbsoluteSize
	local s = math.min(1.1, (area.X - 90) / (sizeX + 20), (area.Y - 30) / (sizeY + 70))
	scale.Scale = math.max(0.3, s)
	window.Size = UDim2.fromOffset(sizeX, sizeY)
	notice.Size = UDim2.fromOffset(math.min(460, area.X - 32), 50)
end

local function hover(button, onClick)
	local s = button:FindFirstChildOfClass("UIScale")
	if s then
		button.MouseEnter:Connect(function()
			TweenService:Create(s, TweenInfo.new(0.1), { Scale = 1.04 }):Play()
		end)
		button.MouseLeave:Connect(function()
			TweenService:Create(s, TweenInfo.new(0.1), { Scale = 1 }):Play()
		end)
	end
	if onClick then
		button.Activated:Connect(onClick)
	end
end

local function showMessage(text)
	message.Text = text or ""
	message.Visible = text ~= nil
end

local function setButton(button, text, color)
	button.Caption.Text = text
	if color then
		button.BackgroundColor3 = color
	end
end

local function buy(key, onDone)
	local ok, r = pcall(function()
		return storeAction:InvokeServer("Buy", key)
	end)
	if not ok or type(r) ~= "table" then
		notify("Please try again in a moment.", C(220, 50, 60))
		return false
	end
	if not r.ok then
		notify(r.reason or "Not available.", C(220, 50, 60))
		return false
	end
	if r.test then
		notify("Studio test purchase granted.", C(60, 170, 60))
	end
	if onDone then
		onDone(r)
	end
	return true
end

StoreWindows.buy = buy

local function trollPage(refresh)
	local page = pages.Troll
	local v = version
	showMessage("Finding words...")
	local ok, r = pcall(function()
		return storeAction:InvokeServer("TrollOffers", refresh == true)
	end)
	if v ~= version then
		return
	end
	if not ok or type(r) ~= "table" or not r.ok then
		showMessage("Words are unavailable right now.")
		return
	end
	showMessage(nil)
	trollOffers = {}
	for _, card in ipairs(page.Grid:GetChildren()) do
		if card:IsA("GuiObject") then
			card.Visible = false
		end
	end
	for _, o in ipairs(r.Offers or {}) do
		local card = page.Grid:FindFirstChild(o.Tier)
		if card then
			trollOffers[o.Tier] = o
			card.Word.Text = o.Word
			WordIcons.Apply(card.Icon, o.Category)
			setButton(card.Buy, ROBUX .. " " .. tostring(o.Price or "?"))
			card.Visible = true
		end
	end
	page.Visible = true
	if (r.Queued or 0) > 0 then
		notify(r.Queued .. " word(s) already picked for the next rounds.", C(150, 70, 230))
	end
end

local function shopPage()
	local page = pages.Shop
	local v = version
	showMessage("Loading...")
	local ok, r = pcall(function()
		return storeAction:InvokeServer("Catalog")
	end)
	if v ~= version then
		return
	end
	if not ok or type(r) ~= "table" or not r.ok then
		showMessage("The shop is unavailable right now.")
		return
	end
	showMessage(nil)
	catalogItems = {}
	for _, item in ipairs(r.Items or {}) do
		catalogItems[item.Key] = item
	end
	for _, frame in ipairs({ page.Gems, page.Hints, page.Passes }) do
		for _, card in ipairs(frame:GetChildren()) do
			if card:IsA("GuiObject") then
				local item = catalogItems[card.Name]
				if card.Name == "GemHints" then
					card.Visible = true
				elseif item then
					card.Visible = true
					if item.Kind == "Pass" then
						card.BackgroundColor3 = item.Owned and C(120, 200, 90) or C(255, 150, 40)
						setButton(card.Buy, item.Owned and "Owned" or (ROBUX .. " " .. tostring(item.Price or "?")), item.Owned and GRAY or GREEN)
					else
						setButton(card.Buy, ROBUX .. " " .. tostring(item.Price or "?"))
					end
				else
					card.Visible = false
				end
			end
		end
	end
	page.Visible = true
end

local function fillRow(row, data, mine, icon)
	local rank = data.Rank
	row.BackgroundColor3 = mine and C(255, 214, 40) or C(110, 195, 255)
	row.Badge.BackgroundColor3 = (not mine and rank and MEDALS[rank]) or C(30, 90, 190)
	row.Badge.Rank.Text = rank and tostring(rank) or "100+"
	row.Avatar.Image = data.UserId and data.UserId > 0 and string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", data.UserId) or ""
	row.PlayerName.Text = data.Name or "Player"
	row.Score.Text = icon .. " " .. short(data.Score)
end

local function rankingsPage()
	local page = pages.Rankings
	local board = BOARDS[rankIndex]
	title.Text = board.Icon .. " " .. board.Title .. " " .. board.Icon
	leftArrow.Visible = true
	rightArrow.Visible = true
	for _, scope in ipairs({ "World", "Country" }) do
		page.Tabs[scope].BackgroundColor3 = rankScope == scope and C(255, 214, 40) or C(25, 85, 180)
	end
	for _, child in ipairs(page.List:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	page.MyRow.Visible = false
	page.Live.Visible = false
	page.Visible = true
	local v = version
	showMessage("Loading rankings...")
	local ok, r = pcall(function()
		return rankingAction:InvokeServer(board.Id, rankScope)
	end)
	if v ~= version then
		return
	end
	if not ok or type(r) ~= "table" or not r.ok then
		showMessage("Rankings are unavailable right now.")
		return
	end
	showMessage(nil)
	if rankScope == "Country" and not r.Country then
		showMessage("Your country is not available.")
	elseif #(r.Rows or {}) == 0 then
		showMessage("No one here yet - win a round to be first!")
	end
	for i, data in ipairs(r.Rows or {}) do
		local row = templates.RankRow:Clone()
		fillRow(row, data, data.UserId == player.UserId, board.Icon)
		row.Name = "Row"
		row.LayoutOrder = i
		row.Visible = true
		row.Parent = page.List
	end
	fillRow(page.MyRow, r.Me or {}, true, board.Icon)
	page.MyRow.Visible = true
	page.Live.Visible = r.Live == true
	if board.Weekly then
		local left = r.WeekLeft or 0
		pill.Caption.Text = string.format("Week ends in: %dd %dh", math.floor(left / 86400), math.floor(left % 86400 / 3600))
		pill.Visible = true
	end
end

PAGES.Troll.Build = trollPage
PAGES.Shop.Build = shopPage
PAGES.Rankings.Build = rankingsPage

function StoreWindows.isOpen(name)
	return current ~= nil and (name == nil or current == name)
end

function StoreWindows.close(quiet)
	if not gui then
		return
	end
	local was = current
	current = nil
	version += 1
	window.Visible = false
	dimmer.Visible = false
	pill.Visible = false
	if was and not quiet then
		setModal(false)
	end
end

function StoreWindows.open(name, arg)
	local def = PAGES[name]
	if not def or not gui then
		return
	end
	local meta = script.Parent:FindFirstChild("MetaController")
	if meta then
		pcall(function()
			require(meta):Close()
		end)
	end
	local opening = current ~= name
	current = name
	version += 1
	sizeX, sizeY = def.Size.X, def.Size.Y
	fit()
	for _, page in pairs(pages) do
		page.Visible = false
	end
	showMessage(nil)
	pill.Visible = false
	leftArrow.Visible = false
	rightArrow.Visible = false
	window.BackgroundColor3 = def.Color
	studs.ImageColor3 = def.Studs
	title.Text = def.Title
	title.TextXAlignment = def.Center and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
	title.Position = def.Center and UDim2.new(0, 70, 0, -38) or UDim2.fromOffset(24, -38)
	title.Size = UDim2.new(1, -140, 0, 64)
	window.Visible = true
	dimmer.Visible = true
	setModal(true)
	if opening then
		local base = scale.Scale
		scale.Scale = base * 0.92
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = base }):Play()
	end
	task.spawn(def.Build, arg)
end

function StoreWindows.toggle(name)
	if current == name then
		StoreWindows.close()
	else
		StoreWindows.open(name)
	end
end

function StoreWindows.Init()
	storeAction = Remotes.fn("StoreAction")
	rankingAction = Remotes.fn("RankingAction")
	gui = player:WaitForChild("PlayerGui"):WaitForChild("StoreWindows")
	dimmer = gui:WaitForChild("Backdrop")
	window = gui:WaitForChild("Window")
	scale = window:WaitForChild("UIScale")
	studs = window:WaitForChild("Studs")
	title = window:WaitForChild("Title")
	body = window:WaitForChild("Body")
	message = body:WaitForChild("Message")
	leftArrow = window:WaitForChild("Prev")
	rightArrow = window:WaitForChild("Next")
	pill = window:WaitForChild("WeekEnds")
	notice = gui:WaitForChild("Toast")
	templates = gui:WaitForChild("Templates")
	for key, def in pairs(PAGES) do
		pages[key] = body:WaitForChild(def.Page)
	end

	dimmer.Activated:Connect(function()
		StoreWindows.close()
	end)
	hover(window:WaitForChild("Close"), function()
		StoreWindows.close()
	end)
	hover(leftArrow, function()
		rankIndex = (rankIndex - 2) % #BOARDS + 1
		StoreWindows.open("Rankings")
	end)
	hover(rightArrow, function()
		rankIndex = rankIndex % #BOARDS + 1
		StoreWindows.open("Rankings")
	end)
	for _, scope in ipairs({ "World", "Country" }) do
		hover(pages.Rankings.Tabs[scope], function()
			if rankScope ~= scope then
				rankScope = scope
				StoreWindows.open("Rankings")
			end
		end)
	end

	hover(pages.Troll.NewWords, function()
		StoreWindows.open("Troll", true)
	end)
	for _, card in ipairs(pages.Troll.Grid:GetChildren()) do
		if card:IsA("GuiObject") then
			local tier = card.Name
			hover(card.Buy, function()
				local offer = trollOffers[tier]
				if offer then
					buy(offer.Key, function(result)
						if not result.prompted then
							StoreWindows.close()
						end
					end)
				end
			end)
		end
	end

	for _, frame in ipairs({ pages.Shop.Gems, pages.Shop.Hints, pages.Shop.Passes }) do
		for _, card in ipairs(frame:GetChildren()) do
			if card:IsA("GuiObject") and card:FindFirstChild("Buy") then
				local key = card.Name
				hover(card.Buy, function()
					if key == "GemHints" then
						local ok, r = pcall(function()
							return ReplicatedStorage.Remotes.MetaRequest:InvokeServer("BuyHints", {})
						end)
						if ok and type(r) == "table" then
							notify(r.Message or "Done", r.Ok and C(60, 170, 60) or C(220, 50, 60))
						end
						return
					end
					local item = catalogItems[key]
					if item and item.Kind == "Pass" then
						if not item.Owned then
							buy(key, function(result)
								if result.test then
									StoreWindows.open("Shop")
								end
							end)
						end
					else
						buy(key)
					end
				end)
			end
		end
	end

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and current and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
			StoreWindows.close()
		end
	end)
	Remotes.event("StoreNotice").OnClientEvent:Connect(function(data)
		notify(type(data) == "table" and data.Text or tostring(data), C(150, 70, 230))
	end)
	player:GetAttributeChangedSignal("InRound"):Connect(function()
		if current == "Troll" and player:GetAttribute("InRound") ~= true then
			StoreWindows.close()
		end
	end)
end

return StoreWindows
