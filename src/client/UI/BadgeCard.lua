--!nonstrict
--[[
	BadgeCard — what comes up when a badge has been earned. Registered as "BadgeController".

	The plate comes down like a stamp beside BADGE EARNED, its name and its sentence, stands for about four seconds and
	goes. One after the other when there are several. The badges for everything done before there were any come in one
	card, all of them in rows, and it says where to look at them.

	── IT WAITS ────────────────────────────────────────────────────────────────
	It is never in a hurry: whoever earned one has it, seen or not. So it comes up only while nothing else has the
	player's eyes, and has been so for a moment: no film, no card of a wave or a boss, no panel, no vote, no results,
	no tip, and nobody down or dead. When one of those comes while a card is up, the card gives way at once, and comes
	again afterwards if there had been no time to read it. A badge for the end of a round is so on the menu after the
	results, or in the calm before the next round.

	── WHERE ───────────────────────────────────────────────────────────────────
	In a round it stands where a tip does (UI/LessonController) and never together with one: in the free room under the
	prompt and over the captions, and on a phone on the left, between the level bar and the health bars. That is off
	the crosshair, the prompt and the pad on every screen, and no place more for the team's arrow to keep off. Where a
	large team's bars or a narrow window leave no room for it there, it waits for the menu.

	Over the menu it stands at the top in the middle, where the card of a round's XP does (UI/AwardController), and
	again never together with it. The one card for everything done before only comes there: it is a page to read and
	not a word in passing.

	── NOTHING ON IT IS PRESSED ────────────────────────────────────────────────
	It takes no input, and a thumb that lands on it is a thumb on what is under it.

	The one RenderStepped is there only while a card is up or waits.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local BadgeConfig = require(Shared.Config.BadgeConfig)
local Enums = require(Shared.Enums)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BadgePlate = require(script.Parent.BadgePlate)
local CalloutWheel = require(script.Parent.CalloutWheel)
local Covering = require(script.Parent.Covering)
local LobbyClock = require(script.Parent.LobbyClock)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local SHAPE = UITheme.Shape
local GA = Attributes.Game
local PA = Attributes.Player
local ROUND = Enums.RoundState
local STATE = Enums.SurvivorState

local ease = UiMotion.ease
local alpha = UiMotion.alpha
local lerp = UiMotion.lerp

local player = Players.LocalPlayer

-- Seconds: how long one stands, the big one, how it comes and goes, and when the plate lands on it.
local HOLD = 4
local HOLD_BEFORE = 7
local IN = 0.18
local OUT = 0.16
local STAMP_AT = 0.16
local STAMP_TIME = 0.12
-- How much larger the plate starts, and how far under the card the card starts.
local STAMP_FROM = 1.34
local RISE = 14
-- Put away before this much of it had been up, it comes again.
local READ = 1.6
-- How long nothing else may have been up before one comes: over a round, and over the menu, where things arrive in a row.
local CALM = 0.6
local CALM_MENU = 1.4
-- Between two cards.
local APART = 0.35

--[[ In reference px, for a computer and a tablet and for a phone, which draws everything at three quarters and gets it
     set larger. ]]
type Size = { plate: number, kicker: number, name: number, how: number, wide: number, small: number }
local FULL: Size = table.freeze({ plate = 72, kicker = 14, name = 28, how = 16, wide = 420, small = 46 })
local PHONE: Size = table.freeze({ plate = 72, kicker = 16, name = 26, how = 18, wide = 420, small = 44 })
local PAD = 14
local GAP = 14
-- Room round the card inside its group, for the line round it: a CanvasGroup draws nothing outside itself.
local EDGE = 3
-- The least width a badge can be told in.
local NARROWEST = 280
-- And between the card and the health bars under it on a phone.
local CLEAR = 4
-- Between two plates of the big card, and how wide that one may be.
local PLATE_GAP = 10
local WIDEST = 620

local BadgeController = {}

local trove = Trove.new()
local runTrove = Trove.new()

-- One message to show: a badge, or everything done before.
type Item = { ids: { string }, before: boolean }

local queue: { Item } = {}
local state = {
	now = nil :: Item?,
	place = "" :: string, -- "Menu" or "Round", where the one that is up stands
	t = 0,
	stamped = false,
	leaving = false,
	leftFor = 0,
	calm = 0,
	x = 0,
	y = 0,
}

local gui: ScreenGui
local group: CanvasGroup
local ui: any = {}

local function ask(name: string, method: string, ...: any): any
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller, ...)
		return if ok then answer else nil
	end
	return nil
end

-- ── whether now is a moment for it ──────────────────────────────────────────

-- What has the player's eyes wherever they are.
local function isTaken(): boolean
	return GuiService.MenuIsOpen
		or UserInputService:GetFocusedTextBox() ~= nil
		or Covering.anyOpen(false)
		or ask("InventoryController", "isOpen") == true
		or ask("DifficultyPage", "isOpen") == true
		or ask("CodesController", "isOpen") == true
		or ask("MapVoteController", "isOpen") == true
		or ask("OverlayController", "isCinematic") == true
		or ask("SplashController", "isRunning") == true
end

-- The menu with nothing over it: MainMenuController says so itself, for whoever shows somebody around on it.
local function isMenuFree(): boolean
	return ask("MainMenuController", "page") ~= nil
		and not isTaken()
		and ask("TourController", "isOpen") ~= true
		and ask("AwardController", "isUp") ~= true
		and ask("InventoryController", "isTelling") ~= true
end

-- On their feet in a running round, on the survivors' side of it, with the middle of the screen to themselves.
local function isRoundFree(): boolean
	local round = Workspace:GetAttribute(GA.RoundState)
	local survivor = player:GetAttribute(PA.State)
	return (round == ROUND.Starting or round == ROUND.InProgress)
		and (survivor == STATE.Healthy or survivor == STATE.Hurt)
		and ask("MainMenuController", "isOpen") ~= true
		and not isTaken()
		and not CalloutWheel.isUp()
		and not Stage.goingAt("Focus", 0)
		and not Stage.goingAt("Top", 0)
		and ask("LoadoutController", "isPickerOpen") ~= true
		and ask("AbilityController", "isAiming") ~= true
		and ask("WaveController", "getCardBand") == nil
		and ask("LessonController", "isUp") ~= true
		and ask("LessonController", "isHandsNext") ~= true
end

-- ── the card ────────────────────────────────────────────────────────────────

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_BadgeCard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Award
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	group = Instance.new("CanvasGroup")
	group.Name = "Badge"
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.GroupTransparency = 1
	group.Parent = ScaleLayer.new(gui, "Scaled")

	local card = Widgets.frame(group, "Card", COLOR.Background, 0.08)
	card.Position = UDim2.fromOffset(EDGE, EDGE)
	card.Size = UDim2.new(1, -EDGE * 2, 1, -EDGE * 2)
	Widgets.edge(card, SHAPE.Card, COLOR.Accent)
	ui.card = card

	ui.kicker = Widgets.label(card, "Kicker", FONT.Sign, FULL.kicker, COLOR.AccentBright)
	ui.name = Widgets.label(card, "Name", FONT.Heading, FULL.name, COLOR.TextPrimary)
	ui.how = Widgets.label(card, "How", FONT.Body, FULL.how, COLOR.TextPrimary)
	ui.how.TextWrapped = true
	ui.how.TextYAlignment = Enum.TextYAlignment.Top
	ui.how.TextTransparency = 0.12

	-- The plate that is stamped, on a holder of its own size, so that it swells about its middle.
	ui.plate = BadgePlate.new(card)
	ui.plate.frame.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.scale = Instance.new("UIScale")
	ui.scale.Parent = ui.plate.frame

	ui.rows = Widgets.frame(card, "Rows", COLOR.Background, 1)
	ui.plates = {}
end

local function clearPlates()
	for _, plate in ui.plates do
		plate:destroy()
	end
	table.clear(ui.plates)
end

--[[ How one badge's card comes out: its plate on the left, and beside it BADGE EARNED, the name and the sentence. In a
     round on a phone there is less height than that takes, between the level bar and the health bars of a full team,
     and BADGE EARNED stands at the end of the name's line. ]]
local function measure(id: string, size: Size, room: number, tight: boolean): any
	local badge = BadgeConfig.get(id) :: BadgeConfig.Badge
	local pad = if tight then 8 else PAD
	local plate = if tight then 56 else size.plate
	local how = if tight then size.kicker else size.how
	local kicker = if tight then size.kicker - 2 else size.kicker
	local wide = math.min(size.wide, room)
	local x = pad + plate + GAP
	local words = wide - x - pad
	local beside = if tight
		then math.ceil(TouchLayout.textWidth("BADGE EARNED", kicker, FONT.Sign) * 1.04) + GAP
		else 0
	local first = if tight then 0 else kicker + 4
	local second = if tight then 26 else size.name + 4
	local rows = TouchLayout.textRows(badge.how, how, FONT.Body, words)
	local third = rows * (how + (if tight then 2 else 3))
	return {
		badge = badge,
		pad = pad,
		plate = plate,
		how = how,
		kicker = kicker,
		name = TouchLayout.fitText(
			badge.name,
			FONT.Heading,
			words - beside,
			if tight then 23 else size.name,
			14
		),
		wide = wide,
		tall = math.max(plate, first + second + third) + pad * 2,
		x = x,
		words = words,
		first = first,
		second = second,
		third = third,
	}
end

local function dressOne(id: string, size: Size, room: number, tight: boolean): (number, number)
	local m = measure(id, size, room, tight)
	local x, words, tall = m.x, m.words, m.tall
	local y = (tall - m.first - m.second - m.third) / 2

	ui.kicker.Text, ui.kicker.TextSize = "BADGE EARNED", m.kicker
	ui.kicker.TextXAlignment = if tight then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	ui.kicker.Position = UDim2.fromOffset(x, y)
	ui.kicker.Size = UDim2.fromOffset(words, if tight then m.second else m.first)
	ui.name.Text, ui.name.TextSize = m.badge.name, m.name
	ui.name.Position, ui.name.Size = UDim2.fromOffset(x, y + m.first), UDim2.fromOffset(words, m.second)
	ui.how.Text, ui.how.TextSize = m.badge.how, m.how
	ui.how.TextXAlignment = Enum.TextXAlignment.Left
	ui.how.Position = UDim2.fromOffset(x, y + m.first + m.second)
	ui.how.Size = UDim2.fromOffset(words, m.third + 2)
	ui.name.Visible, ui.plate.frame.Visible = true, true
	ui.plate:resize(m.plate)
	ui.plate:set(id, true)
	ui.plate.frame.Position = UDim2.fromOffset(m.pad + m.plate / 2, tall / 2)
	return m.wide, tall
end

-- Everything done before: a line over it, the plates in rows, and where they are to be found.
local function dressBefore(ids: { string }, size: Size, room: number): (number, number)
	local title = if #ids == 1
		then "A BADGE FOR WHAT YOU HAVE DONE SO FAR"
		else string.format("%d BADGES FOR WHAT YOU HAVE DONE SO FAR", #ids)
	-- (With INVENTORY switched off there is nowhere to look at them.)
	local foot = if InventoryConfig.Enabled then "SEE THEM IN YOUR INVENTORY" else "THEY ARE YOURS FOR GOOD"
	local widest = math.min(WIDEST, room)
	local inside = widest - PAD * 2
	-- As many in a row as fit, and rows that are about as long as each other.
	local each = size.small + PLATE_GAP
	local most = math.max(math.floor((inside + PLATE_GAP) / each), 1)
	local rows = math.ceil(#ids / most)
	local across = math.ceil(#ids / rows)
	local line = TouchLayout.fitText(title, FONT.Sign, inside, size.kicker + 4, size.kicker - 2)
	local needs = math.max(
		across * each - PLATE_GAP,
		TouchLayout.textWidth(title, line, FONT.Sign) * 1.04,
		TouchLayout.textWidth(foot, size.kicker, FONT.Body) * 1.04
	)
	local wide = math.min(math.ceil(needs) + PAD * 2 + 4, widest)
	local first = line + 6
	local tall = PAD * 2 + first + GAP * 0.7 + rows * each - PLATE_GAP + GAP * 0.7 + size.kicker + 4

	ui.kicker.Text, ui.kicker.TextSize = title, line
	ui.kicker.TextXAlignment = Enum.TextXAlignment.Center
	ui.kicker.Position, ui.kicker.Size = UDim2.fromOffset(PAD, PAD), UDim2.fromOffset(wide - PAD * 2, first)
	ui.how.Text, ui.how.TextSize = foot, size.kicker
	ui.how.TextXAlignment = Enum.TextXAlignment.Center
	ui.how.Position = UDim2.fromOffset(PAD, tall - PAD - size.kicker - 4)
	ui.how.Size = UDim2.fromOffset(wide - PAD * 2, size.kicker + 4)
	ui.name.Visible, ui.plate.frame.Visible = false, false

	ui.rows.Position = UDim2.fromOffset(0, PAD + first + GAP * 0.7)
	ui.rows.Size = UDim2.fromOffset(wide, rows * each)
	for index, id in ids do
		local row = (index - 1) // across
		local inRow = math.min(#ids - row * across, across)
		local left = (wide - inRow * each + PLATE_GAP) / 2
		local plate = BadgePlate.new(ui.rows)
		plate:resize(size.small)
		plate:set(id, true)
		plate.frame.Position = UDim2.fromOffset(left + (index - 1 - row * across) * each, row * each)
		table.insert(ui.plates, plate)
	end
	return wide, tall
end

--[[ On a phone in a round, down the left: under whatever cards are there, or over the second of them where there is no
     room under it, as a tip does (UI/LessonController, place). ]]
local function phoneTop(screen: TouchLayout.Screen, tall: number): number
	local top = (ask("OrdersController", "getBottom") or TouchLayout.cardTop(screen)) + LAYOUT.ElementGap
	local clues = (player:FindFirstChild("PlayerGui") :: any):FindFirstChild("FL_ClueTracker")
	if clues and clues.Enabled then
		local under = top + (ask("VaultController", "getTrackerHeight") or 0) + LAYOUT.ElementGap
		return if under + tall <= TouchLayout.columnFloor() - CLEAR then under else top
	end
	return top
end

--[[ Where the middle of the card goes. In a round it is the tips' place, by the same rules: elsewhere than on a phone
     that is under the prompt, clear of the thumbstick, which comes further in than the left column on a small
     tablet. ]]
local function place(wide: number, tall: number)
	local screen = TouchLayout.now()
	if state.place == "Menu" then
		local top = LAYOUT.ScreenMargin + LAYOUT.ElementGap
		if LobbyClock.isShown() then
			local chip = LobbyClock.getRect()
			top = chip.top + chip.height + LAYOUT.ElementGap
		end
		-- And under Roblox's own buttons on a screen so narrow that it would reach them.
		top = TouchLayout.stripTop(screen, top, wide)
		state.x, state.y = screen.width / 2, top + tall / 2
		return
	end
	local left, top
	if screen.short then
		left, top = LAYOUT.ScreenMargin, phoneTop(screen, tall)
	else
		local from, right = TouchLayout.promptRoom(screen)
		from = math.max(from, screen.stickRight + LAYOUT.ElementGap)
		left = math.max(math.min((screen.width - wide) / 2, right - wide), from)
		top = TouchLayout.loadout(screen, 3, 0, 0).top + LAYOUT.ElementGap
	end
	state.x, state.y = left + wide / 2, top + tall / 2
end

-- How wide it may be where it stands.
local function roomFor(screen: TouchLayout.Screen, where: string): number
	if where == "Menu" then
		local all = screen.width - LAYOUT.ScreenMargin * 2
		-- A phone's is kept so narrow that it stands beside Roblox's own buttons: under them it would reach PLAY.
		local beside = screen.width - (screen.chrome + LAYOUT.ElementGap) * 2
		return if screen.short and beside >= NARROWEST then math.min(all, beside) else all
	elseif screen.short then
		return TouchLayout.loadout(screen, 3, 0, screen.height).width
	end
	local left, right = TouchLayout.promptRoom(screen)
	return right - math.max(left, screen.stickRight + LAYOUT.ElementGap)
end

--[[ Whether there is room for this badge's card in a round now. A computer and a tablet have it always, but for a
     window that is half of one: between the health bars and the pad there is none left there. On a phone the health
     bars of six or eight people leave no height. It is told over the menu then: those bars are what keeps a team
     alive, and a badge is there tomorrow as well. ]]
local function fitsRound(id: string): boolean
	local screen = TouchLayout.now()
	local room = roomFor(screen, "Round")
	if room < NARROWEST then
		return false
	elseif not screen.short then
		return true
	end
	local shape = measure(id, PHONE, room, true)
	local top = phoneTop(screen, shape.tall)
	--[[ And not over what hangs under the clock, which reaches down past its top there: a boss's bar and the count of
	     what the radio asked for are read in the fight, and the badge has time. ]]
	local x = LAYOUT.ScreenMargin - screen.width / 2
	if TopStack.covers(x, top - CLEAR, x + shape.wide, top + shape.tall) then
		return false
	end
	return top + shape.tall <= TouchLayout.columnFloor() - CLEAR
end

-- Where a card may stand at this moment, or nil.
local function freePlace(item: Item): string?
	if isMenuFree() then
		return "Menu"
	end
	return if not item.before and isRoundFree() and fitsRound(item.ids[1]) then "Round" else nil
end

-- Builds what is up for this screen: again whenever that changes under it.
local function dress()
	local item = state.now
	if not item then
		return
	end
	clearPlates()
	local screen = TouchLayout.now()
	local size = if screen.short then PHONE else FULL
	local room = roomFor(screen, state.place)
	local wide, tall
	if item.before then
		wide, tall = dressBefore(item.ids, size, room)
	else
		wide, tall = dressOne(item.ids[1], size, room, screen.short and state.place == "Round")
	end
	ui.wide, ui.tall = wide, tall
	group.Size = UDim2.fromOffset(wide + EDGE * 2, tall + EDGE * 2)
	place(wide, tall)
end

-- ── one card, from its coming to its going ──────────────────────────────────

local function put(item: Item, where: string)
	state.now, state.place = item, where
	state.t, state.stamped, state.leaving, state.leftFor = 0, false, false, 0
	-- Over the menu there are words behind it, over a round the world.
	ui.card.BackgroundTransparency = if where == "Menu" then 0.02 else 0.12
	gui.DisplayOrder = if where == "Menu" then UITheme.DisplayOrder.Award else UITheme.DisplayOrder.Hud + 1
	dress()
end

local function takeDown()
	state.now = nil
	state.calm = -APART
	gui.Enabled = false
	clearPlates()
end

--[[ The plate comes down on the card, which is there a moment before it as the paper is before the stamp. The many of
     the big card are on it from the start. Either way it is heard once. ]]
local function drawStamp()
	local reduced = UiMotion.isReduced()
	if not state.stamped and (reduced or state.t >= STAMP_AT + STAMP_TIME) then
		state.stamped = true
		UiSound.play(AudioConfig.UI.Stamp)
	end
	local down = if reduced then 1 else ease.inQuad(alpha(state.t - STAMP_AT, STAMP_TIME))
	ui.scale.Scale = lerp(STAMP_FROM, 1, down)
	ui.plate.frame.Visible = state.now ~= nil and not state.now.before and (reduced or state.t >= STAMP_AT)
	ui.rows.Visible = state.now ~= nil and state.now.before
end

local stopRunning: () -> ()

local function step(dt: number)
	local item = state.now
	if not item then
		local first = queue[1]
		if not first then
			stopRunning()
			return
		end
		local where = freePlace(first)
		state.calm = if where then state.calm + dt else math.min(state.calm, 0)
		if where and state.calm >= (if where == "Menu" then CALM_MENU else CALM) then
			table.remove(queue, 1)
			put(first, where)
		end
		return
	end

	state.t += dt
	local hold = if item.before then HOLD_BEFORE else HOLD
	if not state.leaving then
		if freePlace(item) ~= state.place then
			state.leaving = true
			if state.t < READ then
				table.insert(queue, 1, item)
			end
		elseif state.t >= hold then
			state.leaving = true
		end
	else
		state.leftFor += dt
		if state.leftFor >= OUT then
			takeDown()
			return
		end
	end

	drawStamp()
	place(ui.wide, ui.tall)
	local shown = if state.leaving then 1 - alpha(state.leftFor, OUT) else ease.outQuad(alpha(state.t, IN))
	group.GroupTransparency = 1 - shown
	-- Up the last few px as it comes, and straight away as it goes. Under Reduce Motion it only fades.
	local rise = if UiMotion.isReduced() or state.leaving then 0 else (1 - shown) * RISE
	local from = if state.place == "Menu" then -rise else rise
	group.Position = UDim2.fromOffset(math.floor(state.x + 0.5), math.floor(state.y + from + 0.5))
	gui.Enabled = true
end

function stopRunning()
	runTrove:clean()
	state.calm = 0
end

local running = false
local function run()
	if running then
		return
	end
	running = true
	runTrove:connect(RunService.RenderStepped, step)
	runTrove:add(TouchLayout.onChanged(dress))
	runTrove:add(function()
		running = false
	end)
end

--[[ Off the wire, so looked at: ids this build knows, each once, and none that is waiting already. ]]
local function onEarned(payload: any)
	if not BadgeConfig.Enabled or typeof(payload) ~= "table" or typeof(payload.ids) ~= "table" then
		return
	end
	local ids: { string } = {}
	for _, id in payload.ids do
		if BadgeConfig.get(id) and not table.find(ids, id) then
			table.insert(ids, id)
		end
	end
	if #ids == 0 then
		return
	end
	if payload.before == true then
		table.insert(queue, { ids = ids, before = true })
	else
		for _, id in ids do
			table.insert(queue, { ids = { id }, before = false })
		end
	end
	run()
end

-- ── public API ──────────────────────────────────────────────────────────────

-- Whether a card is on the screen: a tip waits for it, and so does the sign in the world on a phone.
function BadgeController:isUp(): boolean
	return gui ~= nil and gui.Enabled
end

--[[ Where the card is while one is up in a round (left, top, right, bottom), in reference px from the middle of the
     screen, or nothing: as LessonController:getRect, and asked by the same (UI/WaypointController). ]]
function BadgeController:getRect(): (number?, number?, number?, number?)
	if not state.now or state.leaving or state.place ~= "Round" then
		return nil, nil, nil, nil
	end
	local screen = TouchLayout.now()
	local x, y = state.x - screen.width / 2, state.y - screen.height / 2
	return x - ui.wide / 2, y - ui.tall / 2, x + ui.wide / 2, y + ui.tall / 2
end

-- How many are still to come, the one that is up included. For a test.
function BadgeController:waiting(): number
	return #queue + (if state.now then 1 else 0)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function BadgeController:init()
	build()
end

function BadgeController:start()
	trove:connect(Remotes.Event.BadgeEarned.OnClientEvent, onEarned)
end

function BadgeController:destroy()
	runTrove:destroy()
	trove:destroy()
end

Registry.register("BadgeController", BadgeController)

return BadgeController
