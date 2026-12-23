--!strict
--[[
	ResultsReveal — THE DEBRIEF: the results poster revealed in beats, under a
	working light, with a badge for every name on it and a layout that fits a
	phone.

	Every player sees this screen after every round, and it used to land in a
	single frame: the outcome, the verdict, the money and the whole scoreboard
	at once, with nowhere for the eye to start. The one number everybody checks
	first — what the round paid — simply appeared whenever its remote did. And
	on a phone the poster did not fit at all: at 520 reference pixels the WAVE
	line printed over the verdict, the column headings over TIME, and the third
	row of names ran under PLAY AGAIN.

	── THE BEATS ───────────────────────────────────────────────────────────────
	Seconds after RoundEnded, every one of them from UITheme.Reveal. S is
	StrikeShift on a victory, so the light can strike before anything lands
	under it, and 0 otherwise.

	    0.00      every line dark; the light above the poster already at work
	    S + 0     the outcome slams down from SlamScale, out of its left edge
	    S + 0.12  impact: UI.Slam, the poster jolts, the confetti goes up
	    S + 0.30  the verdict types on, silently
	    S + 0.55  the orange rule draws, left to right
	    S + 0.70  YOU KILLED 214 ZOMBIES slides in counting, with REACHED and TIME
	              under it; REACHED, then TIME, for somebody who was only watching
	    S + 0.90  the payout counts up from $0, ticking, and lands with a punch
	    S + 1.00  the rows slide in from the right, their numbers counting up
	    S + 1.70  one badge stamped on each row, BadgeGap apart
	    S + 2.20  PLAY AGAIN and RETURN rise in, and a pad lands on PLAY AGAIN

	Every row also carries its player's service tag before the name — the level
	as a graded chip, made by MainMenuController and set once when the rows
	fill (UI/ServiceTag) — which slides and fades in with its row and is never
	redrawn while the poster is up: it is the level the player brought into the
	round, and the award card is the one that stamps the new one.

	A wipe does not slam. WIPED OUT fails on like a tube that will not catch and
	holds on its last on, which is when UI.Slam is heard; once the rule under it
	is drawn, the rule drops and tilts like a sign that lost a nail. No
	confetti, and no jolt: nothing about that poster is a celebration.

	The money is the one beat that is not on a clock. RoundPayout and RoundEnded
	are two remotes with no order between them, so the count starts at its beat
	or when the money arrives, whichever is later — and a payout that never
	arrives leaves the line blank rather than counting up to an invented zero.

	── THE ZOMBIES ─────────────────────────────────────────────────────────────
	What this player killed is a line of its own, across from the money and as large:
	the two things a round is asked about. It is made and written here, off the same
	row as the KILLS column, which is the number that stood beside their health all
	round (UI/KillTally). REACHED and TIME share one line under it, as on a phone.
	Somebody with no body in the round and no kill has no such line, and REACHED and
	TIME the two they always had.

	In the table KILLS is the largest figure of a row, and the most of them has the
	skull and the orange. That says who, and MVP, a badge for more than kills, still
	says what it did.

	── THE LIGHT ───────────────────────────────────────────────────────────────
	The poster is lit from above by one tube: a full-width wash, LightHeight of
	the screen deep, fading out downwards through a gradient. It is the game's
	title as a fixture, and it says how the round went before a word has landed.
	A victory strikes it on with the signature, UI.TubeStrike on each on-edge.
	EXTRACTED is a soft white wash that settles instead — the searchlight still
	on you. A wipe starts under a dimmer tube that gutters out at LightDieAt.

	It strikes with Feel.StrikeFast although it is wider than the 200 pixels
	that pattern is reserved for, and that is a decision rather than an
	oversight. The beats are built on StrikeFast's 0.18 s — the outcome lands at
	StrikeShift, 0.24, just after the light settles — and at LightAlpha the tube
	moves the brightness at the very top of the screen by 0.4% of white, about
	a twenty-fifth of the general-flash threshold the 200-pixel rule exists to
	keep large areas under. The wipe's gutter has no beat to keep, so it takes
	StrikeSafe and dies slowly, which is also how a dying tube looks.

	── BADGES ──────────────────────────────────────────────────────────────────
	Every survivor on the board, living or dead, gets exactly one, stamped on
	their row, and each title is handed out at most once — only the two
	fallbacks repeat. Two kinds of row can go without: somebody whose connection
	dropped, who was back and still waiting for a body as the round ended, has
	one only if they earned it, and the infected of a Versus match have none.
	badgesFor walks the players in the scoreboard's own order and reads nothing
	but the RoundEnded payload and the mode, so every client in the server stamps
	the same word on the same name. See RULES.

	A title is never untrue beside the numbers it is stamped next to. One that
	says somebody did the most of something is only ever worn by whoever did,
	and if they already have a badge then nobody wears it: it does not go to the
	next one down, who would be stamped with it beside a smaller number.

	── SKIP ────────────────────────────────────────────────────────────────────
	A click, a tap, Enter, Space, A or B jumps every element to its last frame:
	counts finish without ticking, badges are simply there, the buttons appear.
	Not in a poster's first SKIP_GRACE: a press that early is one the fight
	left over, and it used to skip a debrief the player never saw.

	The buttons are hidden for the whole reveal, so the press that skips cannot
	land on one. A skip puts them up at once but leaves them dead for SKIP_HOLD,
	so the next press of a masher cannot either — and a pad's focus is handed to
	PLAY AGAIN only once that has passed and the A or B that skipped has been
	let go, so the same press cannot fire it on release.

	── THE PHONE ───────────────────────────────────────────────────────────────
	Below COMPACT_BELOW the poster gets the layout it never had (COMPACT, below),
	and so does a computer's window that low: smaller type, REACHED and TIME on one line, the money top right,
	DAMAGE TAKEN dropped, eight rows that end by 396 and the two buttons side by
	side along the bottom. The verdict and the facts line stop short of
	Reveal.CompactDockX, the column the award card docks into on a phone.

	layout() is the one writer of this poster's geometry, desktop and phone
	alike; MainMenuController builds the pieces and says nothing about where
	they go.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	Nothing strikes, slams, slides or jolts. At ReducedAt every line fades in
	together over ReducedTime, already holding its final value; the buttons
	appear as the fade ends, and there is no confetti. Every number, every badge
	and the Slam that marks the outcome are still there.

	── PURE ────────────────────────────────────────────────────────────────────
	No ScreenGui and no loop. MainMenuController builds the poster, hands its
	pieces to new(), and steps update(dt) from its one RenderStepped beside the
	confetti. Everything this makes — a scale on the outcome and one on the
	money, the light's gradient, four text limits, and eight badge chips with
	their counters — is made in new(). While the poster moves, a property is
	written only when its value changed; once it has settled, update() is a
	clock and one test.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local AudioConfig = require(Shared.Config.AudioConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local KillTally = require(script.Parent.KillTally)
local LobbyClock = require(script.Parent.LobbyClock)
local TouchLayout = require(script.Parent.TouchLayout)
local MENU = require(script.Parent.MainMenuLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local REVEAL = UITheme.Reveal
local TAG = UITheme.ServiceTag
local TEXT = UITheme.TextSize

local CUE = AudioConfig.UI

local ease = UiMotion.ease
local lerp = UiMotion.lerp
local alpha = UiMotion.alpha

local player = Players.LocalPlayer

-- ── the poster's measurements ───────────────────────────────────────────────

--[[ The desktop poster, exactly as buildResults used to write it: the outcome
     line, the buttons, and the fractions of the screen each block hangs from.
     Moved here with the rest of the geometry, so there is one writer of it. ]]
local TITLE_LINE = TEXT.Title + 6
local TITLE_LINE_COMPACT = TEXT.Display + 6
local BUTTON_HEIGHT = TEXT.Display + LAYOUT.PanelPadding
local BUTTON_WIDTH = 0.3
local ROW_WIDTH = 1 - MENU.COLUMN_X * 2
local TITLE_TOP = 0.14
local FACTS_TOP = 0.32
local MONEY_TOP = 0.3
local ROWS_TOP = 0.5

--[[ The height, in reference pixels, under which the phone's poster is used.
     Higher than the menu's own COMPACT_HEIGHT: the rows here start half way
     down, and in a window between the two the last of eight ran under PLAY
     AGAIN. ]]
local COMPACT_BELOW = 830

--[[
	The phone poster, in reference pixels from the top of a screen shorter than
	COMPACT_BELOW (and, for Bottom, from its bottom). These are the plan's
	numbers, checked on the smallest phone this game supports — 640x360, which
	is 480 reference pixels — where eight rows of Reveal.CompactRowHeight from
	RowsY end at 396 and the buttons begin at 402.

	The right-hand column from 92 to 164, right of Reveal.CompactDockX, belongs
	to the award card (UITheme.AwardFx.DockY and CompactHeight). That is why the
	header starts at 168, and why the verdict and the facts line both stop
	DockGap short of the dock rather than running under the card.
]]
local COMPACT = table.freeze({
	OutcomeY = 22,
	VerdictY = 82,
	FactsY = 106,
	--[[ Under the facts line rather than between it and the verdict, where the
	     desktop draws it: at these sizes there is no gap there to draw in. ]]
	RuleY = 132,
	-- What this player killed: under the rule, over the names, and short of the award card.
	KillsY = 137,
	PayoutY = 22,
	BreakdownY = 60,
	HeaderY = 168,
	HeaderHeight = 20,
	RowsY = 188,
	Bottom = 22,
	--[[ What is left between the outcome's last letter and the countdown's chip
	     (UI/LobbyClock), which hangs over the middle of the same line. ]]
	ClockGap = 8,
	DockGap = 12,
	ReturnX = 0.37,
	ButtonWidth = 0.26,
	ClockWidth = 0.28,
})

--[[ The column that goes on a phone. Four numbers do not fit beside a name at
     that width, and of the four this is the one nobody reads first. ]]
local COMPACT_DROPS = "damageTaken"

--[[ REACHED and TIME share one line on a phone. Spaced like the gaps inside
     each of them, so the join reads as a pause rather than as a third fact. ]]
local FACTS_JOIN = "   ·   "

-- The skull before the most kills, how far from the number, and how much a row's number grows.
local SKULL = 15
local SKULL_GAP = 6

-- ── motion the theme does not carry ─────────────────────────────────────────

-- How fast the outcome's ink comes up inside its slam.
local SLAM_FADE = 0.06
-- How long the wipe's rule takes to drop off its nail once it is drawn.
local RULE_DROP_TIME = 0.18
--[[ Half time: every line fades in together over this, already final — no
     slam, no slides, no count, no badges. Only the buttons keep their beat. ]]
local HALF_TIME_FADE = MOTION.Normal

--[[ How long the payout counts: COUNT_BASE plus COUNT_PER_DECADE for every
     tenfold of the money, clamped to Reveal.CountMin-CountMax. $100 rolls for
     1.2 s and $1,000 for 1.5; anything from about $2,200 up is given the full
     CountMax, because a number that big deserves to be watched arriving, and
     no bigger one gets longer than that. ]]
local COUNT_BASE = 0.6
local COUNT_PER_DECADE = 0.3

--[[ A count re-aimed at a corrected payout mid-roll gets at least this long to
     reach it, so a correction landing in the last frame still reads as a roll
     and not as a jump. ]]
local COUNT_RETARGET = 0.25

--[[ A badge chip: its text's measured width plus CHIP_PAD, and the name on its
     row gives up the chip's width plus CHIP_GAP. CHIP_FILL is the chip's own
     fill at rest — dark enough that the stamp reads over a name it overlaps
     mid-slam. ]]
local CHIP_PAD = 16
local CHIP_GAP = 12
local CHIP_FILL = 0.15

--[[ How many shades a colour flash is drawn in. The payout's landing and each
     badge's impact fade a colour into another, and a Color3:Lerp every frame
     is a fresh value every frame for a third of a second; nine shades made once
     at load are a lookup, and over 0.15 s they are as smooth as a lerp. ]]
local FLASH_STEPS = 8

--[[ The clock a skip jumps to. Any time later than every beat would do: this
     one makes "everything has happened" a plain comparison. ]]
local FINAL = 1e6

-- Past endAt, with nothing left moving, update() stops looking.
local IDLE_MARGIN = 0.1

-- The badge's impact pushes its row down this far and lets it spring back.
local NUDGE = table.freeze({ REVEAL.BadgeNudge, 0 })

-- What skips the reveal.
local POINTER_SKIPS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}
local KEY_SKIPS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.Space] = true,
}
local PAD_SKIPS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.ButtonA] = true,
	[Enum.KeyCode.ButtonB] = true,
}

--[[ How far into a poster a press starts to count as a skip. A round ends in
     the middle of whatever the player was doing — tapping A or Space to jump,
     clicking, thumbing the screen — and RoundEnded puts this up on the frame
     it lands, so a press in its first few frames is one the fight left over,
     not an answer to a poster nobody has seen yet. A third of a second is two
     or three more taps of a masher, and about as long as it takes anybody to
     take in that a poster is up and decide to skip it — so a skip that was
     meant is rarely the press this drops, and one that is costs a second
     press. ]]
local SKIP_GRACE = 0.35

--[[ How long the buttons a skip has just put up ignore presses. Mashing is a
     stream of presses, not one: the skip takes the first, and the next lands
     on whatever is under it a beat later — PLAY AGAIN for a pad, and on a
     phone either button, because the thumb is over that row. This does not
     stop a player who keeps mashing from pressing one; it makes sure the one
     they press has been on screen for a quarter of a second first, and the
     poster for over half of one. ]]
local SKIP_HOLD = 0.25

-- ── badges ──────────────────────────────────────────────────────────────────

--[[ Not SURVIVOR, which it used to be: that is the first callsign on the pass, so
     a row could say it twice, once for good and once for the round. ]]
local MADE_IT = "MADE IT"
local FELL_FIGHTING = "FELL FIGHTING"

type Rule = {
	title: string,
	-- The stat it is decided on: the most wins, and a tie goes to the earlier row.
	stat: string,
	-- The least that stat may be to qualify at all.
	least: number,
	--[[ Only the highest on the whole board may wear it, badge already or not.
	     On every title that claims the most of something, and on every one whose
	     number is a column of this poster. ]]
	most: boolean?,
	-- The fewest players on the board for the title to say anything.
	crowd: number?,
	--[[ Never in Versus, whose poster holds one half of the match: the other
	     half's survivors stand on it as the infected, with nothing to their name. ]]
	wholeRound: boolean?,
	-- MOST ACCURATE: the fewest shots a share of hits is worth reading off.
	shots: number?,
	-- HEADSHOTS: the headshots must also be at least this share of the player's own kills.
	share: number?,
	-- NEVER DOWN: standing at the end, never knocked down, never dead, and the team got at least this far.
	fromWave: number?,
}

--[[
	The badges, in the order they are handed out. Each goes to the best player
	who qualifies and does not have a badge yet, so nobody gets two and the
	first rule a player wins is the one they wear. Anybody left at the end MADE IT
	if they were standing and FELL FIGHTING if they were down or dead (see fate)
	— the only two words that may appear twice on one board. Somebody with no
	fate, who was watching as it ended, gets neither.

	`score`, `helped` and `accuracy` are worked out in badgesFor, off the row's
	own counters. MVP is the score: what the round's field work was worth in XP,
	which is the game's own answer to who did the most. With two players, the
	better round gets that and the other gets the best title that is true of
	theirs.

	KILLS, HEADSHOTS and REVIVES are columns on this poster, so ZOMBIE SLAYER,
	HEADSHOTS and TEAM MEDIC go to the highest number in that column or to
	nobody. Somebody who picked teammates up, only not the most of them, is a
	TEAM PLAYER, and so is anybody who healed one or stood in a light tower's
	ring as it lit. That one needs a team: a player on their own board lit it
	alone.

	BOSS KILLER counts every boss StatsService counts, the Witch among them,
	which is why it is not called TANK. MOST DAMAGE DEALT says which, because the
	damage this poster has a column for is the damage taken. The thresholds are
	what keep a quiet round from handing ZOMBIE SLAYER to somebody with six, and
	one lucky shot from being MOST ACCURATE.
]]
local RULES: { Rule } = {
	{ title = "MVP", stat = "score", least = 1, most = true, crowd = 2, wholeRound = true },
	{ title = "BOSS KILLER", stat = "bossKills", least = 1 },
	{ title = "TEAM MEDIC", stat = "revives", least = 2, most = true },
	{ title = "ZOMBIE SLAYER", stat = "kills", least = 25, most = true },
	{ title = "MOST ACCURATE", stat = "accuracy", least = 1, most = true, crowd = 2, shots = 50 },
	{ title = "HEADSHOTS", stat = "headshots", least = 10, most = true, share = 0.4 },
	{ title = "PROTECTOR", stat = "specialKills", least = 3 },
	{ title = "TEAM PLAYER", stat = "helped", least = 1, crowd = 2 },
	{ title = "NEVER DOWN", stat = "downs", least = 0, fromWave = 3 },
	{ title = "MOST DAMAGE DEALT", stat = "damageDealt", least = 1, most = true, crowd = 2 },
}

local NO_RECORD: { [string]: any } = table.freeze({})
local NO_BADGES: { [string]: string } = table.freeze({})

type Entry = {
	name: string,
	alive: boolean,
	fell: boolean,
	kills: number,
	record: { [string]: any },
}

-- A stat off a score record, as a number; anything missing or malformed is 0.
local function statOf(record: { [string]: any }, key: string): number
	local value = tonumber(record[key])
	return if value and value == value then value else 0
end

--[[ A player's row with the three figures worked out of it that the rules also
     read. A copy, because the payload is the whole poster's.

     The share of shots that hit is taken from the two counts and not from the
     whole percent the server sends, which would call two players a fraction
     apart equals and hand MOST ACCURATE to either. ]]
local function withFigures(fields: { [string]: any }): { [string]: any }
	local record = table.clone(fields)
	record.score = ProgressionConfig.fieldXp(fields)
	record.helped = statOf(fields, "revives") + statOf(fields, "heals") + statOf(fields, "lights")
	local shots = statOf(fields, "shots")
	record.accuracy = if shots > 0 then statOf(fields, "hits") / shots * 100 else 0
	return record
end

--[[ The highest anybody on the board has of a stat, whatever they are already
     wearing and whether or not they qualify. So a player who hit with all nine
     of the shots they fired is not MOST ACCURATE, on nine shots, and nor is
     anybody else beside them. ]]
local function highestOf(order: { Entry }, stat: string): number
	local highest = 0
	for _, entry in order do
		highest = math.max(highest, statOf(entry.record, stat))
	end
	return highest
end

-- `highest` is the board's, for a rule only the most of it may wear.
local function qualifies(rule: Rule, entry: Entry, waveReached: number, highest: number?): boolean
	local record = entry.record
	local fromWave = rule.fromWave
	if fromWave then
		--[[ Knockdowns counted as they happened, and deaths. Not `incaps`, the count
		     toward black and white: a medkit puts that back to none, and so does
		     coming back from the dead, so a player picked up twice and patched up
		     was stamped NEVER DOWN. A count the payload did not carry is not zero,
		     it is unknown, and this is a claim: it is never made on half the
		     evidence. ]]
		return entry.alive
			and tonumber(record.downs) == 0
			and tonumber(record.deaths) == 0
			and waveReached >= fromWave
	end
	local value = statOf(record, rule.stat)
	if value < rule.least or (highest ~= nil and value < highest) then
		return false
	end
	if rule.shots and statOf(record, "shots") < rule.shots then
		return false
	end
	local share = rule.share
	if share then
		return value >= share * math.max(statOf(record, "kills"), 0)
	end
	return true
end

-- ── types ───────────────────────────────────────────────────────────────────

type Cell = { key: string, label: TextLabel }

--[[ What the poster reads of a row's service tag (UI/ServiceTag's chip): its
     box, to place; its width, for the name beside it; and its fade, to come in
     with the row. Typed by shape rather than required: the poster places the
     chip and never draws it. ]]
type RankChip = {
	frame: Frame,
	getWidth: (...any) -> number,
	fade: (...any) -> (),
}

export type Row = {
	frame: Frame,
	name: TextLabel,
	status: TextLabel,
	cells: { Cell },
	rule: Frame,
	--[[ The service tag before the name, or nil when ServiceTag could not make
	     one. Shown by fillRows only for a player still in the server. ]]
	rank: RankChip?,
	--[[ The player this row is showing, written by MainMenuController's
	     fillRows. How a badge finds its row: by name, never by position. ]]
	who: string?,
}

export type Refs = {
	root: Frame,
	layer: Frame,
	--[[ A bare Frame on the results root, made BEFORE the poster's layer so it
	     draws under every line of the poster. Shaped and lit here. ]]
	light: Frame,
	outcome: TextLabel,
	verdict: TextLabel,
	rule: Frame,
	wave: TextLabel,
	time: TextLabel,
	payout: TextLabel,
	payoutLine: TextLabel,
	header: Frame,
	rows: { Row },
	again: TextButton,
	againLabel: TextLabel,
	againRule: Frame,
	continue: TextButton,
	continueLabel: TextLabel,
	continueRule: Frame,
	returnLabel: TextLabel,
	confetti: any,
	--[[ Called once the buttons are up and the pad's A and B are free, so the
	     menu can hand focus to PLAY AGAIN. MainMenuController's
	     refreshVisibility. ]]
	onButtons: () -> (),
}

export type Flags = {
	victory: boolean,
	wipe: boolean,
	-- This player was in the searchlight: the poster says EXTRACTED.
	extracted: boolean,
	halfTime: boolean,
	versus: boolean,
}

local NO_FLAGS: Flags = table.freeze({
	victory = false,
	wipe = false,
	extracted = false,
	halfTime = false,
	versus = false,
})

--[[ Where a moving element rests, from layout, and how far off it it is this
     frame. Kept as numbers so a frame that moves nothing builds no UDim2. ]]
type Slot = {
	object: GuiObject,
	xScale: number,
	xOffset: number,
	yScale: number,
	yOffset: number,
	x: number,
	y: number,
}

type RowFx = {
	row: Row,
	-- Before the most kills on the board, and dark on every other row.
	skull: KillTally.Skull,
	best: boolean,
	slot: Slot,
	shake: UiMotion.Shake,
	counts: { UiMotion.CountUp },
	-- Per cell, what it counts up to; -1 for a cell that is not a number.
	values: { number },
	chip: Frame,
	chipLabel: TextLabel,
	chipStroke: UIStroke,
	chipScale: UIScale,
	filled: boolean,
	own: boolean,
	title: string?,
	chipWidth: number,
	ruleAlpha: number,
	landed: boolean,
	landedAt: number,
	stamped: boolean,
	stampedAt: number,
	nudge: number,
}

local ResultsReveal = {}
ResultsReveal.__index = ResultsReveal

type State = {
	refs: Refs,
	trove: Trove.Trove,
	compact: boolean,
	-- How wide the screen is, in reference pixels.
	width: number,

	outcomeSlot: Slot,
	ruleSlot: Slot,
	factsSlot: Slot,
	timeSlot: Slot,
	-- YOU KILLED 214 ZOMBIES, how many, and whether it is counting yet. Nil is no such line.
	killsLabel: TextLabel,
	killsSlot: Slot,
	killsCount: UiMotion.CountUp,
	killsTotal: number?,
	killsRun: boolean,
	againSlot: Slot,
	continueSlot: Slot,
	outcomeScale: UIScale,
	punch: UiMotion.Punch,
	count: UiMotion.CountUp,
	jolt: UiMotion.Shake,
	layerScale: UIScale?,
	joltShown: number,
	verdictLimit: UITextSizeConstraint,
	factsLimit: UITextSizeConstraint,
	againLimit: UITextSizeConstraint,
	continueLimit: UITextSizeConstraint,
	headerLabels: { [string]: TextLabel },
	columnKeys: { string },
	rowFx: { RowFx },
	widths: { [string]: number },

	-- What each property was last written as, so nothing is written twice.
	textShown: { [Instance]: number },
	fillShown: { [Instance]: number },
	strokeShown: { [Instance]: number },
	scaleShown: { [Instance]: number },
	turnShown: { [Instance]: number },
	widthShown: { [Instance]: number },
	tintShown: { [Instance]: number },
	visibleShown: { [Instance]: boolean },

	-- The poster being revealed.
	live: boolean,
	mode: string,
	flags: Flags,
	shift: number,
	t: number,
	skipped: boolean,
	finished: boolean,
	idle: boolean,
	endAt: number,
	buttonsAt: number,
	buttonsShown: boolean,
	--[[ When the buttons start taking presses: buttonsAt, or SKIP_HOLD after a
	     skip. `pressable` is what both buttons' Active was last written as. ]]
	pressableAt: number,
	pressable: boolean,
	focusPending: boolean,
	padType: Enum.UserInputType,
	impactFired: boolean,
	lightHeard: number,
	badgeCount: number,
	badgesDone: number,
	waveText: string?,
	timeText: string?,
	verdictLength: number,
	breakdownLength: number,

	-- The money: "none", "waiting" for its beat, "counting", or "landed".
	payTotal: number?,
	payPhase: string,
	payStartAt: number,
	payDuration: number,
	payLandAt: number,
	payShownAt: number,
}

export type Reveal = typeof(setmetatable({} :: State, ResultsReveal))

-- ── small helpers ───────────────────────────────────────────────────────────

local function ramp(from: Color3, to: Color3): { Color3 }
	local shades = table.create(FLASH_STEPS + 1)
	for step = 0, FLASH_STEPS do
		shades[step + 1] = from:Lerp(to, step / FLASH_STEPS)
	end
	return table.freeze(shades)
end

-- The payout lands bright and settles into the orange it always was.
local PAYOUT_FLASH = ramp(COLOR.AccentBright, COLOR.Accent)
-- A badge's fill flashes bright on impact and goes back to the dark it rests on.
local BADGE_FLASH = ramp(COLOR.AccentBright, COLOR.Background)

local function shadeAt(progress: number): number
	return math.clamp(math.floor(progress * FLASH_STEPS + 0.5), 0, FLASH_STEPS) + 1
end

local function payoutText(value: number): string
	-- Exactly what applyPayout writes, so the roll ends on the same characters.
	return "+" .. EconomyConfig.format(value)
end

local KILLS_HEX = string.format(
	"#%02X%02X%02X",
	math.round(COLOR.AccentBright.R * 255),
	math.round(COLOR.AccentBright.G * 255),
	math.round(COLOR.AccentBright.B * 255)
)

local function killsText(value: number): string
	local count = math.floor(value + 0.5)
	return string.format(
		'YOU KILLED <font color="%s">%d</font> %s',
		KILLS_HEX,
		count,
		if count == 1 then "ZOMBIE" else "ZOMBIES"
	)
end

local function countDuration(total: number): number
	return math.clamp(
		COUNT_BASE + COUNT_PER_DECADE * math.log10(math.max(total, 0) + 1),
		REVEAL.CountMin,
		REVEAL.CountMax
	)
end

local function textLimit(least: number, most: number): UITextSizeConstraint
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = least
	limit.MaxTextSize = most
	return limit
end

local function newSlot(object: GuiObject): Slot
	return { object = object, xScale = 0, xOffset = 0, yScale = 0, yOffset = 0, x = 0, y = 0 }
end

local function writeSlot(slot: Slot)
	slot.object.Position = UDim2.new(slot.xScale, slot.xOffset + slot.x, slot.yScale, slot.yOffset + slot.y)
end

-- Where the element rests. Written at once, with whatever offset it has now.
local function rebase(slot: Slot, xScale: number, xOffset: number, yScale: number, yOffset: number)
	slot.xScale = xScale
	slot.xOffset = xOffset
	slot.yScale = yScale
	slot.yOffset = yOffset
	writeSlot(slot)
end

-- How far off its rest it is this frame. Written only when that moved.
local function place(slot: Slot, x: number, y: number)
	if slot.x ~= x or slot.y ~= y then
		slot.x = x
		slot.y = y
		writeSlot(slot)
	end
end

-- ── cached writes ───────────────────────────────────────────────────────────

local function setText(self: Reveal, label: TextLabel, value: number)
	local shown = self.textShown
	if shown[label] ~= value then
		shown[label] = value
		label.TextTransparency = value
	end
end

local function setFill(self: Reveal, object: GuiObject, value: number)
	local shown = self.fillShown
	if shown[object] ~= value then
		shown[object] = value
		object.BackgroundTransparency = value
	end
end

local function setStroke(self: Reveal, stroke: UIStroke, value: number)
	local shown = self.strokeShown
	if shown[stroke] ~= value then
		shown[stroke] = value
		stroke.Transparency = value
	end
end

local function setScale(self: Reveal, scale: UIScale, value: number)
	local shown = self.scaleShown
	if shown[scale] ~= value then
		shown[scale] = value
		scale.Scale = value
	end
end

local function setTurn(self: Reveal, object: GuiObject, value: number)
	local shown = self.turnShown
	if shown[object] ~= value then
		shown[object] = value
		object.Rotation = value
	end
end

local function setVisible(self: Reveal, object: GuiObject, value: boolean)
	local shown = self.visibleShown
	if shown[object] ~= value then
		shown[object] = value
		object.Visible = value
	end
end

--[[ Whether PLAY AGAIN and RETURN take a press. Active, because that is what
     decides whether a GuiButton fires Activated — the only thing either is
     wired to — and an inactive one is still drawn exactly as it was. ]]
local function setPressable(self: Reveal, value: boolean)
	if self.pressable ~= value then
		self.pressable = value
		self.refs.again.Active = value
		self.refs.continue.Active = value
	end
end

--[[ A hairline's length: the title rule's in pixels, a row's in fractions of
     the row. The thickness never changes. ]]
local function setWidth(self: Reveal, frame: Frame, value: number, pixels: boolean)
	local shown = self.widthShown
	if shown[frame] ~= value then
		shown[frame] = value
		frame.Size = if pixels
			then UDim2.new(0, value, 0, LAYOUT.BorderThickness)
			else UDim2.new(value, 0, 0, LAYOUT.BorderThickness)
	end
end

local function tintText(self: Reveal, label: TextLabel, shades: { Color3 }, progress: number)
	local shade = shadeAt(progress)
	local shown = self.tintShown
	if shown[label] ~= shade then
		shown[label] = shade
		label.TextColor3 = shades[shade]
	end
end

local function tintFill(self: Reveal, frame: Frame, shades: { Color3 }, progress: number)
	local shade = shadeAt(progress)
	local shown = self.tintShown
	if shown[frame] ~= shade then
		shown[frame] = shade
		frame.BackgroundColor3 = shades[shade]
	end
end

-- ── the clock ───────────────────────────────────────────────────────────────

--[[ How far a calm poster's one fade has got, for something that became known
     at `known` — the poster's own start, or a payout that came later. Calm is
     Reduce Motion and half time; a poster that was skipped is simply there. ]]
local function calmAlpha(self: Reveal, known: number): number
	if self.finished then
		return 1
	end
	if self.mode == "reduced" then
		return alpha(self.t - math.max(REVEAL.ReducedAt, known), REVEAL.ReducedTime)
	end
	return alpha(self.t - known, HALF_TIME_FADE)
end

--[[ The moment the outcome lands. Once a poster, whatever reaches it first: the
     slam, the wipe's last strike, Reduce Motion's fade, or a skip — which
     marks it heard without playing it. ]]
local function impact(self: Reveal)
	if self.impactFired then
		return
	end
	self.impactFired = true
	UiSound.play(CUE.Slam)
	if self.mode == "full" and self.flags.victory then
		self.jolt:kick(REVEAL.SlamJolt, REVEAL.SlamJoltTime)
		self.refs.confetti:burst()
	end
end

local function startCount(self: Reveal)
	local total = self.payTotal or 0
	self.payPhase = "counting"
	self.payStartAt = self.t
	self.payDuration = countDuration(total)
	self.count:run(0, total, self.payDuration)
end

local function landPayout(self: Reveal)
	self.payPhase = "landed"
	self.payLandAt = self.t
	self.punch:kick(REVEAL.LandPunch, REVEAL.LandTime)
	local text = self.refs.payoutLine.Text
	self.breakdownLength = utf8.len(text) or #text
end

local function landRow(self: Reveal, fx: RowFx)
	fx.landed = true
	fx.landedAt = self.t
	for column, count in fx.counts do
		local value = fx.values[column]
		if value >= 0 then
			count:run(0, value, REVEAL.CellCount)
		end
	end
end

local function stamp(self: Reveal, fx: RowFx)
	fx.stamped = true
	fx.stampedAt = self.t
	UiSound.play(CUE.Stamp)
	fx.shake:kickPattern(NUDGE, REVEAL.BadgeFlash)
end

-- ── what is on screen at time t ─────────────────────────────────────────────

local function applyLight(self: Reveal)
	local flags = self.flags
	local t = self.t
	local value: number
	if flags.halfTime then
		-- A scoreboard between halves: the tube is simply on.
		value = REVEAL.LightAlpha
	elseif flags.wipe then
		local lit = UiMotion.strikeAt(t - REVEAL.LightDieAt, FEEL.StrikeSafe, true)
		value = lerp(1, REVEAL.LightWipe, lit)
	elseif flags.extracted then
		local settle = ease.outQuad(alpha(t, REVEAL.LightExtractedTime))
		value = lerp(REVEAL.LightExtracted, REVEAL.LightExtractedRest, settle)
	else
		local lit = UiMotion.strikeAt(t, FEEL.StrikeFast)
		value = lerp(1, REVEAL.LightAlpha, lit)
		self.lightHeard = UiMotion.strikeTicks(t, FEEL.StrikeFast, CUE.TubeStrike, self.lightHeard)
	end
	setFill(self, self.refs.light, value)
end

-- The outcome, the verdict under it, and the rule under that.
local function applyTitle(self: Reveal)
	local refs = self.refs
	local flags = self.flags
	local calm = self.mode ~= "full"
	local poster = self.t - self.shift

	local ink, size = 0, 1
	if calm then
		ink = 1 - calmAlpha(self, 0)
		if self.mode == "reduced" and not flags.halfTime and self.t >= REVEAL.ReducedAt then
			impact(self)
		end
	elseif flags.wipe then
		local lit, done = UiMotion.strikeAt(poster, FEEL.StrikeSafe)
		ink = 1 - lit
		if done then
			impact(self)
		end
	elseif poster < 0 then
		ink, size = 1, REVEAL.SlamScale
	else
		local slam = alpha(poster, REVEAL.SlamTime)
		ink = 1 - alpha(poster, SLAM_FADE)
		size = lerp(REVEAL.SlamScale, 1, ease.inQuad(slam))
		if slam >= 1 then
			impact(self)
		end
	end
	setText(self, refs.outcome, ink)
	setScale(self, self.outcomeScale, size)

	local verdict = refs.verdict
	if calm then
		setText(self, verdict, 1 - calmAlpha(self, 0))
		UiMotion.typeOn(verdict, 0, 0)
	else
		setText(self, verdict, if poster < REVEAL.VerdictAt then 1 else 0)
		UiMotion.typeOn(verdict, poster - REVEAL.VerdictAt, REVEAL.VerdictRate, self.verdictLength)
	end

	local drawn, shown, drop = 1, 1, 0
	if calm then
		shown = calmAlpha(self, 0)
		-- The fallen rule is where a wipe's poster ends up; Reduce Motion shows it there.
		drop = if flags.wipe and not flags.halfTime then 1 else 0
	else
		drawn = ease.outQuad(alpha(poster - REVEAL.RuleAt, REVEAL.RuleTime))
		shown = if poster >= REVEAL.RuleAt then 1 else 0
		if flags.wipe then
			drop = ease.outQuad(alpha(poster - REVEAL.RuleAt - REVEAL.RuleTime, RULE_DROP_TIME))
		end
	end
	local rule = refs.rule
	setWidth(self, rule, MENU.TITLE_RULE_WIDTH * drawn, true)
	setFill(self, rule, 1 - shown)
	place(self.ruleSlot, 0, REVEAL.RuleDrop * drop)
	setTurn(self, rule, REVEAL.RuleTilt * drop)
end

-- A line that slides in from the left at `start`: its transparency and offset.
local function lineAt(self: Reveal, start: number): (number, number)
	if self.mode ~= "full" then
		return 1 - calmAlpha(self, 0), 0
	end
	local progress = alpha(self.t - self.shift - start, REVEAL.LineTime)
	return 1 - progress, -REVEAL.LineSlide * (1 - ease.outQuad(progress))
end

-- REACHED and TIME, and the column headings that arrive with the rows.
local function applyFacts(self: Reveal)
	local refs = self.refs
	local ink, dx = lineAt(self, REVEAL.LinesAt)
	local total = self.killsTotal
	if total then
		setText(self, self.killsLabel, ink)
		place(self.killsSlot, dx, 0)
		if ink < 1 and not self.killsRun then
			self.killsRun = true
			if self.mode == "full" and not self.finished then
				self.killsCount:run(0, total, countDuration(total))
			end
		end
		-- And under it, what it was done in.
		ink, dx = lineAt(self, REVEAL.LinesAt + REVEAL.LineGap)
	end
	setText(self, refs.wave, ink)
	place(self.factsSlot, dx, 0)
	ink, dx = lineAt(self, REVEAL.LinesAt + REVEAL.LineGap)
	setText(self, refs.time, ink)
	place(self.timeSlot, dx, 0)

	local heading = if self.mode ~= "full"
		then 1 - calmAlpha(self, 0)
		else 1 - alpha(self.t - self.shift - REVEAL.RowsAt, REVEAL.RowTime)
	for _, label in self.headerLabels do
		setText(self, label, heading)
	end
end

local function applyPayout(self: Reveal)
	local refs = self.refs
	local phase = self.payPhase
	if phase == "none" then
		setText(self, refs.payout, 1)
		setText(self, refs.payoutLine, 1)
		return
	end
	if self.mode ~= "full" or self.finished then
		-- No roll: the final figure, faded in from when it was known.
		local ink = 1 - calmAlpha(self, self.payShownAt)
		setText(self, refs.payout, ink)
		setText(self, refs.payoutLine, ink)
		tintText(self, refs.payout, PAYOUT_FLASH, 1)
		UiMotion.typeOn(refs.payoutLine, 0, 0)
		return
	end
	if phase == "waiting" then
		if self.t - self.shift < REVEAL.PayoutAt then
			setText(self, refs.payout, 1)
			setText(self, refs.payoutLine, 1)
			return
		end
		startCount(self)
		phase = self.payPhase
	end
	setText(self, refs.payout, 0)
	if phase == "counting" then
		tintText(self, refs.payout, PAYOUT_FLASH, 1)
		setText(self, refs.payoutLine, 1)
		return
	end
	-- Landed: bright, settling to orange, and the breakdown typing on under it.
	local since = self.t - self.payLandAt
	tintText(self, refs.payout, PAYOUT_FLASH, alpha(since, REVEAL.LandFlash))
	setText(self, refs.payoutLine, 0)
	UiMotion.typeOn(refs.payoutLine, since, self.breakdownLength / REVEAL.BreakdownTime, self.breakdownLength)
end

local function applyChip(self: Reveal, fx: RowFx, index: number, poster: number)
	local chip = fx.chip
	if fx.title == nil then
		setVisible(self, chip, false)
		return
	end
	local rest = if fx.own then REVEAL.OwnRest else 1
	local size, turn = rest, if self.compact then 0 else REVEAL.BadgeRotation
	local shown, ink, flash = true, 1, 1
	if self.mode == "full" then
		local at = UiMotion.stagger(index, REVEAL.BadgeGap, REVEAL.BadgesAt)
		local slam = ease.inQuad(alpha(poster - at, REVEAL.BadgeTime))
		shown = poster >= at
		--[[ Square on a phone, and slammed from less far: at that size a tilted
		     chip clips the name beside it and a 1.9x one covers two rows. ]]
		size = rest * lerp(if self.compact then REVEAL.BadgeFromCompact else REVEAL.BadgeFrom, 1, slam)
		if not self.compact then
			turn = lerp(REVEAL.BadgeFromRotation, REVEAL.BadgeRotation, slam)
		end
		if slam >= 1 and not fx.stamped then
			stamp(self, fx)
		end
		flash = if fx.stamped then alpha(self.t - fx.stampedAt, REVEAL.BadgeFlash) else 1
	else
		ink = calmAlpha(self, 0)
	end
	setVisible(self, chip, shown)
	setScale(self, fx.chipScale, size)
	setTurn(self, chip, turn)
	setFill(self, chip, lerp(1, CHIP_FILL, ink))
	setText(self, fx.chipLabel, 1 - ink)
	setStroke(self, fx.chipStroke, 1 - ink)
	tintFill(self, chip, BADGE_FLASH, flash)
end

local function applyRows(self: Reveal)
	local calm = self.mode ~= "full"
	local poster = self.t - self.shift
	for index, fx in self.rowFx do
		if not fx.filled then
			continue
		end
		local row = fx.row
		local progress, dx, shown = 1, 0, true
		if calm then
			progress = calmAlpha(self, 0)
		else
			local start = UiMotion.stagger(index, REVEAL.RowStagger, REVEAL.RowsAt)
			shown = poster >= start
			progress = alpha(poster - start, REVEAL.RowTime)
			dx = REVEAL.RowSlide * (1 - ease.outQuad(progress))
			if progress >= 1 and not fx.landed then
				landRow(self, fx)
			end
		end
		setVisible(self, row.frame, shown)
		place(fx.slot, dx, fx.nudge)
		local ink = 1 - progress
		setText(self, row.name, ink)
		setText(self, row.status, ink)
		for _, cell in row.cells do
			setText(self, cell.label, ink)
		end
		-- Once the row's numbers have counted, or it would be known before they are.
		local known = calm or (fx.landed and self.t - fx.landedAt >= REVEAL.CellCount)
		setVisible(self, fx.skull.frame, fx.best and known)
		if fx.best and calm then
			fx.skull.fade(ink)
		end
		--[[ The service tag comes in with its row's words. Its fade keeps its
		     own last value and writes nothing when that has not moved. ]]
		local rank = row.rank
		if rank then
			rank.fade(ink)
		end
		setFill(self, row.rule, lerp(1, fx.ruleAlpha, progress))
		--[[ Your own row's hairline is drawn across it once the row has landed,
		     while its numbers count — the one thing on the board that says
		     "this is you" without asking you to read a colour. ]]
		local sweep = 1
		if fx.own and not calm then
			sweep = if fx.landed then alpha(self.t - fx.landedAt, REVEAL.CellCount) else 0
		end
		setWidth(self, row.rule, sweep, false)
		applyChip(self, fx, index, poster)
	end
end

local function applyButtons(self: Reveal)
	local refs = self.refs
	if self.t < self.buttonsAt then
		setVisible(self, refs.again, false)
		setVisible(self, refs.continue, false)
		setText(self, refs.returnLabel, 1)
		return
	end
	if not self.buttonsShown then
		self.buttonsShown = true
		self.focusPending = true
	end
	local progress = if self.mode == "reduced" then 1 else alpha(self.t - self.buttonsAt, REVEAL.ButtonTime)
	local rise = REVEAL.ButtonRise * (1 - ease.outQuad(progress))
	local ink = 1 - progress
	--[[ Never PLAY AGAIN between Versus halves: the match is still going, and
	     the round state closing this poster is the way on. ]]
	setVisible(self, refs.again, not self.flags.halfTime)
	setVisible(self, refs.continue, true)
	place(self.againSlot, 0, rise)
	place(self.continueSlot, 0, rise)
	setText(self, refs.againLabel, ink)
	setText(self, refs.continueLabel, ink)
	setFill(self, refs.againRule, ink)
	setFill(self, refs.continueRule, ink)
	setText(self, refs.returnLabel, ink)
	setPressable(self, self.t >= self.pressableAt)
end

local function apply(self: Reveal)
	applyLight(self)
	applyTitle(self)
	applyFacts(self)
	applyPayout(self)
	applyRows(self)
	applyButtons(self)
end

--[[ PLAY AGAIN takes the pad's focus once the buttons take presses — but not
     while the A or B that skipped is still held, or letting go of it could fire
     the button it just revealed. ]]
local function deliverFocus(self: Reveal)
	if not self.focusPending or self.t < self.pressableAt then
		return
	end
	local pad = self.padType
	if
		UserInputService:IsGamepadButtonDown(pad, Enum.KeyCode.ButtonA)
		or UserInputService:IsGamepadButtonDown(pad, Enum.KeyCode.ButtonB)
	then
		return
	end
	self.focusPending = false
	self.refs.onButtons()
end

local function payoutSettled(self: Reveal): boolean
	local phase = self.payPhase
	if phase == "waiting" or phase == "counting" then
		return false
	end
	if phase ~= "landed" then
		return true
	end
	if self.mode ~= "full" or self.finished then
		return calmAlpha(self, self.payShownAt) >= 1
	end
	return self.t - self.payLandAt >= math.max(REVEAL.LandTime, REVEAL.LandFlash, REVEAL.BreakdownTime)
end

--[[
	Every element to its last frame, now, without a sound: what a skip does,
	and what turning Reduce Motion on in the middle of a reveal does. The
	confetti is the exception — it is part of how a won poster ends, so a
	victory skipped before its impact still gets it.
]]
local function finish(self: Reveal)
	self.finished = true
	if not self.impactFired then
		self.impactFired = true
		if self.mode == "full" and self.flags.victory and not UiMotion.isReduced() then
			self.refs.confetti:burst()
		end
	end
	self.lightHeard = math.huge
	self.jolt:settle()
	self.punch:settle()
	if self.payPhase == "waiting" or self.payPhase == "counting" then
		local total = self.payTotal or 0
		-- No time to roll in: the final figure, written once, with no tick.
		self.count:run(total, total, 0)
		self.payPhase = "landed"
	end
	self.payShownAt = -math.huge
	self.payLandAt = -math.huge
	if self.killsTotal then
		self.killsRun = true
		self.killsCount:run(self.killsTotal, self.killsTotal, 0)
	end
	for _, fx in self.rowFx do
		fx.shake:settle()
		fx.nudge = 0
		fx.landed = true
		fx.landedAt = -math.huge
		fx.stamped = true
		fx.stampedAt = -math.huge
		for column, count in fx.counts do
			local value = fx.values[column]
			if value >= 0 then
				count:run(value, value, 0)
			end
		end
	end
	self.t = math.max(self.t, FINAL)
	self.idle = false
	apply(self)
end

-- ── layout: the one writer of the poster's geometry ─────────────────────────

local function applyFactsText(self: Reveal)
	local wave, time = self.waveText, self.timeText
	if wave == nil or time == nil then
		return
	end
	local text = if self.compact or self.killsTotal then wave .. FACTS_JOIN .. time else wave
	local label = self.refs.wave
	if label.Text ~= text then
		label.Text = text
	end
end

--[[
	How big the outcome is set.

	On a phone it shares its line with the lobby's countdown, which hangs from
	the top of the screen in the middle and is drawn over this poster: HELD THE
	LINE used to run under it and lose its last letters. So the word is set as
	big as it can be and still end ClockGap short of the chip. Only that one is
	ever cut down much; the rest keep most of their size on every phone.

	Always short of the chip, whether or not one is counting, so the word does
	not change size when the next round is called.
]]
local function outcomeSize(self: Reveal): number
	if not self.compact then
		return TEXT.Title
	end
	local label = self.refs.outcome
	local room = self.width * (0.5 - MENU.COLUMN_X) - LobbyClock.getRect().width / 2 - COMPACT.ClockGap
	if room <= 0 then
		return TEXT.Display
	end
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(label.Text, TEXT.Display, label.Font, Vector2.new(9999, 999))
	end)
	if not ok or bounds.X <= room then
		return TEXT.Display
	end
	return math.max(math.floor(TEXT.Display * room / bounds.X), TEXT.Large)
end

local function layoutTitle(self: Reveal)
	local refs = self.refs
	local compact = self.compact

	--[[ Anchored at its left middle for good, so the slam grows out of the
	     poster's margin rather than out of the corner of a box. ]]
	local line = if compact then TITLE_LINE_COMPACT else TITLE_LINE
	local outcome = refs.outcome
	outcome.AnchorPoint = Vector2.new(0, 0.5)
	outcome.TextSize = outcomeSize(self)
	outcome.Size = UDim2.new(0.8, 0, 0, line)
	if compact then
		rebase(self.outcomeSlot, MENU.COLUMN_X, 0, 0, COMPACT.OutcomeY + line / 2)
	else
		rebase(self.outcomeSlot, MENU.COLUMN_X, 0, TITLE_TOP, line / 2)
	end

	local verdict = refs.verdict
	if compact then
		verdict.Position = UDim2.new(MENU.COLUMN_X, 0, 0, COMPACT.VerdictY)
		verdict.Size = UDim2.new(REVEAL.CompactDockX - MENU.COLUMN_X, -COMPACT.DockGap, 0, TEXT.Body + 6)
		verdict.TextSize = TEXT.Body
		verdict.TextScaled = true
		self.verdictLimit.Parent = verdict
	else
		verdict.Position = UDim2.new(MENU.COLUMN_X, 0, TITLE_TOP, TITLE_LINE)
		verdict.Size = UDim2.new(0.8, 0, 0, TEXT.Large + 6)
		verdict.TextSize = TEXT.Large
		verdict.TextScaled = false
		self.verdictLimit.Parent = nil
	end

	if compact then
		rebase(self.ruleSlot, MENU.COLUMN_X, 0, 0, COMPACT.RuleY)
	else
		rebase(self.ruleSlot, MENU.COLUMN_X, 0, TITLE_TOP, TITLE_LINE + TEXT.Large + LAYOUT.PanelPadding * 2)
	end
end

local function layoutFacts(self: Reveal)
	local refs = self.refs
	local wave = refs.wave
	local kills = self.killsLabel
	kills.Visible = self.killsTotal ~= nil
	if self.compact then
		-- As large as the thirty pixels between the rule and the names let it be.
		kills.TextSize = TEXT.Heading - 4
		kills.Size = UDim2.new(REVEAL.CompactDockX - MENU.COLUMN_X, -COMPACT.DockGap, 0, TEXT.Heading)
		rebase(self.killsSlot, MENU.COLUMN_X, 0, 0, COMPACT.KillsY)
	else
		kills.TextSize = TEXT.Display
		kills.Size = UDim2.new(0.6, 0, 0, TEXT.Display + 6)
		rebase(self.killsSlot, MENU.COLUMN_X, 0, FACTS_TOP, -LAYOUT.ElementGap)
	end
	if self.compact then
		rebase(self.factsSlot, MENU.COLUMN_X, 0, 0, COMPACT.FactsY)
		wave.Size = UDim2.new(REVEAL.CompactDockX - MENU.COLUMN_X, -COMPACT.DockGap, 0, TEXT.Small + 6)
		wave.TextSize = TEXT.Small
		wave.TextScaled = true
		self.factsLimit.Parent = wave
	elseif self.killsTotal then
		rebase(self.factsSlot, MENU.COLUMN_X, 0, FACTS_TOP, TEXT.Display + LAYOUT.ElementGap)
		wave.Size = UDim2.new(0.6, 0, 0, TEXT.Large + 6)
		wave.TextSize = TEXT.Large
		wave.TextScaled = false
		self.factsLimit.Parent = nil
	else
		rebase(self.factsSlot, MENU.COLUMN_X, 0, FACTS_TOP, 0)
		wave.Size = UDim2.new(0.8, 0, 0, TEXT.Heading + 6)
		wave.TextSize = TEXT.Heading
		wave.TextScaled = false
		self.factsLimit.Parent = nil
	end
	-- TIME rides on the facts line on a phone, and under a count of kills, so its own line goes.
	refs.time.Visible = not self.compact and not self.killsTotal
	rebase(self.timeSlot, MENU.COLUMN_X, 0, FACTS_TOP, TEXT.Heading + LAYOUT.ElementGap)
	refs.time.Size = UDim2.new(0.8, 0, 0, TEXT.Heading + 6)
	applyFactsText(self)
end

local function layoutPayout(self: Reveal)
	local refs = self.refs
	local payout, line = refs.payout, refs.payoutLine
	payout.AnchorPoint = Vector2.new(1, 0)
	line.AnchorPoint = Vector2.new(1, 0)
	if self.compact then
		payout.TextSize = TEXT.Heading
		payout.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 0, COMPACT.PayoutY)
		payout.Size = UDim2.new(0.5, 0, 0, TEXT.Heading + 6)
		line.TextSize = TEXT.Small
		line.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 0, COMPACT.BreakdownY)
		--[[ In the dock's column, which is the right-hand side of the screen
		     from the verdict's line down: its two lines are right-aligned and a
		     third of a phone wide at most, and a box reaching further left would
		     sit over the verdict's. ]]
		line.Size = UDim2.new(1 - MENU.COLUMN_X - REVEAL.CompactDockX, 0, 0, TEXT.Small * 2 + 4)
	else
		payout.TextSize = TEXT.Display
		payout.Position = UDim2.new(1 - MENU.COLUMN_X, 0, MONEY_TOP, 0)
		payout.Size = UDim2.new(0.5, 0, 0, TEXT.Display + 6)
		line.TextSize = TEXT.Small
		line.Position = UDim2.new(1 - MENU.COLUMN_X, 0, MONEY_TOP, TEXT.Display + 4)
		line.Size = UDim2.new(0.6, 0, 0, TEXT.Body * 2)
	end
end

local function layoutRows(self: Reveal)
	local refs = self.refs
	local compact = self.compact
	local nameWidth = if compact then REVEAL.CompactNameWidth else MENU.NAME_WIDTH
	local rowHeight = if compact then REVEAL.CompactRowHeight else MENU.RESULT_ROW_HEIGHT

	-- Which column each stat lands in on this screen; 0 for the one a phone drops.
	local columnAt: { [string]: number } = {}
	local count = 0
	for _, key in self.columnKeys do
		if compact and key == COMPACT_DROPS then
			columnAt[key] = 0
		else
			count += 1
			columnAt[key] = count
		end
	end
	local columnWidth = (1 - nameWidth - MENU.STATUS_WIDTH) / math.max(count, 1)
	local function placeColumn(label: TextLabel, key: string)
		local column = columnAt[key] or 0
		label.Visible = column > 0
		if column > 0 then
			label.Position = UDim2.fromScale(nameWidth + columnWidth * (column - 1), 0)
			label.Size = UDim2.new(columnWidth, 0, 1, 0)
		end
	end

	local header = refs.header
	header.Size = UDim2.new(ROW_WIDTH, 0, 0, if compact then COMPACT.HeaderHeight else rowHeight)
	header.Position = if compact
		then UDim2.new(MENU.COLUMN_X, 0, 0, COMPACT.HeaderY)
		else UDim2.new(MENU.COLUMN_X, 0, ROWS_TOP, -rowHeight)
	for key, label in self.headerLabels do
		if columnAt[key] ~= nil then
			placeColumn(label, key)
		else
			-- SURVIVORS, over the names.
			label.Size = UDim2.new(nameWidth, 0, 1, 0)
		end
	end

	for index, fx in self.rowFx do
		local row = fx.row
		if compact then
			rebase(fx.slot, MENU.COLUMN_X, 0, 0, COMPACT.RowsY + (index - 1) * rowHeight)
		else
			rebase(fx.slot, MENU.COLUMN_X, 0, ROWS_TOP, (index - 1) * rowHeight)
		end
		row.frame.Size = UDim2.new(ROW_WIDTH, 0, 0, rowHeight)
		--[[ A row with a badge gives its name the chip's width and a gap, and the
		     name truncates rather than running under the stamp. ]]
		local inset = if fx.title then fx.chipWidth + CHIP_GAP else 0
		--[[ And a row with a service tag starts its name after the tag and
		     ServiceTag.Gap, at the left of the name column, centred on the row.
		     On a phone the name column is narrow, so the callsign at the end of
		     the line is what truncates first. ]]
		local lead = 0
		local rank = row.rank
		if rank then
			rank.frame.AnchorPoint = Vector2.new(0, 0.5)
			rank.frame.Position = UDim2.fromScale(0, 0.5)
			if rank.frame.Visible then
				lead = rank.getWidth() + TAG.Gap
			end
		end
		row.name.Position = UDim2.fromOffset(lead, 0)
		row.name.Size = UDim2.new(nameWidth, -(inset + lead), 1, 0)
		for _, cell in row.cells do
			placeColumn(cell.label, cell.key)
			if cell.key == "kills" then
				cell.label.TextSize = if compact then TEXT.Body else TEXT.Large
				-- Clear of the number it will be, which is not the one it is counting through.
				local figure = tostring(math.max(fx.values[1] or 0, 0))
				local wide = TouchLayout.textWidth(figure, cell.label.TextSize, FONT.Numeric)
				fx.skull.frame.Position =
					UDim2.new(nameWidth + columnWidth, -math.ceil(wide) - SKULL_GAP, 0.5, 0)
			end
		end
		row.status.Position = UDim2.fromScale(1 - MENU.STATUS_WIDTH, 0)
		row.status.Size = UDim2.new(MENU.STATUS_WIDTH, 0, 1, 0)
		-- Centred on its own middle, so it slams and tilts about its middle.
		fx.chip.Position = UDim2.new(nameWidth, -fx.chipWidth / 2, 0.5, 0)
	end
end

local function sizeButtonLabel(
	label: TextLabel,
	limit: UITextSizeConstraint,
	compact: boolean,
	height: number
)
	local size = if compact then TEXT.Heading else TEXT.Display
	label.TextSize = size
	--[[ Scaled on a phone, down to TEXT.Large: RETURN TO LOBBY at Heading is
	     within a few pixels of a quarter of a 640-wide screen, and a label
	     that does not fit is a label that runs out of its button. ]]
	label.TextScaled = compact
	limit.Parent = if compact then label else nil
	label.Size = UDim2.new(1, 0, 0, size + 4)
	label.Position = UDim2.fromOffset(0, if compact then (height - size - 4) / 2 else LAYOUT.PanelPadding)
end

local function layoutButtons(self: Reveal)
	local refs = self.refs
	local compact = self.compact
	local height = if compact then REVEAL.CompactButtonHeight else BUTTON_HEIGHT
	local width = if compact then COMPACT.ButtonWidth else BUTTON_WIDTH

	refs.again.AnchorPoint = Vector2.new(0, 1)
	refs.continue.AnchorPoint = Vector2.new(0, 1)
	refs.again.Size = UDim2.new(width, 0, 0, height)
	refs.continue.Size = UDim2.new(width, 0, 0, height)
	if compact then
		--[[ Side by side along the bottom on a phone: stacked, the pair took
		     the room the scoreboard needs, and both are 56 tall — 42 real
		     pixels, the project's tap target. ]]
		rebase(self.againSlot, MENU.COLUMN_X, 0, 1, -COMPACT.Bottom)
		rebase(self.continueSlot, COMPACT.ReturnX, 0, 1, -COMPACT.Bottom)
	else
		-- Stacked, PLAY AGAIN on top, because it is the one people want.
		rebase(
			self.againSlot,
			MENU.COLUMN_X,
			0,
			1,
			-(LAYOUT.ScreenMargin * 2 + BUTTON_HEIGHT + LAYOUT.ElementGap)
		)
		rebase(self.continueSlot, MENU.COLUMN_X, 0, 1, -LAYOUT.ScreenMargin * 2)
	end
	sizeButtonLabel(refs.againLabel, self.againLimit, compact, height)
	sizeButtonLabel(refs.continueLabel, self.continueLimit, compact, height)

	local clock = refs.returnLabel
	if compact then
		-- Centred on the buttons, at the other end of the same line.
		clock.AnchorPoint = Vector2.new(1, 0.5)
		clock.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 1, -(COMPACT.Bottom + height / 2))
		clock.Size = UDim2.new(COMPACT.ClockWidth, 0, 0, TEXT.Small + 6)
	else
		clock.AnchorPoint = Vector2.new(1, 1)
		clock.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 1, -LAYOUT.ScreenMargin * 2)
		clock.Size = UDim2.new(0.4, 0, 0, TEXT.Body)
	end
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[
	Builds what the reveal needs onto the poster MainMenuController has just
	built, once, at init. Everything a reveal touches is made here: nothing is
	created while a poster plays. Lays the poster out for a desktop until the
	menu has measured the screen and calls layout() for real.
]]
function ResultsReveal.new(refs: Refs): Reveal
	local light = refs.light
	light.BackgroundColor3 = COLOR.AccentDim
	light.BackgroundTransparency = 1
	light.Position = UDim2.fromScale(0, 0)
	light.Size = UDim2.fromScale(1, REVEAL.LightHeight)
	local wash = Instance.new("UIGradient")
	-- Top to bottom: full at the tube, most of the way gone by half-way down.
	wash.Rotation = 90
	wash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.55, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	wash.Parent = light

	local outcomeScale = Instance.new("UIScale")
	outcomeScale.Parent = refs.outcome
	local payoutScale = Instance.new("UIScale")
	payoutScale.Parent = refs.payout

	local kills = Widgets.label(refs.layer, "Kills", FONT.Display, TEXT.Display, COLOR.TextPrimary)
	kills.RichText = true
	kills.ZIndex = 2
	kills.Visible = false

	local headerLabels: { [string]: TextLabel } = {}
	for _, child in refs.header:GetChildren() do
		if child:IsA("TextLabel") then
			headerLabels[child.Name] = child
		end
	end
	local columnKeys: { string } = {}
	local first = refs.rows[1]
	if first then
		for _, cell in first.cells do
			table.insert(columnKeys, cell.key)
		end
	end

	--[[ One chip per row, built now and reused by every poster. Measured once,
	     too: there are twelve words a chip can say, and asking TextService for
	     the width of the same word every round would be asking for nothing. ]]
	local widths: { [string]: number } = {}
	local titles = { MADE_IT, FELL_FIGHTING }
	for _, rule in RULES do
		table.insert(titles, rule.title)
	end
	for _, title in titles do
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(title, TEXT.Small, FONT.Heading, Vector2.new(1000, 100))
		end)
		local measured = if ok then bounds.X else #title * TEXT.Small * 0.6
		widths[title] = math.clamp(math.ceil(measured) + CHIP_PAD, REVEAL.BadgeWidthMin, REVEAL.BadgeWidthMax)
	end

	local rowFx: { RowFx } = {}
	for _, row in refs.rows do
		local chip = Widgets.frame(row.frame, "Badge", COLOR.Background, CHIP_FILL)
		chip.AnchorPoint = Vector2.new(0.5, 0.5)
		chip.Size = UDim2.fromOffset(REVEAL.BadgeWidthMin, REVEAL.BadgeHeight)
		chip.ZIndex = 2
		chip.Visible = false
		local stroke = Widgets.edge(chip, UITheme.Shape.Piece, COLOR.Accent)
		local label = Widgets.label(chip, "Label", FONT.Heading, TEXT.Small, COLOR.Accent)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.ZIndex = 2
		local chipScale = Instance.new("UIScale")
		chipScale.Parent = chip

		-- A name that would run under its badge stops short of it instead.
		row.name.TextTruncate = Enum.TextTruncate.AtEnd

		local counts: { UiMotion.CountUp } = {}
		for _, cell in row.cells do
			table.insert(counts, UiMotion.CountUp.new(cell.label, "%d"))
		end
		local skull = KillTally.skull(row.frame, SKULL, COLOR.AccentBright)
		skull.frame.AnchorPoint = Vector2.new(1, 0.5)
		skull.frame.Visible = false
		table.insert(rowFx, {
			row = row,
			skull = skull,
			best = false,
			slot = newSlot(row.frame),
			shake = UiMotion.Shake.new(),
			counts = counts,
			values = table.create(#row.cells, -1),
			chip = chip,
			chipLabel = label,
			chipStroke = stroke,
			chipScale = chipScale,
			filled = false,
			own = false,
			title = nil,
			chipWidth = 0,
			ruleAlpha = 1,
			landed = false,
			landedAt = 0,
			stamped = false,
			stampedAt = 0,
			nudge = 0,
		})
	end

	local self: Reveal = setmetatable({
		refs = refs,
		trove = Trove.new(),
		compact = false,
		width = 0,

		outcomeSlot = newSlot(refs.outcome),
		ruleSlot = newSlot(refs.rule),
		factsSlot = newSlot(refs.wave),
		timeSlot = newSlot(refs.time),
		killsLabel = kills,
		killsSlot = newSlot(kills),
		killsCount = UiMotion.CountUp.new(kills, killsText),
		killsTotal = nil,
		killsRun = false,
		againSlot = newSlot(refs.again),
		continueSlot = newSlot(refs.continue),
		outcomeScale = outcomeScale,
		punch = UiMotion.Punch.new(payoutScale),
		count = UiMotion.CountUp.new(refs.payout, payoutText, { tick = CUE.CountTick }),
		jolt = UiMotion.Shake.new(),
		layerScale = refs.layer:FindFirstChildOfClass("UIScale"),
		joltShown = 0,
		verdictLimit = textLimit(TEXT.Small, TEXT.Body),
		factsLimit = textLimit(TEXT.Small, TEXT.Small),
		againLimit = textLimit(TEXT.Large, TEXT.Heading),
		continueLimit = textLimit(TEXT.Large, TEXT.Heading),
		headerLabels = headerLabels,
		columnKeys = columnKeys,
		rowFx = rowFx,
		widths = widths,

		textShown = {},
		fillShown = {},
		strokeShown = {},
		scaleShown = {},
		turnShown = {},
		widthShown = {},
		tintShown = {},
		visibleShown = {},

		live = false,
		mode = "full",
		flags = NO_FLAGS,
		shift = 0,
		t = 0,
		skipped = false,
		finished = false,
		idle = true,
		endAt = 0,
		buttonsAt = 0,
		buttonsShown = false,
		pressableAt = 0,
		-- A TextButton is made Active, and nothing has written either since.
		pressable = true,
		focusPending = false,
		padType = Enum.UserInputType.Gamepad1,
		impactFired = false,
		lightHeard = 0,
		badgeCount = 0,
		badgesDone = 0,
		waveText = nil,
		timeText = nil,
		verdictLength = 0,
		breakdownLength = 0,

		payTotal = nil,
		payPhase = "none",
		payStartAt = 0,
		payDuration = 0,
		payLandAt = 0,
		payShownAt = 0,
	}, ResultsReveal) :: any

	--[[ The skip. One connection for the life of the menu, which costs one
	     test per input while no reveal is playing. Keys are ignored while
	     chat has them; a click, a tap or a pad button is never typing. Nothing
	     in the first SKIP_GRACE: that press is the round's, not the poster's. ]]
	self.trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if not self.live or self.buttonsShown or self.t < SKIP_GRACE then
			return
		end
		local key = input.KeyCode
		if PAD_SKIPS[key] then
			self.padType = input.UserInputType
		elseif KEY_SKIPS[key] then
			if processed then
				return
			end
		elseif not POINTER_SKIPS[input.UserInputType] then
			return
		end
		ResultsReveal.skip(self)
	end)

	ResultsReveal.layout(self, UITheme.Scale.ReferenceHeight, 0)
	return self
end

--[[ The poster's geometry for a screen `referenceHeight` reference pixels
     tall and `referenceWidth` wide — MainMenuController's layoutColumns calls
     this every time it lays out the menu. Safe mid-reveal: anything moving
     keeps moving, from its new resting place. ]]
function ResultsReveal.layout(self: Reveal, referenceHeight: number, referenceWidth: number)
	self.compact = referenceHeight < COMPACT_BELOW
	self.width = referenceWidth
	layoutTitle(self)
	layoutFacts(self)
	layoutPayout(self)
	layoutRows(self)
	layoutButtons(self)
	if self.live then
		self.idle = false
		apply(self)
	end
end

--[[
	Reveals the poster MainMenuController has just written: every text is
	already on its label, the rows are filled, and the payout — if it came
	first — has been handed to payout(). Starts from nothing, whatever the last
	poster was doing, so a half-played reveal can never show through.

	`payload` is the RoundEnded payload, for the scores the badges are decided
	on. `flags` is what the poster is: a victory (EXTRACTED included), a wipe,
	whether it is a Versus match's, and the scoreboard between its two halves.
]]
function ResultsReveal.play(self: Reveal, payload: any, flags: Flags)
	local refs = self.refs
	local mode = if UiMotion.isReduced() then "reduced" elseif flags.halfTime then "half" else "full"
	self.live = true
	self.mode = mode
	self.flags = flags
	self.shift = if mode == "full" and flags.victory then REVEAL.StrikeShift else 0
	self.t = 0
	self.skipped = false
	self.finished = false
	self.idle = false
	self.buttonsShown = false
	self.focusPending = false
	self.padType = Enum.UserInputType.Gamepad1
	-- Half time lands nothing: no slam, no Slam.
	self.impactFired = flags.halfTime
	self.lightHeard = 0

	-- Everything is written afresh on the first frame, whatever was left before.
	table.clear(self.textShown)
	table.clear(self.fillShown)
	table.clear(self.strokeShown)
	table.clear(self.scaleShown)
	table.clear(self.turnShown)
	table.clear(self.widthShown)
	table.clear(self.tintShown)
	table.clear(self.visibleShown)
	self.jolt:settle()
	self.joltShown = 0
	refs.layer.Position = UDim2.fromOffset(0, 0)
	self.punch:settle()
	-- The word is new, and on a phone how big it can be depends on which it is.
	refs.outcome.TextSize = outcomeSize(self)

	--[[ White for the searchlight that found you, the orange tube for anything
	     else — half time included, whatever else the payload says. ]]
	refs.light.BackgroundColor3 = if flags.extracted and not flags.halfTime
		then COLOR.TextPrimary
		else COLOR.AccentDim

	self.waveText = refs.wave.Text
	self.timeText = refs.time.Text
	local verdictText = refs.verdict.Text
	self.verdictLength = utf8.len(verdictText) or #verdictText

	local scores = if typeof(payload) == "table" then payload.scores else nil
	-- This player's own row, and the most anybody killed. One name on the board is nobody to beat.
	local mine = if typeof(scores) == "table" then scores[player.Name] else nil
	local killed = if typeof(mine) == "table" then tonumber(mine.kills) else nil
	self.killsRun = false
	self.killsTotal = if killed and (killed > 0 or ResultsReveal.fate(mine) ~= nil) then killed else nil
	if self.killsTotal then
		self.killsLabel.Text = killsText(if mode == "full" then 0 else self.killsTotal)
	end
	applyFactsText(self)
	layoutFacts(self)
	local most, names = 0, 0
	if typeof(scores) == "table" then
		for _, record in scores do
			names += 1
			most = math.max(most, if typeof(record) == "table" then statOf(record, "kills") else 0)
		end
	end
	local waveReached = if typeof(payload) == "table" then tonumber(payload.waveReached) or 0 else 0
	local badges = NO_BADGES
	if not flags.halfTime then
		--[[ Guarded: a scores table this cannot read costs the poster its badges,
		     never the poster. ]]
		local ok, decided = pcall(ResultsReveal.badgesFor, scores, waveReached, flags.versus)
		if ok then
			badges = decided
		end
	end
	local filled, badgeCount = 0, 0
	for _, fx in self.rowFx do
		local row = fx.row
		local who = row.who
		fx.filled = row.frame.Visible
		fx.own = fx.filled and who ~= nil and who == player.Name
		fx.title = if fx.filled and who ~= nil then badges[who] else nil
		fx.landed = false
		fx.landedAt = 0
		fx.stamped = false
		fx.stampedAt = 0
		fx.nudge = 0
		fx.shake:settle()
		-- fillRows has just set it: brighter for your own row.
		fx.ruleAlpha = row.rule.BackgroundTransparency
		for column, cell in row.cells do
			--[[ Only a number counts; a dash is MainMenuStats admitting it does
			     not know, and it arrives as a dash. ]]
			local value = if fx.filled then tonumber(cell.label.Text) else nil
			fx.values[column] = if value then value else -1
			if value and mode == "full" then
				-- Where it counts up from, once the row has landed.
				cell.label.Text = "0"
			end
		end
		if fx.filled then
			filled += 1
		end
		-- Two with as many are both the best. The number is the KILLS column's, which is the first.
		fx.best = fx.filled and names > 1 and most > 0 and fx.values[1] == most
		fx.skull.frame.Visible = false
		fx.skull.fade(0)
		if fx.best then
			row.cells[1].label.TextColor3 = COLOR.AccentBright
		end
		local title = fx.title
		if title then
			badgeCount += 1
			fx.chipWidth = self.widths[title] or REVEAL.BadgeWidthMin
			local tone = if fx.own then COLOR.AccentBright else COLOR.Accent
			fx.chipLabel.Text = title
			fx.chipLabel.TextColor3 = tone
			fx.chipStroke.Color = tone
			fx.chip.Size = UDim2.fromOffset(fx.chipWidth, REVEAL.BadgeHeight)
		else
			fx.chipWidth = 0
		end
	end
	self.badgeCount = badgeCount
	-- The names give way to this poster's chips.
	layoutRows(self)

	if mode == "reduced" then
		self.buttonsAt = REVEAL.ReducedAt + REVEAL.ReducedTime
		self.badgesDone = self.buttonsAt
	elseif mode == "half" then
		self.buttonsAt = REVEAL.ButtonsAt
		self.badgesDone = HALF_TIME_FADE
	else
		self.buttonsAt = self.shift + REVEAL.ButtonsAt
		self.badgesDone = self.shift
			+ UiMotion.stagger(math.max(badgeCount, 1), REVEAL.BadgeGap, REVEAL.BadgesAt)
			+ REVEAL.BadgeTime
	end
	-- Pressable as they rise, unless a skip puts them up first: see skip().
	self.pressableAt = self.buttonsAt

	-- When everything on this poster has stopped moving, give or take the money.
	local last = math.max(self.buttonsAt + REVEAL.ButtonTime, self.badgesDone + REVEAL.BadgeFlash)
	if mode == "full" then
		last = math.max(
			last,
			self.shift
				+ UiMotion.stagger(math.max(filled, 1), REVEAL.RowStagger, REVEAL.RowsAt)
				+ REVEAL.RowTime
				+ REVEAL.CellCount,
			self.shift + REVEAL.VerdictAt + self.verdictLength / REVEAL.VerdictRate,
			self.shift + REVEAL.RuleAt + REVEAL.RuleTime + RULE_DROP_TIME,
			self.shift + REVEAL.SlamTime + REVEAL.SlamJoltTime,
			self.shift + UiMotion.strikeLength(FEEL.StrikeSafe)
		)
	end
	if mode == "full" and self.killsTotal then
		last = math.max(last, self.shift + REVEAL.LinesAt + REVEAL.LineTime + countDuration(self.killsTotal))
	end
	if flags.wipe and not flags.halfTime then
		last = math.max(last, REVEAL.LightDieAt + UiMotion.strikeLength(FEEL.StrikeSafe) + FEEL.ReducedFade)
	elseif flags.extracted then
		last = math.max(last, REVEAL.LightExtractedTime)
	else
		last = math.max(last, UiMotion.strikeLength(FEEL.StrikeFast) + FEEL.ReducedFade)
	end
	self.endAt = last + IDLE_MARGIN

	if self.payTotal ~= nil then
		self.payPhase = if mode == "full" then "waiting" else "landed"
		self.payShownAt = 0
	else
		self.payPhase = "none"
	end

	apply(self)
end

--[[
	The money, from applyPayout, after it has written both lines — before the
	poster plays, while it plays, or after: RoundPayout keeps no appointment.
	Before its beat the line stays dark and the count starts on the beat; late,
	the count starts now; mid-count, the roll is re-aimed from where it is. A
	skipped or calm poster shows the final figure. Nil clears it.
]]
function ResultsReveal.payout(self: Reveal, payload: any)
	if typeof(payload) ~= "table" then
		self.payTotal = nil
		self.payPhase = "none"
		if self.live then
			applyPayout(self)
		end
		return
	end
	local total = math.max(tonumber(payload.total) or 0, 0)
	self.payTotal = total
	if not self.live then
		-- Held for the poster about to play: showResults draws the money first.
		return
	end
	self.idle = false
	local phase = self.payPhase
	if self.mode ~= "full" or self.finished then
		if phase ~= "landed" then
			self.payShownAt = self.t
		end
		self.payPhase = "landed"
	elseif phase == "counting" then
		local left = math.max(self.payDuration - (self.t - self.payStartAt), COUNT_RETARGET)
		self.payStartAt = self.t
		self.payDuration = left
		-- From the figure on screen: run() writes it at once, over the total just drawn.
		self.count:run(self.count:value(), total, left)
	elseif phase ~= "landed" then
		self.payPhase = "waiting"
	end
	applyPayout(self)
end

--[[ One frame. From MainMenuController's RenderStepped, beside the confetti,
     while the results poster is up. ]]
function ResultsReveal.update(self: Reveal, dt: number)
	if not self.live then
		return
	end
	-- Reduce Motion switched on mid-reveal: the poster finishes rather than move on.
	if self.mode == "full" and not self.finished and UiMotion.isReduced() then
		finish(self)
	end
	--[[ The clock runs for as long as the poster is up, settled or not, so money
	     that lands late is timed on the same clock as everything before it. ]]
	self.t += dt
	if self.idle then
		return
	end

	local offset = self.jolt:step(dt)
	if offset ~= self.joltShown then
		self.joltShown = offset
		--[[ The layer sits on the unscaled root, so its Position is in real
		     pixels: the jolt is reference pixels times the layer's own scale. ]]
		local layerScale = self.layerScale
		local factor = if layerScale then layerScale.Scale else 1
		self.refs.layer.Position = UDim2.fromOffset(0, offset * factor)
	end
	self.punch:step(dt)
	if self.killsRun and self.mode == "full" and not self.finished then
		self.killsCount:step(dt)
	end
	if self.payPhase == "counting" and not self.count:step(dt) then
		landPayout(self)
	end
	for _, fx in self.rowFx do
		if fx.filled then
			fx.nudge = fx.shake:step(dt)
			--[[ Only the counts THIS poster started: a cell is run when its row
			     lands, and only if it holds a number. A counter some earlier
			     poster left mid-roll is never stepped again until it is run
			     afresh, or it would write that poster's numbers — over a dash,
			     even — onto this one. ]]
			if fx.landed and self.mode == "full" then
				for column, count in fx.counts do
					if fx.values[column] >= 0 then
						count:step(dt)
					end
				end
			end
		end
	end

	apply(self)
	deliverFocus(self)

	if self.t >= self.endAt and not self.focusPending and payoutSettled(self) then
		self.idle = true
	end
end

--[[ Jumps the reveal to its last frame. The skip input calls this; anything
     else may too. Nothing once the buttons are up — by then the poster is the
     poster, and a press is for a button. The buttons it puts up take presses
     SKIP_HOLD later, on the clock finish() moves to FINAL. ]]
function ResultsReveal.skip(self: Reveal)
	if not self.live or self.buttonsShown then
		return
	end
	self.skipped = true
	self.pressableAt = math.max(self.t, FINAL) + SKIP_HOLD
	finish(self)
end

--[[ Stops whatever the poster was doing and forgets it, money included. Beside
     every confetti:clear() in MainMenuController: every way off the poster,
     and the start of every new one. ]]
function ResultsReveal.clear(self: Reveal)
	self.live = false
	self.idle = true
	self.skipped = false
	self.finished = false
	self.buttonsShown = false
	self.focusPending = false
	self.payTotal = nil
	self.payPhase = "none"
	self.jolt:settle()
	self.punch:settle()
	if self.joltShown ~= 0 then
		self.joltShown = 0
		self.refs.layer.Position = UDim2.fromOffset(0, 0)
	end
	for _, fx in self.rowFx do
		fx.shake:settle()
		fx.nudge = 0
		fx.chip.Visible = false
	end
	self.refs.light.BackgroundTransparency = 1
	table.clear(self.fillShown)
	table.clear(self.visibleShown)
	-- A poster left inside a skip's hold does not leave its buttons dead.
	setPressable(self, true)
end

--[[ True from play() until the buttons are up and the reveal has handed the
     pad's focus over (onButtons): while it is, the poster is still arriving, or
     its buttons are not yet taking presses, and the menu leaves the pad's focus
     alone. Selecting PLAY AGAIN inside a skip's hold, or under the A that
     skipped, is the reveal's to do. ]]
function ResultsReveal.isRevealing(self: Reveal): boolean
	return self.live and (not self.buttonsShown or self.focusPending)
end

-- Whether the poster up now was skipped by the player.
function ResultsReveal.wasSkipped(self: Reveal): boolean
	return self.live and self.skipped
end

-- Whether the poster is in its phone layout, which is where the award card docks.
function ResultsReveal.isCompact(self: Reveal): boolean
	return self.compact
end

--[[
	Seconds from now until the award card may land, or nil with no poster up.

	The card waits for the debrief to be done with the screen: AwardAfterBadges
	after the last badge has landed, and AwardAfterPayout after the money has.
	Money that has not arrived is assumed to be arriving now, at the earliest —
	until the buttons are up, after which it is not waited for at all, so a
	payout that never comes cannot hold the card back. 0 once the beat has
	passed, and straight away on a skipped poster. Cheap enough to ask every
	frame, and meant to be: the answer moves when the money lands.
]]
function ResultsReveal.awardDelay(self: Reveal): number?
	if not self.live then
		return nil
	end
	if self.finished then
		return 0
	end
	local t = self.t
	local due = self.badgesDone + REVEAL.AwardAfterBadges
	local phase = self.payPhase
	if self.mode ~= "full" then
		-- No roll on a calm poster: the money has landed once its fade has.
		local fade = if self.mode == "reduced" then REVEAL.ReducedTime else HALF_TIME_FADE
		local from = if self.mode == "reduced" then REVEAL.ReducedAt else 0
		if phase == "landed" then
			due = math.max(due, math.max(from, self.payShownAt) + fade + REVEAL.AwardAfterPayout)
		elseif t < self.buttonsAt then
			due = math.max(due, math.max(from, t) + fade + REVEAL.AwardAfterPayout)
		end
	else
		local earliest = math.max(t, self.shift + REVEAL.PayoutAt)
		if phase == "landed" then
			due = math.max(due, self.payLandAt + REVEAL.AwardAfterPayout)
		elseif phase == "counting" then
			due = math.max(due, self.payStartAt + self.payDuration + REVEAL.AwardAfterPayout)
		elseif phase == "waiting" then
			due = math.max(due, earliest + countDuration(self.payTotal or 0) + REVEAL.AwardAfterPayout)
		elseif t < self.buttonsAt then
			due = math.max(due, earliest + REVEAL.CountMin + REVEAL.AwardAfterPayout)
		end
	end
	return math.max(due - t, 0)
end

--[[
	How the round left a player, off their row: the word printed beside the
	name, and what the board and the badges sort them by.

	The state says it before `alive` does. A team is nearly always lost with its
	last players on the floor, and they were down: not standing, and not dead
	either. Nil for a row with no survivor in the round behind it: somebody whose
	connection dropped, who is back and watching until they are let in again, or
	the infected side of a Versus match.
]]
function ResultsReveal.fate(record: any): string?
	local fields: { [string]: any } = if typeof(record) == "table" then record else NO_RECORD
	if fields.state == Enums.SurvivorState.Spectating then
		return nil
	end
	if
		fields.state == Enums.SurvivorState.Incapacitated
		or fields.state == Enums.SurvivorState.LedgeHanging
	then
		return "DOWN"
	end
	return if fields.alive == true then "STANDING" else "DIED"
end

--[[
	The badge each player on a scoreboard gets: name -> title.

	Pure, and deterministic across clients, which is the point of it: it reads
	only the RoundEnded scores — never what this client counted for itself —
	and walks the players in the scoreboard's order (standing first, then
	kills, then name, as fillRows sorts them), so every machine in the server
	stamps the same word on the same name. `waveReached` is the payload's, and
	`versus` the mode the server says the round was.
]]
function ResultsReveal.badgesFor(scores: any, waveReached: number, versus: boolean?): { [string]: string }
	local badges: { [string]: string } = {}
	if typeof(scores) ~= "table" then
		return badges
	end
	local order: { Entry } = {}
	for name, record in scores do
		if typeof(name) == "string" then
			local fields: { [string]: any } = if typeof(record) == "table" then record else NO_RECORD
			--[[ A NaN would make the sort's comparison inconsistent, and
			     table.sort throws on that — from inside RoundEnded's handler,
			     which would take the whole poster with it. ]]
			local kills = tonumber(fields.kills)
			local fate = ResultsReveal.fate(fields)
			if versus and fate == nil then
				-- One of the infected: nobody for the survivors to be measured against.
				continue
			end
			table.insert(order, {
				name = name,
				alive = fate == "STANDING",
				fell = fate == "DOWN" or fate == "DIED",
				kills = if kills == nil or kills ~= kills then -1 else kills,
				record = withFigures(fields),
			})
		end
	end
	table.sort(order, function(a: Entry, b: Entry): boolean
		if a.alive ~= b.alive then
			return a.alive
		end
		if a.kills ~= b.kills then
			return a.kills > b.kills
		end
		return a.name < b.name
	end)

	for _, rule in RULES do
		if #order < (rule.crowd or 1) or (versus and rule.wholeRound) then
			continue
		end
		local highest = if rule.most then highestOf(order, rule.stat) else nil
		local best: Entry? = nil
		local bestValue = -math.huge
		for _, entry in order do
			if badges[entry.name] == nil and qualifies(rule, entry, waveReached, highest) then
				-- NEVER DOWN has no "most": the first who qualifies wears it.
				local value = if rule.fromWave then 0 else statOf(entry.record, rule.stat)
				if best == nil or value > bestValue then
					best = entry
					bestValue = value
				end
			end
		end
		if best then
			badges[best.name] = rule.title
		end
	end
	for _, entry in order do
		if badges[entry.name] == nil then
			badges[entry.name] = if entry.alive then MADE_IT elseif entry.fell then FELL_FIGHTING else nil
		end
	end
	return badges
end

function ResultsReveal.destroy(self: Reveal)
	self.live = false
	self.trove:destroy()
end

return ResultsReveal
