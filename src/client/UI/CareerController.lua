--!nonstrict
--[[
	CareerController — the level, the day's and the week's quests, and the pass,
	on one screen.

	Built as its own module rather than as four more sections of
	MainMenuController, which scripts/audit.py already reports as "182 top-level
	locals, heading for Luau's 200-per-scope limit". The menu opens this the same
	way it opens the shop; everything about the panel's chrome comes from
	Widgets.panel and UITheme, so it is visibly the same game as the two screens
	beside it.

	── ONE SCREEN, NOT TABS ─────────────────────────────────────────────────────
	The quests and the pass are the same loop seen from two ends — quests are how
	Scrip arrives, the pass is where it goes — and putting them behind tabs would
	hide the connection at exactly the moment a player is deciding whether the
	grind is worth it. So: the banner says where you are, the left column says
	what to do today and this week, the right column says what it buys. Nothing
	is more than one glance away from the thing that justifies it.

	── IT ASKS AGAIN WHEN IT OPENS ──────────────────────────────────────────────
	Today's orders, this week's and CLAIMED all go out of date at midnight UTC
	with nobody having done anything, so every open asks the server for the
	truth (ProgressionController.ask) and draws it when it comes. The rows are
	the server's list, never this device's calendar, and are built again if the
	answer names different ones. A round that began before midnight is paid from
	the orders it began with, so mid-round those stay up and the caption over
	them says new ones are coming.

	── IT DECIDES NOTHING ───────────────────────────────────────────────────────
	Same rule as the shop. No number on this screen is computed from a purchase
	this client believes it made; the CLAIM button sends a request and the panel
	redraws when the server answers. ProgressionController is the mirror and even
	IT is not authoritative — see its header for the one number that is computed
	locally, and why that is safe.

	── IT FILLS IN ──────────────────────────────────────────────────────────────
	On open the XP bar fills from empty and the quest bars follow it down, and
	the streak's lit pips come on left to right. Banking today's pip
	with CLAIM TODAY punches it, flashes it and plays a pickup: the streak is the
	thing a player came back TODAY for. All of it lands on the numbers this
	screen always drew. A redraw while it is moving leaves a bar that is already
	heading for the right number alone, and writes the true value over any other.
	The moving parts are UI/ShopFloor's; under Reduce Motion everything is simply
	there.

	── CLAIMS LAND WHERE THEY ARE MADE ──────────────────────────────────────────
	A tier bought here is celebrated here: its row is banked in the streak
	pip's own vocabulary (ShopFloor.RowBank — UI.Pickup, the ClaimFlash, the
	ClaimPunch pop), the banner's callsign pops when the claim put it on, and
	the footer names what happened. AwardController holds its TIER and STREAK
	cards back while this is open, because they draw on the Award layer UNDER
	this panel: before, a claim's only answer was a card nobody could see.

	A claimed callsign is worn at once — except over an earned title, which the
	server leaves on (ProfileService.claimNextPassTier). The footer then says
	CLAIMED · PICK TO WEAR instead of NOW WORN, and nothing pops on the banner,
	because nothing on it changed.

	── WHO YOU ARE ──────────────────────────────────────────────────────────────
	Beside the level, the grade it puts the player in (RecordConfig.gradeFor)
	and the callsign or title they wear, in its accent (UI/ServiceTag's own
	title text, so this reads exactly as RANKS and the debrief do). Under the
	number, a 2-px rule in the grade's colour, the banner's version of the
	service-tag chip every other screen draws: the number is already here at
	display size, and a second copy of it in a box would only repeat it.

	── OVER A LIVE ROUND ────────────────────────────────────────────────────────
	Opened from the pause menu mid-round, the banner shows what the round has
	earned so far (ProgressionController.pendingRound) as a dim segment running
	on behind the XP fill, the words "+2,960 PENDING" or "LEVEL 8 AT ROUND
	END", and the Scrip it will pay beside the balance. All of it in this
	screen's pending colours, TextDim and AccentDim — the quest rows' rule —
	because none of it is banked until the round ends, and a player who leaves
	first is paid none of it. The bar follows the orders card's: once a whole
	level is pending the committed fill empties and the segment shows the way
	into the next one.

	── THE SERVICE RECORD ───────────────────────────────────────────────────────
	The right column is the pass or the record (UI/ServiceRecord), swapped by
	the footer toggle beside CLAIM. Each open shows the record once the pass is
	finished, and the pass before that, except that an open the menu's NEW
	TITLE / NEW MARK marker sent the player to lands on the record, which is
	what clears it. The first time the player picks one it is what every later
	open shows, for the rest of the session; the toggle then carries the
	marker's dot while the record has something new.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local Later = require(script.Parent.Later)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ServiceRecord = require(script.Parent.ServiceRecord)
local ServiceTag = require(script.Parent.ServiceTag)
local ShopFloor = require(script.Parent.ShopFloor)
local TabKeys = require(script.Parent.TabKeys)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local RECORD = UITheme.Record
local TAG = UITheme.ServiceTag
local TEXT = UITheme.TextSize

local player = Players.LocalPlayer

-- ── layout, in reference pixels ─────────────────────────────────────────────
--[[ The same two numbers the shop declares, and for the same reason: everything
     else — header, footer, rows, scrim, hairlines — comes from UITheme.Panel, so
     this screen tracks the rest of the interface without being told to. ]]
local PANEL_WIDTH = 860
local PANEL_MAX_HEIGHT = 620

local HEADER_HEIGHT = PANEL.HeaderHeight
local FOOTER_HEIGHT = PANEL.FooterHeight
local RULE_LIFT = 3

--[[ The banner across the top: level, the bar, and the Scrip balance. Tall
     enough for a display-size number, because the level IS the headline of this
     screen and setting it in body type would make the quests below look like the
     point. ]]
local BANNER_HEIGHT = 86

--[[ The split. A fraction rather than an offset so it survives a phone, where
     the whole panel is narrower — the shop's LIST_WIDTH does the same. ]]
local QUEST_WIDTH = 0.42

local COLUMN_GAP = 14
local SECTION_LABEL_HEIGHT = 20
-- The longer caption, SERVICE RECORD, is 60 wide, and LB and RB take 28 at either end.
local VIEW_ROW_WIDTH = 126

local QUEST_ROW_HEIGHT = 62

--[[ Where the week's caption sorts in the left column, with its rows after it:
     past the streak card at 0 and the day's quests, which count up from 1. ]]
local WEEK_ORDER = 100

local DAY_SECONDS = 86400

--[[
	The streak card, above today's orders.

	It sits at the top of the left column rather than on a screen of its own,
	because it is the same sentence as the quests underneath it: here is what
	today owes you. A separate panel would need its own button on the menu, and a
	daily reward behind two clicks is a daily reward most people never find.

	The height is fixed and every term is at an offset from the top of the card,
	on a phone as much as on a desktop. A seven-pip row that reflowed would be a
	row whose pips stopped reading as "seven", which is the only thing they are
	there to say.

	── AND THE BUTTON IS A TOUCH TARGET ────────────────────────────────────
	CLAIM TODAY was 38 reference pixels, which on a phone — where the whole
	panel is drawn at ScaleLayer's 0.75 floor — is 28.5 REAL pixels against
	this project's 42-pixel standard. It is now sized from PANEL.RowHeightTouch
	like every other control somebody presses, and the card grew to hold it.

	Unconditional rather than input-dependent, on the argument the main menu's
	NAV_HEIGHT already makes: the difference is invisible on a desktop, and a
	control that resizes when the input scheme changes is two layouts to keep
	working instead of one.
]]
local STREAK_BUTTON_HEIGHT = PANEL.RowHeightTouch
local STREAK_PIP_HEIGHT = 9
local STREAK_PIP_GAP = 4
--[[ Everything above the button, plus the button, plus its inset. Derived so
     the two cannot drift: a card sized by hand around a button that grew is how
     a CLAIM control ends up half outside the frame it lives in. ]]
local STREAK_REWARD_TOP = 28 + STREAK_PIP_HEIGHT + 6
local STREAK_CARD_HEIGHT = STREAK_REWARD_TOP + (TEXT.Small + 2) + 6 + STREAK_BUTTON_HEIGHT + 8

--[[
	A pass tier row, and the same row on a phone.

	34 was chosen against a mouse and is a real defect with a finger: the whole
	panel is drawn at ScaleLayer's 0.75 floor on a phone, so 34 reference pixels
	is 26 REAL ones — well under the 42 that PANEL.RowHeightTouch works out to,
	and these rows are stacked touching each other, so a mis-tap does not miss,
	it wears the wrong reward.

	Four panels in this interface already made this distinction. This one and the
	play panel did not, which is what happens when a screen is built without a
	phone in front of it.
]]
local TIER_ROW_HEIGHT = 34
local TIER_ROW_HEIGHT_TOUCH = PANEL.RowHeightTouch

--[[ The footer has to grow with the button in it. A CLAIM button that stayed
     30 reference pixels tall would be 22 real ones — half the standard, on the
     one control that spends a currency it took days to earn. ]]
--[[ Tall enough to HOLD a full-size button plus its inset, not merely to
     equal one. A 56-pixel footer with a button inset inside it yields a
     46-pixel button, which is 34 real pixels and still under the standard
     the footer grew for. ]]
local FOOTER_HEIGHT_TOUCH = PANEL.RowHeightTouch + 8

--[[ Where the two columns begin, under the header and the banner. A constant
     because every term in it is one — and because build() and applyTouchSizing
     both need it, and two copies of this sum would drift the moment the banner
     changed height. ]]
local BODY_TOP = HEADER_HEIGHT + LAYOUT.PanelPadding + BANNER_HEIGHT + LAYOUT.PanelPadding

--[[ How thick the XP and quest bars are. One number for both: they mean the same
     thing — how far through something you are — and drawing them at two weights
     would suggest they do not. ]]
local BAR_HEIGHT = 6

--[[ How long a message under the footer stays up. Long enough to read a refusal,
     short enough that it is gone before the player has decided what to do about
     it. ]]
local MESSAGE_SECONDS = 3.2

--[[ The footer's two buttons, right to left: CLAIM, then the view toggle
     (UITheme.Record.ToggleWidth), a padding apart. The hint gets what is left
     of Record.HintWidth of the panel once both are placed; on a phone that is
     285-344 px, and the longest message wraps to two lines of the touch
     footer's three. ]]
local CLAIM_WIDTH = 200
local BUTTON_GAP = LAYOUT.PanelPadding

--[[ The level number's box, and the grade rule under it: the digits' baseline
     falls at about y 60-67 of the banner (Oswald's line box at Display size,
     measured from the font file), so a rule two below the box clears them and
     still sits twelve px above the banner's bottom edge. ]]
local LEVEL_TOP = 16
local LEVEL_RULE_TOP = LEVEL_TOP + TEXT.Display + 2

--[[ The grade-and-callsign line beside the level. Anchored on its left middle
     so the claim's pop grows out of its first letter and stays clear of the XP
     bar under it: 1.6 times 19 px about y 23.5 spans y 8-39, and the bar is at
     44. ]]
local SUB_TOP = 14
local SUB_HEIGHT = TEXT.Body + 2
local SUB_SEPARATOR = "  ·  "

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 200)

local CareerController = {}

local trove = Trove.new()

local gui: ScreenGui
local furnish: () -> ()
local panel: Frame
local levelLabel: TextLabel
--[[ The 2-px rule under the level number, in the grade's colour, as wide as
     the number. ]]
local levelRule: Frame
local levelSub: TextLabel
-- levelSub's pop, for a claim that puts a callsign on.
local levelPop: ShopFloor.Pop
local xpFill: Frame
--[[ The round in progress, behind xpFill: AccentDim from the bar's start to
     where the pending XP would take it. Empty outside a live round. ]]
local pendingFill: Frame
local xpLabel: TextLabel
local scripCaption: TextLabel
local scripLabel: TextLabel
local streakLabel: TextLabel
local streakReward: TextLabel
local streakButton: TextButton
local streakButtonLabel: TextLabel
--[[ The seven rungs, in order. The SET never changes the way the quest set
     does — it is always seven — so these are written into rather than destroyed
     and rebuilt. ShopFloor draws them and lights them; refreshStreak says what
     each one is. ]]
local streakPips: ShopFloor.Pips
local questHolder: ScrollingFrame
local questCaption: TextLabel
local weekCaption: TextLabel
local viewRow: Frame
local passCaption: TextLabel
local tierList: ScrollingFrame
-- The service record, in the tier list's rect. See UI/ServiceRecord.
local record: any
local claimButton: TextButton
local claimLabel: TextLabel
local toggleButton: TextButton
local toggleLabel: TextLabel
local footRule: Frame
local hint: TextLabel

local state = {
	open = false,
	suppressed = false,
	messageUntil = 0,
	firstRow = nil :: GuiButton?,
	--[[ What the right column shows: "pass" or "record". `chosen` is the
	     player's own pick, nil until they first press the toggle and then kept
	     for the session; until then each open picks (see defaultView). ]]
	view = "pass",
	chosen = nil :: string?,
	--[[ Set when CLAIM TODAY's request goes out, and spent on the first redraw
	     the server's answer to it makes — see refreshStreak. Dropped if the
	     claim ends any other way. ]]
	claimArmed = false,
	--[[ ProgressionAwarded has said today was paid, and the sync that draws it
	     banked has not landed yet. See the awarded handler in start. ]]
	claimPaid = false,
	--[[ What the daily drop turned out to be, "+$300", once today was claimed
	     on this open of the screen. "" otherwise. ]]
	dropped = "",
}

--[[ Owned here rather than shared, because these screens nest: this one opens
     over a live round from the pause menu, and a shared slot would have the
     inner screen hand back the outer screen's camera. Written by FreeCursor. ]]
local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

--[[ The day's quests and then the week's, in one list. Kept so `refresh` can
     write into them rather than tearing the column down, which would drop a
     controller's selection every time a kill landed. `id` is the quest the row
     was built for, which is how refreshQuests knows a new day or week has come.
     `tween` is the open's fill, while it runs, and `goal` where the bar was last
     drawn, which is where that fill is going. ]]
type QuestRow = {
	id: string,
	fill: Frame,
	count: TextLabel,
	text: TextLabel,
	tween: Tween?,
	goal: number?,
}
local questRows: { QuestRow } = {}
--[[ The XP bar's fill from the open, while it runs, and where the bar was last
     drawn. Whatever writes another number there cancels it first: see
     refreshBanner. ]]
local xpTween: Tween? = nil
local xpGoal = 0
--[[ `bank` is the row's claim landing (ShopFloor.RowBank): a wash under the
     row and a pop on its name. ]]
type TierRow = {
	button: TextButton,
	name: TextLabel,
	cost: TextLabel,
	mark: Frame,
	bank: ShopFloor.RowBank,
}
local tierRows: { TierRow } = {}

-- ── small helpers ───────────────────────────────────────────────────────────

local function progression()
	return Registry.find("ProgressionController")
end

local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

--[[
	Everything this panel has to take off the game while it is up.

	It did not need any of this when it only opened from the main menu — the menu
	had already suppressed the round, exactly as the shop relies on. The pause
	menu changed that: CAREER now opens over a live first-person round, where the
	mouse is locked to the middle of the screen and nothing on this panel can be
	clicked. Modelled on SettingsController, which has opened over a round from
	the start and got this right.
]]
local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	-- With PAUSED over this they are off for it as well, and its to give back.
	local pause = Registry.find("PauseController")
	if not value and pause and pause:isOpen() then
		return
	end
	callController("InputController", "setEnabled", not value)
	callController("CrosshairController", "setVisible", not value)
	callController("PromptController", "setEnabled", not value)
	callController("TouchController", "setVisible", not value)
end

--[[ The cursor, unconditionally — NOT conditional on the menu being open the way
     suppression is. The menu can close underneath this panel, which hands the
     camera back to a live survivor and pins the cursor to the middle of a screen
     that is still up. ]]
local function claimCursor(value: boolean)
	if value then
		FreeCursor.take(restore)
	else
		FreeCursor.giveBack(restore)
	end
end

--[[ The scheme, asked at layout time rather than remembered. A player who picks
     up a phone-sized window or plugs in a keyboard mid-session gets the right
     targets on the next open — SettingsController rebuilds its rows for exactly
     this reason. ]]
local function isTouch(): boolean
	local input = Registry.find("InputController")
	if not input or typeof(input.isTouchScheme) ~= "function" then
		return false
	end
	local ok, touch = pcall(input.isTouchScheme, input)
	return ok and touch == true
end

local function footerHeight(): number
	return if isTouch() then FOOTER_HEIGHT_TOUCH else FOOTER_HEIGHT
end

local function menuIsOpen(): boolean
	local menu = Registry.find("MainMenuController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

--[[ Thousands separators. A five-figure Scrip balance set solid is a number
     nobody reads, and this interface has no other place that formats one. ]]
local function commas(value: number): string
	local text = tostring(math.max(math.floor(value), 0))
	local out = text
	while true do
		local replaced: number
		out, replaced = string.gsub(out, "^(%-?%d+)(%d%d%d)", "%1,%2")
		if replaced == 0 then
			break
		end
	end
	return out
end

local function scripText(value: number): string
	return ProgressionConfig.CurrencySymbol .. " " .. commas(value)
end

--[[ What an order pays: "+400 XP ◈ 40", and only the XP for one that pays no
     Scrip, because "◈ 0" reads as a prize that was taken away. ]]
local function rewardText(quest: ProgressionConfig.Quest, gap: string): string
	local text = "+" .. commas(quest.xp) .. " XP"
	return if quest.scrip > 0 then text .. gap .. scripText(quest.scrip) else text
end

--[[ A daily drop as the amount it adds: "+$300" or "+◈ 5". "" for nothing, and
     for a server that did not say. ]]
local function dropText(drop: any): string
	if typeof(drop) ~= "table" then
		return ""
	end
	local parts = {}
	local dollars, scrip = tonumber(drop.dollars) or 0, tonumber(drop.scrip) or 0
	if dollars > 0 then
		table.insert(parts, EconomyConfig.Symbol .. commas(dollars))
	end
	if scrip > 0 then
		table.insert(parts, scripText(scrip))
	end
	return if #parts > 0 then "+" .. table.concat(parts, " ") else ""
end

--[[ A run of RichText in `color`. Everything this screen tints is a number, a
     fixed word or a grade label, none of which can hold a reserved character;
     a worn callsign goes through ServiceTag.titleText, which escapes. ]]
local function tint(text: string, color: Color3): string
	return string.format(
		'<font color="#%02X%02X%02X">%s</font>',
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5),
		text
	)
end

--[[ How wide the level number is set, so the grade rule under it is exactly as
     wide. Two hundred strings at most, so every real measurement is kept; one
     TextService would not give is guessed at half an em a figure (Oswald's run
     0.39-0.5) and asked again next time. ]]
local numberWidths: { [string]: number } = {}
local function numberWidth(text: string): number
	local cached = numberWidths[text]
	if cached then
		return cached
	end
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, TEXT.Display, FONT.Display, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" then
		local measured = math.ceil(bounds.X)
		numberWidths[text] = measured
		return measured
	end
	return math.ceil(#text * TEXT.Display * 0.5)
end

--[[ The grade's colour for the rule: its chip's outline, else its fill. Outline
     first so a promotion never dims the rule — LANTERN's fill is AccentDim,
     darker than the Accent outline TORCH wore — and the sequence runs TextDim,
     TextSecondary, Accent, Accent, Accent, AccentBright, TextPrimary. ]]
local function gradeColor(grade: RecordConfig.Grade): Color3
	local style = (TAG.Grades :: any)[grade.id]
	if style then
		return style.stroke or style.fill or style.text or COLOR.TextDim
	end
	return COLOR.TextDim
end

local function showMessage(text: string, color: Color3)
	hint.Text = text
	hint.TextColor3 = color
	state.messageUntil = os.clock() + MESSAGE_SECONDS
end

--[[ What a refusal from the server actually means, in words. The server sends a
     short reason code rather than a sentence, so that the sentence can be
     changed here without a server deploy. ]]
local function claimRefusal(reason: string): string
	if reason == "cost" then
		return "NOT ENOUGH " .. ProgressionConfig.CurrencyName .. "."
	end
	if reason == "complete" then
		return "THE TRACK IS FINISHED. NOTHING LEFT TO CLAIM."
	end
	if reason == "notready" then
		return "PROFILE STILL LOADING."
	end
	return "COULD NOT CLAIM THAT TIER."
end

-- ── drawing ─────────────────────────────────────────────────────────────────

local function refreshBanner()
	local store = progression()
	if not store then
		return
	end

	local level, into, cost = store:getLevelProgress()
	--[[ The round in progress, or nil outside a live one. While there is one
	     the number drawn is the level pendingRound counted its levels from, as
	     on the orders card, so "7" and "LEVEL 8 AT ROUND END" cannot disagree.
	     It is the Level attribute's number too, except in the moment a code's
	     XP grant has moved the attribute ahead of the last sync. ]]
	local pending = if typeof(store.pendingRound) == "function" then store:pendingRound() else nil
	local levels = if pending then pending.levels else 0
	if pending then
		level = pending.level - levels
	end
	levelLabel.Text = tostring(level)

	local _, grade = RecordConfig.gradeFor(level)
	levelRule.BackgroundColor3 = gradeColor(grade)
	levelRule.Size = UDim2.fromOffset(numberWidth(tostring(level)), LAYOUT.BorderThickness)

	--[[ A finished curve reports a cost of 0 — see ProgressionConfig.resolve.
	     Dividing by it would be inf, and a bar at inf draws as a bar at zero,
	     which is the most confusing possible way to show a maxed level.

	     The pending segment runs from the bar's start to where the round would
	     take it; the committed fill draws over its first part. Once a whole
	     level is pending the committed fill empties and the segment shows the
	     way into the level after — the bar the player will come back to. Full
	     at MAX LEVEL, committed or pending. ]]
	local committed = if cost > 0 then math.clamp(into / cost, 0, 1) else 1
	local ahead = 0
	if pending then
		ahead = if pending.cost > 0 then math.clamp(pending.into / pending.cost, 0, 1) else 1
		if levels > 0 then
			committed = 0
		end
	end
	--[[ The open's fill is left to land while it is still heading for the right
	     number: every open asks the server for a fresh sync, and the answer
	     comes back in the middle of the cascade, nearly always with nothing new
	     in it. With another number the fill stops first. Left running, its tail
	     would drag the bar back over what this has just drawn. ]]
	if xpTween and xpGoal ~= committed then
		xpTween:Cancel()
		xpTween = nil
	end
	if not xpTween then
		Widgets.setFill(xpFill, committed, BAR_HEIGHT)
	end
	xpGoal = committed
	Widgets.setFill(pendingFill, ahead, BAR_HEIGHT)

	local banked = if cost <= 0 then "MAX LEVEL" else commas(into) .. " / " .. commas(cost) .. " XP"
	if pending and pending.xp > 0 then
		--[[ The banked half in the label's own colour, everything the round has
		     not banked in TextDim, and every pending figure says PENDING or AT
		     ROUND END in words: colour alone is not a promise anybody reads. ]]
		local tail = " · +" .. commas(pending.xp) .. " PENDING"
		xpLabel.Text = if levels > 0
			then tint(string.format("LEVEL %d AT ROUND END", pending.level) .. tail, COLOR.TextDim)
			else banked .. tint(tail, COLOR.TextDim)
	else
		xpLabel.Text = banked
	end
	scripCaption.Text = if pending and pending.scrip > 0
		then ProgressionConfig.CurrencyName .. " · +" .. commas(pending.scrip) .. " PENDING"
		else ProgressionConfig.CurrencyName

	--[[ "TORCH  ·  STEADY HAND": the grade dim, then the worn callsign or
	     earned title in its accent, else in the line's own Accent. ServiceTag
	     resolves it, so a title arrives with its mark and RichText escaped. ]]
	local title = ServiceTag.titleText(ServiceTag.read(player), nil, COLOR.Accent)
	levelSub.Text = tint(grade.label .. SUB_SEPARATOR, COLOR.TextDim)
		.. (if title ~= "" then title else tint("NO CALLSIGN", COLOR.TextDim))

	scripLabel.Text = scripText(store:getScrip())
end

--[[
	The streak card.

	Everything drawn here comes off one server-supplied row — see
	ProgressionController.getLogin. `streak` is what today's claim would make it,
	not what is banked, so a player on six days with today unclaimed is shown a
	lit seventh pip and the seventh reward: the thing they are about to get,
	rather than the thing they already have.
]]
local function refreshStreak()
	local store = progression()
	if not store then
		return
	end

	local login = store:getLogin()
	local rung = ProgressionConfig.loginReward(login.streak).day
	local pending = store:canClaimLogin()

	streakLabel.Text = if login.streak > 0
		then string.format("DAY %d OF 7   ·   %d-DAY STREAK", rung, login.streak)
		else "DAY 1 OF 7"

	for index = 1, streakPips:count() do
		--[[ Three states, and the middle one is the point of the card: days
		     already banked, the one on offer right now, and the ones still to
		     come. A card that only knew "done" and "not done" would light the
		     same pip whether the player had claimed today or merely could. ]]
		local look: ShopFloor.Look = if index < rung or (index == rung and not pending)
			then "Banked"
			elseif index == rung then "Offer"
			else "Ahead"
		streakPips:set(index, look)
	end

	--[[
		The claim landing: the first redraw with nothing in flight whose row says
		nothing is owed today. Read off the server's answer, never off a pip's
		look. The look changes at the click — claimLogin marks the request in
		flight and redraws before it returns, and a rung drawn against a claim in
		flight is drawn banked — so a test for today's pip turning from on offer
		to banked found the turn already taken by the time anything was armed,
		and the celebration never played once.

		The pip is the row's own rung, which is the one that was on offer: the
		streak a row carries is what claiming would make it, so a claim landing
		does not move it. A refusal is answered by the same sync, owing nothing,
		and celebrates too: in practice it is a second press after the first
		claim's answer outlived the timeout below, so today is banked either way.
	]]
	if state.claimArmed and not store:isLoginPending() then
		if not login.pending then
			state.claimArmed = false
			state.claimPaid = false
			streakPips:bank(rung)
		elseif not state.claimPaid then
			--[[ Nothing answered — the request's own timeout has given the
			     button back — so a later answer is not this claim's to
			     celebrate. Unless the award said it was paid: then this is the
			     redraw between that and its sync, still on the old row. ]]
			state.claimArmed = false
		end
	end

	--[[ The rung's own reward, and the drop beside it: that there is one while
	     today is still to be claimed, and what it was once it has been. A later
	     open says neither, because the server does not keep what it was. ]]
	local reward =
		string.format("%s%s   %s", EconomyConfig.Symbol, commas(login.dollars), scripText(login.scrip))
	if login.pending then
		reward ..= "   + DAILY DROP"
	elseif state.dropped ~= "" then
		reward ..= "   DAILY DROP " .. state.dropped
	end
	streakReward.Text = reward

	if store:isLoginPending() then
		streakButtonLabel.Text = "CLAIMING…"
		streakButtonLabel.TextColor3 = COLOR.TextDim
		streakButton.Active = false
	elseif pending then
		streakButtonLabel.Text = "CLAIM TODAY"
		streakButtonLabel.TextColor3 = COLOR.TextPrimary
		streakButton.Active = true
	else
		--[[ Deliberately not "COME BACK TOMORROW". The rollover is UTC midnight
		     and for most of the world that is not tomorrow — it is later today,
		     or it was an hour ago. Saying "claimed" is true everywhere. ]]
		streakButtonLabel.Text = "CLAIMED"
		streakButtonLabel.TextColor3 = COLOR.TextDim
		--[[ Still pressable, dimmed. An inactive GuiButton does not fire
		     Activated, so the "already claimed" line its handler exists to say
		     could never show. Only an in-flight claim goes properly dead. ]]
		streakButton.Active = true
	end
end

local function buildQuestRow(name: string, order: number, quest: ProgressionConfig.Quest)
	local row = Widgets.frame(questHolder, name, COLOR.PanelRaised, PANEL.RaisedFill)
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, QUEST_ROW_HEIGHT)
	Widgets.edge(row, SHAPE.Row)
	Widgets.stripe(row, "Edge", COLOR.Border)
	local left = Widgets.StripeText
	local across = -(left + LAYOUT.PanelPadding)

	local text = Widgets.label(row, "Text", FONT.Body, TEXT.Body, COLOR.TextPrimary)
	text.Position = UDim2.fromOffset(left, 8)
	text.Size = UDim2.new(1, across, 0, TEXT.Body + 4)
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.Text = quest.text

	local track = Widgets.frame(row, "Track", COLOR.Background, 0.25)
	track.Position = UDim2.fromOffset(left, 32)
	track.Size = UDim2.new(1, across, 0, BAR_HEIGHT)
	Widgets.round(track)
	local fill = Widgets.frame(track, "Fill", COLOR.TextSecondary, 0)
	Widgets.round(fill)
	Widgets.setFill(fill, 0, BAR_HEIGHT)

	local count = Widgets.label(row, "Count", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
	count.Position = UDim2.fromOffset(left, 32 + BAR_HEIGHT + 4)
	count.Size = UDim2.new(1, across, 0, TEXT.Small + 2)
	count.Text = ""

	-- What an order for teammates asks of somebody who has none.
	local alone = ProgressionConfig.aloneText(quest)
	if alone then
		row.Size += UDim2.fromOffset(0, TEXT.Small + 4)
		local line = Widgets.label(row, "Alone", FONT.Body, TEXT.Small, COLOR.TextSecondary)
		line.Position = count.Position + UDim2.fromOffset(0, TEXT.Small + 4)
		line.Size = count.Size
		line.TextTruncate = Enum.TextTruncate.AtEnd
		line.Text = alone
	end

	table.insert(questRows, { id = quest.id, fill = fill, count = count, text = text })
end

--[[ Every order row, from the server's list. Rebuilt rather than written into,
     because the SET changes at midnight and a row holding yesterday's quest text
     with today's counter behind it is worse than a rebuild nobody sees. ]]
local function buildQuests()
	-- An open's fills stop before the rows they fill are destroyed under them.
	for _, row in questRows do
		local tween = row.tween
		if tween then
			tween:Cancel()
		end
	end
	table.clear(questRows)
	for _, child in questHolder:GetChildren() do
		--[[ By NAME, not by class. The streak card is a Frame in this same
		     scroller now, and a midnight rebuild that swept every Frame would
		     take it with the quests — leaving a column with no card and every
		     reference in refreshStreak pointing at a destroyed instance. ]]
		if child:IsA("Frame") and string.sub(child.Name, 1, 5) == "Quest" then
			child:Destroy()
		end
	end

	local store = progression()
	if not store then
		return
	end
	for index, view in store:questView() do
		buildQuestRow("Quest" .. index, index, view.quest)
	end
	for index, view in store:weeklyView() do
		buildQuestRow("QuestWeek" .. index, WEEK_ORDER + index, view.quest)
	end
end

--[[ How long the week's orders have left. Days while there are any, then hours:
     "ENDS IN 0 DAYS" is Sunday saying it is already over. In as few words as each
     can be said in, because weekPrize goes on the end of the same line. ]]
local function weekText(): string
	local left = ProgressionConfig.weekLeft(Workspace:GetServerTimeNow())
	local days, hours = left // DAY_SECONDS, left // 3600
	if days >= 1 then
		return string.format("THIS WEEK  ·  ENDS IN %d DAY%s", days, if days == 1 then "" else "S")
	elseif hours >= 1 then
		return string.format("THIS WEEK  ·  ENDS IN %d HOUR%s", hours, if hours == 1 then "" else "S")
	end
	return "THIS WEEK  ·  ENDS THIS HOUR"
end

--[[ The title that finishing all three of the week's orders would earn, for the end
     of that line: "" in a week that earns none, and once they are finished. A
     week's order looks like a bigger daily, and what is really behind it, titles
     nothing else in the game gives, was only said at the foot of the record. ]]
local function weekPrize(store: any): string
	for _, view in store:weeklyView() do
		if not view.complete then
			local weeks = ProgressionConfig.statOf(store:getLifetime(), "weeklies")
			local title = RecordConfig.titleAt("weeklies", weeks + 1)
			return if title then "  ·  ALL 3 EARN " .. RecordConfig.EarnedMark .. title.label else ""
		end
	end
	return ""
end

local function refreshQuests()
	local store = progression()
	if not store then
		return
	end

	--[[ The caption over the column says that the week's orders are in it: the
	     day's four fill it to the bottom, on a computer and a tablet alike, so
	     nothing else would. ]]
	local dayKept, weekKept = store:ordersKept()
	questCaption.Text = if dayKept
		then "TODAY  ·  NEW ORDERS AFTER THIS ROUND"
		else "TODAY  ·  WEEKLY ORDERS BELOW"
	weekCaption.Text = if weekKept
		then "THE WEEK  ·  NEW ORDERS AFTER THIS ROUND"
		else weekText() .. weekPrize(store)

	local views = store:questView()
	for _, view in store:weeklyView() do
		table.insert(views, view)
	end
	--[[ Other orders than the rows were built for: the day or the week has
	     turned since, and the server has just said so. ]]
	local same = #views == #questRows
	for index, view in views do
		same = same and questRows[index].id == view.quest.id
	end
	if not same then
		buildQuests()
	end

	for index, view in views do
		local row = questRows[index]
		if not row then
			break
		end
		local quest = view.quest
		row.text.Text = quest.text
		-- The open's fill gives way to a number it was not filling to, as the XP bar's does.
		local share = math.clamp(view.progress / quest.target, 0, 1)
		local tween = row.tween
		if tween and row.goal ~= share then
			tween:Cancel()
			row.tween = nil
		end
		if not row.tween then
			Widgets.setFill(row.fill, share, BAR_HEIGHT)
		end
		row.goal = share

		if view.complete and view.pending then
			--[[ Finished this round and not paid until it ends. The banner's
			     +N PENDING already counts it, so the row says the same thing in
			     the same colours: a player who leaves before the bell never
			     banks it, and a banked-looking DONE would have promised it. ]]
			row.count.Text = "DONE  " .. rewardText(quest, "  ") .. "  PENDING"
			row.count.TextColor3 = COLOR.TextDim
			row.fill.BackgroundColor3 = COLOR.AccentDim
			row.text.TextColor3 = COLOR.TextSecondary
		elseif view.complete then
			row.count.Text = "DONE  " .. rewardText(quest, "  ")
			row.count.TextColor3 = COLOR.Accent
			row.fill.BackgroundColor3 = COLOR.Accent
			row.text.TextColor3 = COLOR.TextSecondary
		else
			--[[ The reward on the row before it is reached, so an order says
			     what it is worth while there is still time to go after it. ]]
			row.count.Text = string.format(
				"%s / %s · %s",
				commas(view.progress),
				commas(quest.target),
				rewardText(quest, " ")
			)
			--[[ Dimmer while part of the number is this round's and has not been
			     written down yet. "You have done this" and "you will have done
			     this when the round ends" are different promises and the screen
			     should not make them in the same colour. ]]
			row.count.TextColor3 = if view.pending then COLOR.TextDim else COLOR.TextSecondary
			row.fill.BackgroundColor3 = if view.pending then COLOR.AccentDim else COLOR.TextSecondary
			row.text.TextColor3 = COLOR.TextPrimary
		end
	end
end

local function refreshTiers()
	local store = progression()
	if not store then
		return
	end
	local claimed = store:getPassTier()
	local callsign, accent = store:getWorn()

	for index, row in tierRows do
		local reward = ProgressionConfig.PassTrack[index]
		local worn = (reward.kind == "Accent" and accent == reward.id)
			or (reward.kind == "Callsign" and callsign == reward.id)
		local swatch = if reward.kind == "Accent" then reward.color else nil

		row.name.Text = string.format("%02d  %s", index, reward.label)

		if index <= claimed then
			--[[ Accents preview themselves. A colour reward whose row is drawn in
			     the interface's own text colour is a colour reward you cannot see
			     until you wear it. ]]
			row.name.TextColor3 = if reward.kind == "Accent" and reward.color
				then reward.color
				else COLOR.TextPrimary
			row.cost.Text = if worn then "WORN" else "OWNED"
			row.cost.TextColor3 = if worn then COLOR.Accent else COLOR.TextDim
			row.mark.BackgroundColor3 = if worn then COLOR.Accent else COLOR.Border
			row.mark.BackgroundTransparency = 0
			row.button.Active = true
		elseif index == claimed + 1 then
			row.name.TextColor3 = COLOR.TextPrimary
			row.cost.Text = scripText(ProgressionConfig.passCost(index))
			row.cost.TextColor3 = if store:getScrip() >= ProgressionConfig.passCost(index)
				then COLOR.Accent
				else COLOR.TextDim
			--[[ An accent not yet bought shows its colour on the row's edge, full
			     on the next tier and faint further on, so a player can see what
			     they are saving for before they have it. The name stays in the
			     interface's colours: a colour you can wear is the claimed row's
			     preview, not this one's. ]]
			row.mark.BackgroundColor3 = if swatch then swatch else COLOR.Accent
			row.mark.BackgroundTransparency = 0
			row.button.Active = true
		else
			row.name.TextColor3 = COLOR.TextDim
			row.cost.Text = scripText(ProgressionConfig.passCost(index))
			row.cost.TextColor3 = COLOR.TextDim
			row.mark.BackgroundColor3 = if swatch then swatch else COLOR.Border
			row.mark.BackgroundTransparency = 0.6
			row.button.Active = false
		end
	end
end

local function refreshClaim()
	local store = progression()
	if not store then
		return
	end

	local reward, cost = store:nextTier()
	if not reward then
		claimLabel.Text = "TRACK COMPLETE"
		claimLabel.TextColor3 = COLOR.TextDim
		-- Pressable so the handler can say why; see the streak button.
		claimButton.Active = true
		return
	end

	if store:isClaimPending() then
		claimLabel.Text = "CLAIMING…"
		claimLabel.TextColor3 = COLOR.TextDim
		claimButton.Active = false
		return
	end

	local scrip = store:getScrip()
	if scrip >= cost then
		claimLabel.Text = "CLAIM  " .. scripText(cost)
		claimLabel.TextColor3 = COLOR.TextPrimary
	else
		--[[ Short, it says by how much and for which tier — the goal, in the
		     place the player looks to reach it — rather than a price to do the
		     subtraction against. ]]
		claimLabel.Text =
			string.format("TIER %02d · %s SHORT", store:getPassTier() + 1, scripText(cost - scrip))
		claimLabel.TextColor3 = COLOR.TextDim
	end
	-- Pressable when short too: the handler answers with how much more.
	claimButton.Active = true
end

--[[
	The footer, from the right: CLAIM, the view toggle beside it, and the hint
	in what is left. Here rather than in applyTouchSizing alone because the
	hint's width follows the panel's, which changes with the viewport.

	The hint is Record.HintWidth of the panel, never past the toggle, and wraps.
	At every phone width the longest message fits at Small in two lines of the
	touch footer's three; below a phone's width (a desktop window under about
	650 reference px) it shrinks toward Tiny rather than spill out of the
	footer — see build.
]]
local function layoutFooter()
	if not (panel and footRule and hint and claimButton and toggleButton) then
		return
	end
	local touch = isTouch()
	local foot = footerHeight()
	--[[ The full touch height on a phone, inset only on a desktop where the
	     pointer is exact. ]]
	local buttonHeight = if touch then PANEL.RowHeightTouch else foot - 10
	-- A gap over the buttons, which have a line of their own.
	footRule.Position = UDim2.new(0, 0, 1, -foot - RULE_LIFT)
	claimButton.Size = UDim2.fromOffset(CLAIM_WIDTH, buttonHeight)
	toggleButton.Size = UDim2.fromOffset(RECORD.ToggleWidth, buttonHeight)

	local width = panel.Size.X.Offset
	local room = width - (LAYOUT.PanelPadding * 2 + CLAIM_WIDTH + RECORD.ToggleWidth + BUTTON_GAP * 2)
	hint.Size = UDim2.fromOffset(math.max(math.min(RECORD.HintWidth * width, room), 0), foot)
end

--[[ Everything whose size depends on the input scheme, applied together. Called
     from build so the first frame is right, and from open so a scheme change
     between two openings is picked up. ]]
local function applyTouchSizing()
	local touch = isTouch()
	local rowHeight = if touch then TIER_ROW_HEIGHT_TOUCH else TIER_ROW_HEIGHT
	for _, row in tierRows do
		row.button.Size = UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, rowHeight)
	end
	if record then
		record:setTouch(touch)
	end

	local foot = footerHeight()
	layoutFooter()
	if tierList then
		tierList.Size = UDim2.new(
			1 - QUEST_WIDTH,
			-(LAYOUT.PanelPadding * 2 + COLUMN_GAP),
			1,
			-(BODY_TOP + foot + LAYOUT.PanelPadding + SECTION_LABEL_HEIGHT)
		)
	end
	if record then
		--[[ The tier list's rect plus the caption row above it, which the
		     record's counts share with the column caption. ]]
		record.root.Size = UDim2.new(
			1 - QUEST_WIDTH,
			-(LAYOUT.PanelPadding * 2 + COLUMN_GAP),
			1,
			-(BODY_TOP + foot + LAYOUT.PanelPadding)
		)
	end
	if questHolder then
		questHolder.Size = UDim2.new(
			QUEST_WIDTH,
			-LAYOUT.PanelPadding,
			1,
			-(BODY_TOP + foot + LAYOUT.PanelPadding + SECTION_LABEL_HEIGHT)
		)
	end
end

--[[ What the footer says on the pass when nothing else is being said: how
     to wear a tier, led by when the next one comes within reach once this
     session has paid a round to measure by (GoalBook.rounds). Nothing is
     promised before then — an estimate needs a rate, and a guess from the
     economy model would be wrong for everyone who does not play like it. ]]
local function passHint(store: any): string
	local wear = "PICK A CLAIMED TIER TO WEAR IT"
	local reward, cost = store:nextTier()
	local short = cost - store:getScrip()
	local goals = Registry.find("GoalBook")
	if not reward or short <= 0 or not goals or typeof(goals.rounds) ~= "function" then
		return wear
	end
	local rounds = goals.rounds("scrip", short)
	if typeof(rounds) ~= "number" then
		return wear
	end
	return string.format(
		"TIER %02d IN ~%d ROUND%s · %s",
		store:getPassTier() + 1,
		rounds,
		if rounds == 1 then "" else "S",
		wear
	)
end

local function refresh()
	if not state.open then
		return
	end
	refreshBanner()
	refreshStreak()
	refreshQuests()
	refreshTiers()
	refreshClaim()

	if os.clock() >= state.messageUntil then
		local store = progression()
		local onRecord = state.view == "record"
		if store and store:isDegraded() then
			--[[ Said on this screen and not only in the shop. Scrip spent against
			     a profile that will not save is Scrip gone at the next join, and
			     the pass is the slowest thing in the game to earn back. On the
			     record it is the counters: a degraded profile never folds a
			     round into its lifetime row, so nothing played now will show. ]]
			hint.Text = if onRecord
				then "OFFLINE — THIS SESSION IS NOT RECORDED"
				else "OFFLINE — NOTHING EARNED THIS SESSION WILL BE SAVED"
			hint.TextColor3 = COLOR.Warning
		else
			hint.Text = if onRecord
				then "PICK AN EARNED TITLE TO WEAR IT"
				elseif store then passHint(store)
				else "PICK A CLAIMED TIER TO WEAR IT"
			hint.TextColor3 = COLOR.TextDim
		end
	end

	--[[ The toggle carries the menu marker's dot while the record has something
	     new, so a player whose pick for the session is the pass can still see
	     where NEW TITLE / NEW MARK leads. Here rather than in applyView, because
	     a sync can earn a mark while the panel is open. ]]
	if state.view ~= "record" then
		local store = progression()
		local mark, title = false, false
		if store and typeof(store.newMarks) == "function" then
			mark, title = store:newMarks()
		end
		toggleLabel.Text = if mark or title then "SERVICE RECORD  •" else "SERVICE RECORD"
	end

	--[[ Last: on screen, the record puts out the menu's NEW MARK, which fires
	     `changed`, and this redraws from inside that. ]]
	if record then
		record:refresh()
	end
end

--[[ The right column shows `view`: the pass's tier list or the record, with
     the caption over it and the toggle's label following. Draws nothing; the
     caller refreshes. ]]
local function applyView(view: string)
	state.view = view
	local onRecord = view == "record"
	tierList.Visible = not onRecord
	record:setVisible(onRecord)
	passCaption.Text = if onRecord then "SERVICE RECORD" else "THE PASS"
	toggleLabel.Text = if onRecord then "THE PASS" else "SERVICE RECORD"
end

--[[ The other view, by the toggle or by a controller's bumpers. The player's pick is
     kept for the session: from here on every open shows what they last chose rather
     than what defaultView would. ]]
local function switchView()
	state.chosen = if state.view == "record" then "pass" else "record"
	applyView(state.chosen)
	refresh()
	if state.view == "record" then
		record:fillIn()
	end
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

--[[ Where a pad lands on a view: on the first tier, or on the toggle when the record
     is up. The record's first title sits below all of its ladders, and selecting it
     would scroll them out of sight. ]]
local function viewLanding(): GuiButton?
	return if state.view == "record" then toggleButton else state.firstRow
end

--[[ The view an open starts on: the player's own pick once they have made one
     this session; else the record when the pass is finished, since nothing is
     left on it to buy and the record keeps moving; else the record when it is
     what the menu's marker sent the player here for; else the pass.

     The marker reads NEW TITLE or NEW MARK only once neither the daily nor a
     tier outranks it (ProgressionController.summaryLine), and the same test is
     made here: while a claim is the marker the pass stays first, because a
     claim's celebration plays on its row and the record view hides the rows.
     Landing on the record is what clears the marker, through ServiceRecord. ]]
local function defaultView(): string
	if state.chosen then
		return state.chosen
	end
	local store = progression()
	if store and store:getPassTier() >= #ProgressionConfig.PassTrack then
		return "record"
	end
	if store and typeof(store.newMarks) == "function" then
		local mark, title = store:newMarks()
		if (mark or title) and not store:getLogin().pending and not store:canClaim() then
			return "record"
		end
	end
	return "pass"
end

--[[
	A pass claim the server accepted, celebrated where it was made.

	The row is banked: cue, flash, pop. A callsign goes on at once unless an
	earned title was worn when it was claimed, which the server leaves on; the
	footer says which, and only a callsign that went on pops the banner, the
	one time the banner changed. Read off the worn callsign as it stands: the
	server publishes the attributes before it answers, so the new one is
	normally already here — and if it is not, the old one being a title or not
	is exactly the server's own test.

	No row, no flourish, but still the words: a claim is never silent.
]]
local function celebrateTier(tier: number?)
	local reward = if tier then ProgressionConfig.PassTrack[tier] else nil
	if not reward then
		showMessage("TIER CLAIMED", COLOR.Accent)
		return
	end
	local store = progression()
	local callsign = if store then store:getWorn() else ""
	local worn = reward.kind ~= "Callsign" or callsign == reward.id or RecordConfig.getTitle(callsign) == nil

	local row = tierRows[tier]
	if row then
		row.bank:bank()
	end
	if worn and reward.kind == "Callsign" then
		levelPop:kick()
	end
	showMessage(
		string.format(
			"TIER %02d · %s — %s",
			tier,
			reward.label,
			if worn then "NOW WORN" else "CLAIMED · PICK TO WEAR"
		),
		COLOR.Accent
	)
end

--[[ Today's reward in words, once it is paid: "12 DAY STREAK · $1,200 ◈ 28 ·
     DAILY DROP +$300 BANKED". The pip banks on the sync (refreshStreak); this is
     what it was worth, said where the claim was made rather than on a card
     under it. ]]
local function dailyLine(payload: any): string
	local drop = dropText(payload.drop)
	return string.format(
		"%d DAY STREAK · %s%s %s%s BANKED",
		math.max(math.floor(tonumber(payload.streak) or 1), 1),
		EconomyConfig.Symbol,
		commas(tonumber(payload.dollars) or 0),
		scripText(tonumber(payload.scrip) or 0),
		if drop ~= "" then " · DAILY DROP " .. drop else ""
	)
end

-- ── build ───────────────────────────────────────────────────────────────────

local function refreshPanelSize()
	if not panel then
		return
	end
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	local viewport = if camera and factor > 0 then camera.ViewportSize / factor else nil

	local width = math.min(
		PANEL_WIDTH,
		math.max((if viewport then viewport.X else PANEL_WIDTH) - LAYOUT.ScreenMargin * 2, 280)
	)
	local height =
		math.min(PANEL_MAX_HEIGHT, (if viewport then viewport.Y else PANEL_MAX_HEIGHT) * PANEL.HeightScale)
	panel.Size = UDim2.fromOffset(width, height)
	-- The hint's share of the footer follows the panel's width.
	layoutFooter()
end

local function buildBanner()
	local banner = Widgets.frame(panel, "Banner", COLOR.PanelRaised, PANEL.RaisedFill)
	banner.Position = UDim2.fromOffset(LAYOUT.PanelPadding, HEADER_HEIGHT + LAYOUT.PanelPadding)
	banner.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, BANNER_HEIGHT)
	Widgets.edge(banner, SHAPE.Tile)

	--[[ The accent stripe down the left edge. Every raised surface in this
	     interface earns one; without it a filled rectangle reads as a hole rather
	     than as a card. ]]
	Widgets.stripe(banner, "Edge", COLOR.Accent)

	local caption = Widgets.label(banner, "Caption", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	caption.Position = UDim2.fromOffset(Widgets.StripeText, 8)
	caption.Size = UDim2.fromOffset(120, TEXT.Tiny + 2)
	caption.Text = "LEVEL"

	levelLabel = Widgets.label(banner, "Level", FONT.Display, TEXT.Display, COLOR.TextPrimary)
	levelLabel.Position = UDim2.fromOffset(Widgets.StripeText, LEVEL_TOP)
	levelLabel.Size = UDim2.fromOffset(120, TEXT.Display)
	levelLabel.Text = "1"

	-- Written by refreshBanner: the grade's colour, as wide as the number.
	levelRule = Widgets.frame(banner, "GradeRule", COLOR.TextDim, 0)
	levelRule.Position = UDim2.fromOffset(Widgets.StripeText, LEVEL_RULE_TOP)
	levelRule.Size = UDim2.fromOffset(TAG.MinWidth, LAYOUT.BorderThickness)
	Widgets.round(levelRule)

	--[[ RichText: the grade in TextDim, then the callsign in its accent. Accent
	     is the line's own colour, which the callsign takes when no accent is
	     worn. ]]
	levelSub = Widgets.label(banner, "Callsign", FONT.Heading, TEXT.Body, COLOR.Accent)
	levelSub.AnchorPoint = Vector2.new(0, 0.5)
	levelSub.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 132, SUB_TOP + SUB_HEIGHT / 2)
	levelSub.Size = UDim2.new(0.5, 0, 0, SUB_HEIGHT)
	levelSub.RichText = true
	levelSub.Text = ""
	levelPop = ShopFloor.Pop.new(levelSub, trove)

	local track = Widgets.frame(banner, "XpTrack", COLOR.Background, 0.25)
	track.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 132, 44)
	track.Size = UDim2.new(1, -(LAYOUT.PanelPadding * 2 + 132 + 150), 0, BAR_HEIGHT)
	Widgets.round(track)
	-- Made first, so the committed fill draws over it.
	pendingFill = Widgets.frame(track, "Pending", COLOR.AccentDim, 0)
	xpFill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
	for _, fill in { pendingFill, xpFill } do
		Widgets.round(fill)
		Widgets.setFill(fill, 0, BAR_HEIGHT)
	end

	xpLabel = Widgets.label(banner, "Xp", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
	xpLabel.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 132, 44 + BAR_HEIGHT + 4)
	xpLabel.Size = UDim2.new(0.5, 0, 0, TEXT.Small + 2)
	xpLabel.RichText = true
	xpLabel.Text = ""

	scripCaption = Widgets.label(banner, "ScripCaption", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	scripCaption.AnchorPoint = Vector2.new(1, 0)
	scripCaption.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 12)
	scripCaption.Size = UDim2.fromOffset(140, TEXT.Tiny + 2)
	scripCaption.TextXAlignment = Enum.TextXAlignment.Right
	scripCaption.Text = ProgressionConfig.CurrencyName

	scripLabel = Widgets.label(banner, "Scrip", FONT.Numeric, TEXT.Heading, COLOR.Accent)
	scripLabel.AnchorPoint = Vector2.new(1, 0)
	scripLabel.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 28)
	scripLabel.Size = UDim2.fromOffset(180, TEXT.Heading)
	scripLabel.TextXAlignment = Enum.TextXAlignment.Right
	scripLabel.Text = scripText(0)
end

--[[
	The card, as the FIRST ROW OF THE LEFT COLUMN rather than a fixed block above
	it.

	It was the second, and the arithmetic did not survive a phone. The left column
	was a plain frame of fixed height holding three 62-pixel quest rows, and it
	had never fitted on a handset — three rows plus their gaps want 198 reference
	pixels and the column had 186, so it was twelve over before any of this. The
	card took another 139 with it and turned a twelve-pixel overflow into a
	hundred and seventy: on an iPhone the orders were simply not on the screen.

	So the column is a scroller now, exactly like the pass track beside it, and
	the card is a row inside it with LayoutOrder 0. On a desktop everything is
	visible and nothing looks different; on a phone the whole column scrolls as
	one, which is what a player would try anyway. It also deletes the fixed-height
	arithmetic entirely — nothing computes where the quests start any more,
	because the layout does.
]]
local function buildStreak()
	local card = Widgets.frame(questHolder, "Streak", COLOR.PanelRaised, PANEL.RaisedFill)
	--[[ Zero, so it sorts above every quest row. They start at 1 — see
	     buildQuests, which uses the quest's own index. ]]
	card.LayoutOrder = 0
	card.Size = UDim2.new(1, 0, 0, STREAK_CARD_HEIGHT)
	-- The line round it is the same orange: a stripe inside that would be two beside each other.
	Widgets.edge(card, SHAPE.Tile, COLOR.Accent)

	streakLabel = Widgets.label(card, "Days", FONT.Heading, TEXT.Small, COLOR.TextPrimary)
	streakLabel.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 8)
	streakLabel.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Small + 2)
	streakLabel.Text = "DAY 1 OF 7"

	local pips = Widgets.frame(card, "Pips", COLOR.PanelRaised, 1)
	pips.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 28)
	pips.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, STREAK_PIP_HEIGHT)
	local row = Widgets.list(pips, STREAK_PIP_GAP)
	row.FillDirection = Enum.FillDirection.Horizontal

	--[[ One pip a rung, sized by scale so the seven fill the row exactly at any
	     panel width. ShopFloor builds them so it can light them: each is a slot
	     the row lays out, holding a lamp that pops from its own centre. ]]
	streakPips = ShopFloor.Pips.new(pips, #ProgressionConfig.LoginStreak, STREAK_PIP_GAP, trove)

	streakReward = Widgets.label(card, "Reward", FONT.Numeric, TEXT.Small, COLOR.Accent)
	streakReward.Position = UDim2.fromOffset(LAYOUT.PanelPadding, STREAK_REWARD_TOP)
	streakReward.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Small + 2)
	streakReward.Text = ""

	streakButton = Widgets.button(card, "ClaimLogin")
	streakButton.AnchorPoint = Vector2.new(0, 1)
	streakButton.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, -8)
	streakButton.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, STREAK_BUTTON_HEIGHT)
	streakButton.BackgroundColor3 = COLOR.PanelRaised
	streakButton.BackgroundTransparency = PANEL.ActionFill
	local stroke = Widgets.edge(streakButton, SHAPE.Row)

	streakButtonLabel = Widgets.label(streakButton, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	streakButtonLabel.Size = UDim2.fromScale(1, 1)
	streakButtonLabel.TextXAlignment = Enum.TextXAlignment.Center
	streakButtonLabel.Text = "CLAIM TODAY"
	Widgets.outlineHover(trove, streakButton, stroke)

	trove:connect(streakButton.Activated, function()
		local store = progression()
		if not store then
			return
		end
		--[[ Refused on the client so it says why on the client, the same as the
		     pass claim below. The one refusal worth words is "already claimed" —
		     a button that goes dead with no explanation reads as broken. ]]
		if not store:claimLogin() then
			showMessage("TODAY IS ALREADY CLAIMED.", COLOR.TextDim)
			UiSound.play(AudioConfig.UI.MenuBack)
			return
		end
		UiSound.play(AudioConfig.UI.MenuConfirm)
		--[[ Armed only now the request is out. Every redraw until the server
		     answers sees it in flight and decides nothing. See refreshStreak. ]]
		state.claimPaid = false
		state.claimArmed = true
		refreshStreak()
	end)
end

local function wearTier(index: number)
	local store = progression()
	if not store then
		return
	end
	if index > store:getPassTier() then
		showMessage("CLAIM THAT TIER FIRST.", COLOR.TextDim)
		UiSound.play(AudioConfig.UI.MenuBack)
		return
	end
	local reward = ProgressionConfig.PassTrack[index]
	local callsign, accent = store:getWorn()
	local current = if reward.kind == "Accent" then accent else callsign
	--[[ A second tap takes it off. Without it there is no way back to the plain
	     name once anything has been worn, and the only alternative would be a
	     "NONE" row at the top of a track that is otherwise all rewards. ]]
	store:setWorn(reward.kind, if current == reward.id then "" else reward.id)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

local function buildTierRow(index: number, reward: ProgressionConfig.PassTier)
	local button = Widgets.button(tierList, "Tier" .. index)
	button.LayoutOrder = index
	button.Size = UDim2.new(1, -PANEL.ScrollBarWidth - 2, 0, TIER_ROW_HEIGHT)
	Widgets.round(button, SHAPE.Row)
	local plate = Widgets.plate(button)
	local mark = Widgets.stripe(button, "Mark", COLOR.Border)

	--[[ Anchored on its left middle: the claim's pop (RowBank, below) grows the
	     name out of its own first letter, and at the full ClaimPunch the
	     longest name still ends some 130 px short of the cost on the narrowest
	     phone. ]]
	local name = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, COLOR.TextDim)
	name.AnchorPoint = Vector2.new(0, 0.5)
	name.Position = UDim2.new(0, Widgets.StripeText, 0.5, 0)
	name.Size = UDim2.new(0.62, 0, 1, 0)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	--[[ Written here as well as in refreshTiers so the track reads correctly on
	     the frame it is built, before the first refresh has run. An empty column
	     of rows is what a screen looks like when it is broken. ]]
	name.Text = string.format("%02d  %s", index, reward.label)

	local cost = Widgets.label(button, "Cost", FONT.Numeric, TEXT.Small, COLOR.TextDim)
	cost.AnchorPoint = Vector2.new(1, 0)
	cost.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
	cost.Size = UDim2.new(0.36, 0, 1, 0)
	cost.TextXAlignment = Enum.TextXAlignment.Right

	trove:connect(button.Activated, function()
		wearTier(index)
		refresh()
	end)
	Widgets.rowHover(trove, button, nil, plate)

	if index == 1 then
		state.firstRow = button
	end
	table.insert(tierRows, {
		button = button,
		name = name,
		cost = cost,
		mark = mark,
		bank = ShopFloor.RowBank.new(button, name, trove),
	})
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Career"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
end

-- What is in it, built when somebody first reaches for it: see UI/Later.
local function fillPage()
	local layer = ScaleLayer.new(gui, "Scaled")
	local chrome = Widgets.panel(layer, trove, "CAREER", function()
		CareerController:close()
	end)
	panel = chrome.frame
	panel.Size = UDim2.new(0, PANEL_WIDTH, PANEL.HeightScale, 0)

	buildBanner()

	local top = BODY_TOP
	local bodyHeight = -(top + FOOTER_HEIGHT + LAYOUT.PanelPadding)

	questCaption = Widgets.label(panel, "QuestCaption", FONT.Heading, TEXT.Small, COLOR.TextDim)
	questCaption.Position = UDim2.fromOffset(LAYOUT.PanelPadding, top)
	questCaption.Size = UDim2.new(QUEST_WIDTH, 0, 0, SECTION_LABEL_HEIGHT)
	questCaption.Text = "TODAY"

	--[[ A scroller, matching the pass track opposite. It was a plain frame, and
	     a plain frame is a promise that everything inside it fits — which on a
	     phone it never did. See buildStreak. ]]
	questHolder = Widgets.scroller(panel, "Quests")
	questHolder.Position = UDim2.fromOffset(LAYOUT.PanelPadding, top + SECTION_LABEL_HEIGHT)
	questHolder.Size = UDim2.new(QUEST_WIDTH, -LAYOUT.PanelPadding, 1, bodyHeight - SECTION_LABEL_HEIGHT)
	questHolder.AutomaticCanvasSize = Enum.AutomaticSize.Y
	Widgets.list(questHolder, LAYOUT.ElementGap)
	Widgets.lineRoom(questHolder)

	buildStreak()

	-- Over the week's rows, inside the scroller with them. See refreshQuests.
	weekCaption = Widgets.label(questHolder, "WeekCaption", FONT.Heading, TEXT.Small, COLOR.TextDim)
	weekCaption.LayoutOrder = WEEK_ORDER
	weekCaption.Size = UDim2.new(1, 0, 0, SECTION_LABEL_HEIGHT)
	weekCaption.TextYAlignment = Enum.TextYAlignment.Bottom
	weekCaption.Text = "THIS WEEK"

	--[[ Follows the view: THE PASS or SERVICE RECORD. See applyView. In a row of its
	     own, only as wide as the longer of the two and a sign at either end of it
	     (UI/TabKeys): the record's counts have the rest of the line. ]]
	viewRow = Widgets.frame(panel, "Views", COLOR.Panel, 1)
	viewRow.Position = UDim2.new(QUEST_WIDTH, LAYOUT.PanelPadding + COLUMN_GAP, 0, top)
	viewRow.Size = UDim2.fromOffset(VIEW_ROW_WIDTH, SECTION_LABEL_HEIGHT)
	passCaption = Widgets.label(viewRow, "PassCaption", FONT.Heading, TEXT.Small, COLOR.TextDim)
	passCaption.Size = UDim2.fromScale(1, 1)
	passCaption.Text = "THE PASS"

	tierList = Widgets.scroller(panel, "Tiers")
	tierList.Position =
		UDim2.new(QUEST_WIDTH, LAYOUT.PanelPadding + COLUMN_GAP, 0, top + SECTION_LABEL_HEIGHT)
	tierList.Size = UDim2.new(
		1 - QUEST_WIDTH,
		-(LAYOUT.PanelPadding * 2 + COLUMN_GAP),
		1,
		bodyHeight - SECTION_LABEL_HEIGHT
	)
	tierList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	Widgets.list(tierList)
	for index, reward in ProgressionConfig.PassTrack do
		buildTierRow(index, reward)
	end

	--[[ The record, over the same rect plus the caption row: its counts share
	     that row with the column caption. Hidden until the view says.
	     applyTouchSizing sizes it with the tier list. ]]
	record = ServiceRecord.new(panel, trove, {
		say = showMessage,
		captionHeight = SECTION_LABEL_HEIGHT,
	})
	record.root.Position = UDim2.new(QUEST_WIDTH, LAYOUT.PanelPadding + COLUMN_GAP, 0, top)

	footRule = Widgets.glow(panel, "FootRule", COLOR.Border)
	footRule.AnchorPoint = Vector2.new(0, 1)
	footRule.Position = UDim2.new(0, 0, 1, -FOOTER_HEIGHT - RULE_LIFT)

	--[[ Wrapped, and scaled down only when it must: the size constraint keeps
	     it at Small wherever it fits (every phone, every desktop), and lets a
	     window narrower than a phone shrink it toward Tiny instead of running
	     the lines out of the footer. Sized by layoutFooter. ]]
	hint = Widgets.label(panel, "Hint", FONT.Body, TEXT.Small, COLOR.TextDim)
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.new(0, LAYOUT.PanelPadding, 1, 0)
	hint.Size = UDim2.fromOffset(0, FOOTER_HEIGHT)
	hint.TextWrapped = true
	hint.TextScaled = true
	local hintBounds = Instance.new("UITextSizeConstraint")
	hintBounds.MaxTextSize = TEXT.Small
	hintBounds.MinTextSize = TEXT.Tiny
	hintBounds.Parent = hint
	hint.Text = ""

	--[[ The view toggle, left of CLAIM. It names the view it would show, the
	     way a door is labelled with the room behind it. A surface you pick
	     rather than one that spends (RaisedFill, not CLAIM's ActionFill), so
	     the one button that commits Scrip stays the loudest thing here. ]]
	toggleButton = Widgets.button(panel, "View")
	toggleButton.AnchorPoint = Vector2.new(1, 1)
	toggleButton.Position = UDim2.new(1, -(LAYOUT.PanelPadding + CLAIM_WIDTH + BUTTON_GAP), 1, -6)
	toggleButton.Size = UDim2.fromOffset(RECORD.ToggleWidth, FOOTER_HEIGHT - 10)
	toggleButton.BackgroundColor3 = COLOR.PanelRaised
	toggleButton.BackgroundTransparency = PANEL.RaisedFill
	local toggleStroke = Widgets.edge(toggleButton, SHAPE.Row)

	toggleLabel = Widgets.label(toggleButton, "Label", FONT.Heading, TEXT.Body, COLOR.TextSecondary)
	toggleLabel.Size = UDim2.fromScale(1, 1)
	toggleLabel.TextXAlignment = Enum.TextXAlignment.Center
	toggleLabel.Text = "SERVICE RECORD"
	Widgets.outlineHover(trove, toggleButton, toggleStroke)

	trove:connect(toggleButton.Activated, switchView)

	claimButton = Widgets.button(panel, "Claim")
	claimButton.AnchorPoint = Vector2.new(1, 1)
	claimButton.Position = UDim2.new(1, -LAYOUT.PanelPadding, 1, -6)
	claimButton.Size = UDim2.fromOffset(CLAIM_WIDTH, FOOTER_HEIGHT - 10)
	claimButton.BackgroundColor3 = COLOR.PanelRaised
	claimButton.BackgroundTransparency = PANEL.ActionFill
	local claimStroke = Widgets.edge(claimButton, SHAPE.Row)

	claimLabel = Widgets.label(claimButton, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
	claimLabel.Size = UDim2.fromScale(1, 1)
	claimLabel.TextXAlignment = Enum.TextXAlignment.Center
	claimLabel.Text = "CLAIM"
	Widgets.outlineHover(trove, claimButton, claimStroke)

	trove:connect(claimButton.Activated, function()
		local store = progression()
		if not store then
			return
		end
		if not store:canClaim() then
			--[[ Refused on the client, so it says WHY on the client. Firing the
			     remote to be told "not enough" by a server that already published
			     the balance this screen is drawing is a round trip to learn
			     something already on screen. ]]
			local reward, cost = store:nextTier()
			if not reward then
				showMessage(claimRefusal("complete"), COLOR.TextDim)
			else
				showMessage(
					"NEED "
						.. scripText(cost - store:getScrip())
						.. " MORE "
						.. ProgressionConfig.CurrencyName,
					COLOR.TextDim
				)
			end
			UiSound.play(AudioConfig.UI.MenuBack)
			refresh()
			return
		end
		store:claim()
		UiSound.play(AudioConfig.UI.MenuConfirm)
		refresh()
	end)

	applyTouchSizing()
	refreshPanelSize()
	-- Two views, so either bumper is the other one.
	trove:add(TabKeys.on(gui, viewRow, function()
		switchView()
		return viewLanding()
	end))
end

--[[ The open's cascade: the XP bar from empty, the quests after it, each
     CareerStagger behind the last, and the streak's lit pips left to right.
     Called straight after refresh() has drawn every bar at its true value,
     which is what each fill fills back to. ]]
local function fillOnOpen()
	xpTween = ShopFloor.fillIn(xpFill, 0)
	for index, row in questRows do
		row.tween = ShopFloor.fillIn(row.fill, index)
	end
	streakPips:light()
	-- The record's bars cascade down the right column at the same time.
	if record:isVisible() then
		record:fillIn()
	end
end

--[[ Everything the open set moving lands, now. Cancelling a fill leaves its bar
     wherever it had got to, which is fine for a screen going away: the next
     open draws every bar true before it fills anything. ]]
local function settleFills()
	if xpTween then
		xpTween:Cancel()
		xpTween = nil
	end
	for _, row in questRows do
		local tween = row.tween
		if tween then
			tween:Cancel()
			row.tween = nil
		end
	end
	streakPips:settle()
	for _, row in tierRows do
		row.bank:settle()
	end
	levelPop:settle()
	record:settle()
end

-- ── public API ──────────────────────────────────────────────────────────────

function CareerController:isOpen(): boolean
	return state.open
end

function CareerController:open()
	if state.open then
		return
	end
	furnish()
	state.open = true
	gui.Enabled = true
	refreshPanelSize()
	--[[ Built on open rather than at boot, from what the server last said, and
	     again if its answer to the ask names other orders: they turn over at
	     midnight UTC, and a player who left the game running through it should
	     get today's without rejoining. ]]
	buildQuests()
	local store = progression()
	if store then
		store:ask()
	end
	--[[ Before refresh, so the first frame after an open is already at the right
	     size rather than resizing under the player's thumb. ]]
	applyTouchSizing()
	applyView(defaultView())
	refresh()
	fillOnOpen()
	setSuppressed(not menuIsOpen())
	claimCursor(true)
	GamepadFocus.capture(viewLanding())
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

function CareerController:close()
	if not state.open then
		return
	end
	state.open = false
	gui.Enabled = false
	settleFills()
	--[[ A claim still in flight as the screen closes is not celebrated on some
	     later open: by then the pip is simply banked. ]]
	state.claimArmed = false
	state.claimPaid = false
	state.dropped = ""
	GamepadFocus.release(state.firstRow)
	setSuppressed(false)
	claimCursor(false)
	--[[ The menu can have been open underneath the whole time, or have opened
	     while this was up — a round ending is the obvious way. Either way the
	     release above has just handed input and the HUD back over a menu that is
	     still on screen. The menu puts both right. ]]
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

function CareerController:toggle()
	if state.open then
		self:close()
	else
		self:open()
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function CareerController:init()
	build()
	furnish = Later.on("CareerController", fillPage)
end

function CareerController:start()
	--[[ A round starting closes this. It opens from the lobby menu and the lobby
	     clock runs while it is up; the menu closing under it handed input and
	     the HUD back to a round played behind a full-screen panel. ]]
	--[[ Not for a player who is not in the round, having left it or come too late to
	     be spawned with it: their menu stays up, and so may this. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		local now = Workspace:GetAttribute(Attributes.Game.RoundState)
		local watching = Enums.SurvivorState.Spectating
		if
			state.open
			and (now == Enums.RoundState.Starting or now == Enums.RoundState.InProgress)
			and Players.LocalPlayer:GetAttribute(Attributes.Player.LeftMatch) ~= true
			and Attributes.get(Players.LocalPlayer, Attributes.Player.State, watching) ~= watching
		then
			CareerController:close()
		end
	end)
	local store = progression()
	if store and store.changed then
		trove:add(store.changed:connect(refresh))
	end
	if store and store.awarded then
		trove:add(store.awarded:connect(function(payload: any)
			if not state.open or typeof(payload) ~= "table" then
				return
			end
			--[[ Both answers are said here, before the redraw below, so the
			     redraw leaves the message up rather than writing the idle hint
			     over it. With this screen open, AwardController holds the TIER
			     and STREAK cards back: this is the only place either is told. ]]
			if payload.kind == "Pass" then
				if payload.ok == false then
					showMessage(claimRefusal(tostring(payload.reason or "")), COLOR.Danger)
				elseif payload.ok == true then
					celebrateTier(tonumber(payload.tier))
				end
			end
			if payload.kind == "Login" then
				--[[ Today's reward, paid. The server syncs before it sends this,
				     but two remotes are two remotes: if this one lands first, the
				     claim is no longer in flight while the row still owes today,
				     which is exactly what a claim nobody answered looks like.
				     Marked here, before the redraw below sees it, so
				     refreshStreak waits for the sync instead of dropping the
				     claim. ]]
				if state.claimArmed then
					state.claimPaid = true
				end
				state.dropped = dropText(payload.drop)
				showMessage(dailyLine(payload), COLOR.Accent)
			end
			refresh()
		end))
	end

	local viewportConnection: RBXScriptConnection? = nil
	local function watchViewport()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshPanelSize)
		end
		refreshPanelSize()
	end
	trove:add(function()
		if viewportConnection then
			viewportConnection:Disconnect()
		end
	end)
	trove:connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), watchViewport)
	watchViewport()

	trove:add(WayBack.on(gui, function()
		CareerController:close()
	end))
end

function CareerController:destroy()
	if streakPips then
		settleFills()
	end
	table.clear(questRows)
	table.clear(tierRows)
	trove:destroy()
end

Registry.register("CareerController", CareerController)

return CareerController
