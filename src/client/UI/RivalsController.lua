--!nonstrict
--[[
	RivalsController — the screens of EVERY MAN FOR THEMSELVES while it is played.

	Four things, and never two of them on one place:

	  THE CARD   under the clock, one at a time, whichever matters most (`wanted`): what the
	             round is and when it starts, in the clock's own place through the calm;
	             BACK TO THE LIGHT for as long as it hurts; what the light has just done; and
	             that nobody can hurt you yet, right after you are back.
	  THE LIST   who is still in and with how many lives, over your own health panel, where a
	             team's panels are in the other modes. A computer's and a tablet's: a phone has
	             no room for eight names, and there the count under the clock says it.
	  THE DARK   outside the light the edges close in and the colour goes, so that it is felt
	             before it is read.
	  THE OUT CARD  your place, whom and what you beat, and the two things left to do.

	Everything is read from the attributes the server writes; nothing here is told anything
	by a remote but the name of a stage. The questions two screens ask are UI/RivalsKit's.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local EveryManConfig = require(Shared.Config.EveryManConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Covering)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local RivalsKit = require(script.Parent.RivalsKit)
local RivalsPoster = require(script.Parent.RivalsPoster)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TeamPanel = require(script.Parent.TeamPanel)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local GA = Attributes.Game
local PA = Attributes.Player
local STATE = Enums.SurvivorState

local TICK = 0.1

-- ── the card's faces ────────────────────────────────────────────────────────

-- The seconds before the fight stand here, on the left of the calm's card.
local COUNT_WIDTH = 92
local CARD_MARGIN = 16
local LINE_CARD = 60 -- a title and a line
local WORD_CARD = 42 -- a title alone
local STAGE_HOLD = 3.6
local FIGHT_HOLD = 1
local CARD_IN = 0.18

type Face = {
	id: string,
	title: string,
	line: string,
	tone: Color3,
	edge: Color3,
	size: number,
}

local function face(
	id: string,
	title: string,
	line: string,
	tone: Color3?,
	edge: Color3?,
	size: number?
): Face
	return table.freeze({
		id = id,
		title = title,
		line = line,
		tone = tone or COLOR.TextPrimary,
		edge = edge or COLOR.Border,
		size = size or 25,
	})
end

local CALM = face("calm", "LAST ONE STANDING WINS", "", nil, COLOR.Accent, 27)
local FIGHT = face("fight", "FIGHT", "", COLOR.AccentBright, COLOR.Accent, 34)
local OUTSIDE = face("outside", "BACK TO THE LIGHT", "THE DARK HURTS YOU", COLOR.Danger, COLOR.Danger)
local SAFE_LINE = string.format("SAFE FOR %d SECONDS, OR UNTIL YOU ATTACK", EveryManConfig.Back.Safe)
local SAFE = face("safe", "YOU ARE BACK", SAFE_LINE)
-- Let in during the first minute: they were never away.
local SAFE_FIRST = face("first", "YOU ARE IN", SAFE_LINE)
local CLOSING = face("closing", "THE LIGHT IS CLOSING", "FOLLOW THE ARROW", COLOR.AccentBright, COLOR.Accent)
local LAST = face("last", "NO MORE LIVES", "IF YOU FALL NOW, YOU ARE OUT", COLOR.Danger, COLOR.Danger)

-- ── the list, the dark, the out card ────────────────────────────────────────

--[[ Seven of these and your own panel are no taller than the four panels of a full team, over
     which the ability cards stand (TouchLayout.abilityFoot). ]]
local ROW_HEIGHT = 17
local LIST_PAD = 5
local MOST_ROWS = 7

-- How much of the screen each edge takes, how dark it is at the rim, and how long it takes to come.
local DARK_EDGE = 0.3
local DARK_RIM = 0.12
local DARK_FADE = 0.3
local DARK_BRIGHTNESS = -0.12
local DARK_SATURATION = -0.4
local DARK_BEAT = 1.1 -- seconds a pulse of it takes

-- The body falls first (OverlayController's death card has these seconds), and then it says so.
local OUT_AFTER = 3
local OUT_WIDTH = 440
local OUT_HEIGHT = 246
local BUTTON_HEIGHT = 48

local RivalsController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local gui: ScreenGui
local card: Frame
local cardEdge: UIStroke
local cardTitle: TextLabel
local cardLine: TextLabel
local count: Frame
local countNumber: TextLabel
local countPunch: any
local facts: Frame
local factDots: any
local factWords: TextLabel

local list: Frame
type Row = { frame: Frame, name: TextLabel, dots: RivalsKit.Dots, place: TextLabel }
local rows: { Row } = {}

local darkGui: ScreenGui
local darkEdges: { Frame } = {}
local darkGrade: ColorCorrectionEffect? = nil

local outGui: ScreenGui
local outCard: Frame
local outPlace: TextLabel
local outOf: TextLabel
local outBeaten: TextLabel
local outZombies: TextLabel
local newMatch: TextButton
local watch: TextButton
local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

local state = {
	nextTickAt = 0,
	mode = false,
	short = false,
	-- The face that is up, when it came, and how far in it is.
	face = nil :: Face?,
	faceAt = 0,
	fade = 1,
	top = -1,
	-- A face with an hour of its own: FIGHT and what a stage has to say.
	news = nil :: Face?,
	newsUntil = 0,
	whole = -1,
	open = false,
	dark = 0,
	-- The most that were in at once: OF 6 on the card of whoever is out.
	most = 0,
	outAt = 0, -- when this player was out, by os.clock; 0 while they are not
	outShown = false,
	outUp = false,
	outAgain = false, -- it was up as a panel opened over it, and comes back when that closes
}

-- ── what is going on ────────────────────────────────────────────────────────

local function game_(name: string, default: any): any
	return Attributes.get(Workspace, name, default)
end

-- A round of this mode, from its first second to its last.
local function running(): boolean
	return Rivals.isOn()
		and (game_(GA.RoundEndsAt, 0) :: number) > 0
		and game_(GA.WavePhase, "Over") ~= "Over"
		and game_(GA.RoundState, "") ~= Enums.RoundState.Victory
end

-- Whether the game is what is on this screen: not the menu, a film or a result.
local function shown(): boolean
	local hud = Registry.find("HudController")
	return hud == nil or typeof(hud.isVisible) ~= "function" or hud:isVisible() == true
end

local function standing(target: Player): boolean
	local now = Attributes.get(target, PA.State, STATE.Spectating)
	return now ~= STATE.Dead and now ~= STATE.Spectating
end

local function outOfIt(target: Player): boolean
	return (tonumber(target:GetAttribute(PA.Place)) or 0) > 0
end

--[[ Whether somebody belongs on the list: with a body, on the way back to one, or out. Not
     whoever is only watching, or in the menu. ]]
local function takesPart(target: Player): boolean
	return outOfIt(target)
		or RivalsKit.isWaiting(target)
		or Attributes.get(target, PA.State, STATE.Spectating) ~= STATE.Spectating
end

local function myRoot(): BasePart?
	local body = player.Character
	local root = body and body:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function outside(): boolean
	local root = if standing(player) and Rivals.isOpen() then myRoot() else nil
	return root ~= nil and Rivals.outside(root.Position, Workspace:GetServerTimeNow())
end

-- ── the card ────────────────────────────────────────────────────────────────

local function wanted(dark: boolean): Face?
	if game_(GA.WavePhase, "") == "Prep" then
		return CALM
	elseif dark then
		return OUTSIDE
	elseif state.news and os.clock() < state.newsUntil then
		return state.news
	elseif Rivals.isOpen() and standing(player) and player:GetAttribute(PA.Safe) == true then
		return if (tonumber(player:GetAttribute(PA.Deaths)) or 0) > 0 then SAFE else SAFE_FIRST
	end
	return nil
end

local function tell(news: Face, seconds: number)
	state.news = news
	state.newsUntil = os.clock() + seconds
end

--[[ Where the card hangs and how big it is. The calm's stands where the clock will be, and
     every other in the strip under it, in this mode's own slot. ]]
local function dress(now: Face)
	local calm = now == CALM
	local tall = if calm then RivalsKit.CardHeight elseif now.line ~= "" then LINE_CARD else WORD_CARD
	local left = if calm then COUNT_WIDTH else CARD_MARGIN
	local titleWide = TouchLayout.textWidth(now.title, now.size, FONT.Heading)
	local lineWide = TouchLayout.textWidth(now.line, TEXT.Body, FONT.Body)
	local wide = if calm
		then RivalsKit.CardWidth
		else math.ceil(math.max(titleWide, lineWide)) + 2 * CARD_MARGIN + 12
	card.Size = UDim2.fromOffset(wide, tall)
	cardEdge.Color = now.edge
	count.Visible = calm
	facts.Visible = calm
	cardTitle.Text = now.title
	cardTitle.TextColor3 = now.tone
	cardTitle.TextSize = now.size
	cardTitle.TextXAlignment = if calm then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	cardTitle.Position = UDim2.fromOffset(left, if calm then 10 elseif now.line ~= "" then 6 else 4)
	cardTitle.Size = UDim2.new(1, -left - CARD_MARGIN, 0, 34)
	cardLine.Text = now.line
	cardLine.Position = UDim2.fromOffset(left, 36)
	cardLine.Size = UDim2.new(1, -left - CARD_MARGIN, 0, TEXT.Body + 2)
	TopStack.set("Rivals", if calm then 0 else tall, if calm then nil else wide)
end

local function placeCard()
	local now = state.face
	if not now then
		return
	end
	local top = if now == CALM then TouchLayout.blockTop(TouchLayout.now()) else TopStack.top("Rivals")
	if top ~= state.top then
		state.top = top
		card.Position = UDim2.new(0.5, 0, 0, top)
	end
end

local function setFace(now: Face?)
	if now == state.face then
		return
	end
	state.face = now
	state.faceAt = os.clock()
	state.top = -1
	card.Visible = now ~= nil
	-- On a phone a boss's card would come down on these same pixels: it waits.
	Stage.occupy("Focus", "RivalsCard", now ~= nil)
	if now then
		dress(now)
		placeCard()
	else
		TopStack.set("Rivals", 0)
	end
end

local function drawCalm()
	local left = math.max(math.ceil((game_(GA.WaveEndsAt, 0) :: number) - Workspace:GetServerTimeNow()), 0)
	if left ~= state.whole then
		state.whole = left
		countNumber.Text = tostring(left)
		if left <= 5 then
			countPunch:kick(1.2, 0.28)
		end
	end
	local lives = RivalsKit.livesOf(player)
	factDots.set(lives, COLOR.Accent)
	local people = game_(GA.RivalsLeft, 0) :: number
	local words = string.format("%d LIVES   \194\183   NO TEAM", RivalsKit.Lives)
	if people > 1 then
		words ..= string.format("   \194\183   %d PLAYERS", people)
	end
	if factWords.Text ~= words then
		factWords.Text = words
	end
end

local function fadeCard(clear: number)
	if clear == state.fade then
		return
	end
	state.fade = clear
	card.BackgroundTransparency = 0.08 + 0.92 * clear
	cardEdge.Transparency = clear
	for _, label in { cardTitle, cardLine } do
		label.TextTransparency = clear
	end
end

-- ── who is still in ─────────────────────────────────────────────────────────

local function hideList()
	list.Visible = false
	TeamPanel.over = 0
end

local function drawList()
	local screen = TouchLayout.now()
	if screen.short or not running() then
		hideList()
		return
	end
	local people: { Player } = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and takesPart(other) then
			table.insert(people, other)
		end
	end
	if #people == 0 then
		hideList()
		return
	end
	--[[ Whoever has most lives first, and by name, so that nobody moves for no reason; the ones
	     who are out below, the last of them to fall first. ]]
	table.sort(people, function(a, b)
		local outA, outB = outOfIt(a), outOfIt(b)
		if outA ~= outB then
			return outB
		elseif outA then
			local placeA, placeB = a:GetAttribute(PA.Place) :: number, b:GetAttribute(PA.Place) :: number
			return if placeA ~= placeB then placeA < placeB else a.UserId < b.UserId
		end
		local livesA, livesB = RivalsKit.livesOf(a), RivalsKit.livesOf(b)
		if livesA ~= livesB then
			return livesA > livesB
		end
		local nameA, nameB = string.upper(a.DisplayName), string.upper(b.DisplayName)
		return if nameA ~= nameB then nameA < nameB else a.UserId < b.UserId
	end)

	local used = math.min(#people, MOST_ROWS)
	for index, row in rows do
		local who = people[index]
		row.frame.Visible = who ~= nil and index <= used
		if not row.frame.Visible then
			continue
		end
		local gone = outOfIt(who)
		row.name.Text = string.upper(who.DisplayName)
		row.name.TextColor3 = if gone then COLOR.TextDim else COLOR.TextPrimary
		row.dots.frame.Visible = not gone
		row.dots.set(RivalsKit.livesOf(who), COLOR.TextPrimary)
		row.place.Visible = gone
		row.place.Text = if gone then RivalsPoster.ordinal(who:GetAttribute(PA.Place) :: number) else ""
	end
	local tall = used * ROW_HEIGHT + LIST_PAD * 2
	list.Size = UDim2.fromOffset(LAYOUT.SurvivorPanelWidth, tall)
	list.Position = UDim2.new(
		0,
		LAYOUT.ScreenMargin,
		1,
		-(TouchLayout.panelFoot(screen) + TouchLayout.panelHeight(screen, true) + LAYOUT.SurvivorPanelGap + 2)
	)
	list.Visible = true
	TeamPanel.over = tall + LAYOUT.SurvivorPanelGap + 2
end

-- ── the dark ────────────────────────────────────────────────────────────────

local function drawDark(dt: number, dark: boolean)
	local want = if dark then 1 else 0
	if state.dark == want and want == 0 then
		return
	end
	local step = dt / DARK_FADE
	state.dark = if want > state.dark then math.min(state.dark + step, 1) else math.max(state.dark - step, 0)
	local on = state.dark > 0
	darkGui.Enabled = on
	local beat = 1
	if not UiMotion.isReduced() then
		beat = 0.86 + 0.14 * math.sin(os.clock() * math.pi * 2 / DARK_BEAT)
	end
	for _, edge in darkEdges do
		edge.BackgroundTransparency = 1 - (1 - DARK_RIM) * state.dark * beat
	end

	local camera = Workspace.CurrentCamera
	if on and camera then
		if not darkGrade then
			local grade = Instance.new("ColorCorrectionEffect")
			grade.Name = "FL_RivalsDark"
			darkGrade = grade
		end
		local grade = darkGrade :: ColorCorrectionEffect
		if grade.Parent ~= camera then
			grade.Parent = camera
		end
		grade.Brightness = DARK_BRIGHTNESS * state.dark
		grade.Saturation = DARK_SATURATION * state.dark
	elseif darkGrade then
		darkGrade:Destroy()
		darkGrade = nil
	end
end

-- ── out ─────────────────────────────────────────────────────────────────────

local function plural(amount: number, one: string, many: string): string
	return string.format("%d %s", amount, if amount == 1 then one else many)
end

local function closeOut()
	if not state.outUp then
		return
	end
	state.outUp = false
	outGui.Enabled = false
	GamepadFocus.release(newMatch)
	FreeCursor.giveBack(restore)
end

local function openOut()
	if state.outUp then
		return
	end
	local place = tonumber(player:GetAttribute(PA.Place)) or 0
	outPlace.Text = RivalsPoster.ordinal(place)
	outOf.Text = string.format("OF %d", math.max(state.most, place))
	outBeaten.Text = plural(tonumber(player:GetAttribute(PA.Beaten)) or 0, "PLAYER BEATEN", "PLAYERS BEATEN")
	outZombies.Text = plural(tonumber(player:GetAttribute(PA.RoundKills)) or 0, "ZOMBIE", "ZOMBIES")
	state.outShown = true
	state.outUp = true
	outGui.Enabled = true
	FreeCursor.take(restore)
	GamepadFocus.capture(newMatch)
end

--[[ Out of the round and to the menu, as PAUSE's own LEAVE MATCH does it, and the search for
     another of these at once. ]]
local function findNewMatch()
	closeOut()
	Remotes.Event.LeaveMatch:FireServer()
	for _, call in
		{
			{ "MainMenuController", "open" },
			{ "QuickMatchController", "begin", GameModeConfig.Modes.EveryMan },
		}
	do
		local controller = Registry.find(call[1])
		if controller and typeof(controller[call[2]]) == "function" then
			local ok, err = pcall(controller[call[2]], controller, call[3])
			if not ok then
				warn(string.format("[RivalsController] %s:%s failed: %s", call[1], call[2], tostring(err)))
			end
		end
	end
end

local function keepOut(live: boolean)
	local out = live and outOfIt(player) and not standing(player)
	if not out then
		state.outAt = 0
		state.outShown = false
		state.outAgain = false
		closeOut()
		return
	end
	if state.outAt == 0 then
		state.outAt = os.clock()
	end
	if not shown() then
		state.outAgain = false
		closeOut()
	elseif Covering.anyOpen() then
		-- Never under PAUSE or SETTINGS: a pad would press its buttons there, unseen.
		state.outAgain = state.outAgain or state.outUp
		closeOut()
	elseif state.outAgain or (not state.outShown and os.clock() - state.outAt >= OUT_AFTER) then
		state.outAgain = false
		openOut()
	end
end

-- ── the loop ────────────────────────────────────────────────────────────────

local function tick()
	local on = Rivals.isOn()
	local live = running()
	if on ~= state.mode then
		state.mode = on
		local hud = Registry.find("HudController")
		if hud and typeof(hud.refreshRoster) == "function" then
			hud:refreshRoster()
		end
	end
	if not live then
		state.most = 0
		state.news = nil
		state.open = false
		state.whole = -1
	else
		state.most = math.max(state.most, game_(GA.RivalsLeft, 0) :: number)
		local open = Rivals.isOpen()
		if open and not state.open and state.face == CALM then
			tell(FIGHT, FIGHT_HOLD)
		end
		state.open = open
	end
	keepOut(live)
	local visible = live and shown() and not state.outUp
	gui.Enabled = visible
	setFace(if visible then wanted(state.isOutside) else nil)
	-- BE THE LAST ONE STANDING, under the clock, steps aside for a card, and for good once you are not.
	TopStack.stepAside("Objective", "Rivals", live and (state.face ~= nil or outOfIt(player)))
	drawList()
end

local function update(dt: number)
	local now = os.clock()
	if now >= state.nextTickAt then
		state.nextTickAt = now + TICK
		state.isOutside = running() and shown() and outside()
		tick()
	end
	drawDark(dt, state.isOutside == true)
	if state.face then
		if state.face == CALM then
			drawCalm()
			countPunch:step(dt)
		end
		placeCard()
		fadeCard(if UiMotion.isReduced() then 0 else 1 - math.clamp((now - state.faceAt) / CARD_IN, 0, 1))
	end
end

--[[ A stage has begun. Only what changes something is told: that the light closes, and that
     lives are over. FIGHT is the calm's own end, and a boss has a card of its own. ]]
local function onWaveChanged(payload: any)
	if not Rivals.isOn() or typeof(payload) ~= "table" then
		return
	end
	for _, stage in EveryManConfig.Stages :: { any } do
		if stage.name == payload.name then
			if stage.closing then
				tell(CLOSING, STAGE_HOLD)
			elseif stage.last then
				tell(LAST, STAGE_HOLD)
			end
		end
	end
end

-- ── building ────────────────────────────────────────────────────────────────

local function newGui(name: string, order: number): ScreenGui
	local made = Instance.new("ScreenGui")
	made.Name = name
	made.ResetOnSpawn = false
	made.IgnoreGuiInset = true
	made.DisplayOrder = order
	made.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	made.Enabled = false
	made.Parent = player:WaitForChild("PlayerGui")
	trove:add(made)
	return made
end

local function centred(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3
): TextLabel
	local label = Widgets.label(parent, name, font, size, color)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

local function buildCard(layer: Frame)
	card = Widgets.frame(layer, "Card", COLOR.Panel, 0.08)
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Visible = false
	cardEdge = Widgets.edge(card, SHAPE.Card, COLOR.Accent)
	cardTitle = Widgets.label(card, "Title", FONT.Heading, 25, COLOR.TextPrimary)
	cardLine = centred(card, "Line", FONT.Body, TEXT.Body, COLOR.TextSecondary)

	count = Widgets.frame(card, "Count", COLOR.Panel, 1)
	count.Size = UDim2.new(0, COUNT_WIDTH, 1, 0)
	local caption = centred(count, "Caption", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	caption.Position = UDim2.fromOffset(0, 9)
	caption.Size = UDim2.new(1, 0, 0, TEXT.Small + 2)
	caption.Text = "FIGHT IN"
	countNumber = centred(count, "Seconds", FONT.Numeric, 44, COLOR.AccentBright)
	countNumber.AnchorPoint = Vector2.new(0.5, 0.5)
	countNumber.Position = UDim2.new(0.5, 0, 0, 47)
	countNumber.Size = UDim2.new(1, 0, 0, 44)
	local swell = Instance.new("UIScale")
	swell.Parent = countNumber
	countPunch = UiMotion.Punch.new(swell)

	facts = Widgets.frame(card, "Facts", COLOR.Panel, 1)
	facts.Position = UDim2.fromOffset(COUNT_WIDTH, 45)
	facts.Size = UDim2.new(1, -COUNT_WIDTH, 0, 20)
	factDots = RivalsKit.dots(facts, "Lives")
	factDots.frame.AnchorPoint = Vector2.new(0, 0.5)
	factDots.frame.Position = UDim2.fromScale(0, 0.5)
	factWords = Widgets.label(facts, "Words", FONT.Body, TEXT.Body, COLOR.TextSecondary)
	factWords.Position = UDim2.fromOffset(RivalsKit.DotsWidth + 9, 0)
	factWords.Size = UDim2.new(1, -RivalsKit.DotsWidth - 9, 1, 0)
end

local function buildList(layer: Frame)
	list = Widgets.frame(layer, "StillIn", COLOR.Panel, 0.12)
	list.AnchorPoint = Vector2.new(0, 1)
	list.Visible = false
	Widgets.edge(list, SHAPE.Row)
	for index = 1, MOST_ROWS do
		local frame = Widgets.frame(list, "Row" .. index, COLOR.Panel, 1)
		frame.Position = UDim2.fromOffset(12, LIST_PAD + (index - 1) * ROW_HEIGHT)
		frame.Size = UDim2.new(1, -24, 0, ROW_HEIGHT)
		local name = Widgets.label(frame, "Name", FONT.Heading, TEXT.Small + 1, COLOR.TextPrimary)
		name.Size = UDim2.new(1, -RivalsKit.DotsWidth - 10, 1, 0)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local dots = RivalsKit.dots(frame, "Lives")
		dots.frame.AnchorPoint = Vector2.new(1, 0.5)
		dots.frame.Position = UDim2.fromScale(1, 0.5)
		local place = Widgets.label(frame, "Place", FONT.Heading, TEXT.Small, COLOR.TextDim)
		place.AnchorPoint = Vector2.new(1, 0)
		place.Position = UDim2.fromScale(1, 0)
		place.Size = UDim2.new(0, RivalsKit.DotsWidth, 1, 0)
		place.TextXAlignment = Enum.TextXAlignment.Right
		rows[index] = { frame = frame, name = name, dots = dots, place = place }
	end
end

--[[ The four edges, each a frame of black that is gone towards the middle. Under the HUD, so
     nothing that is read in there gets any harder to read. ]]
local function buildDark()
	darkGui = newGui("FL_RivalsDark", UITheme.DisplayOrder.Vignette)
	SafeArea.bleed(darkGui)
	local function edge(name: string, anchor: Vector2, across: boolean, rotation: number)
		local side = Widgets.frame(darkGui, name, Color3.new(0, 0, 0), 1)
		side.AnchorPoint = anchor
		side.Position = UDim2.fromScale(anchor.X, anchor.Y)
		side.Size = if across then UDim2.fromScale(1, DARK_EDGE) else UDim2.fromScale(DARK_EDGE, 1)
		local fade = Instance.new("UIGradient")
		fade.Rotation = rotation
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.45, 0.62),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = side
		table.insert(darkEdges, side)
	end
	edge("Left", Vector2.new(0, 0), false, 0)
	edge("Right", Vector2.new(1, 0), false, 180)
	edge("Top", Vector2.new(0, 0), true, 90)
	edge("Bottom", Vector2.new(0, 1), true, 270)
end

local function outButton(name: string, words: string, left: number, wide: number, main: boolean): TextButton
	local button = Widgets.button(outCard, name)
	button.Position = UDim2.new(0, left, 1, -BUTTON_HEIGHT - 18)
	button.Size = UDim2.fromOffset(wide, BUTTON_HEIGHT)
	button.BackgroundColor3 = if main then COLOR.Accent else COLOR.PanelRaised
	button.BackgroundTransparency = if main then 0 else 0.1
	local edge = Widgets.edge(button, SHAPE.Tile, if main then COLOR.Accent else COLOR.Border)
	local label = centred(
		button,
		"Label",
		FONT.Heading,
		TEXT.Large,
		if main then COLOR.Background else COLOR.TextPrimary
	)
	label.Size = UDim2.fromScale(1, 1)
	label.Text = words
	if not main then
		Widgets.outlineHover(trove, button, edge)
	end
	return button
end

local function buildOut()
	outGui = newGui("FL_RivalsOut", UITheme.DisplayOrder.Overlay)
	local layer = ScaleLayer.new(outGui, "Scaled")
	outCard = Widgets.frame(layer, "Out", COLOR.Panel, 0.04)
	outCard.AnchorPoint = Vector2.new(0.5, 0.5)
	outCard.Position = UDim2.fromScale(0.5, 0.5)
	outCard.Size = UDim2.fromOffset(OUT_WIDTH, OUT_HEIGHT)
	outCard.Active = true
	Widgets.edge(outCard, SHAPE.Modal)

	local title = centred(outCard, "Title", FONT.Heading, TEXT.Large, COLOR.TextSecondary)
	title.Position = UDim2.fromOffset(0, 14)
	title.Size = UDim2.new(1, 0, 0, TEXT.Large + 4)
	title.Text = "YOU ARE OUT"

	-- The place and what it is out of read as one line: 4TH OF 6.
	outPlace = Widgets.label(outCard, "Place", FONT.Heading, TEXT.Display + 6, COLOR.AccentBright)
	outPlace.Position = UDim2.fromOffset(0, 40)
	outPlace.Size = UDim2.new(0.5, 26, 0, 68)
	outPlace.TextXAlignment = Enum.TextXAlignment.Right
	outOf = Widgets.label(outCard, "Of", FONT.Heading, TEXT.Heading, COLOR.TextPrimary)
	outOf.Position = UDim2.new(0.5, 36, 0, 54)
	outOf.Size = UDim2.new(0.5, -36, 0, 48)

	local line = Widgets.glow(outCard, "Line", COLOR.Accent)
	line.Position = UDim2.new(0, 40, 0, 112)
	line.Size = UDim2.new(1, -80, 0, SHAPE.Glow)

	outBeaten = centred(outCard, "Beaten", FONT.Body, TEXT.Body + 2, COLOR.TextPrimary)
	outBeaten.Position = UDim2.fromOffset(0, 126)
	outBeaten.Size = UDim2.new(0.5, 0, 0, TEXT.Large)
	outZombies = centred(outCard, "Zombies", FONT.Body, TEXT.Body + 2, COLOR.TextPrimary)
	outZombies.Position = UDim2.new(0.5, 0, 0, 126)
	outZombies.Size = UDim2.new(0.5, 0, 0, TEXT.Large)

	newMatch = outButton("NewMatch", "FIND A NEW MATCH", 20, 254, true)
	watch = outButton("Watch", "WATCH", 286, OUT_WIDTH - 286 - 20, false)
	trove:connect(newMatch.Activated, findNewMatch)
	trove:connect(watch.Activated, function()
		UiSound.play(AudioConfig.UI.MenuBack)
		closeOut()
	end)
	trove:add(WayBack.on(outGui, closeOut))
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

--[[ Whether the card of somebody who is out is up. SpectateController's own card waits for it. ]]
function RivalsController:isOutCardUp(): boolean
	return state.outUp
end

--[[ Whether this player has just been beaten for the last time and is still looking at where:
     the camera stays there until the card, instead of jumping to somebody else at once. ]]
function RivalsController:isFalling(): boolean
	return running()
		and not state.outShown
		and Attributes.get(player, PA.Eliminated, false) == true
		and Attributes.get(player, PA.State, STATE.Spectating) == STATE.Dead
end

function RivalsController:init()
	-- Over the HUD's own pieces and level with the clock's, which the card takes the place of.
	gui = newGui("FL_Rivals", UITheme.DisplayOrder.Hud + 1)
	local layer = ScaleLayer.new(gui, "Scaled")
	buildCard(layer)
	buildList(layer)
	buildDark()
	buildOut()
end

function RivalsController:start()
	trove:connect(Remotes.Event.WaveChanged.OnClientEvent, onWaveChanged)
	--[[ Your own lives, in your own health panel, which HudController draws again only when your
	     health or your state moves. ]]
	local function roster()
		local hud = Registry.find("HudController")
		if Rivals.isOn() and hud and typeof(hud.refreshRoster) == "function" then
			hud:refreshRoster()
		end
	end
	for _, name in { PA.Deaths, PA.Place, PA.Eliminated } do
		trove:connect(player:GetAttributeChangedSignal(name), roster)
	end
	trove:connect(Workspace:GetAttributeChangedSignal(GA.LightLast), roster)
	trove:connect(RunService.RenderStepped, update)
end

function RivalsController:destroy()
	closeOut()
	hideList()
	if darkGrade then
		darkGrade:Destroy()
	end
	trove:destroy()
end

Registry.register("RivalsController", RivalsController)

return RivalsController
