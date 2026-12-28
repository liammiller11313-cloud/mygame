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
	is drawn, the rule drops and tilts like a sign that lost a nail (on a phone it
	only drops, a little: tilted, it lay across the line under it). No confetti,
	and no jolt: nothing about that poster is a celebration.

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

	Under them is YOUR BEST, or NEW BEST with a stamp (UI/BestLine says which, and when there is
	none). A phone has no line to spare there: YOUR BEST is left out, and NEW BEST stands in
	REACHED's own line, where the wave's name was.

	In the table KILLS is the largest figure of a row, and the most of them has the
	skull and the orange.

	── A TEAM'S CAMPAIGN ───────────────────────────────────────────────────────
	A Campaign that ends with two or more on the board has no table. It gets
	UI/TeamPoster: the team's numbers, a card with a face for everybody, and NOBODY
	LEFT BEHIND. This file still runs it, on the same clock, with the same light,
	outcome, money, buttons and skip, which `layoutTeam` puts where TeamPoster's plan
	says. The buttons and the money are at the foot there, the lines under the outcome
	are gone (the team's numbers say them), and the second button is called MAIN MENU,
	which is where a Campaign always ends. Its clock is longer as well
	(GameModeConfig.Matchmaking.CampaignResultsDuration).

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

	A title is never untrue beside the numbers it is stamped next to. It is only
	ever worn by whoever did the most of what it is for, and if they already have
	a badge then nobody wears it: it does not go to the next one down, who would
	be stamped with it beside a smaller number. Each has a line that says why
	(`why` in RULES), which a team's cards print under it and the table has no
	room for.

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
	and so does a computer's window that low: smaller type, the outcome beside
	Roblox's own buttons (or below them, where there is no room beside) and never
	under them, REACHED and TIME on one line, the money top right, DAMAGE TAKEN
	dropped, eight rows that end clear of the buttons (by 396 on the smallest phone)
	and the two buttons side by side along the bottom. The verdict and the facts line stop short of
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
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BestLine = require(script.Parent.BestLine)
local KillTally = require(script.Parent.KillTally)
local LobbyClock = require(script.Parent.LobbyClock)
local SafeArea = require(script.Parent.SafeArea)
local TeamLine = require(script.Parent.TeamLine)
local TeamPoster = require(script.Parent.TeamPoster)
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
--[[ After a Classic round that was won it gets light outside (AtmosphereService), and this poster is as good as
     black. So it opens a little, from the top, where the sky is: how clear it gets at its top, under the
     headline, at the table and at its foot, and in which seconds. Little enough for the smallest gray line on it
     to be read against a sunrise. ]]
local DAWN = table.freeze({ Top = 0.42, Headline = 0.2, Table = 0.1, Foot = 0.06, From = 0.8, Time = 5.5 })
-- The team's line under the last name (UI/TeamLine), and what it needs to itself between the names and PLAY AGAIN.
local TEAM_LINE = TEXT.Large + 6
local TEAM_LINE_ROOM = 20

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
	     (UI/LobbyClock), which hangs over the middle of the same line, and between
	     Roblox's own buttons, at the left end of it, and the first. ]]
	ClockGap = 8,
	ButtonsGap = 14,
	--[[ Between the two there can be no room for a headline. Under this size it goes below them
	     instead, and everything under it moves down by Lower, where the screen has that much
	     to spare over the smallest one (LeastHeight). ]]
	OutcomeLeast = 40,
	Lower = 38,
	-- And the word itself this much more, to clear Roblox's buttons whole.
	LowerWord = 9,
	LeastHeight = 480,
	-- How far a wipe's rule falls: what there is between it and the line under it.
	RuleDrop = 3,
	DockGap = 12,
	ReturnX = 0.37,
	ButtonWidth = 0.26,
	ClockWidth = 0.28,
})

--[[
	A tall screen that is not wide: a phone held upright (460 reference pixels across), half a tablet's window (647).
	The poster is the large one there, with its words cut down to the width: HELD THE LINE ran off the glass, the
	money lay on the kills and every badge on a name. So it starts higher, the facts follow the rule instead of
	hanging from a fraction of the screen, and the money has a line of its own under them.
]]
local NARROW = table.freeze({
	Below = 860,
	TitleTop = 104,
	TitleSize = 70,
	TitleRoom = 0.8,
	-- From the rule to the kills, and from the facts to the money.
	KillsGap = 10,
	MoneyGap = 4,
	-- What the money and the two lines under it need over the names.
	BreakdownRoom = 30,
	NameWidth = 0.46,
	-- Under this there is room for two of the numbers beside a name, and for no badge.
	SlimBelow = 560,
	SlimNameWidth = 0.52,
	ButtonWidth = 0.56,
	-- The middle of the award card, over the buttons.
	AwardUp = 74,
})
local SLIM_DROPS = "headshots"

--[[ The column that goes on a phone. Four numbers do not fit beside a name at
     that width, and of the four this is the one nobody reads first. ]]
local COMPACT_DROPS = "damageTaken"

--[[ REACHED and TIME share one line on a phone. Spaced like the gaps inside
     each of them, so the join reads as a pause rather than as a third fact. ]]
local FACTS_JOIN = "   ·   "

-- Between that line and YOUR BEST under it.
local BEST_GAP = 4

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
-- A Campaign that was won while this player was dead: the team took them along.
local CARRIED_OUT = "CARRIED OUT"

type Rule = {
	title: string,
	--[[ The stat it is decided on. Only the highest on the whole board may wear it,
	     badge already or not, and a tie goes to the earlier row. ]]
	stat: string,
	-- The least that stat may be to qualify at all.
	least: number,
	-- What it was for, off the wearer's own row: the line under the title on a team's card.
	why: (record: { [string]: any }) -> string,
	-- The fewest players on the board for the title to say anything.
	crowd: number?,
	-- SHARPSHOOTER: the fewest shots a share of hits is worth reading off.
	shots: number?,
	-- HEADHUNTER: the headshots must also be at least this share of the player's own kills.
	share: number?,
	-- Only for somebody on their feet at the end, who was not dead when it was won.
	standing: boolean?,
	--[[ IRON SKIN: standing at the end, never knocked down, never dead, and the team got at
	     least this far. The one title with no most to it: the first who qualifies has it. ]]
	fromWave: number?,
}

-- A stat off a score record, as a number; anything missing or malformed is 0.
local function statOf(record: { [string]: any }, key: string): number
	local value = tonumber(record[key])
	return if value and value == value then value else 0
end

-- "1 BOSS", "2 BOSSES".
local function plural(value: number, one: string, many: string): string
	return string.format("%d %s", value, if value == 1 then one else many)
end

--[[
	The badges, in the order they are handed out. Each goes to the player with the
	most of what it is for, if they do not have a badge yet, so nobody gets two and
	the first rule a player wins is the one they wear. What was done for the others
	comes first: it is what a team remembers, and the KILLS column speaks for itself.
	Anybody left at the end MADE IT if they were standing and FELL FIGHTING if they
	were down or dead (see fate), and CARRIED OUT if a Campaign was won while they
	were dead: the only words that may appear twice on one board. Somebody with no
	fate, who was watching as it ended, gets none of them.

	`medic` and `accuracy` are worked out in withFigures, off the row's own counters.
	BODYGUARD, FIELD MEDIC and LIFESAVER go by what the server counted
	(StatsService: covers, revives and healed, frees). In a mode that does not count
	covers and frees nobody can win those two.

	BOSS KILLER counts every boss StatsService counts, the Witch among them, which is
	why it is not called TANK. The thresholds are what keep a quiet round from
	handing BIGGEST THREAT to somebody with six, and one lucky shot from being a
	SHARPSHOOTER.
]]
local RULES: { Rule } = {
	{
		title = "BODYGUARD",
		stat = "covers",
		least = 8,
		why = function(record)
			return string.format("COVERED FRIENDS %d TIMES", statOf(record, "covers"))
		end,
	},
	{
		title = "FIELD MEDIC",
		stat = "medic",
		least = 60,
		why = function(record)
			local healed, revives = statOf(record, "healed"), statOf(record, "revives")
			if healed < 1 then
				return string.format("GOT FRIENDS UP %d TIMES", revives)
			elseif revives < 1 then
				return string.format("HEALED %d", healed)
			end
			return string.format("HEALED %d · HELPED %d UP", healed, revives)
		end,
	},
	{
		title = "LIFESAVER",
		stat = "frees",
		least = 2,
		why = function(record)
			return string.format("SET FRIENDS FREE %d TIMES", statOf(record, "frees"))
		end,
	},
	{
		title = "BOSS KILLER",
		stat = "bossKills",
		least = 1,
		why = function(record)
			return "TOOK DOWN " .. plural(statOf(record, "bossKills"), "BOSS", "BOSSES")
		end,
	},
	{
		title = "BIGGEST THREAT",
		stat = "kills",
		least = 25,
		why = function(record)
			return string.format("%d ZOMBIES", statOf(record, "kills"))
		end,
	},
	{
		title = "SHARPSHOOTER",
		stat = "accuracy",
		least = 1,
		crowd = 2,
		shots = 50,
		why = function(record)
			return string.format("%d%% OF SHOTS HIT", math.floor(statOf(record, "accuracy") + 0.5))
		end,
	},
	{
		title = "HEADHUNTER",
		stat = "headshots",
		least = 10,
		share = 0.4,
		why = function(record)
			return string.format("%d HEADSHOTS", statOf(record, "headshots"))
		end,
	},
	{
		title = "LIGHT KEEPER",
		stat = "lights",
		least = 2,
		why = function(record)
			return string.format("LIT %d LIGHTS", statOf(record, "lights"))
		end,
	},
	{
		title = "IRON SKIN",
		stat = "downs",
		least = 0,
		fromWave = 3,
		why = function()
			return "NEVER WENT DOWN"
		end,
	},
	{
		title = "STILL STANDING",
		stat = "downs",
		least = 2,
		standing = true,
		why = function(record)
			return string.format("GOT BACK UP %d TIMES", statOf(record, "downs"))
		end,
	},
}

local NO_RECORD: { [string]: any } = table.freeze({})
local NO_BADGES: { [string]: string } = table.freeze({})

type Entry = {
	name: string,
	alive: boolean,
	fell: boolean,
	-- Dead as a Campaign's finale was survived, whatever the film made of them after it.
	carried: boolean,
	kills: number,
	record: { [string]: any },
}

--[[ A player's row with the two figures worked out of it that the rules also
     read. A copy, because the payload is the whole poster's.

     The share of shots that hit is taken from the two counts and not from the
     whole percent the server sends, which would call two players a fraction
     apart equals and hand SHARPSHOOTER to either. FIELD MEDIC's is what the two
     are worth to a team: getting somebody up is as good as 80 health. ]]
local function withFigures(fields: { [string]: any }): { [string]: any }
	local record = table.clone(fields)
	record.medic = statOf(fields, "revives") * 40 + statOf(fields, "healed") / 2
	local shots = statOf(fields, "shots")
	record.accuracy = if shots > 0 then statOf(fields, "hits") / shots * 100 else 0
	return record
end

--[[ The highest anybody on the board has of a stat, whatever they are already
     wearing and whether or not they qualify. So a player who hit with all nine
     of the shots they fired is no SHARPSHOOTER, on nine shots, and nor is
     anybody else beside them. ]]
local function highestOf(order: { Entry }, stat: string): number
	local highest = 0
	for _, entry in order do
		highest = math.max(highest, statOf(entry.record, stat))
	end
	return highest
end

-- `highest` is the board's: only the most of it may wear a title.
local function qualifies(rule: Rule, entry: Entry, waveReached: number, highest: number): boolean
	local record = entry.record
	local fromWave = rule.fromWave
	if fromWave then
		--[[ Knockdowns counted as they happened, and deaths. Not `incaps`, the count
		     toward black and white: a medkit puts that back to none, and so does
		     coming back from the dead, so a player picked up twice and patched up
		     was said never to have been down. A count the payload did not carry is not zero,
		     it is unknown, and this is a claim: it is never made on half the
		     evidence. ]]
		return entry.alive
			and tonumber(record.downs) == 0
			and tonumber(record.deaths) == 0
			and waveReached >= fromWave
	end
	local value = statOf(record, rule.stat)
	if value < rule.least or value < highest then
		return false
	end
	if rule.standing and (not entry.alive or entry.carried) then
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
	-- YOUR BEST, or NEW BEST, where there is one (UI/BestLine).
	best: BestLine.Best?,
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
	-- Tall and not wide (NARROW), and how far down the facts start then.
	narrow: boolean,
	factsTop: number,
	-- How wide and tall the screen is, in reference pixels.
	width: number,
	height: number,
	-- How far down a phone's poster starts, under the buttons and the countdown (fitOutcome).
	lower: number,
	--[[ A team's Campaign (UI/TeamPoster), whether this poster is one, and where its
	     pieces stand; `continueWord` is what the second button says on every other. ]]
	team: TeamPoster.View,
	teamOn: boolean,
	plan: TeamPoster.Plan?,
	continueWord: string,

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
	-- Whether it gets light behind this one, how far it has opened for that, and what opens it.
	dawn: boolean,
	dawnShown: number,
	dawnGround: UIGradient,
	teamLine: TextLabel,
	-- What it says this time, nil for a poster without it.
	teamWords: string?,
	-- YOUR BEST under it, and whether NEW BEST has had its stamp.
	bestLabel: TextLabel,
	bestSlot: Slot,
	bestHeard: boolean,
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
	waveRich: boolean, -- it has colors in it (setReached)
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

--[[ How far the poster has opened for the morning, in fiftieths, so that it is written a few times a second and
     not at all once it is there. The gradient is on the ground alone and touches no word. ]]
local function applyDawn(self: Reveal)
	local share = 0
	if self.dawn then
		share = math.floor(ease.outQuad(alpha(self.t - DAWN.From, DAWN.Time)) * 50 + 0.5) / 50
	end
	if share == self.dawnShown then
		return
	end
	self.dawnShown = share
	self.dawnGround.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, DAWN.Top * share),
		NumberSequenceKeypoint.new(0.25, DAWN.Headline * share),
		NumberSequenceKeypoint.new(0.5, DAWN.Table * share),
		NumberSequenceKeypoint.new(1, DAWN.Foot * share),
	})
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
	local plan = self.plan
	setFill(self, rule, 1 - shown)
	if plan then
		-- Right across, over the team's numbers: a rule that long has nowhere to fall to.
		setWidth(self, rule, plan.width * drawn, true)
		place(self.ruleSlot, 0, 0)
		setTurn(self, rule, 0)
		return
	end
	setWidth(self, rule, MENU.TITLE_RULE_WIDTH * drawn, true)
	place(self.ruleSlot, 0, (if self.compact then COMPACT.RuleDrop else REVEAL.RuleDrop) * drop)
	setTurn(self, rule, if self.compact then 0 else REVEAL.RuleTilt * drop)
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
	local best = self.flags.best
	if best then
		ink, dx = lineAt(self, REVEAL.BestAt)
		setText(self, self.bestLabel, ink)
		place(self.bestSlot, dx, 0)
		if ink <= 0 and not self.bestHeard then
			self.bestHeard = true
			UiSound.play(CUE.Stamp)
		end
	end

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
	if fx.title == nil or (self.narrow and self.width < NARROW.SlimBelow) then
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
	-- The sum of them, once every one of them has counted.
	local summed = if calm
		then calmAlpha(self, 0)
		else alpha(poster - REVEAL.RowsAt - REVEAL.RowTime - REVEAL.CellCount, REVEAL.RowTime)
	setText(self, self.teamLine, 1 - summed)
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
	if self.teamOn then
		local ink = if self.mode == "full" then nil else calmAlpha(self, 0)
		if self.team:apply(self.t - self.shift, ink) then
			self.jolt:kick(REVEAL.SlamJolt, REVEAL.SlamJoltTime)
		end
	else
		applyFacts(self)
		applyRows(self)
	end
	applyPayout(self)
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
	self.team:hush()
	self.bestHeard = true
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
	local best = self.flags.best
	local fresh = self.compact and best ~= nil and best.new
	self.refs.wave.RichText = fresh or self.waveRich
	if fresh then
		-- Up to the wave's name, which goes for it. The line is as long as it was.
		wave = string.format(
			'%s · <font color="%s">NEW BEST</font>',
			string.gsub(wave, " · .*$", ""),
			KILLS_HEX
		)
	end
	local text = if self.compact or self.killsTotal then wave .. FACTS_JOIN .. time else wave
	local label = self.refs.wave
	if label.Text ~= text then
		label.Text = text
	end
end

--[[ Where the outcome starts on a phone: at the margin, or past Roblox's own buttons, which
     stand on the same line there and used to lie over its first letters. ]]
local function outcomeLeft(self: Reveal): number
	return math.max(MENU.COLUMN_X * self.width, math.ceil(SafeArea.read().left) + COMPACT.ButtonsGap)
end

--[[
	How big the outcome is set on a phone, and how far down the poster starts there.

	It shares its line with Roblox's own buttons at the left and with the lobby's
	countdown, which hangs from the top of the screen in the middle and is drawn
	over this poster: HELD THE LINE used to run under it and lose its last letters.
	So the word is set as big as it can be and still end ClockGap short of the chip.
	Where that would leave no headline, it goes under both of them at its full size.

	Always clear of the chip, whether or not one is counting, so the word does not
	change size when the next round is called.
]]
local function fitOutcome(self: Reveal): (number, number)
	local label = self.refs.outcome
	local wide = TouchLayout.textWidth(label.Text, TEXT.Display, label.Font)
	local room = self.width / 2 - outcomeLeft(self) - LobbyClock.getRect().width / 2 - COMPACT.ClockGap
	if wide <= room then
		return TEXT.Display, 0
	end
	local size = math.floor(TEXT.Display * math.max(room, 0) / wide)
	if size >= COMPACT.OutcomeLeast then
		return size, 0
	elseif self.height >= COMPACT.LeastHeight + COMPACT.Lower then
		return TEXT.Display, COMPACT.Lower
	end
	return math.max(size, TEXT.Large), 0
end

-- `size`, or as much of it as lets the words end inside `room`.
local function within(label: TextLabel, size: number, room: number, text: string?): number
	local words = string.gsub(text or label.Text, "<[^>]+>", "")
	return math.floor(size * math.min(room / math.max(TouchLayout.textWidth(words, size, label.Font), 1), 1))
end

local function layoutTitle(self: Reveal)
	local refs = self.refs
	local compact, narrow = self.compact, self.narrow
	local width = self.width * NARROW.TitleRoom

	--[[ Anchored at its left middle for good, so the slam grows out of the
	     poster's margin rather than out of the corner of a box. ]]
	local line = if compact then TITLE_LINE_COMPACT else TITLE_LINE
	local size, lower = TEXT.Title, 0
	if compact then
		size, lower = fitOutcome(self)
	elseif narrow then
		size = within(refs.outcome, NARROW.TitleSize, width)
		line = size + 6
	else
		-- HELD THE LINE ON DEVIL is wider than the table under it on a tablet.
		size = within(refs.outcome, TEXT.Title, width)
	end
	local top = if narrow then 0 else TITLE_TOP
	local down = if narrow then NARROW.TitleTop else 0
	self.lower = lower
	local outcome = refs.outcome
	outcome.AnchorPoint = Vector2.new(0, 0.5)
	outcome.TextSize = size
	outcome.Size = UDim2.new(0.8, 0, 0, line)
	if compact then
		local down = if lower > 0 then lower + COMPACT.LowerWord else 0
		local left = if lower > 0 then MENU.COLUMN_X * self.width else outcomeLeft(self)
		rebase(self.outcomeSlot, 0, left, 0, COMPACT.OutcomeY + down + line / 2)
	else
		rebase(self.outcomeSlot, MENU.COLUMN_X, 0, top, down + line / 2)
	end

	local verdict = refs.verdict
	if compact then
		verdict.Position = UDim2.new(MENU.COLUMN_X, 0, 0, COMPACT.VerdictY + self.lower)
		verdict.Size = UDim2.new(REVEAL.CompactDockX - MENU.COLUMN_X, -COMPACT.DockGap, 0, TEXT.Body + 6)
		verdict.TextSize = TEXT.Body
		verdict.TextScaled = true
		self.verdictLimit.Parent = verdict
	else
		verdict.Position = UDim2.new(MENU.COLUMN_X, 0, top, down + line)
		verdict.Size = UDim2.new(0.8, 0, 0, TEXT.Large + 6)
		verdict.TextSize = if narrow then within(verdict, TEXT.Large, width) else TEXT.Large
		verdict.TextScaled = false
		self.verdictLimit.Parent = nil
	end

	if compact then
		rebase(self.ruleSlot, MENU.COLUMN_X, 0, 0, COMPACT.RuleY + self.lower)
	else
		local under = down + line + TEXT.Large + LAYOUT.PanelPadding * 2
		rebase(self.ruleSlot, MENU.COLUMN_X, 0, top, under)
		self.factsTop = under + NARROW.KillsGap
	end
end

local function layoutFacts(self: Reveal)
	local refs = self.refs
	local wave = refs.wave
	local kills = self.killsLabel
	kills.Visible = self.killsTotal ~= nil
	-- Where the facts hang from, and the width they have to end in.
	local narrow = self.narrow
	local top = if narrow then 0 else FACTS_TOP
	local down = if narrow then self.factsTop else 0
	local width = self.width * NARROW.TitleRoom
	if self.compact then
		-- As large as the thirty pixels between the rule and the names let it be.
		kills.TextSize = TEXT.Heading - 4
		kills.Size = UDim2.new(REVEAL.CompactDockX - MENU.COLUMN_X, -COMPACT.DockGap, 0, TEXT.Heading)
		rebase(self.killsSlot, MENU.COLUMN_X, 0, 0, COMPACT.KillsY + self.lower)
	else
		kills.TextSize = if narrow
			then within(kills, TEXT.Display, width, killsText(self.killsTotal or 0))
			else TEXT.Display
		kills.Size = UDim2.new(if narrow then NARROW.TitleRoom else 0.6, 0, 0, TEXT.Display + 6)
		rebase(self.killsSlot, MENU.COLUMN_X, 0, top, down - LAYOUT.ElementGap)
	end
	if self.compact then
		rebase(self.factsSlot, MENU.COLUMN_X, 0, 0, COMPACT.FactsY + self.lower)
		wave.Size = UDim2.new(REVEAL.CompactDockX - MENU.COLUMN_X, -COMPACT.DockGap, 0, TEXT.Small + 6)
		wave.TextSize = TEXT.Small
		wave.TextScaled = true
		self.factsLimit.Parent = wave
	elseif self.killsTotal then
		rebase(self.factsSlot, MENU.COLUMN_X, 0, top, down + TEXT.Display + LAYOUT.ElementGap)
		wave.Size = UDim2.new(if narrow then NARROW.TitleRoom else 0.6, 0, 0, TEXT.Large + 6)
		wave.TextSize = TEXT.Large
		wave.TextScaled = false
		self.factsLimit.Parent = nil
	else
		rebase(self.factsSlot, MENU.COLUMN_X, 0, top, down)
		wave.Size = UDim2.new(0.8, 0, 0, TEXT.Heading + 6)
		wave.TextSize = TEXT.Heading
		wave.TextScaled = false
		self.factsLimit.Parent = nil
	end
	-- TIME rides on the facts line on a phone, and under a count of kills, so its own line goes.
	refs.time.Visible = not self.compact and not self.killsTotal
	rebase(self.timeSlot, MENU.COLUMN_X, 0, top, down + TEXT.Heading + LAYOUT.ElementGap)
	refs.time.Size = UDim2.new(0.8, 0, 0, TEXT.Heading + 6)
	self.bestLabel.Visible = self.flags.best ~= nil and self.killsTotal ~= nil and not self.compact
	-- A new one as large as the line over it, and the old one under it like a note.
	self.bestLabel.TextSize = if self.flags.best and self.flags.best.new then TEXT.Large else TEXT.Body
	self.bestLabel.Size = UDim2.new(0.6, 0, 0, self.bestLabel.TextSize + 4)
	rebase(
		self.bestSlot,
		MENU.COLUMN_X,
		0,
		top,
		down + TEXT.Display + LAYOUT.ElementGap + TEXT.Large + 6 + BEST_GAP
	)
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
	if self.narrow then
		-- Beside YOUR BEST, under the facts, and what it is made of where there is still room over the names.
		local top = self.factsTop + TEXT.Display + LAYOUT.ElementGap + TEXT.Large + 6 + NARROW.MoneyGap
		payout.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 0, top)
		line.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 0, top + TEXT.Display + 4)
		-- With what the night on HARD or DEVIL was worth it is a long line.
		line.Size = UDim2.new(NARROW.TitleRoom, 0, 0, TEXT.Body * 2)
		line.Visible = top + TEXT.Display + 4 + NARROW.BreakdownRoom
			<= self.height * ROWS_TOP - MENU.RESULT_ROW_HEIGHT + 4
	end
end

local function layoutRows(self: Reveal)
	local refs = self.refs
	local compact = self.compact
	local narrow = self.narrow
	local slim = narrow and self.width < NARROW.SlimBelow
	local nameWidth = if compact
		then REVEAL.CompactNameWidth
		elseif slim then NARROW.SlimNameWidth
		elseif narrow then NARROW.NameWidth
		else MENU.NAME_WIDTH
	local rowHeight = if compact then REVEAL.CompactRowHeight else MENU.RESULT_ROW_HEIGHT

	-- Which column each stat lands in on this screen; 0 for the one a phone drops.
	local columnAt: { [string]: number } = {}
	local count = 0
	for _, key in self.columnKeys do
		if ((compact or narrow) and key == COMPACT_DROPS) or (slim and key == SLIM_DROPS) then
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
		then UDim2.new(MENU.COLUMN_X, 0, 0, COMPACT.HeaderY + self.lower)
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
			rebase(fx.slot, MENU.COLUMN_X, 0, 0, COMPACT.RowsY + self.lower + (index - 1) * rowHeight)
		else
			rebase(fx.slot, MENU.COLUMN_X, 0, ROWS_TOP, (index - 1) * rowHeight)
		end
		row.frame.Size = UDim2.new(ROW_WIDTH, 0, 0, rowHeight)
		--[[ A row with a badge gives its name the chip's width and a gap, and the
		     name truncates rather than running under the stamp. ]]
		local inset = if fx.title and not slim then fx.chipWidth + CHIP_GAP else 0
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

--[[ The team's line, under however many names there are. Only a poster with room for it has one: a phone's
     has none, and neither has a table that reaches down to the buttons. ]]
local function layoutTeamLine(self: Reveal)
	local rows = 0
	for _, fx in self.rowFx do
		if fx.filled then
			rows += 1
		end
	end
	local top = self.height * ROWS_TOP + rows * MENU.RESULT_ROW_HEIGHT + LAYOUT.ElementGap
	local buttons = self.height - LAYOUT.ScreenMargin * 2 - BUTTON_HEIGHT * 2 - LAYOUT.ElementGap
	local label = self.teamLine
	label.Position = UDim2.new(MENU.COLUMN_X, 0, 0, top)
	label.Size = UDim2.new(ROW_WIDTH, 0, 0, TEAM_LINE)
	label.Visible = self.teamWords ~= nil
		and rows > 0
		and not self.compact
		and top + TEAM_LINE + TEAM_LINE_ROOM <= buttons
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
	local width = if compact
		then COMPACT.ButtonWidth
		elseif self.narrow then NARROW.ButtonWidth
		else BUTTON_WIDTH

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
		if self.narrow then
			-- Beside PLAY AGAIN, which is the shorter of the two.
			clock.Position -= UDim2.fromOffset(0, BUTTON_HEIGHT + LAYOUT.ElementGap)
		end
	end
	clock.TextSize = TEXT.Small
end

-- One line of the borrowed pieces, at the right end of the poster.
local function placeRight(label: TextLabel, plan: TeamPoster.Plan, y: number, size: number)
	label.AnchorPoint = Vector2.new(1, 0)
	label.TextSize = size
	label.Position = UDim2.fromOffset(plan.x + plan.width, y)
	label.Size = UDim2.new(0.5, 0, 0, size)
end

local function placeButton(label: TextLabel, limit: UITextSizeConstraint, plan: TeamPoster.Plan)
	label.TextSize = plan.buttonSize
	label.TextScaled = false
	limit.Parent = nil
	label.Size = UDim2.fromScale(1, 1)
	label.Position = UDim2.fromOffset(0, 0)
end

--[[ The whole of a team's Campaign: the pieces it shares with the table where TeamPoster's plan
     has them, and TeamPoster's own by itself. ]]
local function layoutTeam(self: Reveal)
	local refs = self.refs
	local plan = self.team:plan(self.height, self.width, refs.outcome.Text)
	self.plan = plan

	local outcome = refs.outcome
	outcome.AnchorPoint = Vector2.new(0, 0.5)
	outcome.TextSize = plan.outcomeSize
	outcome.Size = UDim2.new(0.8, 0, 0, plan.outcomeSize + 6)
	rebase(self.outcomeSlot, 0, plan.outcomeX, 0, plan.outcomeY)

	local verdict = refs.verdict
	verdict.Position = UDim2.fromOffset(plan.verdictX, plan.verdictY)
	verdict.Size = UDim2.fromOffset(plan.verdictWidth, plan.verdictSize)
	-- Never larger than it was planned, and smaller where the line is a long one.
	verdict.TextScaled = false
	self.verdictLimit.Parent = nil
	local wide = TouchLayout.textWidth(verdict.Text, plan.verdictSize, verdict.Font)
	verdict.TextSize = math.floor(plan.verdictSize * math.min(plan.verdictWidth / math.max(wide, 1), 1))

	rebase(self.ruleSlot, 0, plan.x, 0, plan.ruleY)
	placeRight(refs.payout, plan, plan.moneyY, plan.moneySize)
	placeRight(refs.returnLabel, plan, plan.clockY, plan.clockSize)
	if self.width < NARROW.Below then
		-- It has the whole of the lowest line there.
		refs.returnLabel.Size = UDim2.fromOffset(plan.width, plan.clockSize)
	end

	for _, button in { refs.again, refs.continue } do
		button.AnchorPoint = Vector2.new(0, 0)
		button.Size = UDim2.fromOffset(plan.buttonWidth, plan.footHeight)
	end
	rebase(self.againSlot, 0, plan.x, 0, plan.footY)
	rebase(self.continueSlot, 0, plan.secondX, 0, plan.footY)
	placeButton(refs.againLabel, self.againLimit, plan)
	placeButton(refs.continueLabel, self.continueLimit, plan)
end

--[[ Every piece where this poster has it, and only the pieces this one has: the table and a
     team's Campaign share a layer, and each comes up after the other. ]]
local function layoutAll(self: Reveal)
	local refs = self.refs
	local tabled = not self.teamOn
	refs.wave.Visible = tabled
	refs.header.Visible = tabled
	refs.payoutLine.Visible = tabled
	refs.againRule.Visible = tabled
	refs.continueRule.Visible = tabled
	refs.continueLabel.Text = if tabled then self.continueWord else "MAIN MENU"
	if self.teamOn then
		refs.time.Visible = false
		self.killsLabel.Visible = false
		self.teamLine.Visible = false
		self.bestLabel.Visible = false
		layoutTeam(self)
		return
	end
	self.plan = nil
	layoutTitle(self)
	layoutFacts(self)
	layoutPayout(self)
	layoutRows(self)
	layoutTeamLine(self)
	layoutButtons(self)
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
	local best = Widgets.label(refs.layer, "Best", FONT.Heading, TEXT.Body, COLOR.TextSecondary)
	best.ZIndex = 2
	best.Visible = false

	local teamLine = Widgets.label(refs.layer, "TeamLine", FONT.Heading, TEXT.Large, COLOR.TextSecondary)
	teamLine.ZIndex = 2
	teamLine.Visible = false

	local dawnGround = Instance.new("UIGradient")
	dawnGround.Name = "Dawn"
	dawnGround.Rotation = 90
	dawnGround.Parent = refs.root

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
	     too: there are a dozen or so words a chip can say, and asking TextService for
	     the width of the same word every round would be asking for nothing. ]]
	local widths: { [string]: number } = {}
	local titles = { MADE_IT, FELL_FIGHTING, CARRIED_OUT }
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
		narrow = false,
		factsTop = 0,
		width = 0,
		height = 0,
		lower = 0,
		team = TeamPoster.new(refs.layer),
		teamOn = false,
		plan = nil,
		continueWord = refs.continueLabel.Text,

		outcomeSlot = newSlot(refs.outcome),
		ruleSlot = newSlot(refs.rule),
		factsSlot = newSlot(refs.wave),
		timeSlot = newSlot(refs.time),
		killsLabel = kills,
		killsSlot = newSlot(kills),
		killsCount = UiMotion.CountUp.new(kills, killsText),
		killsTotal = nil,
		killsRun = false,
		dawn = false,
		dawnShown = 0,
		dawnGround = dawnGround,
		teamLine = teamLine,
		teamWords = nil,
		bestLabel = best,
		bestSlot = newSlot(best),
		bestHeard = true,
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
		waveRich = false,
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
	self.narrow = not self.compact and referenceWidth < NARROW.Below
	self.width = referenceWidth
	self.height = referenceHeight
	layoutAll(self)
	if self.live then
		self.idle = false
		apply(self)
	end
end

--[[ What was reached becomes something else after the poster went up: who won a VERSUS match is known a moment later
     than how its last half ended. `text` may have colors in it. ]]
function ResultsReveal.setReached(self: Reveal, text: string)
	self.waveText = text
	self.waveRich = true
	applyFactsText(self)
end

-- The same, on the screen it has: the outcome has become a longer word.
function ResultsReveal.refit(self: Reveal)
	ResultsReveal.layout(self, self.height, self.width)
end

--[[ A row whose player wears the same word for good that they have just been given for the round
     (FIELD MEDIC and HEADHUNTER are on the pass too): the stamp stays, and the one after the
     name goes for as long as this poster is up. fillRows writes the name again each time. ]]
local function sayOnce(name: TextLabel, title: string)
	local text = string.gsub(name.Text, "%s*<font[^>]*>[^<]*" .. title .. "[^<]*</font>$", "")
	name.Text = text
end

-- Defined with the badges, below.
local fillTeam: (self: Reveal, payload: any) -> ()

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
	self.teamOn = false
	self.plan = nil
	self.team:hide()

	--[[ White for the searchlight that found you, the orange tube for anything
	     else — half time included, whatever else the payload says. ]]
	refs.light.BackgroundColor3 = if flags.extracted and not flags.halfTime
		then COLOR.TextPrimary
		else COLOR.AccentDim

	local best = flags.best
	if best then
		self.bestLabel.Text = best.text
		self.bestLabel.TextColor3 = if best.new then COLOR.AccentBright else COLOR.TextSecondary
	end
	-- Only a new one is heard, and nothing is on a poster that keeps still.
	self.bestHeard = not (best and best.new and mode == "full")

	self.waveText = refs.wave.Text
	self.waveRich = false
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
	self.dawn = typeof(payload) == "table" and payload.dawn == true and not flags.halfTime
	applyDawn(self)
	self.teamWords = if flags.halfTime then nil else TeamLine.words(payload)
	self.teamLine.Text = self.teamWords or ""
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
		--[[ And the same for a team's Campaign: one it cannot make sense of is shown as
		     the table, which needs less. ]]
		if TeamPoster.wants(payload) then
			local filled, together = pcall(fillTeam, self, payload)
			self.teamOn = filled
			if not filled then
				warn("[ResultsReveal] no team poster, the table instead: " .. tostring(together))
				self.team:hide()
			elseif flags.victory then
				refs.verdict.TextColor3 = COLOR.Accent
			end
		end
	end
	local filled, badgeCount = 0, 0
	for _, fx in self.rowFx do
		local row = fx.row
		local who = row.who
		if self.teamOn then
			row.frame.Visible = false
		end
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
			sayOnce(row.name, title)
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
	--[[ The names give way to this poster's chips, and the outcome is a new word: on a
	     phone how big it can be depends on which it is. ]]
	layoutAll(self)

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
		if self.teamOn then
			self.badgesDone = self.shift + self.team:landedAt()
		end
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
	if mode == "full" and self.killsTotal and not self.teamOn then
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
	-- A phone's team poster makes room for the lobby's countdown once there is one.
	local plan = self.plan
	if plan and plan.compact and plan.clockUp ~= LobbyClock.isRunning() then
		layoutAll(self)
		self.idle = false
	end
	applyDawn(self)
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
	self.dawn = false
	applyDawn(self)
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
	self.team:hide()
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
	local plan = self.plan
	return if plan then plan.compact else self.compact
end

-- Whether a line that is long on a tablet is too long here: a phone, whichever way it is held.
function ResultsReveal.isShort(self: Reveal): boolean
	return ResultsReveal.isCompact(self) or self.width < NARROW.SlimBelow
end

-- Whether the poster up now is a team's Campaign (UI/TeamPoster) and not the table.
function ResultsReveal.isTeam(self: Reveal): boolean
	return self.live and self.teamOn
end

--[[ Where the award card stands on a team's Campaign, whose top is full: the free ground at the
     foot, by its middle, in reference pixels. Nil for its own place, as over the table. ]]
function ResultsReveal.awardDock(self: Reveal): { x: number, y: number, top: number, width: number }?
	local plan = self.plan
	if self.live and self.narrow and not plan then
		-- At the top it stood under Roblox's buttons and over the word, which is as wide as the screen here.
		local buttons = self.height - LAYOUT.ScreenMargin * 2 - BUTTON_HEIGHT * 2 - LAYOUT.ElementGap
		return { x = self.width / 2, y = buttons - NARROW.AwardUp, top = 0, width = self.width * ROW_WIDTH }
	end
	return if self.live and plan then plan.dock else nil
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

--[[ Everybody on a scoreboard, in the order it stands in (standing first, then
     kills, then name, as fillRows sorts them). `fallen` are the names of those who
     were dead when a Campaign was won. ]]
local function boardOf(scores: { [any]: any }, versus: boolean?, fallen: { string }?): { Entry }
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
				carried = fallen ~= nil and table.find(fallen, name) ~= nil,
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
	return order
end

--[[
	The badge each player on a scoreboard gets: name -> title.

	Pure, and deterministic across clients, which is the point of it: it reads
	only the RoundEnded scores — never what this client counted for itself —
	and walks the players in the scoreboard's order, so every machine in the server
	stamps the same word on the same name. `waveReached` and `fallen` are the
	payload's, and `versus` the mode the server says the round was.
]]
function ResultsReveal.badgesFor(
	scores: any,
	waveReached: number,
	versus: boolean?,
	fallen: { string }?
): { [string]: string }
	local badges: { [string]: string } = {}
	if typeof(scores) ~= "table" then
		return badges
	end
	local order = boardOf(scores, versus, fallen)

	for _, rule in RULES do
		if #order < (rule.crowd or 1) then
			continue
		end
		local highest = highestOf(order, rule.stat)
		for _, entry in order do
			if badges[entry.name] == nil and qualifies(rule, entry, waveReached, highest) then
				badges[entry.name] = rule.title
				break
			end
		end
	end
	for _, entry in order do
		if badges[entry.name] == nil then
			badges[entry.name] = if entry.carried
				then CARRIED_OUT
				elseif entry.alive then MADE_IT
				elseif entry.fell then FELL_FIGHTING
				else nil
		end
	end
	return badges
end

--[[ The line under a title on a team's card. The rule's own; and for the words anybody can have,
     the best thing that can be said of their round, what they did for the others first. ]]
local function reasonFor(title: string?, record: { [string]: any }): string
	for _, rule in RULES do
		if rule.title == title then
			return rule.why(record)
		end
	end
	if title == nil then
		-- Their connection dropped, and they were still waiting to be let back in.
		return "WATCHING"
	end
	local function has(key: string, least: number): number?
		local value = statOf(record, key)
		return if value >= least then value else nil
	end
	local saves, covers, healed = has("saves", 1), has("covers", 3), has("healed", 20)
	local specials, headshots, kills = has("specialKills", 1), has("headshots", 5), has("kills", 1)
	return if saves
		then "SAVED A FRIEND" .. (if saves > 1 then string.format(" %d TIMES", saves) else "")
		elseif covers then string.format("COVERED FRIENDS %d TIMES", covers)
		elseif healed then string.format("HEALED %d", healed)
		elseif specials then "TOOK DOWN " .. plural(specials, "SPECIAL", "SPECIALS")
		elseif headshots then string.format("%d HEADSHOTS", headshots)
		elseif kills then plural(kills, "ZOMBIE", "ZOMBIES")
		else "THERE TO THE END"
end

-- Hands TeamPoster what the server said of everybody. Throws on a payload it cannot read.
function fillTeam(self: Reveal, payload: any)
	local campaign = payload.campaign
	local fallen = if typeof(campaign.fallen) == "table" then campaign.fallen else {}
	local titles = ResultsReveal.badgesFor(payload.scores, tonumber(payload.waveReached) or 0, false, fallen)
	local entries: { TeamPoster.Entry } = {}
	for _, entry in boardOf(payload.scores, false, fallen) do
		local title, record = titles[entry.name], entry.record
		table.insert(entries, {
			name = entry.name,
			title = title or "",
			why = reasonFor(title, record),
			note = if entry.carried and title ~= CARRIED_OUT then CARRIED_OUT else "",
			kills = statOf(record, "kills"),
			saves = statOf(record, "saves"),
			healed = statOf(record, "healed"),
			covers = statOf(record, "covers"),
		})
	end
	self.team:fill(entries, math.max(tonumber(payload.elapsed) or 0, 0), campaign.together == true)
end

function ResultsReveal.destroy(self: Reveal)
	self.live = false
	self.trove:destroy()
end

return ResultsReveal
