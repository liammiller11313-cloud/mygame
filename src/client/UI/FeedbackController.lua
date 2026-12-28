--!nonstrict
--[[
	FeedbackController — Wally asks HOW WAS THAT ROUND?, and TELL SPACECASE201 is there for everybody at any time.

	── WHEN HE ASKS ─────────────────────────────────────────────────────────────
	Back in the menu after a finished round, the first, the fourth and the twelfth (FeedbackConfig.AskAfter), and never
	again. Never in a round and never over the results: only on the menu's front page, once whatever else had something
	to say there has gone (YOU GOT PAID, a badge, an invitation, the vote) and the menu has been free for a moment. When
	one of those comes while he is asking he steps aside for it, and somebody who goes on to the modes has not been held
	up by him. Whoever presses nothing is left alone: he goes by himself.

	That he asked is a mark in the same list as the tips (SettingsController, `taught`): felt1, felt4, felt12. SHOW TIPS
	AGAIN keeps those three.

	── WHAT IS SENT ─────────────────────────────────────────────────────────────
	A face (1 to 3), a line of at most FeedbackConfig.Letters, whether it was about the round or from a menu, and
	whether this is a phone. No name: the server keeps none either (Economy/FeedbackService). Everything here is asked
	again over there.

	── NOTHING THEY WROTE IS LOST ───────────────────────────────────────────────
	A line stays in the box until the server has said it has it, whether it was refused, or CLOSE was pressed, or no
	answer came. And when the round takes somebody who is still writing, the page goes and what they had is sent,
	if it was more than three letters.

	── FINGERS ON A PHONE ───────────────────────────────────────────────────────
	A press on SEND takes the keyboard away before the finger has left the glass, and the page would then move from
	under it. So the page stands still while anything is held and a moment longer.

	The drawing is UI/FeedbackCard's.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Device = require(Shared.Util.Device)
local FeedbackConfig = require(Shared.Config.FeedbackConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Covering)
local FeedbackCard = require(script.Parent.FeedbackCard)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local LobbyClock = require(script.Parent.LobbyClock)
local Paper = require(script.Parent.Gunsmith.Paper)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)

local player = Players.LocalPlayer

local TAUGHT = "taught"
-- How long the menu has been free before he speaks up, in seconds, and how often it is asked.
local FREE_FOR = 0.8
local LOOK_EVERY = 0.2
-- The faces take no press for this long: one that was meant for the menu under them is not an answer.
local SETTLES = 0.25
-- How long the question stays with nobody pressing anything, and what comes after it.
local ASKS = 25
local OFFERS = 5
-- With a controller's highlight on that offer.
local OFFERS_PAD = 10
local THANKED = 2.6
-- Not in the last seconds before a round takes everybody.
local TOO_LATE = 15
-- An answer to a line that never came. The filter is asked three times, which takes the server a few seconds.
local NO_ANSWER = 15
-- The page stands still for so long after the keyboard has gone.
local STILL = 0.4
-- And no longer than this for a finger whose lifting nobody told us about.
local HELD_MOST = 2
-- Somebody who did not get to the question after their first round is still asked after their second or third.
local LATE_ROUNDS = 2
-- What a round that takes them sends has to be longer than this.
local WORTH = 3

local FeedbackController = {}

local trove = Trove.new()
local gui: ScreenGui
local card: any

local state = {
	-- "Ask", "Thanks", "Write" or "Sent", as UI/FeedbackCard has them; nil with nothing up.
	kind = nil :: string?,
	-- How long this kind has been up, not counting while he stood aside.
	at = 0,
	-- The question and its thanks step aside while the menu is not free.
	aside = false,
	freeFor = 0,
	looked = 0,
	-- Finished rounds when they were first known, and the question that is due.
	rounds = nil :: number?,
	due = nil :: number?,
	-- What a controller stood on as the page to write on opened.
	before = nil :: any,
	-- The face they pressed, and whether it has gone to the server.
	face = nil :: number?,
	given = false,
	from = "Menu",
	draft = "",
	typing = false,
	sending = nil :: number?, -- when it was sent
	sent = "",
	said = nil :: string?,
	loud = false,
	overMenu = false,
	-- His thanks where the page was, with the dark behind them: in a round, and in front of SETTINGS.
	paged = false,
	suppressed = false,
	held = false,
	heldSince = 0,
	stillUntil = 0,
	keys = 0,
	seconds = nil :: number?,
	dirty = false,
}

local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

-- The strip of tape on the main menu, once the menu has made room for it.
local strip = { tape = nil :: any, fits = false }

local function ask(name: string, method: string, ...: any): (any, any)
	local controller = Registry.find(name)
	if not controller or typeof(controller[method]) ~= "function" then
		return nil, nil
	end
	local ok, first, second = pcall(controller[method], controller, ...)
	if not ok then
		return nil, nil
	end
	return first, second
end

local function menuIsOpen(): boolean
	return ask("MainMenuController", "isOpen") == true
end

--[[ Whether there is anything here to write with. A television has keys of its own that come up for a controller;
     a computer with a controller and no keyboard has none. ]]
local function canWrite(): boolean
	return UserInputService.KeyboardEnabled
		or UserInputService.TouchEnabled
		or GuiService:IsTenFootInterface()
end

-- ── is it a good moment ─────────────────────────────────────────────────────

--[[ The front page of the menu, and nobody else with something to say on it. ]]
local function menuIsFree(): boolean
	local page, picked = ask("MainMenuController", "page")
	if page ~= "Root" or picked == true then
		return false
	end
	if
		ask("SplashController", "isRunning") == true
		or ask("CutsceneController", "isRunning") == true
		or ask("TourController", "isOpen") == true
		or ask("BadgeController", "isUp") == true
		or (ask("BadgeController", "waiting") or 0) > 0
		or ask("AwardController", "isUp") == true
		or ask("MenuParty", "isAsking") == true
		or ask("CodesController", "isOpen") == true
		or ask("QuickMatchController", "isSearching") == true
	then
		return false
	end
	-- What has just been put into the inventory (UI/Inventory/Note) is said at the same place, for a few seconds.
	local note = player.PlayerGui:FindFirstChild("FL_InventoryNote")
	if note and note.Enabled then
		return false
	end
	if LobbyClock.isRunning() and LobbyClock.getEndsAt() - Workspace:GetServerTimeNow() < TOO_LATE then
		return false
	end
	return not Covering.voteUp() and not Covering.anyOpen()
end

-- How many rounds they have finished, or nil while that is not known for certain.
local function rounds(): number?
	if
		ask("ProgressionController", "isReady") ~= true
		or ask("ProgressionController", "isDegraded") == true
	then
		return nil
	end
	local lifetime = ask("ProgressionController", "getLifetime")
	local count = if typeof(lifetime) == "table" then lifetime.rounds else nil
	return if typeof(count) == "number" then count else nil
end

-- The question that is due after a round that has just been counted, if there is one.
local function lookForRound()
	local count = rounds()
	if not count then
		return
	end
	local before = state.rounds
	state.rounds = count
	if before == nil or count <= before then
		return
	end
	state.due = nil
	-- (Until the server has said what was kept, a mark that is missing may only be late.)
	if ask("SettingsController", "isKept") ~= true then
		state.rounds = before
		return
	end
	local marks = ask("SettingsController", "getMarks", TAUGHT) or {}
	for _, after in FeedbackConfig.AskAfter do
		if count >= after and count <= after + LATE_ROUNDS and not marks[FeedbackConfig.Mark .. after] then
			state.due = after
		end
	end
end

-- ── where it stands ─────────────────────────────────────────────────────────

-- Where a phone's keys begin, from the top of the glass in our px, or 0 while there are none.
local function keyboardTop(): number
	local ok, top = pcall(function()
		if not UserInputService.OnScreenKeyboardVisible then
			return 0
		end
		local at = UserInputService.OnScreenKeyboardPosition.Y - gui.AbsolutePosition.Y
		--[[ Nobody says whether that is counted from under Roblox's own bar. How tall the keys are leaves no doubt,
		     and they stand on the foot of the glass. The higher of the two hides nothing. ]]
		local tall = UserInputService.OnScreenKeyboardSize.Y
		return if tall > 0 then math.min(at, gui.AbsoluteSize.Y - tall) else at
	end)
	return if ok and typeof(top) == "number" then math.max(top / ScaleLayer.getFactor(), 0) else 0
end

local function cornerOf(name: string): (GuiObject?, GuiObject?)
	local lit = ask("MainMenuController", "spot", "Play")
	local play = if typeof(lit) == "table" then lit[1] else nil
	local layer = play and play.Parent
	return play, if layer then layer:FindFirstChild(name) else nil
end

--[[ The ground on the menu that nothing else needs, in our px: right of the game's name, left of tonight's sheet,
     over the party's circles. Nil where there is not enough of it, on a phone held upright. ]]
local function freeGround(wide: number): any
	local factor = ScaleLayer.getFactor()
	local _, name = cornerOf("Fading")
	local play, party = cornerOf("Party")
	if not play or not name then
		return nil
	end
	-- The menu's own corner, which is this one's too: this screen says nothing of itself before it was first drawn.
	local origin = (play.Parent :: GuiObject).AbsolutePosition
	local screen = TouchLayout.now()
	local left = (name.AbsolutePosition.X - origin.X + name.TextBounds.X) / factor + 14
	local right = ask("MenuTonight", "getLeft")
	right = if typeof(right) == "number" and right > left then right - 12 else wide - 12
	local under = if party and party.Visible then party.AbsolutePosition.Y else play.AbsolutePosition.Y
	local bottom = (under - origin.Y) / factor - 8
	-- Beside Roblox's buttons it may begin at the very top, and under them it must not.
	local top = if left > screen.chrome + 8 then 8 else screen.topbar + 4
	if screen.height > 620 then
		-- On anything larger, on the name's own line.
		top = math.max(top, screen.topbar + 12)
	end
	if right - left < 300 and right < wide * 0.75 then
		-- On the smallest phone, over the name and a corner of the sheet, which nobody presses. Never on the circles.
		left, right = screen.chrome + 10, math.max(right, screen.chrome + 10 + 330)
		top = 8
	end
	if right - left < 300 or bottom - top < 170 then
		return nil
	end
	return { x = left, y = top, wide = right - left, tall = math.min(bottom - top, 300) }
end

local function hintFor(): string
	if state.face == 3 then
		return "WHAT WENT WRONG?"
	elseif state.face == 1 then
		return "WHAT DID YOU LIKE?"
	end
	return "WRITE IT HERE."
end

-- How long until the round takes everybody, while somebody writes in the menu: the clock's own chip is under the page.
local function secondsLeft(): number?
	if state.kind ~= "Write" or not state.overMenu or not LobbyClock.isRunning() then
		return nil
	end
	local left = math.ceil(LobbyClock.getEndsAt() - Workspace:GetServerTimeNow())
	return if left >= 0 and left <= 60 then left else nil
end

local function arrange()
	state.dirty = false
	if not state.kind then
		return
	end
	local wide, tall = SafeArea.usable(gui)
	local screen = TouchLayout.now()
	local writes = state.kind == "Write"
	local keys = if writes then state.keys else 0
	local said, loud = state.said, state.loud
	if writes and not said and state.seconds then
		said = string.format("THE ROUND STARTS IN %d.", state.seconds)
	end
	local letters = utf8.len(state.draft) or #state.draft
	card:place({
		kind = state.kind,
		face = state.face,
		-- After the question the face has been given, and the page is only for the words.
		faces = writes and state.from == "Menu",
		box = canWrite(),
		title = if state.from == "Menu" then "TELL SPACECASE201" else "TELL SPACECASE201 WHY",
		about = if canWrite()
			then "THE MAKER OF THIS GAME READS EVERY NOTE. YOUR NAME IS NOT ON IT."
			else "THE MAKER OF THIS GAME READS THESE. WITH A KEYBOARD YOU CAN ADD A LINE.",
		hint = hintFor(),
		text = state.draft,
		letters = letters,
		typing = state.typing,
		sending = state.sending ~= nil,
		ready = letters > 0 or (state.from == "Menu" and state.face ~= nil),
		told = state.sent ~= "",
		said = said,
		loud = loud,
		tap = if screen.touch or UserInputService.TouchEnabled then math.max(screen.tap, 44) else 44,
		wide = wide,
		tall = if keys > 0 then math.min(keys, tall) else tall,
		keys = keys > 0,
		top = screen.topbar,
		strip = wide - screen.chrome - 14,
		region = if writes or state.paged then nil else freeGround(wide),
		paged = state.paged,
	})
end

-- ── coming and going ────────────────────────────────────────────────────────

--[[ The game under the page, in a round. The menu has all of this switched off itself, and another page that is
     still up under this one has it from there. ]]
local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	if not value and (menuIsOpen() or Covering.anyOpen()) then
		return
	end
	ask("InputController", "setEnabled", not value)
	ask("CrosshairController", "setVisible", not value)
	ask("PromptController", "setEnabled", not value)
	ask("TouchController", "setVisible", not value)
end

-- Whether another page is up under this one.
local function overPage(): boolean
	for _, name in Covering.Screens do
		if name ~= "FeedbackController" and ask(name, "isOpen") == true then
			return true
		end
	end
	return false
end

local function show(kind: string)
	local was = state.kind
	state.paged = kind == "Sent" and was == "Write" and (not menuIsOpen() or overPage())
	state.kind, state.at = kind, 0
	-- In front of the menu while he only asks, and in front of the page it was opened from while somebody writes.
	gui.DisplayOrder = if kind == "Write" or state.paged
		then UITheme.DisplayOrder.Settings + 1
		else UITheme.DisplayOrder.Menu + 1
	gui.Enabled = true
	state.dirty = true
	if kind == "Write" and was ~= "Write" then
		state.before = GuiService.SelectedObject
		state.overMenu = menuIsOpen()
		setSuppressed(not state.overMenu)
		FreeCursor.take(restore)
	elseif was == "Write" and kind ~= "Write" and not state.paged then
		FreeCursor.giveBack(restore)
		setSuppressed(false)
	end
	if was ~= kind then
		card:show(false)
		arrange()
		card:show(true, UiMotion.isReduced())
	end
end

-- A controller's highlight back to where it was, if it was on this. (`was` is what has just gone.)
local function handBack(was: string)
	local at = GuiService.SelectedObject
	GamepadFocus.release(card:first())
	local before = state.before
	state.before = nil
	if before and overPage() then
		-- SETTINGS is still there, on the row that led here.
		GamepadFocus.capture(before)
	elseif menuIsOpen() then
		if was == "Write" or state.paged then
			ask("MainMenuController", "reassertSuppression")
		elseif at and at:IsDescendantOf(gui) then
			local _, play = ask("MainMenuController", "spot", "Play")
			GamepadFocus.capture(play)
		end
	end
end

local function hide()
	local was = state.kind
	if not was then
		return
	end
	if card.box:IsFocused() then
		card.box:ReleaseFocus()
	end
	card:show(false)
	gui.Enabled = false
	state.aside = false
	state.said, state.loud, state.typing = nil, false, false
	if was == "Sent" then
		state.face = nil
	end
	-- First gone, then given back: whether another page is up is asked of all of them, this one too.
	state.kind = nil
	if was == "Write" or state.paged then
		FreeCursor.giveBack(restore)
		setSuppressed(false)
	end
	handBack(was)
	state.paged = false
end

local function isPhone(): boolean
	return Device.get() == Device.Class.Mobile
end

local function fire(payload: any)
	payload.phone = isPhone()
	payload.from = state.from
	Remotes.Event.SendFeedback:FireServer(payload)
end

-- The question that this is about has been asked, whatever comes of it.
local function asked()
	if state.due then
		ask("SettingsController", "addMark", TAUGHT, FeedbackConfig.Mark .. state.due)
		state.due = nil
	end
end

-- ── the presses ─────────────────────────────────────────────────────────────

local calls = {}

function calls.face(index: number)
	if state.kind == "Ask" then
		if state.at < SETTLES then
			return
		end
		state.face, state.given = index, true
		fire({ face = index })
		UiSound.play(AudioConfig.UI.MenuConfirm)
		show("Thanks")
		card:answer(index)
		if GuiService.SelectedObject then
			GamepadFocus.capture(card:first())
		end
	elseif state.kind == "Write" and state.from == "Menu" and not state.sending then
		-- Pressed again it is taken back: here it is no question that has to be answered.
		state.face = if state.face == index then nil else index
		UiSound.play(AudioConfig.UI.MenuConfirm)
		if state.face then
			card:answer(index)
		end
		state.dirty = true
	end
end

function calls.why()
	if state.kind ~= "Thanks" then
		return
	end
	UiSound.play(AudioConfig.UI.MenuPage)
	show("Write")
	-- On a phone the keys come up with the first touch in the box, and on anything else one can write at once.
	if UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled then
		card.box:CaptureFocus()
	else
		GamepadFocus.capture(card:first())
	end
end

function calls.leave()
	if not state.kind then
		return
	end
	UiSound.play(AudioConfig.UI.MenuBack)
	hide()
end

function calls.away()
	-- Beside the page: the end of the writing for somebody who is writing, and no way to lose what is written.
	if state.paged then
		hide()
	elseif
		state.kind == "Write"
		and not state.typing
		and os.clock() >= state.stillUntil
		and state.draft == ""
	then
		calls.leave()
	end
end

local function trimmed(): string
	return (string.gsub(string.gsub(state.draft, "^%s+", ""), "%s+$", ""))
end

function calls.send()
	if state.kind ~= "Write" or state.sending then
		return
	end
	local text = trimmed()
	local face = if state.from == "Menu" then state.face else nil
	if text == "" and not face then
		state.said, state.loud, state.dirty = "WRITE A FEW WORDS FIRST.", true, true
		UiSound.play(AudioConfig.UI.MenuBack)
		return
	end
	if card.box:IsFocused() then
		card.box:ReleaseFocus()
	end
	state.said, state.loud = nil, false
	UiSound.play(AudioConfig.UI.MenuConfirm)
	if text == "" then
		-- A face alone. Whether this round has had its face already is nothing they need to hear.
		fire({ face = face })
		state.sent = ""
		show("Sent")
		card:answer(face)
		return
	end
	state.sending, state.sent = os.clock(), text
	fire({ text = text, face = face })
	state.dirty = true
end

local function forget()
	state.draft = ""
	card.box.Text = ""
end

local function onAnswer(payload: any)
	-- (A face is not answered: he has said THANKS already.)
	if typeof(payload) ~= "table" or payload.what ~= "Text" or not state.sending then
		return
	end
	state.sending = nil
	if payload.ok == true then
		local face = state.face
		if state.kind == "Write" then
			UiSound.play(AudioConfig.UI.Purchase)
			show("Sent")
			card:answer(face)
		end
		forget()
		return
	end
	state.said = if typeof(payload.reason) == "string"
		then string.sub(payload.reason, 1, 90)
		else "THAT DID NOT GO THROUGH. TRY AGAIN IN A MOMENT."
	state.loud = true
	state.dirty = true
	if state.kind == "Write" then
		UiSound.play(AudioConfig.UI.MenuBack)
	end
end

--[[ What the box holds, as it may be sent: one line, and no longer than the server takes. Cut at whole letters, or half
     of one would be sent. ]]
local function onText()
	local text = card.box.Text
	local clean = string.gsub(text, "[\r\n\t]+", " ")
	local letters = utf8.len(clean)
	if not letters then
		clean = string.sub(clean, 1, FeedbackConfig.Letters)
	elseif letters > FeedbackConfig.Letters then
		clean = string.sub(clean, 1, (utf8.offset(clean, FeedbackConfig.Letters + 1) or #clean + 1) - 1)
	end
	while #clean > FeedbackConfig.Bytes do
		clean = string.sub(clean, 1, (utf8.offset(clean, -1) or #clean) - 1)
	end
	if clean ~= text then
		-- This comes back here once more, clean.
		card.box.Text = clean
		return
	end
	if clean ~= state.draft then
		state.draft = clean
		if not state.sending then
			state.said, state.loud = nil, false
		end
		state.dirty = true
	end
end

-- ── from frame to frame ─────────────────────────────────────────────────────

-- The next round has them. What they were writing goes, and what they had is not lost.
local function takenAlong()
	local text = trimmed()
	if not state.sending and (utf8.len(text) or #text) > WORTH then
		state.sending, state.sent = os.clock(), text
		fire({ text = text, face = if state.from == "Menu" then state.face else nil })
	end
	hide()
end

local function stepQuestion(dt: number)
	if state.paged then
		state.at += dt
		if state.at >= THANKED or ask("CutsceneController", "isRunning") == true then
			hide()
		end
		return
	end
	local free = menuIsFree()
	if not menuIsOpen() then
		-- A round has begun, or they went to another place.
		hide()
		return
	end
	if free == state.aside then
		state.aside = not free
		if state.aside then
			card:show(false)
			state.freeFor = 0
		end
	end
	if not free then
		return
	end
	state.freeFor += dt
	if state.freeFor < FREE_FOR then
		return
	end
	if not card.sheet.Visible then
		arrange()
		card:show(true, UiMotion.isReduced())
	end
	state.at += dt
	local lasts = if state.kind == "Ask"
		then ASKS
		elseif state.kind == "Thanks" and canWrite() then OFFERS
		else THANKED
	-- A controller's highlight was put on the offer for them, and it takes a moment more to see that.
	local at = GuiService.SelectedObject
	if lasts == OFFERS and at and at:IsDescendantOf(card.sheet) then
		lasts = OFFERS_PAD
	end
	if state.at >= lasts then
		hide()
	end
end

local function stepPage()
	if state.overMenu ~= menuIsOpen() then
		if state.overMenu then
			takenAlong()
			return
		end
		-- The round is over, and they are still writing: the menu is there when they are done.
		state.overMenu = true
	end
	if ask("CutsceneController", "isRunning") == true then
		takenAlong()
		return
	end
	if state.sending and os.clock() - state.sending > NO_ANSWER then
		onAnswer({ what = "Text", ok = false })
	end
	local seconds = secondsLeft()
	if seconds ~= state.seconds then
		state.seconds, state.dirty = seconds, true
	end
	if state.held then
		state.stillUntil = os.clock() + STILL * 0.5
		return
	end
	if os.clock() < state.stillUntil then
		return
	end
	local keys = if state.typing then keyboardTop() else 0
	if math.abs(keys - state.keys) > 0.5 then
		state.keys, state.dirty = keys, true
	end
end

local function stepStrip()
	if not strip.tape then
		return
	end
	local page, picked = ask("MainMenuController", "page")
	strip.tape:show(strip.fits and page == "Root" and picked ~= true)
end

local function frame(dt: number)
	stepStrip()
	if state.held and os.clock() - state.heldSince > HELD_MOST then
		state.held = false
	end
	if state.kind == nil then
		state.looked += dt
		if state.looked < LOOK_EVERY then
			return
		end
		local since = state.looked
		state.looked = 0
		lookForRound()
		if not state.due or not menuIsFree() then
			state.freeFor = 0
			return
		end
		state.freeFor += since
		if state.freeFor >= FREE_FOR then
			state.face, state.given, state.from, state.said = nil, false, "Round", nil
			show("Ask")
			asked()
			UiSound.play(AudioConfig.UI.PromptAppear)
		end
		return
	end
	if state.kind == "Write" then
		stepPage()
	else
		stepQuestion(dt)
	end
	if state.dirty and state.kind and (state.kind ~= "Write" or not state.held) then
		arrange()
	end
	if state.kind then
		card:step(dt)
	end
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ TELL SPACECASE201, from SETTINGS, from PAUSE and from the strip of tape on the menu. Not in the middle of a film:
     it would lie over it, and hand the controls back behind it. ]]
function FeedbackController:tell()
	if
		not FeedbackConfig.Enabled
		or not gui
		or FeedbackController:isOpen()
		or ask("CutsceneController", "isRunning") == true
	then
		return
	end
	if state.kind then
		hide()
	end
	state.from = "Menu"
	if not state.sending then
		state.face, state.given = nil, false
	end
	UiSound.play(AudioConfig.UI.MenuPage)
	show("Write")
	GamepadFocus.capture(card:first())
end

-- Whether the page for a line is up: a page over the round like any other (UI/Covering, UI/PauseController).
function FeedbackController:isOpen(): boolean
	return state.kind == "Write" or (state.kind == "Sent" and state.paged)
end

-- Whether he is asking, or saying his thanks, on the menu.
function FeedbackController:isAsking(): boolean
	return state.kind ~= nil and not FeedbackController:isOpen() and not state.aside
end

function FeedbackController:close()
	hide()
end

--[[ The menu says where its free ground is, between PLAY and the row of names, in its own px: on every change of the
     screen (MainMenuController.layoutColumns). With less than UITheme.Gunsmith.Tap and a little there is no strip. ]]
function FeedbackController:placeStrip(layer: Frame, left: number, top: number, bottom: number)
	if not FeedbackConfig.Enabled then
		return
	end
	local screen = TouchLayout.now()
	local tall = if screen.touch then math.max(screen.tap, UITheme.Gunsmith.Tap) else 44
	strip.fits = bottom - top >= math.max(tall + 8, 64)
	if not strip.tape then
		if not strip.fits then
			return
		end
		strip.tape = Paper.tape(layer, "Tell", 17, -1.1, trove, function()
			FeedbackController:tell()
		end)
		strip.tape:show(false)
	end
	local wide = strip.tape:set("TELL SPACECASE201", nil, "plain", 34)
	strip.tape.holder.Size = UDim2.fromOffset(wide, tall)
	strip.tape.holder.Position = UDim2.fromOffset(left + wide / 2 + 4, (top + bottom) / 2)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Feedback"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Menu + 1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")
	card = FeedbackCard.new(layer, trove, calls)

	trove:connect(card.box:GetPropertyChangedSignal("Text"), onText)
	trove:connect(card.box.Focused, function()
		state.typing, state.dirty = true, true
	end)
	trove:connect(card.box.FocusLost, function(enter: boolean)
		state.typing = false
		state.stillUntil = os.clock() + STILL
		card.edge.Transparency = 0.45
		if enter and state.kind == "Write" and trimmed() ~= "" then
			calls.send()
		end
	end)
	-- Somebody holding something down: the page stands still until they let go of it.
	for _, tape in { card.send, card.leave } do
		trove:connect(tape.holder.MouseButton1Down, function()
			state.held, state.heldSince = true, os.clock()
		end)
	end
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		local kind = input.UserInputType
		if
			kind == Enum.UserInputType.Touch
			or kind == Enum.UserInputType.MouseButton1
			or input.KeyCode == Enum.KeyCode.ButtonA
		then
			state.held = false
		end
	end)
	trove:add(WayBack.on(gui, function()
		calls.leave()
	end, function(): boolean
		return state.kind ~= nil and card.sheet.Visible
	end))
end

function FeedbackController:init()
	if FeedbackConfig.Enabled then
		build()
	end
end

function FeedbackController:start()
	if not FeedbackConfig.Enabled then
		return
	end
	trove:connect(Remotes.Event.FeedbackAnswer.OnClientEvent, onAnswer)
	trove:add(TouchLayout.onChanged(function()
		state.dirty = true
	end))
	trove:connect(RunService.Heartbeat, frame)
end

function FeedbackController:destroy()
	hide()
	trove:destroy()
end

Registry.register("FeedbackController", FeedbackController)

return FeedbackController
