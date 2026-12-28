--!nonstrict
--[[
	OrdersController — your level and today's orders, without leaving the round.

	── WHY THIS EXISTS ──────────────────────────────────────────────────────────
	PauseController's own comment already made the argument: today's orders are
	things you do DURING a round. "Revive four teammates" is a decision you make
	at wave three, not one you plan in a menu, and a player who has to pause the
	game to find out they are on three of four has a quest system that is not
	part of the game.

	Everything about progression lived somewhere the round is not — the CAREER
	panel to look at it, the award card once it is over. This is the part that is
	on screen while it is being earned.

	── WHAT IT DRAWS AND WHAT IT DELIBERATELY DOES NOT ──────────────────────────
	Level, the bar into the next one, Scrip, and the day's three orders with a
	live count, each in the few words that fit beside it (ProgressionConfig's
	`card`). It does not draw the battle pass: a track you claim between rounds
	is not something a player acts on with a horde on them, and the card is small
	because a corner of a shooter is not a menu. The first win of the day and the
	week's orders are not on it either, for the same reason: a win is not a thing
	you are partway through, and a week's order moves a little a day. One of
	those being finished is still said, across the header.

	── ON A PHONE IT IS ITS HEADER ─────────────────────────────────────────────
	The left column of a phone holds this card, the clue counter under it and up
	to four health bars over the thumbstick, in 520 reference pixels, and the
	health bars never give way (UI/TouchLayout). So there the card is the level,
	the round's XP, the Scrip and the bar, and the three rows are away. They come
	back for the seconds a moment plays, if there is room for them over the bars;
	if there is not, an order's moment is said across the header like the rest.

	── THE LEDGER ───────────────────────────────────────────────────────────────
	The committed bar does not move during a round, and that is correct rather
	than broken — ProgressionService commits XP once, at the end. What moves is
	what the round has earned SO FAR, which ProgressionController.pendingRound
	works out from StatsUpdated with the payout's own arithmetic: a bright
	+412 XP in the header, a dim segment running on along the bar past the
	committed fill, and LEVEL 7 +1 once the round has earned a whole level.

	None of it is banked until the award, and the card never pretends otherwise.
	It is all in the pending colours — AccentBright figures, the AccentDim
	segment — and every moment that announces part of it says AT ROUND END or
	PENDING in words. A win and what is paid on top of one are never in it,
	because the middle of a round cannot know them; the award card adds them. So
	for a player still in the match when the round ends, the award is never less
	than the last figure this showed (one who walked out is shown none).

	── IT IS QUIET UNTIL SOMETHING HAPPENS ──────────────────────────────────────
	A permanent bright block in the corner of a horde shooter is noise for the
	fifteen minutes nothing is happening to it. This sits dim, and brightens for
	a couple of seconds when an order actually advances — which is the only
	moment the information is worth a player's attention. See `pulse`.

	Four things get more than a pulse, because they are the moments the round
	becomes worth something new: a level it will bank, an order it has
	finished, a mark on the service record it has passed, and a level of the gun
	in their hands (UI/SmithStore), which is the one that is paid at once and
	says so by saying nothing of ROUND END. Each is a MOMENT —
	three seconds of words in the card, one at a time, from a short queue (see
	`moments`). None of them lands on an opened panel or under the main menu: a
	moment nobody can see is dropped, not saved for later, and the numbers carry
	on updating underneath it.

	── AND IT IS NOT THE CAREER PANEL ───────────────────────────────────────────
	It reads ProgressionController exactly like every other screen and decides
	nothing. No claim button, no worn-title picker, no quest that can be finished
	from here. Anything a player wants to DO with their progression is still one
	pause away, where there is room to think about it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Covering)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local SHAPE = UITheme.Shape
local LEDGER = UITheme.Ledger
local MOMENT = UITheme.Moment
local MOTION = UITheme.Motion
local SHOP_FX = UITheme.ShopFx
local TEXT = UITheme.TextSize

local CUE = AudioConfig.UI
local GA = Attributes.Game
local ROUND = Enums.RoundState

local player = Players.LocalPlayer

--[[
	Top-left, which is the one corner of the HUD nothing else claims: the
	survivor panels are bottom-left, with the ability cards over them where those
	are drawn (never on touch), the kill feed is top-right, the hotbar and the
	wallet are bottom-right, and the wave banner owns the centre.

	Except that Roblox's unibar is in that corner too — the logo button, the chat
	toggle, the party icons — and the HUD's ScreenGuis all set IgnoreGuiInset,
	which is right for a crosshair and a vignette and wrong for the one element
	that lives exactly where the platform draws its own. So the card starts under
	the inset, a little clear of it, and asks again on every resize rather than
	having a number of its own: it is taller on a phone than on a desktop, and
	Roblox has changed it more than once. TouchLayout.cardTop works it out, and
	cardWidth how wide a phone's boss bar leaves it: 208, or a little less.
]]
local LEVEL_HEIGHT = 18
local BAR_HEIGHT = 4
local ORDER_HEIGHT = 26
local ORDER_GAP = 3

--[[ The header row, left to right: the level (UITheme.Ledger.LevelWidth), the
     pending XP right-aligned against the Scrip, and the Scrip at the right
     edge. 70 + 60 + 58 is the inner width of the card, 188, so the three tile
     it; the pending label's right edge sits PENDING_INSET in from the right,
     2 px clear of the Scrip's box.

     Measured against the real faces (Oswald, Roboto Condensed): every LEVEL n
     and LEVEL n +k up to 200 draws at the full TEXT.Small in its 70 px, so the
     level's TextScaled is a guard that never shrinks it, and +9,999 XP is
     48 px of the pending label's 60. The closest the level text and the
     pending text get is about 13 px. ]]
local SCRIP_WIDTH = 58
local PENDING_INSET = SCRIP_WIDTH + 2
--[[ And on a phone, whose card can be 22 px narrower and draws both figures at
     TextSize.Small: a five-figure Scrip is 45 px of its box there, so the pending
     figure comes in to just clear of that and of the level. ]]
local PENDING_INSET_SHORT = 50

--[[ The header plus however many orders the track hands out, written out of the
     same numbers the rows are built from rather than typed — the last three
     times a row changed shape in this project, a hand-written parent height did
     not follow. Hoisted out of build() because the clue counter now sits under
     this card and needs to know where it ends. ]]
local CARD_HEIGHT = LAYOUT.PanelPadding * 2
	+ LEVEL_HEIGHT
	+ BAR_HEIGHT
	+ LAYOUT.ElementGap
	+ ProgressionConfig.DailyQuests * (ORDER_HEIGHT + ORDER_GAP)
-- And with its rows away: the header and the bar.
local HEADER_HEIGHT = LAYOUT.PanelPadding * 2 + LEVEL_HEIGHT + BAR_HEIGHT

--[[
	How faded the card sits when nothing is happening to it, and how solid it
	goes when something is. The gap between the two is the whole design — see
	the header.

	These are GroupTransparency on a CanvasGroup, not BackgroundTransparency on
	a Frame, and that is load-bearing rather than a preference: a Frame's
	transparency does not touch its children, so fading one would have left the
	panel behind the text disappearing while the text itself stayed at full
	strength. A CanvasGroup composites the whole card and then fades the result,
	which is the only way the numbers go quiet with the box they sit in.
]]
--[[ Idle was 0.55, which reads beautifully against the inside of a building and
     not at all against the sky. Clinton's street is bright cloud for most of its
     height and the card sat on top of it at 45% — three order lines in dim grey
     over white. Raised until it survives the worst background in the game, which
     is the only background worth tuning it against; the gap to LIVE is still
     wide enough to see the card answer you. ]]
local IDLE_TRANSPARENCY = 0.42
local LIVE_TRANSPARENCY = 0.0
local PULSE_SECONDS = 2.2
local FADE_SECONDS = 0.5

--[[ The panel's own backing, which the group transparency is applied on top of.
     Constant: it is the card's weight relative to its contents, and that ratio
     should not change when the card brightens.

     Darker than it was, for the same reason as above: the backing is what gives
     the text something that is not sky to sit on, and at 0.3 under a 0.55 group
     fade there was effectively nothing there. ]]
local CARD_TRANSPARENCY = 0.2

local OrdersController = {}

local trove = Trove.new()

local gui: ScreenGui
--[[ A CanvasGroup rather than a Frame, so one property fades the whole card and
     everything drawn in it together. See IDLE_TRANSPARENCY. ]]
local card: CanvasGroup
local levelLabel: TextLabel
local scripLabel: TextLabel
local barFill: Frame
-- The three orders' column, put away on a phone. See layoutCard.
local column: Frame
--[[ The ledger's pieces: the round's XP so far, the bar's pending segment
     (behind barFill, so the banked part always reads on top), and the one line
     a level or mark moment writes across the header while it is up. ]]
local pendingLabel: TextLabel
local pendingFill: Frame
local momentLabel: TextLabel
--[[ Built once with its fill, the way ShopFloor's pips build theirs: a flash
     sets AccentBright and plays this back to the resting colour. ]]
local pendingFlash: Tween

type Row = {
	frame: Frame,
	text: TextLabel,
	count: TextLabel,
	fill: Frame,
	--[[ The fill's flash back to Accent: the resting colour of the only kind of
	     row a moment lights, an order this round has finished. ]]
	flash: Tween,
	-- The quest this row drew last, so an order moment can find it by id.
	quest: string?,
	--[[ What the row's text says when no moment holds it, and in what colour.
	     Kept current by refresh even while a moment does, so the row comes back
	     exactly as it would have been drawn. ]]
	label: string,
	labelColor: Color3,
	-- The fill's resting colour, written whenever its flash is not playing.
	rest: Color3,
}
local rows: { Row } = {}

local state = {
	--[[ The progress last drawn for each order, so a pulse fires on the CHANGE
	     rather than on every refresh. Keyed by quest id: the three quests rotate
	     daily and an index would pulse the wrong row across midnight. ]]
	shown = {} :: { [string]: number },
	--[[ Absolute clock the current pulse fades at, or 0. One timer for the whole
	     card rather than one per row: three orders advancing in the same second
	     is one thing happening, not three. ]]
	brightUntil = 0,
	visible = false,
	--[[ The player's own answer to SettingsConfig `showOrders`. Kept apart from
	     `visible`, which is about whether a round is running: both have to be
	     true, and collapsing them into one boolean is how a HUD element ends up
	     switched off by a round ending. ]]
	allowed = true,
	--[[ The pending XP the header last drew, so a moment that hands the header
	     back can put the label back as it was without a redraw. ]]
	pendingXp = 0,
	-- Whether the rows are on the card: always, but on a phone, where a moment brings them back.
	open = true,
}

--[[
	What the ledger has already shown this round, so a moment fires on a CHANGE
	and never on the first look — the rule `shown` keeps for the pulse.

	`primed` is false until the first draw of a live round, which records
	everything and fires nothing: a player who joins mid-round, turns the card
	back on, or simply watches the first wave land has not just earned what is
	already there. Forgotten whenever the round is not live, or the card is not
	on screen to have shown anything.

	`level` is the highest post-round level seen, not a count of levels.
	pendingRound counts its levels from the committed XP, which a sync can move
	mid-round, and a level is news only when the round itself takes the player
	somewhere they have not been told about. Orders and marks are sets of ids:
	both only grow inside a round (ProgressionController keeps a pending mark
	listed once it has appeared), so an id seen once is never news again.
]]
local ledger = {
	primed = false,
	level = 0,
	orders = {} :: { [string]: boolean },
	marks = {} :: { [string]: boolean },
}

--[[ One moment: its words, and where they go. A level, a mark, a gun's level or
     one of the week's orders takes the header; one of the day's takes its own row. `cue`
     rides on the first moment of a batch only (see noteMoments). ]]
type Moment = {
	kind: string, -- "level" | "mark" | "week" | "gun" | "order"
	text: string,
	quest: string?,
	cue: any?,
}

--[[
	The moments, one on screen at a time for Ledger.MomentSeconds each, with the
	card held at LIVE for as long as one is up.

	A queue rather than a replacement, because the three kinds arrive together:
	the boss that finishes an order is also the FIRST BOSS mark, and often the
	XP that tips a level. Each is worth its three seconds. The queue holds at
	most Ledger.MomentQueue, the one on screen included, so the card is never
	more than about nine seconds behind the round, and a batch is queued most
	important first, so the cap drops the least of it.
]]
local moments = {
	queue = {} :: { Moment }, -- [1] is the one on screen while `showing`
	showing = false,
	endsAt = 0,
	header = false, -- a level, a mark or a weekly order has the header
	row = nil :: Row?, -- the row an order moment has taken over
	lastCueAt = -math.huge,
}

-- ── helpers ─────────────────────────────────────────────────────────────────

local function progression(): any
	return Registry.find("ProgressionController")
end

local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

--[[ The +1 in LEVEL 7 +1, in the pending colour, through RichText so the
     level beside it keeps the label's own TextPrimary. ]]
local PENDING_HEX = hex(COLOR.AccentBright)

--[[ ShopFx.ClaimFlash, the claim flash CAREER's pips use, so a level the round
     has earned and a day the player has banked light up the same way. ]]
local FLASH_INFO = TweenInfo.new(SHOP_FX.ClaimFlash, MOTION.Easing, MOTION.EasingDirection)

--[[ Thousands separators, the same few lines CareerController and
     AwardController carry: +2,960 XP, not +2960. ]]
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

--[[ Whether a round is actually being played. The card is for the round, so it
     is not on screen in the lobby — the main menu is what a player is looking
     at then, and it has a CAREER entry of its own. ]]
local function inRound(): boolean
	local round = Attributes.get(Workspace, GA.RoundState, ROUND.Lobby)
	return round == ROUND.InProgress or round == ROUND.Starting
end

--[[ Whether the whole card, rows and all, would clear whatever is under it down
     the left: the clue counter if it is up, then the health bars. ]]
local function roomForRows(screen: TouchLayout.Screen): boolean
	local need = TouchLayout.cardTop(screen) + CARD_HEIGHT + LAYOUT.ElementGap
	local vault = Registry.find("VaultController")
	if vault and typeof(vault.getTrackerHeight) == "function" then
		local ok, height = pcall(vault.getTrackerHeight, vault)
		if ok and typeof(height) == "number" and height > 0 then
			need += height + LAYOUT.ElementGap
		end
	end
	return need <= TouchLayout.columnFloor()
end

--[[ The card's place, size and type on this screen, with its rows on it or not:
     every screen has them but a phone, which has them only while `moment` is up
     and only if they fit. Called when the screen or the input changes and as a
     moment comes and goes. ]]
local function layoutCard(moment: boolean?)
	if not card then
		return
	end
	local screen = TouchLayout.now()
	state.open = not screen.short or (moment == true and roomForRows(screen))
	column.Visible = state.open
	card.Position = UDim2.fromOffset(LAYOUT.ScreenMargin, TouchLayout.cardTop(screen))
	card.Size =
		UDim2.fromOffset(TouchLayout.cardWidth(screen), if state.open then CARD_HEIGHT else HEADER_HEIGHT)

	local small = TouchLayout.smallText(screen)
	pendingLabel.TextSize = small
	pendingLabel.Position = UDim2.new(1, -(if screen.short then PENDING_INSET_SHORT else PENDING_INSET), 0, 2)
	scripLabel.TextSize = small
	for _, row in rows do
		row.text.TextSize = small
		row.text.Size = UDim2.new(1, -52, 0, small + 2)
		row.count.TextSize = small
		row.count.Size = UDim2.fromOffset(50, small + 2)
	end
end

--[[ Brightens the card and sets it to fade again, `seconds` from now or
     PULSE_SECONDS. Called when an order moves and when a moment goes up, and
     on nothing else: a pulse for a thing the player did not do teaches them to
     stop looking. It never shortens a hold already running, so an order moving
     under a moment does not dim the card before the moment is over. ]]
local function pulse(seconds: number?)
	state.brightUntil = math.max(state.brightUntil, os.clock() + (seconds or PULSE_SECONDS))
	TweenService:Create(card, TweenInfo.new(0.12), { GroupTransparency = LIVE_TRANSPARENCY }):Play()
end

local function dim()
	state.brightUntil = 0
	TweenService:Create(card, TweenInfo.new(FADE_SECONDS), { GroupTransparency = IDLE_TRANSPARENCY }):Play()
end

-- ── moments ─────────────────────────────────────────────────────────────────

--[[ Whether a moment may land now: the player wants the card, it is on
     screen, and nothing is drawn over it — a covering panel, or the main menu
     through Covering's includeMenu. A toast never lands on an opened panel. ]]
local function momentsAllowed(): boolean
	return state.allowed and state.visible and not Covering.anyOpen(true)
end

--[[ AccentBright, played back to the fill's resting colour over ClaimFlash.
     Not under Reduce Motion: in the corner of a firefight that setting means
     nothing that blinks, and the words and the cue carry the moment alone. ]]
local function flash(fill: Frame, tween: Tween)
	if UiMotion.isReduced() then
		return
	end
	tween:Cancel()
	fill.BackgroundColor3 = COLOR.AccentBright
	tween:Play()
end

--[[ Puts back whatever the moment on screen had taken over: the header's three
     labels, or an order row's own text, from what refresh last drew. ]]
local function release()
	if moments.header then
		moments.header = false
		momentLabel.Visible = false
		levelLabel.Visible = true
		scripLabel.Visible = true
		pendingLabel.Visible = state.pendingXp > 0
	end
	local row = moments.row
	if row then
		moments.row = nil
		row.text.Text = row.label
		row.text.TextColor3 = row.labelColor
	end
	moments.showing = false
	-- A phone's rows go back with it, unless the next moment keeps them.
	layoutCard()
end

-- What an order's moment opens with on a phone's header, which has no row to name it.
local ORDER_DONE = "ORDER DONE · "
--[[ And one of the week's, which has no row on any screen. Its Scrip is left for
     CAREER and the award card: with it the line runs past the header, and on a
     phone, 22 px narrower, "WEEKLY ORDER · +1,000 XP PENDING" is all but 4 px of
     it at the smallest size. ]]
local WEEKLY_DONE = "WEEKLY ORDER · "

-- The row drawing quest `id`, if it is on the card.
local function rowFor(id: string?): Row?
	if not id then
		return nil
	end
	for _, row in rows do
		if row.quest == id and row.frame.Visible then
			return row
		end
	end
	return nil
end

--[[ Puts one moment up. False when there is nothing to put it on — an order
     whose row has gone, which a quest set changing under a round can do — so
     the queue moves straight on to the next. ]]
local function show(moment: Moment): boolean
	local row = if moment.kind == "order" then rowFor(moment.quest) else nil
	if moment.kind == "order" and not row then
		return false
	end
	layoutCard(true)
	if row and state.open then
		moments.row = row
		row.text.Text = moment.text
		row.text.TextColor3 = COLOR.AccentBright
		flash(row.fill, row.flash)
	else
		moments.header = true
		-- An order with no row to say it on says what it is about as well.
		momentLabel.Text = if row then ORDER_DONE .. moment.text else moment.text
		momentLabel.Visible = true
		levelLabel.Visible = false
		pendingLabel.Visible = false
		scripLabel.Visible = false
		if moment.kind == "level" then
			--[[ Both fills flash, in that the moment is the whole bar's — but
			     barFill rests at AccentBright already, and with a level pending
			     it is empty, so the flash there is to see is the pending
			     segment's. ]]
			flash(pendingFill, pendingFlash)
		end
	end
	local now = os.clock()
	if moment.cue and now - moments.lastCueAt >= LEDGER.CueGap then
		moments.lastCueAt = now
		UiSound.play(moment.cue)
	end
	moments.showing = true
	moments.endsAt = now + LEDGER.MomentSeconds
	pulse(LEDGER.MomentSeconds)
	return true
end

--[[ Puts the next queued moment up, if one may land. A moment that cannot be
     seen right now is not kept for later: the whole queue goes, the way a
     moment over an opened panel never happens at all.

     One that would land on a wave poster, a cleared card or the Last Light
     lockup is HELD instead, queue intact, until that card gives the middle of
     the screen back (step asks every frame). Those cards play cues of their
     own, a stamp and the pips' strike ticks, and two cues stacked a fifth of a
     second apart on one moment read as one noise. The hold is at most the
     card's length, about 2.5 s, and MomentQueue still caps the backlog. ]]
local function nextMoment()
	while moments.queue[1] do
		if not momentsAllowed() then
			table.clear(moments.queue)
			return
		end
		if Stage.goingAt("Focus", MOMENT.Priority.Wave) then
			return
		end
		if show(moments.queue[1]) then
			return
		end
		table.remove(moments.queue, 1)
	end
end

local function finishMoment()
	table.remove(moments.queue, 1)
	release()
	nextMoment()
end

--[[ Ends the moment on screen and forgets the rest, with every flash put back
     to rest: for the card going away, a panel opening over it, or the round
     ending. Nothing to do on all but a handful of calls — refresh asks on every
     change while the card is hidden — so it says so first. ]]
local function clearMoments()
	if not moments.showing and not moments.queue[1] then
		return
	end
	table.clear(moments.queue)
	if moments.showing then
		release()
	end
	pendingFlash:Cancel()
	pendingFill.BackgroundColor3 = COLOR.AccentDim
	for _, row in rows do
		if row.flash.PlaybackState == Enum.PlaybackState.Playing then
			row.flash:Cancel()
			row.fill.BackgroundColor3 = row.rest
		end
	end
end

-- Forgets what the ledger has shown, so its next live draw records and does not fire.
local function forgetLedger()
	ledger.primed = false
	ledger.level = 0
	table.clear(ledger.orders)
	table.clear(ledger.marks)
end

--[[ A finished order's reward as its row reads it for the moment: +350 XP ◈ 50
     PENDING. Measured: every order in the table fits the row's 136, at the 12 or
     13 of a computer and the 14 of a tablet. No dot between the two rewards: at
     14 there was no room for one, and it took the end off PENDING. ]]
local function orderText(order: any): string
	local text = "+" .. commas(order.xp) .. " XP"
	if (order.scrip or 0) > 0 then
		text ..= " " .. ProgressionConfig.CurrencySymbol .. " " .. commas(order.scrip)
	end
	return text .. " PENDING"
end

--[[
	Compares this draw's pending round with what the ledger has already shown,
	and queues a moment for each thing that is new: a level the round will bank,
	then a finished order of the week's, which has taken days and has no row to
	light instead, then each mark (pendingRound hands them most significant
	first), then each finished order of the day's. That is the priority, so it is
	the order they queue in and the order a full queue drops them from the back.

	ONE cue for a batch, on its first moment, because that is the most important
	thing in it: a level's TubeStrike, a mark's or a weekly order's Stamp, an
	order's Pickup, and three sounds for one kill is a slot machine. It plays as
	its moment goes up, so the sound arrives with the words, and never within
	Ledger.CueGap of the last one.

	Everything is recorded whether or not it can be shown. A moment that lands
	while the card is covered is dropped for good, not fired when the panel
	closes, over news whose moment has passed.

	Marks come only from the five counters a round moves one kill at a time
	(RecordConfig.LiveStats). Rounds, victories and the furthest wave are
	announced at the end, where the wave poster and the LAST LIGHT lockup
	already own those moments.
]]
local function noteMoments(pending: any)
	-- No live round: nothing in the queue is about a round that is still going.
	if not pending then
		clearMoments()
		forgetLedger()
		return
	end
	local primed = ledger.primed
	ledger.primed = true
	local fresh: { Moment } = {}

	if primed and pending.levels > 0 and pending.level > ledger.level then
		table.insert(fresh, {
			kind = "level",
			text = string.format("LEVEL %d AT ROUND END", pending.level),
			cue = CUE.TubeStrike,
		})
	end
	ledger.level = math.max(ledger.level, pending.level)

	local daily: { Moment } = {}
	for _, order in pending.orders do
		if not ledger.orders[order.id] then
			ledger.orders[order.id] = true
			if primed and order.weekly then
				table.insert(fresh, {
					kind = "week",
					text = string.format("%s+%s XP PENDING", WEEKLY_DONE, commas(order.xp)),
					cue = CUE.Stamp,
				})
			elseif primed then
				table.insert(
					daily,
					{ kind = "order", text = orderText(order), quest = order.id, cue = CUE.Pickup }
				)
			end
		end
	end

	for _, mark in pending.marks do
		if not ledger.marks[mark.key] then
			ledger.marks[mark.key] = true
			if primed then
				--[[ A rung that earns a title is named by the title, with the mark
				     every earned title wears: ◆ BIG GAME, not 10 BOSSES. ]]
				local name = if mark.title then RecordConfig.EarnedMark .. mark.title.label else mark.label
				table.insert(fresh, { kind = "mark", text = name .. " · AT ROUND END", cue = CUE.Stamp })
			end
		end
	end

	table.move(daily, 1, #daily, #fresh + 1, fresh)

	if #fresh == 0 or not momentsAllowed() then
		return
	end
	for index, moment in fresh do
		if index > 1 then
			moment.cue = nil
		end
		if #moments.queue < LEDGER.MomentQueue then
			table.insert(moments.queue, moment)
		end
	end
	if not moments.showing then
		nextMoment()
	end
end

--[[ A gun has reached a level (SmithStore.levelled): which one and what it paid, then what is the gun's
     from now on and what can be bought for it, as far as the queue has room. Behind whatever is up
     already, and with the queue's own manners: never over a wave's card, never under a panel, and one
     nobody can see is not kept. The bench has it all the same, with a flag on what is new. ]]
local function noteGun(weaponId: string, level: number, opened: { string }, scrip: number)
	local smith = Registry.find("SmithStore")
	if not smith or not inRound() or not momentsAllowed() then
		return
	end
	for index, text in smith:levelWords(weaponId, level, opened, scrip) do
		if #moments.queue < LEDGER.MomentQueue then
			table.insert(moments.queue, {
				kind = "gun",
				text = text,
				cue = if index == 1 then CUE.Stamp else nil,
			})
		end
	end
	if not moments.showing then
		nextMoment()
	end
end

-- ── drawing ─────────────────────────────────────────────────────────────────

--[[ How far through an order is, in the 50 px beside its words: 149/150, closed
     up because spaced out it is 53 px at a tablet's size, and a percentage for
     anything counted in thousands. Rounded down, so nothing says 100% that is
     not DONE. ]]
local function countText(progress: number, target: number): string
	if target >= 1000 then
		return string.format("%d%%", progress * 100 // target)
	end
	return string.format("%d/%d", progress, target)
end

--[[
	The header and the bar.

	The committed fill is getLevelProgress, as it always was. While a round is
	live the pending segment runs on behind it to where the round's XP would
	take it. Once the round has earned a whole level the committed fill empties
	and the segment shows the way into the level after — the bar the player
	will come back to — while the header says LEVEL 7 +1. At MAX LEVEL the bar
	is full, committed or pending.

	The level drawn is the one pendingRound counted its levels from, so LEVEL
	7 +1 and LEVEL 8 AT ROUND END can never disagree. It is the Level
	attribute's number too, except in the moment a code's XP grant has moved
	the attribute ahead of the last sync.
]]
local function drawLedger(level: number, into: number, cost: number, pending: any)
	local levels = if pending then pending.levels else 0
	local base = if pending then pending.level - levels else level
	levelLabel.Text = if levels > 0
		then string.format('LEVEL %d <font color="%s">+%d</font>', base, PENDING_HEX, levels)
		else string.format("LEVEL %d", base)

	local xp = if pending then pending.xp else 0
	state.pendingXp = xp
	pendingLabel.Text = "+" .. commas(xp) .. " XP"
	pendingLabel.Visible = xp > 0 and not moments.header

	--[[ Clamped, not asserted. `cost` is zero at the top of the track and a bar
	     that divided by it would be a full-screen error over a firefight. ]]
	local committed = if cost > 0 then math.clamp(into / cost, 0, 1) else 1
	local ahead = 0
	if pending then
		ahead = if pending.cost > 0 then math.clamp(pending.into / pending.cost, 0, 1) else 1
		if levels > 0 then
			committed = 0
		end
	end
	Widgets.setFill(barFill, committed, BAR_HEIGHT)
	Widgets.setFill(pendingFill, ahead, BAR_HEIGHT)
end

local function refresh()
	local store = progression()
	local ready = store ~= nil and typeof(store.isReady) == "function" and store:isReady()

	--[[ Nothing until the profile has landed. A card reading LEVEL 0 for the
	     first two seconds of a round is a card that lies before it tells the
	     truth. ]]
	local wanted = state.allowed and ready and inRound()
	if wanted ~= state.visible then
		state.visible = wanted
		gui.Enabled = wanted
	end
	if not wanted then
		--[[ A card nobody can see shows no moments and keeps no record of them:
		     whatever happened while it was away is old news by the time it is
		     back, and its first draw then records without firing. ]]
		clearMoments()
		forgetLedger()
		return
	end

	local level, into, cost = store:getLevelProgress()
	local pending = if typeof(store.pendingRound) == "function" then store:pendingRound() else nil
	drawLedger(level, into, cost, pending)
	scripLabel.Text = string.format("%s %d", ProgressionConfig.CurrencySymbol, store:getScrip())

	local views = store:questView()
	local advanced = false
	for index, row in rows do
		local view = views[index]
		row.frame.Visible = view ~= nil
		row.quest = if view then view.quest.id else nil
		if not view then
			continue
		end
		local quest = view.quest
		--[[ An order finished THIS round is done but not paid, so it says DONE
		     in the pending colour on an accent bar, and only an order the
		     server has written down turns HealthGood. Green for a reward the
		     round has not banked was the card claiming more than it knows: a
		     player who leaves before the end is never paid it. ]]
		local banked = view.complete and not view.pending
		local there = Workspace:GetAttribute(GA.Mode) == "Campaign" and CampaignConfig.wayOut()
		row.label = string.upper(
			(if there then quest.cardWayOut else nil) or store:aloneCard(quest) or quest.card or quest.text
		)
		row.labelColor = if view.complete then COLOR.TextDim else COLOR.TextSecondary
		if row ~= moments.row then
			row.text.Text = row.label
			row.text.TextColor3 = row.labelColor
		end
		row.count.Text = if view.complete then "DONE" else countText(view.progress, quest.target)
		row.count.TextColor3 = if banked
			then COLOR.HealthGood
			elseif view.pending then COLOR.AccentBright
			else COLOR.TextDim
		Widgets.setFill(row.fill, view.progress / math.max(quest.target, 1), BAR_HEIGHT - 1)
		row.rest = if banked then COLOR.HealthGood else COLOR.Accent
		if row.flash.PlaybackState ~= Enum.PlaybackState.Playing then
			row.fill.BackgroundColor3 = row.rest
		end

		--[[ The pulse fires on an order that MOVED, and the first draw of a
		     round is not a move: `shown` starts empty, so the initial pass
		     records every number without lighting anything up. ]]
		local previous = state.shown[quest.id]
		if previous ~= nil and view.progress > previous then
			advanced = true
		end
		state.shown[quest.id] = view.progress
	end

	if advanced then
		pulse()
	end
	-- After the rows, so an order moment finds its row by the quest it now draws.
	noteMoments(pending)
end

--[[ The only per-frame work here, and on nearly every frame it is two
     comparisons: it exists to end a moment and to end a pulse. A tween cannot
     schedule its own reversal without a second tween that would fight the
     first if two orders advanced a second apart.

     While a moment is up it also asks whether a panel has opened over the
     card, a dozen pcall'd lookups for at most nine seconds, so a moment is
     never left running under one to be found half-over when it closes. The
     moment is ended before the pulse is checked, because the next moment
     extends the hold the last one set. ]]
local function step()
	if moments.showing then
		if not momentsAllowed() then
			clearMoments()
		elseif os.clock() >= moments.endsAt then
			finishMoment()
		end
	elseif moments.queue[1] then
		-- A moment held behind a wave card goes up the frame the card is done.
		nextMoment()
	end
	if state.brightUntil > 0 and os.clock() >= state.brightUntil then
		dim()
	end
end

-- ── build ───────────────────────────────────────────────────────────────────

local function buildRow(parent: Instance, index: number)
	local frame = Widgets.frame(parent, "Order" .. index, COLOR.Background, 1)
	frame.LayoutOrder = index
	frame.Size = UDim2.new(1, 0, 0, ORDER_HEIGHT)
	frame.Visible = false

	-- The size of both, and their type, are layoutCard's.
	local text = Widgets.label(frame, "Text", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
	text.Position = UDim2.fromOffset(0, 0)
	text.TextTruncate = Enum.TextTruncate.AtEnd

	local count = Widgets.label(frame, "Count", FONT.Numeric, TEXT.Tiny, COLOR.TextDim)
	count.AnchorPoint = Vector2.new(1, 0)
	count.Position = UDim2.new(1, 0, 0, 0)
	count.TextXAlignment = Enum.TextXAlignment.Right

	local track = Widgets.frame(frame, "Track", COLOR.Background, 0.35)
	track.AnchorPoint = Vector2.new(0, 1)
	track.Position = UDim2.new(0, 0, 1, -4)
	track.Size = UDim2.new(1, 0, 0, BAR_HEIGHT - 1)

	Widgets.round(track)

	local fill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
	Widgets.round(fill)
	Widgets.setFill(fill, 0, BAR_HEIGHT - 1)

	rows[index] = {
		frame = frame,
		text = text,
		count = count,
		fill = fill,
		flash = TweenService:Create(fill, FLASH_INFO, { BackgroundColor3 = COLOR.Accent }),
		quest = nil,
		label = "",
		labelColor = COLOR.TextSecondary,
		rest = COLOR.Accent,
	}
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Orders"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")

	card = Instance.new("CanvasGroup")
	card.Name = "Card"
	card.BackgroundColor3 = COLOR.Panel
	card.BackgroundTransparency = CARD_TRANSPARENCY
	card.BorderSizePixel = 0
	card.GroupTransparency = IDLE_TRANSPARENCY
	card.Parent = layer
	--[[ Inside the group, so the outline fades with everything else. A card with
	     a permanent hard edge is a card that stays loud however faded its
	     contents are. ]]
	Widgets.edge(card, SHAPE.Card)

	local inner = Widgets.frame(card, "Inner", COLOR.Panel, 1)
	inner.Position = UDim2.fromOffset(LAYOUT.PanelPadding, LAYOUT.PanelPadding)
	inner.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 1, -LAYOUT.PanelPadding * 2)

	--[[ RichText for the +N in the pending colour. TextScaled down to
	     Ledger.LevelMinText so a number that did not fit would shrink rather than
	     run under the pending figure; measured, nothing up to LEVEL 200 needs it
	     (see SCRIP_WIDTH). ]]
	levelLabel = Widgets.label(inner, "Level", FONT.Heading, TEXT.Small, COLOR.TextPrimary)
	levelLabel.Size = UDim2.fromOffset(LEDGER.LevelWidth, LEVEL_HEIGHT)
	levelLabel.RichText = true
	levelLabel.TextScaled = true
	local levelBounds = Instance.new("UITextSizeConstraint")
	levelBounds.MaxTextSize = TEXT.Small
	levelBounds.MinTextSize = LEDGER.LevelMinText
	levelBounds.Parent = levelLabel

	--[[ What the round has earned so far: +412 XP, in the pending colour, gone
	     at zero. Right-aligned against the Scrip, so the two numbers read as a
	     pair and the gap to the level is on the side that can afford it. ]]
	pendingLabel = Widgets.label(inner, "Pending", FONT.Numeric, TEXT.Tiny, COLOR.AccentBright)
	pendingLabel.AnchorPoint = Vector2.new(1, 0)
	pendingLabel.Size = UDim2.fromOffset(LEDGER.PendingWidth, LEVEL_HEIGHT)
	pendingLabel.TextXAlignment = Enum.TextXAlignment.Right
	pendingLabel.Visible = false

	scripLabel = Widgets.label(inner, "Scrip", FONT.Numeric, TEXT.Tiny, COLOR.Accent)
	scripLabel.AnchorPoint = Vector2.new(1, 0)
	scripLabel.Position = UDim2.new(1, 0, 0, 2)
	scripLabel.Size = UDim2.fromOffset(SCRIP_WIDTH, LEVEL_HEIGHT)
	scripLabel.TextXAlignment = Enum.TextXAlignment.Right

	--[[ A level, mark or weekly moment: one line across the whole header, over the
	     three labels it hides while it is up. TextScaled down to TEXT.Tiny,
	     because the longest marks (250,000 HEADSHOTS · AT ROUND END, ◆ GUARDIAN
	     ANGEL · AT ROUND END) run a few px past 188 at TEXT.Small and fit at 13.
	     The same row as the header, so the card does not grow by a pixel:
	     VaultController stacks the clue counter on getBottom. ]]
	momentLabel = Widgets.label(inner, "Moment", FONT.Heading, TEXT.Small, COLOR.AccentBright)
	momentLabel.Size = UDim2.new(1, 0, 0, LEVEL_HEIGHT)
	momentLabel.TextScaled = true
	local momentBounds = Instance.new("UITextSizeConstraint")
	momentBounds.MaxTextSize = TEXT.Small
	momentBounds.MinTextSize = TEXT.Tiny
	momentBounds.Parent = momentLabel
	momentLabel.Visible = false

	local barTrack = Widgets.frame(inner, "Bar", COLOR.Background, 0.35)
	barTrack.Position = UDim2.fromOffset(0, LEVEL_HEIGHT)
	barTrack.Size = UDim2.new(1, 0, 0, BAR_HEIGHT)
	Widgets.round(barTrack)

	--[[ The round's pending XP, under the committed fill, so the part already
	     banked always reads on top of the part that is not. Explicit ZIndex
	     rather than build order: the two are siblings on a Sibling-sorted gui. ]]
	pendingFill = Widgets.frame(barTrack, "Pending", COLOR.AccentDim, 0)
	Widgets.round(pendingFill)
	Widgets.setFill(pendingFill, 0, BAR_HEIGHT)
	pendingFill.ZIndex = 1
	pendingFlash = TweenService:Create(pendingFill, FLASH_INFO, { BackgroundColor3 = COLOR.AccentDim })

	barFill = Widgets.frame(barTrack, "Fill", COLOR.AccentBright, 0)
	Widgets.round(barFill)
	Widgets.setFill(barFill, 0, BAR_HEIGHT)
	barFill.ZIndex = 2

	--[[ The orders sit under the bar in their own laid-out column, so adding a
	     fourth daily quest is a config change rather than three more offsets. ]]
	column = Widgets.frame(inner, "Orders", COLOR.Panel, 1)
	column.Position = UDim2.fromOffset(0, LEVEL_HEIGHT + BAR_HEIGHT + LAYOUT.ElementGap)
	column.Size = UDim2.new(1, 0, 1, -(LEVEL_HEIGHT + BAR_HEIGHT + LAYOUT.ElementGap))
	Widgets.list(column, ORDER_GAP)

	for index = 1, ProgressionConfig.DailyQuests do
		buildRow(column, index)
	end
	layoutCard()
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[
	The player's switch, from SettingsConfig `showOrders`.

	Applied at boot as well as on every change — SettingsController pushes every
	definition once at start — so a player who turned this off on their last
	server never sees it here.

	A hidden card is not kept up to date: `refresh` stops at the visibility test,
	because three labels nobody is looking at are three labels not worth
	redrawing. It is fully redrawn on the way back IN, which is the only moment
	its contents have to be right.

	Coming back on clears the pulse memory for the same reason a round starting
	does. The orders may well have advanced while the card was away, and lighting
	it up for progress the player made ten minutes ago would be announcing old
	news as though it had just happened. The ledger's moments go the same way:
	refresh forgets them while the card is hidden, so the first draw back
	records what the round has reached and fires nothing. The numbers, pending
	XP included, are simply right again.
]]
function OrdersController:setEnabled(value: boolean)
	local wanted = value == true
	if state.allowed == wanted then
		return
	end
	state.allowed = wanted
	if wanted then
		table.clear(state.shown)
	end
	refresh()
end

function OrdersController:isEnabled(): boolean
	return state.allowed
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

--[[
	Where this card stops, in the scaled layer's own pixels — or where the top of
	the left column is, when the card is not on screen.

	The left column is now a column: the clue counter draws under this. Asked
	rather than guessed, because everything about this card's Y is conditional —
	Roblox's chrome inset, the scale factor it is divided by, and whether the
	profile has landed yet — and a second file working any of that out for itself
	is the mistake TopStack exists to have stopped making in the centre.
]]
function OrdersController:getBottom(): number
	local top = TouchLayout.cardTop(TouchLayout.now())
	if not state.visible then
		return top
	end
	return top + (if state.open then CARD_HEIGHT else HEADER_HEIGHT)
end

function OrdersController:init()
	build()
end

function OrdersController:start()
	--[[ Laid out again on everything that can move it: the viewport changing
	     changes the factor Roblox's inset is divided by, the inset itself changes
	     when Roblox's own chrome does, and a finger taking over from a mouse
	     changes the size its small type is read at. None is frequent and each
	     leaves the card wrong if nothing listens. A moment on screen keeps its
	     rows. ]]
	trove:add(TouchLayout.onChanged(function()
		layoutCard(moments.row ~= nil)
	end))
	layoutCard()

	--[[ Everything this draws is a mirror with a signal, so it redraws on the
	     change rather than on a clock. `changed` covers a sync, a level, a Scrip
	     spend and — through StatsUpdated — an order advancing. ]]
	local store = progression()
	if store and store.changed then
		trove:add(store.changed:connect(refresh))
	end

	local smith = Registry.find("SmithStore")
	if smith then
		trove:add(smith.levelled:connect(noteGun))
	end

	--[[ Rounds starting and ending are what put it on screen and take it off,
	     and the orders are cleared with the round: last round's counters are not
	     this round's, and `shown` holding them would swallow the first pulse of
	     the next one. The ledger goes with them, and a moment still queued is
	     dropped rather than played over the results. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if not inRound() then
			table.clear(state.shown)
			clearMoments()
			forgetLedger()
			state.brightUntil = 0
			card.GroupTransparency = IDLE_TRANSPARENCY
		end
		refresh()
	end)

	trove:connect(RunService.Heartbeat, step)
	refresh()
end

function OrdersController:destroy()
	trove:destroy()
	-- The gui went with the trove, so the moment state is dropped without writing to it.
	table.clear(moments.queue)
	moments.showing = false
	moments.header = false
	moments.row = nil
	forgetLedger()
	table.clear(rows)
	table.clear(state.shown)
end

Registry.register("OrdersController", OrdersController)

return OrdersController
