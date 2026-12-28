--!strict
--[[
	AwardController — the card that says what a round was worth.

	The CAREER panel is where a player goes to LOOK at their progression. This is
	the part that finds them: a round ends, and before they have decided whether
	to play another one, the screen tells them what the last one did to the
	number.

	── WHY IT IS NOT PART OF THE RESULTS SCREEN ─────────────────────────────────
	The results screen is MainMenuController's, and that file lives close to
	Luau's 200 top-level locals — audit.py counts them on every run. It is also
	on a different clock: ProgressionAwarded is fired once the server has written
	the round into the profile, a DataStore round trip after RoundEnded, and
	RoundPayout arrives on its own; nothing orders any of the three.

	So this is its own layer, above the results card and the map vote and below
	anything the player opened deliberately — see UITheme.DisplayOrder.Award.

	── ONE CARD, NOT A QUEUE ────────────────────────────────────────────────────
	The obvious build is a stack of toasts: one for the XP, one per level, one per
	quest. Four of those animating past each other over a results screen is noise,
	and the last one is on screen long after the player has moved on.

	One card, three lines, everything the round did. It is a summary, and a
	summary of three things is exactly what a summary is for.

	── THE XP THAT HAS A NAME ───────────────────────────────────────────────────
	Some of a round's XP is for something worth being told about: the first win of
	the day, a win beside a friend. The server names each one with what it paid
	(ProgressionConfig.Bonuses), and all of it is already in the number above.
	They get a row of their own under the detail line, FIRST WIN +500   WITH A
	FRIEND +100, and a card that has the LEVEL chip as well is one row taller for
	it. A phone's card cannot grow, because it docks four pixels above the
	scoreboard: there the names have the detail line's place while the XP counts
	and for a breath after it (OPENING_HOLD), and then the line takes it back.
	The daily drop gets the same row on the card of a claim.

	── LEVEL UP: THE CARD ON THE RESULTS CLOCK ──────────────────────────────────
	A round's card no longer lands the moment its remote does. It waits for the
	debrief: MainMenuController:awardDelay says when the last badge has been
	stamped and the payout has landed, so the LEVEL stamp never comes down on the
	outcome's slam or on somebody's badge. With no poster up it lands at once,
	which is also how it behaves with no debrief at all.

	Then it counts. The headline rolls from +0 XP to what the round paid, and
	the bar under it fills on the same clock, in XP, from where the player stood
	before the round. Every level crossed fills the bar, holds it bright for a
	beat, rolls the numbers at its two ends over and drops it back to empty to
	keep filling. The first crossing slams LEVEL N onto the card (UI/LevelStamp)
	and later ones only bump the number. The detail line comes up once the count
	is done, its Scrip counting up silently, and the card holds AwardFx.HoldAfter
	— clamped so it has gone by LeaveBy after RoundEnded, because the map vote
	opens at eight seconds and a reward sitting on top of the vote is the reward
	getting in the way of the game. It always stays MinShow past the stamp,
	though: a level-up that flashed past is not one anybody saw.

	A team's Campaign has its own poster (UI/TeamPoster), full to the top, that people
	take a picture of. There the card comes up from below instead, between the buttons
	and the money, on the ground the poster says is free (`awardDock`), and goes back
	down. It is gone at the same LeaveBy, which leaves that poster's last twelve
	seconds with nothing on it.

	Login and Pass cards are what they always were, apart from how they land.

	── THE LONG NIGHT ───────────────────────────────────────────────────────────
	While there is a season, what the round lit of it is said here as well: +157
	WATTS, LAMP 9 IS LIT, with a small lamp that goes on (UI/AwardLamp). On a wide
	screen that is a scrap of paper taped to the card's right edge, because the
	card itself has no pixel left; on a phone and on a team's poster it is a line
	under the LEVEL chip. The stamps of a mission sheet are on the scrap, and where
	there is none they stand with the XP that has a name. It comes when the count
	is done and never moves the moment the card leaves.

	── NOT UNDER CAREER ─────────────────────────────────────────────────────────
	A tier or a streak claimed inside CAREER is celebrated on the row the player
	just pressed: the panel banks it in place. This card draws on Award, under
	the Settings layer CAREER uses, so a Pass or Login card that landed then was
	the same moment twice, once behind the panel — and on a phone, wholly
	hidden. So a Pass or Login award that arrives while CAREER is open gets no
	card. Asked at arrival: a claim answered after the panel closed has nowhere
	else to be seen, and lands exactly as it always did. Round cards never ask.

	── WHAT IS NEXT, IN THE CAPTION ─────────────────────────────────────────────
	On a desktop the EXPERIENCE caption gives way to one note when the detail
	line comes up: a personal best the round beat (NEW RECORD · FASTEST ESCAPE
	21:40), else what it did to the service record (NEW TITLE · ◆ FIRST LIGHT,
	NEW MARK · FIRST BOSS, 12 NEW MARKS), else the tier the Scrip now covers
	(TIER 07 READY TO CLAIM), else GoalBook's next career goal. The record is
	first because this card is the only place it is ever said: a title and a mark
	leave a marker on the menu. At most 30 characters beside the LEVEL chip and
	56 without, and never wider than the row in pixels: a form too wide steps
	down to its shorter one. A phone has no caption row, so it gets a NEW RECORD,
	NEW TITLE or NEW MARK part on the detail line instead. A level that crosses a
	grade (RecordConfig.gradeFor) says PROMOTED · TORCH there. Everything on that
	line has shorter ways of being said, and gives way in turn before it could
	push the Scrip off the end (fitDetail). None of it changes when the card
	leaves.

	── WHERE THE COUNT STARTS FROM ──────────────────────────────────────────────
	This card used to draw only the state AFTER the award, and said why: the sync
	carrying the new numbers lands just before the award, and a bar animated
	between the two would be animating from a number it had already been told was
	wrong. But the starting point is not lost — it is arithmetic. The mirror holds
	the level and the XP into it after the round; the award says how much XP the
	round was worth; ProgressionConfig.resolve of the difference is exactly where
	the bar stood before, by the same function the server levels with. If the
	mirror disagrees with the award about the level reached or the number of
	levels crossed, the arithmetic is not trusted and the card draws the final
	state as it always did, with the chip placed rather than stamped.

	── WHAT IT DOES NOT DO ──────────────────────────────────────────────────────
	It never takes input. The card is never Active, so a tap aimed at PLAY AGAIN
	is a tap on PLAY AGAIN wherever the card happens to be. And it only runs
	while it has something to do: its one RenderStepped is connected while a card
	waits or moves and dropped the moment it rests, the way MenuBackdrop drops
	its own. A card holding still is a card costing nothing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local AwardLamp = require(script.Parent.AwardLamp)
local HardnessWord = require(script.Parent.HardnessWord)
local LevelStamp = require(script.Parent.LevelStamp)
local MENU = require(script.Parent.MainMenuLayout)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local AWARD = UITheme.AwardFx
local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local REVEAL = UITheme.Reveal
local TEXT = UITheme.TextSize

local CUE = AudioConfig.UI

local ease = UiMotion.ease
local alpha = UiMotion.alpha

local player = Players.LocalPlayer

local CARD_WIDTH = 340
local CARD_HEIGHT = 92
local BAR_HEIGHT = 5

--[[ How long a Login or Pass card holds once it has arrived, counted from the
     moment it started to land. Long enough to read three lines twice. A round's
     card is on the results clock instead — see settle(). ]]
local HOLD_SECONDS = 5.0

--[[ Where it rests, and where it comes from. Off the top rather than fading in:
     a card that arrives from somewhere reads as a thing that just happened, and
     one that fades up reads as a thing that was always there. Reduce Motion is
     the exception, and fades.

     It rests this high for the results poster under it. The letters of the
     outcome begin 128 down, and on a tablet the end of the word is under the
     card; on a computer only HELD THE LINE is long enough to be. The card's
     foot, its border included, is at 120. ]]
local RESTING_Y = 26
local HIDDEN_Y = -(CARD_HEIGHT + 20)

--[[
	The card's rows, in its own pixels, on a desktop and on a phone.

	A phone drops the EXPERIENCE caption and loses twenty pixels of height with
	it (AwardFx.CompactHeight), so everything moves up. UnderY is the row under
	the headline the detail line drops to when the LEVEL chip has taken its
	top-right slot — always, on a phone, where the slot beside a 30-pixel
	headline is the chip's or nobody's. SlotY is the middle of the chip at rest.
	On a desktop it sits low enough that its six degrees of tilt stay on the
	card.
]]
local DESKTOP = table.freeze({
	HeadlineY = 20,
	UnderY = 46,
	BottomY = CARD_HEIGHT - 26,
	SlotY = 26,
})
local COMPACT = table.freeze({
	HeadlineY = 4,
	UnderY = 34,
	BottomY = AWARD.CompactHeight - 18,
	SlotY = 20,
})
--[[ One row of the card. What a desktop card grows by when it has both a detail
     line under the headline and named XP to put under that. ]]
local EXTRA_ROW = TEXT.Small + 4

-- What stays free between the season's scrap of paper and the edge of the screen.
local SEASON_EDGE = 16
-- The detail line in its own slot, top right, as it always sat.
local DETAIL_Y = 24
local DETAIL_WIDTH = 0.62
-- Between the detail line and the chip beside it, and the headline and the chip.
local CHIP_GAP = 8

local TRACK_FILL = 0.25

--[[ How long the XP counts: COUNT_BASE plus COUNT_PER_DECADE for every tenfold
     of the XP in hundreds, clamped to AwardFx.CountMin-CountMax. +240 XP rolls
     for 0.88 s, +1,240 for 1.1 and a won round's 3,346 for 1.24; nothing gets
     longer than 1.4, because the card has the vote to beat. ]]
local COUNT_BASE = 0.7
local COUNT_PER_DECADE = 0.35
local COUNT_UNIT = 100

--[[ The longest the card waits on the debrief, whatever awardDelay says. It is
     bounded by its own design — the buttons beat stops it waiting for money —
     but a reward that never appeared because a different screen's clock went
     wrong is the one failure this card must not have. ]]
local WAIT_CAP = 6

--[[ How long a phone's named XP keeps the detail line's place once the count is
     done. The LEVEL stamp lands on the end of that line for most of the count,
     so without this the names were up and hardly ever seen. The card
     leaves when it always did: this comes out of its hold. Under Reduce Motion
     the count takes no time and nothing covers the names, so what they get here
     is all they get, and it is longer. ]]
local OPENING_HOLD = 0.9
local OPENING_HOLD_STILL = 1.8

--[[ A Round award this long after RoundEnded is not that round's, and is not
     held to LeaveBy. Nothing sends one that late; it is here so nothing can. ]]
local ROUND_LINK = 20

-- The drop is home once it is within this many pixels and pixels a second.
local DROP_EPSILON = 0.5

--[[ The bar is written in thousandths of its length: finer than its 250-odd
     pixels can show, coarse enough that a count does not rewrite it with a
     fraction that rounds to the same place. ]]
local FILL_STEPS = 1000

--[[ On a phone the card can be as narrow as 280 pixels, and a 30-pixel
     headline and a chip at AwardFx.StampSlot do not both fit across that. The
     chip gives way first, down to this; below it, it rests where it would have
     and draws over the end of the number. The narrowest card the dock is
     allowed to make is COMPACT_MIN_WIDTH. ]]
local SLOT_FLOOR = 0.6
local COMPACT_MIN_WIDTH = 220

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 100)
-- A character's width in ems if TextService will not answer. Oswald runs under it.
local CHAR_GUESS = 0.55

local SEPARATOR = "   "

-- The caption row's own word, until a round's note takes its place.
local CAPTION = "EXPERIENCE"

--[[ The caption note's budget in characters, which is what GoalBook budgets
     in: beside the LEVEL chip it has the row up to the chip's column, and the
     whole row without one. Then pixels, measured, because thirty of the
     widest letters run a few pixels past the chip — a form too wide for the
     row steps down to its shorter one rather than sliding under the stamp. ]]
local NOTE_CHIP = 30
local NOTE_FREE = 56
-- Inside the note, and between PROMOTED and its grade.
local NOTE_JOIN = " · "

--[[ How old a feat may be and still be this round's. The sync that folds a
     round into the lifetime lands a moment before its award; a feat older
     than this came a sync late, and the menu's NEW MARK has had it since. ]]
local FEAT_AGE = 20

local AwardController = {}

local trove = Trove.new()
-- The frame loop, while a card waits or moves. Empty whenever one is at rest.
local runTrove = Trove.new()
-- The pending exit: its delay, its tween and the tween's connection.
local exitTrove = Trove.new()

local gui: ScreenGui
local card: Frame
local cardStroke: UIStroke
local edge: Frame
local caption: TextLabel
local headline: TextLabel
local levelLabel: TextLabel
local levelOut: TextLabel
local nextLabel: TextLabel
local nextOut: TextLabel
local track: Frame
local barFill: Frame
local detail: TextLabel
-- The XP that has a name, or the daily drop. See THE XP THAT HAS A NAME.
local extras: TextLabel
local stamp: LevelStamp.LevelStamp
-- What the round did for THE LONG NIGHT.
local lamp: any = nil
local xpCount: UiMotion.CountUp
local scripCount: UiMotion.CountUp

-- The landing. One spring, made once and reset for every card.
local drop = UiMotion.spring(HIDDEN_Y, AWARD.DropSpeed, AWARD.DropDamping)

--[[ Bumped on every award. A card that is already up when a second award lands
     must not have the first one's hide timer close it early, and the second
     must not inherit the first one's count or stamp — the token is how every
     delayed thing knows it is no longer the current one. ]]
local generation = 0
local running = false

--[[ When this client heard RoundEnded, and what the mirror said at that
     moment: the profile before the round was paid, which is what the count's
     rebuilt starting point is checked against in Studio. ]]
local roundEndedAt: number? = nil
local preRound = { known = false, level = 0, into = 0, cost = 0 }

-- What is on screen, per instance, so a frame that changes nothing writes nothing.
local shown: { [Instance]: number } = {}
local lifted: { [Instance]: number } = {}

type Run = {
	token: number,
	kind: string,
	-- The Round card that counts, as against one drawn final.
	counting: boolean,
	-- A LEVEL chip will be on this card, so the detail line moves out of its slot.
	chip: boolean,
	waiting: boolean,
	receivedAt: number,
	compact: boolean,
	xScale: number,
	xOffset: number,
	-- At the foot of a team's Campaign and not in one of its own two places.
	docked: boolean,
	restY: number,
	hiddenY: number,
	-- The bar's row, which a taller card has further down.
	bottomY: number,
	reduced: boolean,
	t: number,
	shownAt: number,
	ink: number,
	dropped: boolean,
	cardY: number,
	-- What the round paid, as the award described it.
	xp: number,
	scrip: number,
	levels: number,
	level: number,
	-- Where the bar starts and where it ends.
	level0: number,
	into0: number,
	level1: number,
	into1: number,
	cost1: number,
	-- The count.
	countAt: number,
	started: boolean,
	counted: boolean,
	skipped: boolean,
	cursor: number,
	base: number,
	crossings: number,
	holdUntil: number,
	rollAt: number,
	detailAt: number,
	prefix: string,
	--[[ The detail line as it comes up once the count is done, and what stands
	     in its place on a phone until then ("" for nothing). ]]
	line: string,
	opening: string,
	openingEnds: number,
	scripping: boolean,
	leaving: boolean,
	leaveT: number,
	-- The bar as last written.
	fill: number,
	bright: boolean,
	--[[ A Round card's award, kept for its detail line: that is written as the
	     card arrives, once layout() has said how much room it has and whether
	     this is a phone. ]]
	payload: any,
	-- The service-record rungs this round passed (ProgressionController:takeFeats).
	feats: { any },
	-- And the personal bests it beat (takeRecords), the first to be named first.
	records: { any },
	-- What goes on the row of its own, or "" for no row.
	extra: string,
	-- The season's scrap of paper is beside the card, and has the stamps on it.
	tagged: boolean,
	-- The caption's note and its colour, or "" to leave EXPERIENCE up.
	note: string,
	noteColor: Color3,
	-- The room layout() left the detail line and the caption row, in pixels.
	detailWidth: number,
	captionWidth: number,
}

local run: Run = {
	token = 0,
	kind = "",
	counting = false,
	chip = false,
	waiting = false,
	receivedAt = 0,
	compact = false,
	xScale = 0.5,
	xOffset = 0,
	docked = false,
	restY = RESTING_Y,
	hiddenY = HIDDEN_Y,
	bottomY = DESKTOP.BottomY,
	reduced = false,
	t = 0,
	shownAt = 0,
	ink = 1,
	dropped = true,
	cardY = HIDDEN_Y,
	xp = 0,
	scrip = 0,
	levels = 0,
	level = 1,
	level0 = 1,
	into0 = 0,
	level1 = 1,
	into1 = 0,
	cost1 = 0,
	countAt = 0,
	started = false,
	counted = false,
	skipped = false,
	cursor = 1,
	base = 0,
	crossings = 0,
	holdUntil = -1,
	rollAt = -1,
	detailAt = -1,
	prefix = "",
	line = "",
	opening = "",
	openingEnds = -1,
	scripping = false,
	leaving = false,
	leaveT = 0,
	fill = -1,
	bright = false,
	payload = nil,
	feats = {},
	records = {},
	extra = "",
	tagged = false,
	note = "",
	noteColor = COLOR.TextDim,
	detailWidth = 0,
	captionWidth = 0,
}

-- The frame loop, declared here so the two halves of its lifecycle can name it.
local step: (dt: number) -> ()

-- ── text ────────────────────────────────────────────────────────────────────

local function commas(value: number): string
	local out = tostring(math.max(math.floor(value), 0))
	while true do
		local replaced: number
		out, replaced = string.gsub(out, "^(%-?%d+)(%d%d%d)", "%1,%2")
		if replaced == 0 then
			break
		end
	end
	return out
end

-- The headline, at any point of its count and at its end alike.
local function formatXp(value: number): string
	return "+" .. commas(value) .. " XP"
end

-- The detail line with its Scrip at `value`: whatever else the round did, then the Scrip.
local function formatDetail(value: number): string
	return run.prefix .. ProgressionConfig.CurrencySymbol .. " " .. commas(value)
end

--[[ The levels part of the third line, or "". With a LEVEL chip on the card a
     single level is left out — the chip already says LEVEL 7 in letters four
     times the size — but "2 LEVELS" stays, because the chip only shows where
     the round ended. ]]
local function levelPart(payload: any, chip: boolean): string
	local levels = tonumber(payload.levels) or 0
	if levels > 1 or (levels == 1 and not chip) then
		local reached = tonumber(payload.level) or 0
		return if levels == 1 then "LEVEL " .. reached else levels .. " LEVELS"
	end
	return ""
end

--[[ The orders part of the third line, longest way of saying it first: the
     day's, then the week's, then simply how many there were. { "" } for a round
     that finished none. ]]
local function orderForms(payload: any): { string }
	local daily = if typeof(payload.quests) == "table" then #payload.quests else 0
	local weekly = if typeof(payload.weekly) == "table" then #payload.weekly else 0
	if daily + weekly == 0 then
		return { "" }
	end
	local day = if daily == 1 then "ORDER" else daily .. " ORDERS"
	local week = if weekly == 1 then "WEEKLY ORDER" else weekly .. " WEEKLY ORDERS"
	if weekly == 0 then
		return { day .. " COMPLETE", if daily == 1 then "1 ORDER" else day }
	elseif daily == 0 then
		return { week .. " COMPLETE", week }
	end
	local all = (daily + weekly) .. " ORDERS"
	return {
		day .. " COMPLETE" .. SEPARATOR .. week .. " COMPLETE",
		day .. SEPARATOR .. week,
		all .. " COMPLETE",
		all,
	}
end

--[[ The round's named XP, longest way of saying it first: FIRST WIN +500   WITH
     A FRIEND +100, then the short names, then the short names alone. { "" }
     when nothing in it had a name. An id this build does not know is left out:
     its XP is in the total either way. The last of them is the night itself: ON
     HARD +240 +◈ 15, what it paid beside MEDIUM, and ON EASY -40 where that is
     less. In front of them all, on a card without the season's scrap of paper,
     the stamps a mission sheet got: each is there once and never again. ]]
local function bonusForms(payload: any): { string }
	local long, short, bare = {}, {}, {}
	local stamps = if run.tagged then nil else lamp:stampForms()
	if stamps then
		table.insert(long, stamps[1])
		table.insert(short, stamps[2])
		table.insert(bare, stamps[3])
	end
	local list = if typeof(payload.bonuses) == "table" then payload.bonuses else {}
	for _, bonus in list do
		local row = if typeof(bonus) == "table" then ProgressionConfig.Bonuses[bonus.id] else nil
		local xp = if row then math.floor(tonumber(bonus.xp) or 0) else 0
		if row and xp > 0 then
			table.insert(long, row.label .. " +" .. commas(xp))
			table.insert(short, row.short .. " +" .. commas(xp))
			table.insert(bare, row.short)
		end
	end
	local paid = HardnessWord.paid(payload)
	local night = if paid then HardnessWord.name(paid.hardness) else ""
	if paid and night ~= "" and (paid.extra ~= 0 or paid.scrip > 0) then
		local worth = ""
		if paid.extra ~= 0 then
			worth = (if paid.extra > 0 then " +" else " -") .. commas(math.abs(paid.extra))
		end
		if paid.scrip > 0 then
			worth ..= " +" .. ProgressionConfig.CurrencySymbol .. " " .. commas(paid.scrip)
		end
		table.insert(long, "ON " .. night .. worth)
		table.insert(short, night .. worth)
		table.insert(bare, night)
	end
	if #long == 0 then
		return { "" }
	end
	return {
		table.concat(long, SEPARATOR),
		table.concat(short, SEPARATOR),
		table.concat(bare, SEPARATOR),
	}
end

--[[ What a claim's drop turned out to be: DAILY DROP +$300, or +◈ 5. "" from a
     server that did not say. ]]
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
		table.insert(parts, ProgressionConfig.CurrencySymbol .. " " .. commas(scrip))
	end
	return if #parts > 0 then "DAILY DROP +" .. table.concat(parts, " ") else ""
end

--[[ The third line, as its parts in the order they are read: what happened
     beyond the raw XP. Built as a list and joined, so a round that levelled AND
     finished two orders says both in one line rather than picking whichever the
     code checked first. Empty parts are left out. ]]
local function detailParts(
	payload: any,
	lead: string,
	orders: string,
	bonus: string,
	mark: string
): { string }
	local parts: { string } = {}
	local function add(text: string)
		if text ~= "" then
			table.insert(parts, text)
		end
	end
	add(lead)
	add(orders)
	--[[ Only the login card carries this today, and it costs a round card
	     nothing: a payload with no `dollars` reads 0 and adds no part. Put ahead
	     of the Scrip because that is the order the streak panel lists them in
	     and two screens describing one reward should not disagree about which
	     currency comes first. ]]
	local dollars = tonumber(payload.dollars) or 0
	if dollars > 0 then
		add(EconomyConfig.Symbol .. commas(dollars))
	end
	add(bonus)
	add(mark)
	return parts
end

--[[ The Scrip, apart from the rest, because on a round's card it is the part
     that counts up. ]]
local function scripOf(payload: any): number
	return math.max(tonumber(payload.scrip) or 0, 0)
end

-- The whole line: the parts, then the Scrip at `scrip`.
local function joinDetail(parts: { string }, scrip: number): string
	local line = table.concat(parts, SEPARATOR)
	if scrip > 0 then
		local amount = ProgressionConfig.CurrencySymbol .. " " .. commas(scrip)
		line = if line == "" then amount else line .. SEPARATOR .. amount
	end
	return line
end

-- Characters, not bytes: "·" is two bytes and "◆" three.
local function chars(text: string): number
	return utf8.len(text) or #text
end

-- ── other controllers ───────────────────────────────────────────────────────

--[[ A method on another controller, if it is registered and has it, with
     everything it returned. Every one this file asks is optional — no debrief
     means no wait, no mirror means a card drawn without a bar — so nothing here
     may throw because one of them is absent. The first value is whether the
     call happened at all. ]]
local function callController(name: string, method: string, ...: any): (boolean, ...any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		return pcall(controller[method], controller, ...)
	end
	return false
end

local function revealSkipped(): boolean
	local ok, skipped = callController("MainMenuController", "revealSkipped")
	return ok and skipped == true
end

-- ── small helpers ───────────────────────────────────────────────────────────

local function countDuration(xp: number): number
	return math.clamp(
		COUNT_BASE + COUNT_PER_DECADE * math.log10(math.max(xp, 0) / COUNT_UNIT + 1),
		AWARD.CountMin,
		AWARD.CountMax
	)
end

local function isMilestone(level: number): boolean
	return level > 0 and level % ProgressionConfig.MilestoneEvery == 0
end

-- Whether any level in (from, to] is a milestone: a static chip's tape.
local function crossedMilestone(from: number, to: number): boolean
	for level = from + 1, to do
		if isMilestone(level) then
			return true
		end
	end
	return false
end

--[[ How wide one line of `text` is in this type. Asked a handful of times per
     card as it arrives, never per frame: on a phone, to make room for the chip
     beside the headline, and on any card that has a note or a promotion to fit
     into the room the chip leaves. ]]
local function measure(text: string, size: number, font: Enum.Font): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" then
		return bounds.X
	end
	return chars(text) * size * CHAR_GUESS
end

-- ── cached writes ───────────────────────────────────────────────────────────

local function setText(label: TextLabel, value: number)
	if shown[label] ~= value then
		shown[label] = value
		label.TextTransparency = value
	end
end

local function setFill(frame: Frame, value: number)
	if shown[frame] ~= value then
		shown[frame] = value
		frame.BackgroundTransparency = value
	end
end

local function setStroke(stroke: UIStroke, value: number)
	if shown[stroke] ~= value then
		shown[stroke] = value
		stroke.Transparency = value
	end
end

--[[ One of the four labels at the bar's ends, `dy` off its row. The left pair
     hang from the card's left edge and the right pair from its right, so a
     card of any width keeps them at its ends. ]]
local function lift(label: TextLabel, dy: number)
	if lifted[label] == dy then
		return
	end
	lifted[label] = dy
	local y = run.bottomY + dy
	if label == nextLabel or label == nextOut then
		label.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, y)
	else
		label.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 6, y)
	end
end

--[[ The bar: how full, and whether it is holding bright on a level just
     crossed. Quantised, so a count that has not visibly moved it does not
     write it. ]]
local function drawBar(fraction: number, bright: boolean)
	local fill = math.floor(math.clamp(fraction, 0, 1) * FILL_STEPS + 0.5) / FILL_STEPS
	if fill ~= run.fill then
		run.fill = fill
		Widgets.setFill(barFill, fill, BAR_HEIGHT)
	end
	if bright ~= run.bright then
		run.bright = bright
		barFill.BackgroundColor3 = if bright then COLOR.AccentBright else COLOR.Accent
	end
end

-- The numbers at the bar's two ends for a player at `level`: this one, and the next or MAX.
local function endTexts(level: number): (string, string)
	if ProgressionConfig.xpForLevel(level) <= 0 then
		return tostring(level), "MAX"
	end
	return tostring(level), tostring(level + 1)
end

--[[ Everything on the card that fades: the card itself under Reduce Motion
     (run.ink), the roll at the bar's ends, and the detail line arriving after
     the count. Written every frame the loop runs, through the caches above, so
     it costs comparisons when nothing changed. ]]
local function drawInk()
	local ink = run.ink
	setFill(card, 1 - ink * (1 - PANEL.Transparency))
	setStroke(cardStroke, 1 - ink * (1 - SHAPE.EdgeRest))
	setFill(edge, 1 - ink)
	setText(headline, 1 - ink)
	setFill(track, 1 - ink * (1 - TRACK_FILL))
	setFill(barFill, 1 - ink)

	-- The roll: the new number up from below, the old one up and away.
	local roll = 1
	if run.rollAt >= 0 and not UiMotion.isReduced() then
		roll = alpha(run.t - run.rollAt, AWARD.LabelRoll)
	end
	local rise = ease.outQuad(roll)
	local incoming = AWARD.LabelSlide * (1 - rise)
	local outgoing = -AWARD.LabelSlide * rise
	lift(levelLabel, incoming)
	lift(nextLabel, incoming)
	lift(levelOut, outgoing)
	lift(nextOut, outgoing)
	setText(levelLabel, 1 - ink * roll)
	setText(nextLabel, 1 - ink * roll)
	setText(levelOut, 1 - ink * (1 - roll))
	setText(nextOut, 1 - ink * (1 - roll))

	--[[ The detail line and the row under it come up together once the count is
	     done. Until then the line is empty, but on a phone whose round had
	     named XP, where those names have it. ]]
	local shownDetail, shownExtras = 1, 1
	if run.detailAt >= 0 then
		shownDetail = if run.reduced then 1 else alpha(run.t - run.detailAt, AWARD.DetailFade)
		shownExtras = shownDetail
	elseif run.counting then
		shownDetail = if run.opening ~= "" then 1 else 0
		shownExtras = 0
	end
	setText(detail, 1 - ink * shownDetail)
	setText(extras, 1 - ink * shownExtras)

	--[[ EXPERIENCE until the count is done; then, on a card with a note, the
	     note, coming up on the detail line's own fade (finishCount swaps the
	     words). A card drawn final has its note from the moment it arrives. ]]
	local shownCaption = 1
	if run.counting and run.note ~= "" and run.detailAt >= 0 then
		shownCaption = shownDetail
	end
	setText(caption, 1 - ink * shownCaption)

	stamp:setInk(ink)
	lamp:draw(ink)
end

local function writeY(y: number)
	if y ~= run.cardY then
		run.cardY = y
		card.Position = UDim2.new(run.xScale, run.xOffset, 0, y)
	end
end

-- ── layout ──────────────────────────────────────────────────────────────────

--[[ The row of named XP, in the longest form that fits. Four names side by side are wider than the card, and the
     last to be cut was the team's. Shorter ones then, the same three ways a phone has them. ]]
local function fitExtras(room: number)
	extras.Size = UDim2.fromOffset(room, EXTRA_ROW)
	for _, form in if run.payload then bonusForms(run.payload) else {} do
		extras.Text = form
		if measure(form, TEXT.Small, FONT.Heading) <= room then
			break
		end
	end
end

--[[
	Where everything on the card goes, for this card: a desktop card at the top
	of the screen, or a phone's docked right in the column THE DEBRIEF leaves it.

	The phone card is AwardFx.CompactHeight tall with the caption dropped, and
	docks with its right edge on the menu's right margin at AwardFx.DockY. Its
	width is 340 where that fits and narrower where it does not: the column runs
	from Reveal.CompactDockX to the margin, and on a 640x360 phone that is about
	280 reference pixels. A 340-pixel card there would start at half the width
	and sit on the verdict line.

	`dock` is a poster's own place for it, by its middle: the foot of a team's
	Campaign. The card is as wide as fits there and comes up from under the screen.
]]
local function layout(compact: boolean, dock: any?)
	local width, height = CARD_WIDTH, CARD_HEIGHT
	if compact then
		height = AWARD.CompactHeight
		local camera = Workspace.CurrentCamera
		if camera and camera.ViewportSize.X > 0 then
			local column = camera.ViewportSize.X
				/ ScaleLayer.getFactor()
				* (1 - MENU.COLUMN_X - REVEAL.CompactDockX)
			width = math.clamp(math.floor(column), COMPACT_MIN_WIDTH, CARD_WIDTH)
		end
	end
	if dock then
		width = math.clamp(math.floor(dock.width), COMPACT_MIN_WIDTH, CARD_WIDTH)
	end
	local rows = if compact then COMPACT else DESKTOP
	--[[ The season's scrap of paper, where there is room for it beside a card at the top. Whether there is one decides
	     where the stamps are said, so the named XP is put together again here. ]]
	local seasonal = run.kind == "Round" and lamp:read(run.payload)
	lamp:clear()
	run.tagged = false
	if run.kind == "Round" then
		local view = Workspace.CurrentCamera
		local across = if view then view.ViewportSize.X / ScaleLayer.getFactor() else 0
		run.tagged = seasonal
			and not compact
			and not dock
			and (across - width) / 2 >= AwardLamp.Wide + SEASON_EDGE
		run.extra = bonusForms(run.payload)[1]
	end
	--[[ The row of named XP, on every card but a phone's. Without a chip the
	     detail line sits beside the headline and the row under it is free. With
	     one the detail line has that row, and the card grows by one more: up,
	     because growing down would cover the tops of the outcome's last letters
	     (RESTING_Y). ]]
	local hasExtras = run.extra ~= "" and not compact
	local extraHeight = if hasExtras and run.chip then EXTRA_ROW else 0
	height += extraHeight
	extras.Visible = hasExtras
	extras.Text = run.extra
	local extrasRoom = width - LAYOUT.PanelPadding * 2 - 6
	-- Two pixels lower when it is right under the headline, whose figures nearly reach it.
	extras.Position =
		UDim2.fromOffset(LAYOUT.PanelPadding + 6, rows.UnderY + (if extraHeight > 0 then extraHeight else 2))

	run.compact = compact
	run.xScale = if compact then 1 - MENU.COLUMN_X else 0.5
	run.restY = if compact then AWARD.DockY else RESTING_Y - extraHeight
	run.hiddenY = -(height + 20)
	run.bottomY = rows.BottomY + extraHeight

	run.docked = dock ~= nil
	run.xOffset = 0
	local camera = Workspace.CurrentCamera
	if dock and camera then
		local screen = camera.ViewportSize.Y / ScaleLayer.getFactor()
		run.xScale, run.xOffset = 0, math.floor(dock.x)
		-- In the middle of its ground, off the cards over it, and all of it on the screen.
		run.restY = math.floor(math.min(math.max(dock.y - height / 2, dock.top), screen - height - 4))
		run.hiddenY = math.ceil(screen) + 20
	end

	card.AnchorPoint = if compact and not dock then Vector2.new(1, 0) else Vector2.new(0.5, 0)
	card.Size = UDim2.fromOffset(width, height)
	caption.Visible = not compact
	headline.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 4, rows.HeadlineY)
	track.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 34, run.bottomY + 4)
	-- The end labels are placed by lift(); this makes them all redraw for the new row.
	table.clear(lifted)

	--[[ What the headline's final number, the widest it will be, leaves on its
	     own row: the chip's on a phone, the detail line's on a card without a
	     chip. ]]
	local besideHeadline = width
		- LAYOUT.PanelPadding * 2
		- 4
		- CHIP_GAP
		- (if run.kind == "Round" then measure(formatXp(run.xp), TEXT.Heading, FONT.Display) else 0)

	--[[ The chip's resting size. A desktop card always has room for StampSlot;
	     a phone's is measured against that number. ]]
	local span = AWARD.StampWidth + LevelStamp.Border * 2
	local slotScale = AWARD.StampSlot
	if compact and run.chip then
		slotScale = math.clamp(besideHeadline / span, SLOT_FLOOR, AWARD.StampSlot)
	end

	-- Where the chip's column starts, counted in from the card's right edge.
	local chipColumn = if run.chip
		then LAYOUT.PanelPadding + span * slotScale + CHIP_GAP
		else LAYOUT.PanelPadding
	local left = LAYOUT.PanelPadding + 6
	if run.chip or compact then
		-- Under the headline, stopping short of the chip's column when there is one.
		run.detailWidth = math.max(width - left - chipColumn, 0)
		detail.AnchorPoint = Vector2.new(0, 0)
		detail.Position = UDim2.fromOffset(left, rows.UnderY)
		detail.Size = UDim2.fromOffset(run.detailWidth, TEXT.Small + 4)
		detail.TextXAlignment = Enum.TextXAlignment.Left
	else
		run.detailWidth = math.max(math.min(width * DETAIL_WIDTH, besideHeadline), 0)
		detail.AnchorPoint = Vector2.new(1, 0)
		detail.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, DETAIL_Y)
		detail.Size = UDim2.new(DETAIL_WIDTH, 0, 0, TEXT.Small + 4)
		detail.TextXAlignment = Enum.TextXAlignment.Right
	end

	--[[ The season's line, at the right end of the row under the headline. Beside a chip that is the ground under
	     it, which nothing else has; without one it takes its room from what stands on that row. ]]
	if run.tagged then
		lamp:placeTag(width, height)
	elseif seasonal then
		local right = width - LAYOUT.PanelPadding
		local limit = if run.chip then span * slotScale else math.floor(width * 0.55)
		local taken = lamp:placeLine(right, rows.UnderY + (if compact then 2 else 3), limit) + CHIP_GAP
		if not run.chip and compact then
			run.detailWidth = math.max(run.detailWidth - taken, 0)
			detail.Size = UDim2.fromOffset(run.detailWidth, TEXT.Small + 4)
		elseif hasExtras and not run.chip then
			extrasRoom -= taken
		end
	end
	if hasExtras then
		fitExtras(extrasRoom)
	end

	--[[ The caption row stops short of the chip's column too, now that it can
	     carry a note as long as thirty characters; the note is fitted to this
	     width, and the truncation set at build is only a backstop. ]]
	run.captionWidth = math.max(width - left - chipColumn, 0)
	caption.Size = UDim2.fromOffset(run.captionWidth, TEXT.Tiny + 2)

	--[[ Where it comes down: as big as there is room for between that number and the
	     card's right edge, against that edge and over the bar's row, so that the number
	     it is for and the levels it is between can be read all through the slam's hold. ]]
	local landScale = math.clamp(besideHeadline / span, slotScale, AWARD.StampRest)
	stamp:layout(
		width - LAYOUT.PanelPadding - span * landScale / 2,
		math.min(height / 2, run.bottomY - (AWARD.StampHeight / 2 + LevelStamp.Border) * landScale),
		landScale,
		width - LAYOUT.PanelPadding - span * slotScale / 2,
		rows.SlotY,
		slotScale,
		compact
	)
end

-- ── the loop's lifecycle ────────────────────────────────────────────────────

local function stopLoop()
	if not running then
		return
	end
	running = false
	runTrove:clean()
end

local function startLoop()
	if running then
		return
	end
	running = true
	runTrove:connect(RunService.RenderStepped, step)
end

--[[ The card off the screen and everything on it forgotten. The end of every
     exit, and the start of every new card. ]]
local function hide()
	card.Visible = false
	stamp:clear()
	lamp:clear()
	run.leaving = false
	--[[ Unknown from here: an exit tween cut short leaves the card wherever it
	     got to, so the next card's first position is written whatever it is. ]]
	run.cardY = math.huge
end

--[[ The exit, as it always was: a tween off the way it came. It runs on its own
     after the loop has gone, which is the point of keeping it a tween. ]]
local function slideTo(y: number, token: number)
	local tween = TweenService:Create(
		card,
		TweenInfo.new(MOTION.Normal, MOTION.Easing, MOTION.EasingDirection),
		{ Position = UDim2.new(run.xScale, run.xOffset, 0, y) }
	)
	exitTrove:add(tween)
	exitTrove:add(function()
		tween:Cancel()
	end)
	exitTrove:add(tween.Completed:Connect(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed and token == generation then
			hide()
		end
	end))
	tween:Play()
end

--[[ Time to go. Slides out, or under Reduce Motion fades out through the loop —
     a slide is exactly the movement that setting is for. ]]
local function leave(token: number)
	if token ~= generation or not card.Visible then
		return
	end
	if UiMotion.isReduced() then
		run.leaving = true
		run.leaveT = 0
		startLoop()
		return
	end
	run.cardY = run.hiddenY
	slideTo(run.hiddenY, token)
end

--[[
	Everything has landed: decide how long the card holds, and stop the loop.

	A round's card holds HoldAfter — but has slid out by LeaveBy after
	RoundEnded, when the vote is about to open, and never earlier than MinShow
	past its stamp. When those disagree, the stamp wins: a late award (a slow
	profile write) can sit over the vote for a moment, which is better than a
	level-up nobody had time to see. Login and Pass cards keep their five
	seconds from the moment they started to land.
]]
local function settle()
	local now = os.clock()
	local exitAt: number
	if run.kind == "Round" then
		exitAt = now + AWARD.HoldAfter
		local ended = roundEndedAt
		if ended and run.receivedAt - ended < ROUND_LINK then
			exitAt = math.min(exitAt, ended + AWARD.LeaveBy - MOTION.Normal)
		end
		local landed = stamp:landedAt()
		exitAt = math.max(exitAt, (landed or now) + AWARD.MinShow, now)
	else
		exitAt = math.max(run.shownAt + HOLD_SECONDS, now)
	end
	stopLoop()
	exitTrove:add(task.delay(exitAt - now, leave, run.token))
end

-- ── the count ───────────────────────────────────────────────────────────────

--[[ A level crossed, mid-count. The bar has filled: it holds full and bright
     for CrossHold, and the first crossing stamps LEVEL N while later ones bump
     the number. The headline lights up on the first, because from here on the
     number it is counting is a number that levelled somebody. ]]
local function cross(level: number)
	run.crossings += 1
	run.holdUntil = run.t + AWARD.CrossHold
	if run.crossings == 1 then
		headline.TextColor3 = COLOR.AccentBright
		stamp:play(level, isMilestone(level))
	else
		stamp:bump(level, isMilestone(level))
	end
end

--[[ The bar on the count's clock: `gained` XP of the round so far, unrounded,
     walked through the levels from where the player started. Every level it
     passes is crossed; the ends roll once for however many passed this frame. ]]
local function advance(gained: number)
	local from = run.cursor
	local cost = ProgressionConfig.xpForLevel(run.cursor)
	while cost > 0 and run.cursor < run.level1 and gained - run.base >= cost do
		run.base += cost
		run.cursor += 1
		cross(run.cursor)
		cost = ProgressionConfig.xpForLevel(run.cursor)
	end
	if run.cursor ~= from then
		local oldLeft, oldRight = endTexts(from)
		local newLeft, newRight = endTexts(run.cursor)
		levelOut.Text = oldLeft
		nextOut.Text = oldRight
		levelLabel.Text = newLeft
		nextLabel.Text = newRight
		run.rollAt = run.t
	end

	if run.t < run.holdUntil then
		drawBar(1, true)
	elseif cost <= 0 then
		drawBar(1, false)
	else
		drawBar((gained - run.base) / cost, false)
	end
end

--[[ The count is done: the bar is exactly where the mirror says, and the detail
     line comes up with its Scrip counting from nothing, silently — the XP had
     the ticks, and two counters ticking at once is a clock, not a reward. ]]
local function finishCount()
	run.counted = true
	run.detailAt = run.t
	detail.Text = run.line
	-- The caption says what is next from here, fading up with the detail line.
	if run.note ~= "" then
		caption.Text = run.note
		caption.TextColor3 = run.noteColor
	end
	if run.scrip > 0 then
		run.scripping = true
		scripCount:run(0, run.scrip, AWARD.ScripCount)
		if run.skipped then
			scripCount:finish()
		end
	end
end

local function startCount()
	run.started = true
	xpCount:run(0, run.xp, countDuration(run.xp))
end

--[[ The count's frame. Returns whether any of it is still moving: the roll, the
     bright hold, the XP, the detail line's fade and its Scrip. ]]
local function stepCount(dt: number): boolean
	if not run.started then
		if run.t < run.countAt then
			return true
		end
		startCount()
	end

	--[[ THE DEBRIEF's skip means "everything, now" for the whole screen: the
	     count jumps to its end. The stamp it crosses into still plays. ]]
	if not run.skipped and revealSkipped() then
		run.skipped = true
		if xpCount:isRunning() then
			xpCount:finish()
		end
		if scripCount:isRunning() then
			scripCount:finish()
		end
		lamp:finish()
	end

	local moving = lamp:step(dt)
	if not run.counted then
		local rolling = xpCount:step(dt)
		advance(xpCount:value())
		if not rolling and run.openingEnds < 0 then
			-- Everything the count had to say has been said: the season's turn.
			lamp:begin(run.reduced or run.skipped)
			local hold = if run.reduced then OPENING_HOLD_STILL else OPENING_HOLD
			run.openingEnds = run.t + (if run.opening ~= "" then hold else 0)
		end
		if not rolling and (run.t >= run.openingEnds or run.skipped) then
			finishCount()
		end
		moving = true
	elseif run.t < run.holdUntil then
		advance(run.xp)
		moving = true
	else
		drawBar(run.into1 / run.cost1, false)
	end

	if run.scripping then
		run.scripping = scripCount:step(dt)
		moving = moving or run.scripping
	end
	if run.rollAt >= 0 and run.t - run.rollAt < AWARD.LabelRoll then
		moving = true
	end
	if run.detailAt >= 0 and run.t - run.detailAt < AWARD.DetailFade then
		moving = true
	end
	return moving
end

-- ── a card's life ───────────────────────────────────────────────────────────

--[[ The bar and its ends from whatever the mirror says NOW: the state after the
     award. Every card that does not count draws this — Login, Pass, and a round
     whose numbers could not be trusted to count from. ]]
local function drawFinal()
	local ok, level, into, cost = callController("ProgressionController", "getLevelProgress")
	if not ok or typeof(level) ~= "number" or typeof(into) ~= "number" or typeof(cost) ~= "number" then
		levelLabel.Text = ""
		nextLabel.Text = ""
		drawBar(0, false)
		return
	end
	levelLabel.Text = tostring(level)
	if cost <= 0 then
		nextLabel.Text = "MAX"
		drawBar(1, false)
	else
		nextLabel.Text = tostring(level + 1)
		drawBar(into / cost, false)
	end
end

--[[ The grade this round's levels crossed into, or nil: RecordConfig.gradeFor
     at the level reached against the level the round began on. ]]
local function promotion(): string?
	if run.levels <= 0 or run.level <= 0 then
		return nil
	end
	local before = RecordConfig.gradeFor(run.level - run.levels)
	local after, grade = RecordConfig.gradeFor(run.level)
	return if after > before then grade.label else nil
end

--[[ The word a phone's detail line gets for what this round did to the service
     record, which its caption row cannot show: NEW RECORD, then the rarer NEW
     TITLE over NEW MARK, plural for several. "" for none. ]]
local function markWord(records: { any }, feats: { any }): string
	if #records > 0 then
		return if #records == 1 then "NEW RECORD" else "NEW RECORDS"
	end
	if #feats == 0 then
		return ""
	end
	for _, feat in feats do
		if typeof(feat) == "table" and typeof(feat.title) == "table" then
			return "NEW TITLE"
		end
	end
	return if #feats == 1 then "NEW MARK" else "NEW MARKS"
end

-- Whether `text` fits the detail line's room.
local function detailFits(text: string): boolean
	return measure(text, TEXT.Small, FONT.Heading) <= run.detailWidth
end

--[[
	A round's third line in the longest form that fits the room layout() has
	just given it, measured with the Scrip at its final value.

	Each part comes with the ways it can be said, longest first, and they give
	way in this order: the levels (PROMOTED · TORCH, PROMOTED, 2 LEVELS, and
	nothing at all beside a chip that already says where the round ended), then
	the orders, then a phone's named XP, and last the word for what is new on the
	record. The Scrip never does: it used to run off the end of the line on any
	good round, because "5 LEVELS   2 ORDERS COMPLETE   ◈ 205" is 209 pixels and
	the chip leaves 159.
]]
local function fitDetail(payload: any, bonuses: { string }): { string }
	local plain = levelPart(payload, run.chip)
	local leads = { plain }
	local grade = promotion()
	if grade then
		leads = { "PROMOTED" .. NOTE_JOIN .. grade, "PROMOTED", plain }
	end
	if run.chip and plain ~= "" then
		table.insert(leads, "")
	end
	local word = if run.compact then markWord(run.records, run.feats) else ""
	local marks = if word ~= "" then { word, "" } else { "" }

	local scrip = scripOf(payload)
	local parts: { string } = {}
	for _, mark in marks do
		for _, bonus in bonuses do
			for _, orders in orderForms(payload) do
				for _, lead in leads do
					parts = detailParts(payload, lead, orders, bonus, mark)
					if detailFits(joinDetail(parts, scrip)) then
						return parts
					end
				end
			end
		end
	end
	-- Not even the shortest of everything: that, and the truncation set at build.
	return parts
end

--[[ A round's third line, and on a phone what stands in its place while the XP
     counts. ]]
local function writeRoundDetail()
	local payload = run.payload
	if typeof(payload) ~= "table" then
		return
	end

	--[[ A phone's named XP: the longest form that fits, in the line's place
	     until the count is done. A card drawn final has no count to wait for, so
	     there the names take their chances in the line itself. ]]
	run.opening = ""
	local inLine = { "" }
	if run.compact and run.extra ~= "" then
		local forms = bonusForms(payload)
		if run.counting then
			for _, form in forms do
				if detailFits(form) then
					run.opening = form
					break
				end
			end
		else
			inLine = forms
			table.insert(inLine, "")
		end
	end

	local parts, scrip = fitDetail(payload, inLine), scripOf(payload)
	if run.counting then
		run.scrip = scrip
		local prefix = table.concat(parts, SEPARATOR)
		if prefix ~= "" and scrip > 0 then
			prefix ..= SEPARATOR
		end
		run.prefix = prefix
		--[[ What the line will say once it lands, so a card with no Scrip to
		     count still has its orders to fade up. ]]
		run.line = if scrip > 0 then formatDetail(0) else prefix
		detail.Text = run.opening
	else
		detail.Text = joinDetail(parts, scrip)
	end
end

--[[
	The caption's note: a personal best this round beat, else what it did to the
	service record, else the tier the Scrip now covers, else GoalBook's next
	career goal. Each comes in
	its longest form that is inside `limit` characters AND inside the caption
	row in pixels; "" leaves EXPERIENCE up.
]]
local function noteFor(limit: number): (string, Color3)
	local room = run.captionWidth
	local function fits(text: string): boolean
		return text ~= "" and chars(text) <= limit and measure(text, TEXT.Tiny, FONT.Body) <= room
	end

	local records = run.records
	if #records > 0 then
		local best = records[1]
		local head = if #records == 1 then "NEW RECORD" else #records .. " NEW RECORDS"
		for _, form in { head .. NOTE_JOIN .. best.label, head .. NOTE_JOIN .. best.short, head } do
			if fits(form) then
				return form, COLOR.AccentBright
			end
		end
		return "", COLOR.TextDim
	end

	local feats = run.feats
	if #feats > 0 then
		local title: any = nil
		for _, feat in feats do
			if typeof(feat) == "table" and typeof(feat.title) == "table" then
				title = feat.title
				break
			end
		end
		local first = feats[1]
		local forms: { string }
		if title then
			forms =
				{ "NEW TITLE" .. NOTE_JOIN .. RecordConfig.EarnedMark .. tostring(title.label), "NEW TITLE" }
		elseif #feats == 1 then
			forms = { "NEW MARK" .. NOTE_JOIN .. tostring(first.label), "NEW MARK" }
		else
			local many = #feats .. " NEW MARKS"
			forms = { many .. NOTE_JOIN .. tostring(first.label), many }
		end
		for _, form in forms do
			if fits(form) then
				return form, COLOR.AccentBright
			end
		end
		return "", COLOR.TextDim
	end

	local gotClaim, claimable = callController("ProgressionController", "canClaim")
	local gotTier, tier = callController("ProgressionController", "getPassTier")
	if gotClaim and claimable == true and gotTier and typeof(tier) == "number" then
		local ready = string.format("TIER %02d READY TO CLAIM", math.floor(tier) + 1)
		if fits(ready) then
			return ready, COLOR.Accent
		end
	end

	--[[ GoalBook's longest form inside the budget. When that is too wide for the
	     row, it is asked again one character tighter, which hands back its next
	     form down: the tier without its reward's name, the mark without its
	     estimate. ]]
	local gotGoal, goal = callController("GoalBook", "careerGoal", limit)
	if gotGoal and typeof(goal) == "string" and goal ~= "" then
		if fits(goal) then
			return goal, COLOR.TextSecondary
		end
		local gotShorter, shorter = callController("GoalBook", "careerGoal", chars(goal) - 1)
		if gotShorter and typeof(shorter) == "string" and shorter ~= goal and fits(shorter) then
			return shorter, COLOR.TextSecondary
		end
	end
	return "", COLOR.TextDim
end

--[[ A round card's note, worked out as it lands: on a desktop only, where the
     caption row exists. A card drawn final shows it at once; a counting card
     keeps EXPERIENCE until finishCount swaps the words. ]]
local function writeNote()
	run.note, run.noteColor = "", COLOR.TextDim
	if run.compact then
		return
	end
	run.note, run.noteColor = noteFor(if run.chip then NOTE_CHIP else NOTE_FREE)
	if run.note ~= "" and not run.counting then
		caption.Text = run.note
		caption.TextColor3 = run.noteColor
	end
end

--[[ The card comes in: laid out for this screen, every line written for the
     moment it lands, and the drop begun — or, under Reduce Motion, the fade. ]]
local function arrive(compact: boolean, dock: any?)
	run.waiting = false
	layout(compact, dock)
	if run.kind == "Round" then
		writeRoundDetail()
		writeNote()
	end
	run.t = 0
	run.shownAt = os.clock()
	run.reduced = UiMotion.isReduced()
	run.leaving = false
	run.ink = if run.reduced then 0 else 1
	run.dropped = run.reduced
	run.countAt = if run.reduced then 0 else AWARD.CountAt

	levelOut.Text = ""
	nextOut.Text = ""
	if run.counting then
		headline.Text = formatXp(0)
		headline.TextColor3 = COLOR.TextPrimary
		local left, right = endTexts(run.level0)
		levelLabel.Text = left
		nextLabel.Text = right
		drawBar(run.into0 / math.max(ProgressionConfig.xpForLevel(run.level0), 1), false)
	end

	--[[ A static chip lands with the card: the level-up is still news, so it is
	     still heard. ]]
	if run.kind == "Round" and not run.counting and run.chip then
		stamp:place(run.level, crossedMilestone(run.level - run.levels, run.level), true)
	end

	if run.reduced then
		drop:reset(run.restY)
		writeY(run.restY)
	else
		drop:reset(run.hiddenY)
		drop.target = run.restY
		writeY(run.hiddenY)
	end
	-- A card that does not count has its numbers from the start, and so has the season.
	if not run.counting then
		lamp:begin(true)
		lamp:step(0)
	end
	card.Visible = true
	drawInk()
end

-- While a round's card waits on the debrief: has its moment come?
local function poll()
	local ok, seconds, compact, dock = callController("MainMenuController", "awardDelay")
	local ready = not ok or typeof(seconds) ~= "number" or seconds <= 0
	if ready or os.clock() - run.receivedAt >= WAIT_CAP then
		arrive(ok and compact == true, if ok and typeof(dock) == "table" then dock else nil)
	end
end

function step(dt: number)
	if run.waiting then
		poll()
		return
	end

	-- Leaving under Reduce Motion: the card fades out where it is.
	if run.leaving then
		run.leaveT += dt
		run.ink = 1 - alpha(run.leaveT, MOTION.Normal)
		drawInk()
		if run.ink <= 0 then
			hide()
			stopLoop()
		end
		return
	end

	run.t += dt
	local moving = stamp:step(dt)

	if run.counting then
		local counting = stepCount(dt)
		moving = moving or counting
	end

	-- The landing: the drop's spring, or Reduce Motion's fade in place.
	local y = run.restY
	if run.reduced then
		run.ink = alpha(run.t, MOTION.Normal)
		moving = moving or run.ink < 1
	elseif not run.dropped then
		y = UiMotion.springStep(drop, dt)
		if drop:isSettled(DROP_EPSILON) then
			drop:reset(run.restY)
			y = run.restY
			run.dropped = true
		else
			moving = true
		end
	end
	writeY(y + stamp:offset())
	drawInk()

	if not moving then
		settle()
	end
end

--[[
	Turns a Round award into the numbers its card counts with.

	The mirror already holds the state after the award — the server syncs
	before it fires (ProgressionService.awardRound) — so the start is the
	total it describes, less the XP the award reports, resolved by the same
	function that levelled the profile. Two things must agree before that is
	trusted: the level the mirror is at against the one the award reached,
	and the levels the arithmetic crosses against the levels the award says
	were crossed. Either disagreeing means the mirror is not the profile the
	award came from, and a count from it would be a count from a wrong number.
]]
local function prepareRound()
	run.counting = false
	run.chip = run.levels > 0 and run.level > 0

	local ok, level, into, cost = callController("ProgressionController", "getLevelProgress")
	if not ok or typeof(level) ~= "number" or typeof(into) ~= "number" or typeof(cost) ~= "number" then
		return
	end
	if run.level <= 0 then
		-- An award that did not say where it ended: the mirror's word for it.
		run.level = level
		run.chip = run.levels > 0
	elseif level ~= run.level then
		warn(
			string.format(
				"[AwardController] the mirror is at level %d and the award reached %d; drawing the final state",
				level,
				run.level
			)
		)
		return
	end
	if cost <= 0 then
		-- The top of the curve: MAX, and nothing left to count into.
		return
	end

	local total = into
	for each = 1, level - 1 do
		total += ProgressionConfig.xpForLevel(each)
	end
	local before = total - run.xp
	if before < 0 then
		warn(
			string.format(
				"[AwardController] +%d XP is more than the profile holds; drawing the final state",
				run.xp
			)
		)
		return
	end
	local level0, into0 = ProgressionConfig.resolve(before)
	if level - level0 ~= run.levels then
		warn(
			string.format(
				"[AwardController] counting back from level %d crosses %d levels and the award says %d; "
					.. "drawing the final state",
				level,
				level - level0,
				run.levels
			)
		)
		return
	end

	run.counting = true
	run.level0 = level0
	run.into0 = into0
	run.level1 = level
	run.into1 = into
	run.cost1 = cost
	run.cursor = level0
	run.base = -into0

	--[[ The acceptance check, printed where a tester can read it: the start
	     this card rebuilt, against the mirror as it stood when RoundEnded
	     arrived — before this round was paid. Studio only. ]]
	if RunService:IsStudio() then
		local against = if preRound.known
			then string.format(
				"the mirror at RoundEnded read level %d, %d/%d (%s)",
				preRound.level,
				preRound.into,
				preRound.cost,
				if preRound.level == level0 and preRound.into == into0 then "match" else "MISMATCH"
			)
			else "no mirror reading from RoundEnded"
		print(
			string.format(
				"[AwardController] +%d XP: rebuilt the start as level %d, %d/%d, ending at level %d, %d/%d; %s",
				run.xp,
				level0,
				into0,
				ProgressionConfig.xpForLevel(level0),
				level,
				into,
				cost,
				against
			)
		)
	end
end

local function onAwarded(payload: any)
	if typeof(payload) ~= "table" then
		return
	end

	local kind = payload.kind
	if kind == "Pass" then
		--[[ Only a SUCCESSFUL claim gets a card. A refusal is already answered on
		     the panel the player is looking at, and answering it twice in two
		     places is how one of them ends up saying something different. ]]
		if payload.ok ~= true then
			return
		end
	elseif kind == "Round" then
		--[[ A round somebody spent dead on wave one is worth nothing, and a card
		     saying so is a card that makes the system look broken. ]]
		if (tonumber(payload.xp) or 0) <= 0 then
			return
		end
	elseif kind ~= "Login" then
		return
	end

	--[[ No toast under an open panel (docs/UI_MOTION.md). A tier or a streak
	     claimed in CAREER is celebrated on the row that was pressed, and this
	     card would land under the panel — on a phone, wholly behind it. Asked
	     now, as the award arrives: CAREER closed first means the card is the
	     only place left to see it, and it lands as it always did. Before the
	     generation moves, so a round's card already up is not taken down for a
	     card that was never shown. ]]
	if kind == "Pass" or kind == "Login" then
		local ok, open = callController("CareerController", "isOpen")
		if ok and open == true then
			return
		end
	end

	--[[ A new card. Whatever the last one was doing — waiting, counting,
	     stamping, holding or leaving — stops here, and it is taken down at once
	     rather than left to finish over the top of this one. ]]
	generation += 1
	exitTrove:clean()
	stopLoop()
	hide()

	run.token = generation
	run.kind = kind
	run.receivedAt = os.clock()
	run.counting = false
	run.chip = false
	run.started = false
	run.counted = false
	run.skipped = false
	run.crossings = 0
	run.holdUntil = -1
	run.rollAt = -1
	run.detailAt = -1
	run.scripping = false
	run.xp = 0
	run.scrip = 0
	run.levels = 0
	run.level = 0
	run.payload = nil
	run.feats = {}
	run.records = {}
	run.extra = ""
	run.line = ""
	run.opening = ""
	run.openingEnds = -1
	run.note = ""
	headline.TextColor3 = COLOR.TextPrimary
	caption.Text = CAPTION
	caption.TextColor3 = COLOR.TextDim

	if kind == "Pass" then
		local tier = tonumber(payload.tier) or 0
		local reward = ProgressionConfig.PassTrack[tier]
		headline.Text = string.format("TIER %02d", tier)
		headline.TextColor3 = COLOR.Accent
		detail.Text = if reward then reward.label else ""
		drawFinal()
		arrive(false)
		startLoop()
		return
	end

	if kind == "Login" then
		--[[ The card the whole streak is for. It says the STREAK rather than the
		     rung, because "DAY 3" is what the panel already showed and "12 DAY
		     STREAK" is the number a player is actually keeping. ]]
		local streak = math.max(math.floor(tonumber(payload.streak) or 1), 1)
		headline.Text = string.format("%d DAY STREAK", streak)
		headline.TextColor3 = COLOR.AccentBright
		detail.Text = joinDetail(detailParts(payload, "", "", "", ""), scripOf(payload))
		run.extra = dropText(payload.drop)
		drawFinal()
		arrive(false)
		startLoop()
		return
	end

	run.xp = math.floor(tonumber(payload.xp) or 0)
	run.levels = math.max(math.floor(tonumber(payload.levels) or 0), 0)
	run.level = math.floor(tonumber(payload.level) or 0)
	run.payload = payload
	prepareRound()

	--[[ The rungs this round passed, taken now: the sync that folded the round
	     into the lifetime landed just before this award, and takeFeats hands
	     each feat out once, so they are this card's from here — kept on it
	     however long it waits behind the poster. ]]
	local gotFeats, feats = callController("ProgressionController", "takeFeats", FEAT_AGE)
	run.feats = if gotFeats and typeof(feats) == "table" then feats else {}
	-- And the personal bests it beat, handed over the same way.
	local gotRecords, records = callController("ProgressionController", "takeRecords", FEAT_AGE)
	run.records = if gotRecords and typeof(records) == "table" then records else {}

	--[[ The detail line and the note are written as the card arrives (see
	     arrive): how much room they have depends on whether it lands as a
	     phone's card, which the debrief only says then. ]]
	if not run.counting then
		headline.Text = formatXp(run.xp)
		headline.TextColor3 = if run.levels > 0 then COLOR.AccentBright else COLOR.TextPrimary
		drawFinal()
	end

	-- On the results clock: the loop asks the debrief every frame until it may land.
	run.waiting = true
	startLoop()
end

--[[ The round is over and the poster is going up: the results clock starts
     here, and the mirror still holds the profile as it was before the round
     was paid. ]]
local function onRoundEnded()
	roundEndedAt = os.clock()
	local ok, level, into, cost = callController("ProgressionController", "getLevelProgress")
	preRound.known = ok
		and typeof(level) == "number"
		and typeof(into) == "number"
		and typeof(cost) == "number"
	if preRound.known then
		preRound.level = level
		preRound.into = into
		preRound.cost = cost
	end
end

-- ── build ───────────────────────────────────────────────────────────────────

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Award"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Award
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")

	--[[ Passive on purpose: never Active, nothing on it a button. It can sit
	     over a poster's buttons for a moment as it lands, and a tap there
	     belongs to the poster. ]]
	card = Widgets.frame(layer, "Card", COLOR.Panel, PANEL.Transparency)
	card.Active = false
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, HIDDEN_Y)
	card.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	card.Visible = false
	cardStroke = Widgets.edge(card, SHAPE.Card)
	edge = Widgets.stripe(card, "Edge", COLOR.Accent)

	caption = Widgets.label(card, "Caption", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	caption.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 6, 8)
	caption.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Tiny + 2)
	-- A backstop only: every note is fitted to the row before it is written.
	caption.TextTruncate = Enum.TextTruncate.AtEnd
	caption.Text = CAPTION

	headline = Widgets.label(card, "Headline", FONT.Display, TEXT.Heading, COLOR.TextPrimary)
	headline.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 4, DESKTOP.HeadlineY)
	headline.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, TEXT.Heading)
	headline.Text = ""

	--[[ Two labels at each end of the bar: the number showing, and the one it
	     just replaced, which rolls up and away as the new one rises into its
	     place. The outgoing pair is invisible whenever nothing is rolling. ]]
	levelLabel = Widgets.label(card, "Level", FONT.Numeric, TEXT.Tiny, COLOR.TextSecondary)
	levelLabel.Size = UDim2.fromOffset(26, TEXT.Tiny + 2)
	levelOut = Widgets.label(card, "LevelOut", FONT.Numeric, TEXT.Tiny, COLOR.TextSecondary)
	levelOut.Size = UDim2.fromOffset(26, TEXT.Tiny + 2)
	levelOut.TextTransparency = 1

	nextLabel = Widgets.label(card, "Next", FONT.Numeric, TEXT.Tiny, COLOR.TextDim)
	nextLabel.AnchorPoint = Vector2.new(1, 0)
	nextLabel.Size = UDim2.fromOffset(26, TEXT.Tiny + 2)
	nextLabel.TextXAlignment = Enum.TextXAlignment.Right
	nextOut = Widgets.label(card, "NextOut", FONT.Numeric, TEXT.Tiny, COLOR.TextDim)
	nextOut.AnchorPoint = Vector2.new(1, 0)
	nextOut.Size = UDim2.fromOffset(26, TEXT.Tiny + 2)
	nextOut.TextXAlignment = Enum.TextXAlignment.Right
	nextOut.TextTransparency = 1

	track = Widgets.frame(card, "Track", COLOR.Background, TRACK_FILL)
	track.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 34, DESKTOP.BottomY + 4)
	track.Size = UDim2.new(1, -(LAYOUT.PanelPadding * 2 + 68), 0, BAR_HEIGHT)
	Widgets.round(track)
	barFill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
	Widgets.round(barFill)
	Widgets.setFill(barFill, 0, BAR_HEIGHT)

	detail = Widgets.label(card, "Detail", FONT.Heading, TEXT.Small, COLOR.Accent)
	detail.AnchorPoint = Vector2.new(1, 0)
	detail.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, DETAIL_Y)
	detail.Size = UDim2.new(DETAIL_WIDTH, 0, 0, TEXT.Small + 4)
	detail.TextXAlignment = Enum.TextXAlignment.Right
	detail.TextTruncate = Enum.TextTruncate.AtEnd
	detail.Text = ""

	-- Placed by layout(), and only ever on a card that has something to put on it.
	extras = Widgets.label(card, "Extras", FONT.Heading, TEXT.Small, COLOR.AccentBright)
	extras.Position = UDim2.fromOffset(LAYOUT.PanelPadding + 6, DESKTOP.UnderY)
	extras.Size = UDim2.new(1, -(LAYOUT.PanelPadding * 2 + 6), 0, EXTRA_ROW)
	extras.TextTruncate = Enum.TextTruncate.AtEnd
	extras.Text = ""
	extras.Visible = false

	lamp = AwardLamp.new(card)

	-- Last, so the chip and its shockwave are the newest children: over everything.
	stamp = LevelStamp.new(card)
	trove:add(stamp)

	xpCount = UiMotion.CountUp.new(headline, formatXp, { tick = CUE.CountTick })
	scripCount = UiMotion.CountUp.new(detail, formatDetail)

	run.compact = false
	drawInk()
end

--[[ Whether the card stands at the top of the screen right now, where the lobby
     clock's chip hangs (UI/LobbyClock): on anything but a phone, whose card docks
     lower, and a team's Campaign, whose card is at the foot. After a Classic win
     that clock is already running, and the chip is drawn over this, across the XP
     and the LEVEL it had just earned. ]]
function AwardController:isAtTop(): boolean
	return card ~= nil and card.Visible and not run.compact and not run.docked
end

-- Whether it is on the screen at all, wherever it stands: a badge's card waits for it (UI/BadgeCard).
function AwardController:isUp(): boolean
	return card ~= nil and card.Visible
end

function AwardController:init()
	build()
end

function AwardController:start()
	local store = Registry.find("ProgressionController")
	if store and store.awarded then
		trove:add(store.awarded:connect(onAwarded))
	end
	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, onRoundEnded)
end

function AwardController:destroy()
	generation += 1
	exitTrove:destroy()
	runTrove:destroy()
	running = false
	trove:destroy()
end

Registry.register("AwardController", AwardController)

return AwardController
