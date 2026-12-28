--!strict
--[[
	WaveFx — the two beats a wave gets: TAPE SLAM as it starts, and CLEAR STAMP
	when the team has beaten it.

	There used to be one card for both. A line of text faded in at the focal
	point, held, and faded out — legible, and weightless. The wave that was about
	to kill you and the wave you had just survived arrived with the same polite
	dissolve, and the breather, which WaveController's own header calls the one
	moment the interface is allowed to be the loudest thing on screen, said
	"WAVE 7 CLEARED" and nothing about what you had done in it.

	── TAPE SLAM ───────────────────────────────────────────────────────────────
	A wave starting is a poster going up. A dark slab cuts in behind the card on
	the first frame, two lengths of quarantine tape are pulled across above and
	below it — the top one from the left, the bottom from the right — and the
	title stamps down from oversized and lands with a 3 px drop. The subtitle
	types on under it. Then the tape is pulled back out the way it came, 1.84 s
	after it went up, which is what the old card took. A boss wave's tape and
	title are red, because that one announcement is a warning, not a title.

	A boss wave's poster also speaks for its boss. The wave's first boss lands on
	the poster's own frame, and rather than the boss card printing the same news
	over it, the poster's subtitle is re-typed as the card's line — TANK · FIRE
	IS THE ANSWER., in the tier's colour — and no card shows. See foldBossLine.

	The tape is Widgets.hazardBand inside a holder that clips it, so "pulled
	across" is the band sliding through its own 640 px slot rather than a strip
	flying in from the edge of the screen: at a tenth of a second the second one
	is a blur, and the first one reads as tape.

	── CLEAR STAMP ─────────────────────────────────────────────────────────────
	A wave beaten is a form being stamped. WAVE 7, then CLEARED slammed down
	beside it in a box; a spark leaves the stamp and arcs up into the seventh
	pip, which strikes on (UI/WaveTubes); and under it, what YOU did — your kills,
	your money and the XP the wave put on your round, rolling up from nothing —
	then NO ONE DOWN, if the whole team stayed on its feet.

	The XP is the one figure on the line that is not yours yet: progression
	commits once, when the round ends. So it is drawn a step dimmer than the
	kills and the money (TextSecondary, against TextPrimary and the accent) and
	counts in silence. The colour is the only mark it carries, by design: the
	tally has no room for a word, and the words live on the orders card in the
	corner, where the same XP is adding up and its moments read AT ROUND END
	and PENDING.

	All of that under the stamp is the survivors' report. In Versus a player on
	the infected side gets WAVE N, CLEARED and the spark into the tube, and none
	of it: their kills are not the wave's, they earn nothing, and NO ONE DOWN
	would be their own side's failure stamped in the accent.

	The first three clears, the boss waves and the last breather get all of that
	(WaveFx.FullClears). Every other clear is the short version: no thud, no
	stamp sound, no ticks, a shorter hold. Fifteen identical celebrations is how
	a celebration becomes a loading screen, and the server's own WaveCleared
	sting is still the sound of every one of them.

	── LAST LIGHT ──────────────────────────────────────────────────────────────
	The last wave is not a poster: it is the game's own logo. A darker slab cuts
	in, LAST lands in white, and LIGHT strikes on beside it in the accent like
	the menu title's tube — on StrikeSafe, the slow pattern, because a word
	that size flashing any faster is a photosensitivity line this game does
	not cross. Behind it the lit pips re-strike left to right and settle dim
	(WaveTubes.chain), the wave's word punches in underneath in red, LIGHT
	settles into the title's own failing-tube flicker, and the whole thing goes
	in 2.5 s. It holds the Focus band at LastLight priority, the highest there
	is, so nothing cuts it and a boss card waits for it.

	On a phone the slab is cut down until it cannot reach the pip row above it
	— about 116 px on a 520 px screen — and the type with it.

	── THE BOOKS ───────────────────────────────────────────────────────────────
	Nothing here asks the server for anything. WaveController feeds three things
	in, and this keeps the books for the wave in progress:

	  * KILLS are StatsService's own tally, which it pushes on every phase edge
	    as well as on its five-second clock. The first snapshot after the wave
	    starts is the baseline; the one that follows the breather is the end; the
	    difference is the wave. That second one is waited for up to TallyWait,
	    and if it does not come, or there was never a baseline — a player who
	    joined mid-wave — the kills are left off rather than guessed at.
	  * MONEY is every ProfileController.earned since the wave started, which is
	    exactly what the "+$" popups added up to. Money that lands while the
	    tally is rolling bends the roll toward the new total.
	  * XP is ProgressionConfig.fieldXp of the same two snapshots the kills are
	    measured from — the end's less the baseline's — plus the wave's own
	    WaveReached, which the round pays for every wave it reaches. One
	    function for this stamp, the orders card and the payout, so the three
	    cannot disagree about what a wave was worth. It rides with the kills:
	    measured off the same snapshots, it is shown exactly when they are.
	  * DOWNS are survivors who went Incapacitated, LedgeHanging or Dead between
	    the wave starting and its breather, counted once each, off the same
	    SurvivorStateChanged the server sends for every state change there is.
	    A wave this client did not see start gets no verdict at all: NO ONE DOWN
	    is a claim, and it is never made on half the evidence.

	── SHARING THE MIDDLE OF THE SCREEN ─────────────────────────────────────────
	Both cards hold the Focus band through UI/Stage at Wave priority, with cut,
	for exactly as long as they are on screen. A boss card waits for them; the
	Last Light lockup, at a higher priority, cuts them, and a cut card fades out
	within Motion.FastOut. A card that gets no band at all does not show.

	The cards stand at 0.30 of the height whatever hangs under the clock, unlike
	the countdown, which has nothing behind it and gives way (WaveController's
	placeCallout). On a phone that is right on top of the boss bar and the event
	strip; the objective line has stepped aside for the card (WaveController's
	holdObjective). With all three up the band reaches them on anything under
	about 883 reference px. The poster's slab is always there; the cleared
	card's goes down wherever the card would land on what the stack is holding
	as it goes up (TopStack.bottom). That slab is what keeps the card from
	being printed through them.

	── PURE ────────────────────────────────────────────────────────────────────
	No ScreenGui and no loop. WaveController builds this into its FL_Wave layer
	and steps it from its one RenderStepped. Every Instance is made in build();
	while a card is up the only allocation is the values being written, and
	while none is, step() is one comparison.

	REDUCE MOTION: the tapes fade in place, the title and the stamp arrive at
	rest, nothing drops or thuds, the spark does not fly, the tube fades on, and
	the tally shows its final numbers. The lockup fades in and out with no
	strike, no flicker, no chain and no punch. Every word and every number is
	still there, and so are the sounds that carry them.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UITheme = require(Shared.Config.UITheme)

local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TitleFlicker = require(script.Parent.TitleFlicker)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local WaveTubes = require(script.Parent.WaveTubes)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MARQUEE = UITheme.Marquee
local MOMENT = UITheme.Moment
local MOTION = UITheme.Motion
local STRIPE = UITheme.Stripe
local TEXT = UITheme.TextSize
local WAVE = UITheme.WaveFx

local CUE = AudioConfig.UI

--[[ The card's box: the old announcement card's to the pixel, so the countdown
     that shares the focal point and everything that learned where the poster
     sits are where they were. ]]
local CARD_HEIGHT = TEXT.Display + TEXT.Large + LAYOUT.ElementGap * 4
local TITLE_HEIGHT = TEXT.Display + LAYOUT.ElementGap
local SUBTITLE_HEIGHT = TEXT.Large + LAYOUT.ElementGap
-- The cleared card's second line: the tally, and the verdict at Heading size beside it.
local TALLY_HEIGHT = TEXT.Heading + 4

-- How fast the poster's title comes up once it starts to stamp in.
local TITLE_FADE = 0.06
--[[ The cleared card's thud: down WaveFx.StampThud and back up, over this. A
     touch slower than the poster's landing, because a stamp is heavier than a
     sheet of paper. ]]
local THUD_TIME = 0.10
-- Room inside the CLEARED box either side of the word, and between the box and WAVE 7.
local STAMP_PAD = 10
local STAMP_GAP = 16
-- Between the pieces of the tally line.
local TALLY_GAP = 18
-- The longest money a phone's tally has room for with the XP beside it: +$999.
local MONEY_ON_PHONE = 5

-- Both jolts are one keyframe and an implied return to zero (UiMotion.Shake).
local LAND_JOLT = table.freeze({ WAVE.LandDrop })
local THUD_JOLT = table.freeze({ WAVE.StampThud })

--[[ The lockup's slab stays this far below the round block's bottom edge, so on
     a phone, where the block and the band at 0.30 are near neighbours, it can
     never reach the pip row. ]]
local LOCKUP_CLEARANCE = 4
--[[ How much of the slab each line of the lockup may take: the logo, then the
     wave's word, with LOCKUP_GAP between. At 140 they come out at the full
     Title and Heading sizes; on a 116 px phone slab at Display and Heading. ]]
local LOCKUP_TITLE_SHARE = 0.6
local LOCKUP_WORD_SHARE = 0.34
local LOCKUP_GAP = 4
-- The space between LAST and LIGHT, as a fraction of the type's size.
local LOCKUP_SPACE = 0.3
--[[ When LIGHT's one flicker comes, in seconds into the lockup. TitleFlicker
     opens with a dip the moment it is first asked, and at 0.82 — the instant
     the strike finishes — that dip would put a fourth and fifth flash inside
     the same second as the strike's last two, on a word 84 px tall. A dip can
     buzz three times on its own, so it is held back until the strike's last
     on-edge is more than a second (and a slow frame) behind it: no second of
     the lockup then holds more than three. Its longest dip is still over
     before the fade at LockupHold. ]]
local LOCKUP_DIP_AT = 1.86

local CUT: Stage.RequestOptions = table.freeze({ cut = true })
local CENTRE = UDim2.fromScale(0.5, 0.5)
-- One line, as wide as it likes: GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 200)

type Tape = {
	holder: Frame,
	slider: Frame,
	caution: Frame,
	danger: Frame,
	band: Frame, -- whichever of the two this poster shows
	side: number, -- -1 pulled in from the left, +1 from the right
	x: number,
	alpha: number,
}

type Parts = {
	root: Frame,
	group: Frame,
	slab: Frame,
	tapes: { Tape },
	poster: Frame,
	posterScale: UIScale,
	title: TextLabel,
	subtitle: TextLabel,
	cleared: Frame,
	waveTitle: TextLabel,
	stamp: Frame,
	stampStroke: UIStroke,
	stampText: TextLabel,
	stampScale: UIScale,
	stampWidth: number,
	kills: TextLabel,
	money: TextLabel,
	xp: TextLabel,
	down: TextLabel,
	spark: Frame,
	posterJolt: UiMotion.Shake,
	clearedJolt: UiMotion.Shake,
	wavePunch: UiMotion.Punch,
	downPunch: UiMotion.Punch,
	--[[ Two of each count, one that ticks and one that does not, so a card can
	     choose which carries the tick without reaching into either. ]]
	killsLoud: UiMotion.CountUp,
	killsQuiet: UiMotion.CountUp,
	moneyLoud: UiMotion.CountUp,
	moneyQuiet: UiMotion.CountUp,
	-- Only ever quiet: see startTally.
	xpCount: UiMotion.CountUp,
	-- The Last Light lockup, and the focal point it is centred on.
	focusY: number,
	lockup: Frame,
	lockLast: TextLabel,
	lockLight: TextLabel,
	lockWord: TextLabel,
	wordPunch: UiMotion.Punch,
}

local WaveFx = {}

local player = Players.LocalPlayer
local parts: Parts? = nil

--[[ The tube behind the lockup's LIGHT once its strike is done: the menu
     title's own fixture (UI/TitleFlicker), its first dip held back to
     LOCKUP_DIP_AT every time a lockup starts. Driven off the lockup's own
     clock, which is all a TitleFlicker needs. ]]
local lockFlicker = TitleFlicker.new()

--[[ The card on screen, if any. One at a time: a new one ends the last on the
     spot, the way a new announcement always replaced the old one. ]]
local card = {
	kind = "none", -- "none" | "slam" | "cleared" | "lockup"
	ticket = nil :: Stage.Ticket?,
	clock = 0,
	-- When the card starts to leave, how long its text and its tape take to, and when it is gone.
	outAt = 0,
	outTime = 0,
	tapeOut = 0,
	endAt = 0,
	jolt = 0,

	-- the poster
	typed = 0, -- the subtitle's length in graphemes, for the typewriter
	typeAt = 0, -- when the subtitle starts typing: SubtitleAt, or later for a folded boss line
	landed = false,
	boss = false, -- a boss wave's poster, the only kind a boss line can fold into
	folded = false, -- a boss line has already been folded into this poster

	-- the cleared card
	index = 0,
	full = false,
	tally = true, -- the books are shown: false for the infected side in Versus
	slabbed = false, -- the card would land on the TopStack, so it has its slab: see cleared
	impact = false,
	spark = "waiting", -- "waiting" | "flying" | "skipped" | "landed"
	x0 = 0,
	y0 = 0,
	cx = 0,
	cy = 0,
	x2 = 0,
	y2 = 0,
	baseline = nil :: number?,
	xpBase = nil :: number?, -- the baseline row's fieldXp, taken with `baseline`
	killsWanted = false,
	kills = nil :: number?,
	xp = nil :: number?, -- the wave's XP, set with `kills` and only with it
	downs = -1, -- -1: this client did not see the wave start, so no verdict
	tallying = false,
	killsCount = nil :: UiMotion.CountUp?,
	moneyCount = nil :: UiMotion.CountUp?,
	moneyText = "",
	downShown = false,

	-- the lockup
	heard = 0, -- LIGHT's strike edges already ticked, for UiMotion.strikeTicks
	chained = false, -- the pips have been sent down their chain
	worded = false, -- the wave's word has punched in
}

--[[ The books on the wave in progress. See the header. ]]
local ledger = {
	index = 0, -- the wave whose start this client saw
	open = false, -- between that start and its breather
	baseline = nil :: number?,
	xpBase = nil :: number?,
	wantBaseline = false,
	earned = 0,
	downed = {} :: { [Instance]: boolean },
	downs = 0,
}

-- ── small pieces ────────────────────────────────────────────────────────────

--[[ A line's width at a size, in the reference pixels the layer is drawn in, so
     no scale factor applies. A conservative estimate if the service refuses:
     every font this measures runs under 0.6 em a glyph. ]]
local function textWidth(text: string, font: Enum.Font, size: number): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" then
		return bounds.X
	end
	return #text * size * 0.6
end

local function killsText(count: number): string
	return if count == 1 then "1 KILL" else string.format("%d KILLS", count)
end

-- The same "+$4" the HUD pops for every kill, totalled.
local function moneyText(amount: number): string
	return "+" .. EconomyConfig.format(amount)
end

--[[ The XP the wave put on the round: "+84 XP". Grouped like the money beside
     it, because a wave with bosses in it can pass a thousand. ]]
local function xpText(amount: number): string
	local text = tostring(math.max(math.floor(amount), 0))
	while true do
		local grouped, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = grouped
		if count == 0 then
			break
		end
	end
	return "+" .. text .. " XP"
end

--[[ Every animated number on the cards, written only when it changes — and
     compared against what was last WRITTEN, never read back. Roblox keeps these
     properties as 32-bit floats, so 0.3 reads back as 0.30000001 and a
     read-and-compare would rewrite a slab holding perfectly still on every
     frame of its hold. One property per Instance, which is all any of these
     has; cleared when a card starts, because a card starts by writing all of
     them directly. ]]
local written: { [Instance]: number } = {}

local function setTextAlpha(label: TextLabel, transparency: number)
	if written[label] ~= transparency then
		written[label] = transparency
		label.TextTransparency = transparency
	end
end

local function setFrameAlpha(frame: Frame, transparency: number)
	if written[frame] ~= transparency then
		written[frame] = transparency
		frame.BackgroundTransparency = transparency
	end
end

local function setStrokeAlpha(stroke: UIStroke, transparency: number)
	if written[stroke] ~= transparency then
		written[stroke] = transparency
		stroke.Transparency = transparency
	end
end

local function setScale(scale: UIScale, size: number)
	if written[scale] ~= size then
		written[scale] = size
		scale.Scale = size
	end
end

--[[ The centre of `object` in `space`'s reference pixels. AbsolutePosition is
     real pixels, and both sit inside the same ScaleLayer. ]]
local function centreIn(object: GuiObject, space: GuiObject): Vector2
	local centre = object.AbsolutePosition + object.AbsoluteSize / 2 - space.AbsolutePosition
	return centre / ScaleLayer.getFactor()
end

-- How far the card has got through leaving, 0 to 1, for something that takes `seconds` to go.
local function leaving(seconds: number): number
	if card.clock < card.outAt then
		return 0
	end
	return UiMotion.alpha(card.clock - card.outAt, seconds)
end

--[[ The Focus band for `seconds`, at Wave priority unless told otherwise. False
     if Stage will not give it — something of equal or higher priority is up —
     in which case the card never shows. ]]
local function claim(seconds: number, priority: number?): boolean
	local ticket = Stage.request("Focus", priority or MOMENT.Priority.Wave, seconds, CUT)
	if Stage.state(ticket) ~= "go" then
		Stage.release(ticket)
		return false
	end
	card.ticket = ticket
	return true
end

--[[ A length of tape `across` of the way into its slot: slid along it, or under
     Reduce Motion, faded in where it lies. ]]
local function drawTape(tape: Tape, across: number, reduced: boolean)
	local x = if reduced then 0 else tape.side * (1 - across)
	local alpha = if reduced then 1 - (1 - STRIPE.Transparency) * across else STRIPE.Transparency
	if tape.x ~= x then
		tape.x = x
		tape.slider.Position = UDim2.fromScale(x, 0)
	end
	if tape.alpha ~= alpha then
		tape.alpha = alpha
		tape.band.BackgroundTransparency = alpha
	end
end

local function place(label: TextLabel, left: number, width: number)
	label.Size = UDim2.fromOffset(width, TALLY_HEIGHT)
	label.Position = UDim2.new(0.5, left + width / 2, 1, -TALLY_HEIGHT / 2)
end

--[[ The tally line, laid out from what it will END on, so nothing on it moves
     while the numbers roll: the kills right-aligned against the money, the
     money and then the XP left-aligned, the verdict after them, the whole line
     centred. Measured once a card, and again only if money arriving mid-roll
     makes the figure longer.

     All four slots far past their widest — 999 KILLS, +$99,999, +9,999 XP and
     NO ONE DOWN — come to about 500 px. A 640 x 360 phone held sideways, the
     narrowest landscape screen there is any reason to expect, is 853 wide at
     the 0.75 floor. ]]
local function layoutTally(p: Parts)
	local kills = card.kills
	-- The XP rides with the kills: measured off the same two snapshots, it is known exactly when they are.
	local xp = if kills then card.xp else nil
	local killsWidth = if kills then textWidth(killsText(kills), FONT.Numeric, TEXT.Large) else 0
	local moneyWidth = textWidth(card.moneyText, FONT.Numeric, TEXT.Large)
	local xpWidth = if xp then textWidth(xpText(xp), FONT.Numeric, TEXT.Large) else 0
	local downWidth = if card.downs >= 0 then textWidth(p.down.Text, p.down.Font, p.down.TextSize) else 0

	local total = moneyWidth
	if kills then
		total += killsWidth + TALLY_GAP
	end
	if xp then
		total += xpWidth + TALLY_GAP
	end
	if card.downs >= 0 then
		total += downWidth + TALLY_GAP
	end

	local screen = TouchLayout.now()
	--[[ A wave worth four figures is a longer line than a phone has: it began under the level's card at the far
	     left, and upright it filled the glass from edge to edge. The XP goes, which that card counts anyway. ]]
	if
		xp
		and (
			(screen.short and #card.moneyText > MONEY_ON_PHONE)
			or total > screen.width - LAYOUT.ScreenMargin * 2
		)
	then
		total -= xpWidth + TALLY_GAP
		xp = nil
	end
	local left = -total / 2
	if screen.short then
		-- Left of the middle on a phone, where a full line is longer than up to the pad: NO ONE DOWN ran into MELEE.
		local _, to = TouchLayout.promptRoom(screen)
		left = math.min(left, to - screen.width / 2 - total)
	end
	if kills then
		place(p.kills, left, killsWidth)
		left += killsWidth + TALLY_GAP
	end
	place(p.money, left, moneyWidth)
	left += moneyWidth + TALLY_GAP
	if xp then
		place(p.xp, left, xpWidth)
		left += xpWidth + TALLY_GAP
	end
	if card.downs >= 0 then
		place(p.down, left, downWidth)
	end
	p.kills.Visible = kills ~= nil
	p.xp.Visible = xp ~= nil
	p.down.Visible = card.downs >= 0
end

--[[ Takes the card down at once, wherever it had got to, and gives the band
     back. A cleared card that goes before its spark lands still owes the row a
     light, and pays it here: a card cut short is not a wave that was not won.
     A lockup that goes before its chain ran owes the row its dimming, the same
     way: the last wave's look does not depend on the lockup finishing. ]]
local function finish(p: Parts)
	if card.kind == "none" then
		return
	end
	local owesStrike = card.kind == "cleared" and card.spark ~= "landed"
	local owesChain = card.kind == "lockup" and not card.chained
	card.kind = "none"
	Stage.release(card.ticket)
	card.ticket = nil
	p.group.Visible = false
	p.spark.Visible = false
	p.posterJolt:settle()
	p.clearedJolt:settle()
	p.wavePunch:settle()
	p.downPunch:settle()
	p.wordPunch:settle()
	if owesStrike then
		WaveTubes.settle()
	end
	if owesChain then
		WaveTubes.chain(true)
	end
end

--[[ Starts the two rolls. ONE of them carries the tick, so the pair never
     ticks faster than Feel.TickRate — whichever has further to roll, so the
     ticking runs the length of the count instead of stopping after a handful
     of kills while the money is still climbing. A short clear counts in
     silence. ]]
local function startTally(p: Parts)
	card.tallying = true
	local seconds = if card.full then WAVE.TallyTime else WAVE.TallyTimeShort
	local kills = card.kills
	local earned = ledger.earned
	local killsTick = card.full and kills ~= nil and kills >= earned
	local killsCount = if kills == nil then nil elseif killsTick then p.killsLoud else p.killsQuiet
	local moneyCount = if card.full and not killsTick then p.moneyLoud else p.moneyQuiet
	card.killsCount = killsCount
	card.moneyCount = moneyCount
	card.moneyText = moneyText(earned)
	layoutTally(p)
	if killsCount and kills then
		killsCount:run(0, kills, seconds)
	end
	moneyCount:run(0, earned, seconds)
	--[[ The XP rolls on the same clock and never ticks. One tick for the pair is
	     already the budget, and a number the round has not banked yet is the
	     last thing on this card that should be heard. ]]
	local xp = card.xp
	if kills and xp then
		p.xpCount:run(0, xp, seconds)
	end
end

--[[ 0.25 to 0.60: a spark leaves the stamp and arcs up into the pip it has just
     earned, on a quadratic curve whose control point sits SparkArc above the
     midpoint — up and over, like something thrown, rather than a straight line
     across the HUD. Where it lands is read off the laid-out screen once, at
     launch. Under Reduce Motion it does not fly, and the tube simply comes on
     when it would have landed. ]]
local function stepSpark(p: Parts, t: number, reduced: boolean)
	if card.spark == "landed" then
		return
	end
	local spark = p.spark
	if t >= WAVE.SparkAt + WAVE.SparkTime then
		card.spark = "landed"
		if spark.Visible then
			spark.Visible = false
		end
		WaveTubes.strike(card.index)
		return
	end
	if t < WAVE.SparkAt then
		return
	end
	if card.spark == "waiting" then
		card.spark = "skipped"
		local target = if reduced then nil else WaveTubes.pipCentre(card.index, p.root)
		if target then
			local origin = centreIn(p.stamp, p.root)
			card.x0, card.y0 = origin.X, origin.Y
			card.x2, card.y2 = target.X, target.Y
			card.cx = (origin.X + target.X) / 2
			card.cy = (origin.Y + target.Y) / 2 - WAVE.SparkArc
			card.spark = "flying"
			spark.Position = UDim2.fromOffset(origin.X, origin.Y)
			spark.Visible = true
		end
	end
	if card.spark ~= "flying" then
		return
	end
	if reduced then
		card.spark = "skipped"
		spark.Visible = false
		return
	end
	local a = UiMotion.ease.inQuad(UiMotion.alpha(t - WAVE.SparkAt, WAVE.SparkTime))
	local u = 1 - a
	spark.Position = UDim2.fromOffset(
		u * u * card.x0 + 2 * u * a * card.cx + a * a * card.x2,
		u * u * card.y0 + 2 * u * a * card.cy + a * a * card.y2
	)
end

-- ── the two cards, frame by frame ───────────────────────────────────────────

local function stepSlam(p: Parts, dt: number)
	local t = card.clock
	local reduced = UiMotion.isReduced()
	local keep = 1 - leaving(card.outTime)

	-- 0.00: the slab is down on the first frame, and the tape is pulled across over TapeIn.
	setFrameAlpha(p.slab, 1 - (1 - WAVE.SlabAlpha) * keep)
	local across = UiMotion.ease.outQuad(UiMotion.alpha(t, WAVE.TapeIn))
		* (1 - UiMotion.ease.inQuad(leaving(card.tapeOut)))
	for _, tape in p.tapes do
		drawTape(tape, across, reduced)
	end

	-- 0.08: the title stamps down from oversized, overshooting a hair on outBack.
	if t >= WAVE.TitleAt then
		local since = t - WAVE.TitleAt
		setTextAlpha(p.title, 1 - UiMotion.alpha(since, TITLE_FADE) * keep)
		local size = if reduced
			then 1
			else UiMotion.lerp(
				WAVE.TitleFrom,
				1,
				UiMotion.ease.outBack(UiMotion.alpha(since, WAVE.TitleTime))
			)
		setScale(p.posterScale, size)
		-- 0.24: it lands, and the card drops LandDrop and comes back up. Shake-gated.
		if not card.landed and since >= WAVE.TitleTime then
			card.landed = true
			p.posterJolt:kickPattern(LAND_JOLT, WAVE.LandTime)
		end
	end
	local jolt = p.posterJolt:step(dt)
	if jolt ~= card.jolt then
		card.jolt = jolt
		p.poster.Position = UDim2.new(0.5, 0, 0.5, jolt)
	end

	--[[ 0.22: the subtitle types on under it — from typeAt, which a folded boss
	     line moves later so the new line types from its first letter. ]]
	if t >= WAVE.SubtitleAt then
		setTextAlpha(p.subtitle, 1 - keep)
		UiMotion.typeOn(p.subtitle, t - card.typeAt, WAVE.TypeRate, card.typed)
	end
end

local function stepCleared(p: Parts, dt: number)
	local t = card.clock
	local reduced = UiMotion.isReduced()
	local keep = 1 - leaving(card.outTime)

	-- 0.00: WAVE N. A full clear punches it in from ClearedTitleFrom.
	setTextAlpha(p.waveTitle, 1 - UiMotion.alpha(t, MOTION.FastIn) * keep)
	p.wavePunch:step(dt)

	-- 0.10: the stamp comes down, accelerating into the page.
	if t >= WAVE.StampAt then
		local since = t - WAVE.StampAt
		local shown = if reduced then UiMotion.alpha(since, FEEL.ReducedFade) else 1
		local from = if card.full then WAVE.StampFrom else WAVE.StampFromShort
		local size = if reduced
			then 1
			else UiMotion.lerp(from, 1, UiMotion.ease.inQuad(UiMotion.alpha(since, WAVE.StampTime)))
		local alpha = 1 - shown * keep
		setTextAlpha(p.stampText, alpha)
		setStrokeAlpha(p.stampStroke, alpha)
		setScale(p.stampScale, size)
	end

	-- 0.22: it hits. A full clear thuds and is heard; a short one is silent.
	if not card.impact and t >= WAVE.StampAt + WAVE.StampTime then
		card.impact = true
		if card.full then
			p.clearedJolt:kickPattern(THUD_JOLT, THUD_TIME)
			UiSound.play(CUE.Stamp)
		end
	end
	local jolt = p.clearedJolt:step(dt)
	if jolt ~= card.jolt then
		card.jolt = jolt
		p.cleared.Position = UDim2.new(0.5, 0, 0.5, jolt)
	end

	stepSpark(p, t, reduced)

	--[[ 0.30: the tally — once the snapshot that follows the breather is in, or
	     at TallyWait without it, in which case the money rolls alone. Never on
	     a card with no books to show (see cleared). ]]
	if card.tally and not card.tallying and t >= WAVE.TallyAt then
		if card.killsWanted and t >= WAVE.TallyWait then
			card.killsWanted = false
		end
		if not card.killsWanted then
			startTally(p)
		end
	end
	if card.tallying then
		local killsCount = card.killsCount
		if killsCount then
			killsCount:step(dt)
		end
		local moneyCount = card.moneyCount
		if moneyCount then
			moneyCount:step(dt)
		end
		if card.kills and card.xp then
			p.xpCount:step(dt)
		end
		setTextAlpha(p.kills, 1 - keep)
		setTextAlpha(p.money, 1 - keep)
		setTextAlpha(p.xp, 1 - keep)
	end

	-- 1.15: the verdict. NO ONE DOWN is stamped on a full clear; anything else just appears.
	if card.downs >= 0 and t >= WAVE.NoneDownAt then
		if not card.downShown then
			card.downShown = true
			if card.full and card.downs == 0 then
				p.downPunch:kick(WAVE.NoneDownPunch, WAVE.NoneDownTime)
				UiSound.play(CUE.Stamp)
			end
		end
		setTextAlpha(p.down, 1 - keep)
	end
	p.downPunch:step(dt)

	if card.slabbed then
		setFrameAlpha(p.slab, 1 - (1 - WAVE.SlabAlpha) * keep)
	end
end

local function stepLockup(p: Parts, dt: number)
	local t = card.clock
	local reduced = UiMotion.isReduced()
	-- 2.20 to 2.50: everything goes together.
	local keep = 1 - leaving(card.outTime)

	-- 0.00: the slab cuts in on the first frame. Under Reduce Motion it fades up.
	local slab = if reduced then UiMotion.alpha(t, FEEL.ReducedFade) else 1
	setFrameAlpha(p.slab, 1 - (1 - WAVE.LockupSlabAlpha) * slab * keep)

	--[[ 0.10: LAST lands, and LIGHT strikes on StrikeSafe — on-edges at 0.10,
	     0.42 and 0.82, a TubeStrike tick on each. From 0.82, when the strike
	     is done, LIGHT hangs on the title's failing tube instead. Under Reduce
	     Motion the strike is a plain fade and LIGHT then holds steady. ]]
	if t >= WAVE.LockupLightAt then
		local since = t - WAVE.LockupLightAt
		local landed = if reduced then UiMotion.alpha(since, FEEL.ReducedFade) else 1
		setTextAlpha(p.lockLast, 1 - landed * keep)
		local lit = UiMotion.strikeAt(since, FEEL.StrikeSafe)
		card.heard = UiMotion.strikeTicks(since, FEEL.StrikeSafe, CUE.TubeStrike, card.heard)
		if not reduced and t >= WAVE.ChainAt then
			lit = 1 - lockFlicker:alphaAt(t)
		end
		setTextAlpha(p.lockLight, 1 - lit * keep)
	end

	-- 0.82: the pips re-strike behind it, left to right, and settle dim.
	if not card.chained and t >= WAVE.ChainAt then
		card.chained = true
		WaveTubes.chain()
	end

	--[[ 0.90: the wave's word, in red, punched in from SurvivePunch. Stepped
	     before it is kicked, so the frame it lands on shows the whole punch. ]]
	p.wordPunch:step(dt)
	if t >= WAVE.SurviveAt then
		if not card.worded then
			card.worded = true
			p.wordPunch:kick(WAVE.SurvivePunch)
		end
		local shown = if reduced then UiMotion.alpha(t - WAVE.SurviveAt, FEEL.ReducedFade) else 1
		setTextAlpha(p.lockWord, 1 - shown * keep)
	end
end

--[[ How much of a length of tape is there from one end to the other. It runs out
     over the last twentieth: it is 640 px of tape across a wider screen, and an
     end cut straight off is the end of a box. ]]
local TAPE_ENDS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.07, 0),
	NumberSequenceKeypoint.new(0.93, 0),
	NumberSequenceKeypoint.new(1, 1),
})

local function buildTape(parent: Frame, name: string, tone: Color3?): Frame
	local band = Widgets.hazardBand(parent, name, WAVE.TapeHeight, tone)
	band.Size = UDim2.fromScale(1, 1)
	local stripes = band:FindFirstChildOfClass("UIGradient")
	if stripes then
		stripes.Transparency = TAPE_ENDS
	end
	return band
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[ Builds both cards, hidden, into WaveController's scaled layer, centred on
     the focal point `focusY` the countdown shares with them. Called once. ]]
function WaveFx.build(root: Frame, focusY: number)
	local group = Widgets.frame(root, "WaveFx", COLOR.Background, 1)
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Position = UDim2.fromScale(0.5, focusY)
	group.Size = UDim2.new(1, 0, 0, CARD_HEIGHT)
	-- Over the round block and the countdown: on a phone the top tape crosses the block's last line.
	group.ZIndex = 2
	group.Visible = false

	--[[ The slab: Background at SlabAlpha, the full width of the screen. On a
	     desktop it is a dark band the poster sits on; on a phone it is the thing
	     standing between the poster and the boss bar, objective and event strip
	     it lands on. Every card sizes it for itself, so it stands in a frame
	     that goes past the safe area to the glass at both ends, and is as wide
	     as that: a band that stops at a phone's notch is a box. ]]
	local ground = Widgets.frame(group, "Ground", COLOR.Background, 1)
	ground.Size = UDim2.fromScale(1, 1)
	SafeArea.cover(ground, { left = true, right = true })
	local slab = Widgets.frame(ground, "Slab", COLOR.Background, 1)
	slab.AnchorPoint = Vector2.new(0.5, 0.5)
	slab.Position = CENTRE
	slab.Size = UDim2.new(1, 0, 0, CARD_HEIGHT)
	slab.ZIndex = 1

	local tapes: { Tape } = {}
	for index, side in { -1, 1 } do
		local holder = Widgets.frame(group, if side < 0 then "TapeTop" else "TapeBottom", COLOR.Background, 1)
		-- Above the card and below it, outside its box, so the title never sits on tape.
		holder.AnchorPoint = Vector2.new(0.5, if side < 0 then 1 else 0)
		holder.Position = UDim2.fromScale(0.5, if side < 0 then 0 else 1)
		holder.Size = UDim2.fromOffset(WAVE.TapeWidth, WAVE.TapeHeight)
		holder.ClipsDescendants = true
		holder.ZIndex = 2

		local slider = Widgets.frame(holder, "Slider", COLOR.Background, 1)
		slider.Size = UDim2.fromScale(1, 1)

		--[[ Both colours are built here, once, and a poster shows one of them:
		     the yellow tape, or Danger on a boss wave. Re-tinting one band would
		     mean rebuilding its stripe sequence every poster. ]]
		local caution = buildTape(slider, "Caution")
		local danger = buildTape(slider, "Danger", COLOR.Danger)
		danger.Visible = false

		tapes[index] = {
			holder = holder,
			slider = slider,
			caution = caution,
			danger = danger,
			band = caution,
			side = side,
			x = math.huge,
			alpha = -1,
		}
	end

	-- ── the poster ──
	local poster = Widgets.frame(group, "Poster", COLOR.Background, 1)
	poster.AnchorPoint = Vector2.new(0.5, 0.5)
	poster.Position = CENTRE
	poster.Size = UDim2.fromScale(1, 1)
	poster.ZIndex = 3

	local posterScale = Instance.new("UIScale")
	posterScale.Parent = poster

	--[[ "SOMETHING IS CALLING THEM" is twenty-five characters at Display size. It
	     fits a desktop frame and does not fit a phone, so the title shrinks to
	     fit, down to Heading, rather than running off both edges. ]]
	local title = Widgets.label(poster, "Title", FONT.Display, TEXT.Display, COLOR.TextPrimary)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = CENTRE
	title.Size = UDim2.new(1, -LAYOUT.ScreenMargin * 2, 0, TITLE_HEIGHT)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextScaled = true
	local titleBounds = Instance.new("UITextSizeConstraint")
	titleBounds.MaxTextSize = TEXT.Display
	titleBounds.MinTextSize = TEXT.Heading
	titleBounds.Parent = title

	local subtitle = Widgets.label(poster, "Subtitle", FONT.Heading, TEXT.Large, COLOR.TextSecondary)
	subtitle.AnchorPoint = Vector2.new(0.5, 1)
	subtitle.Position = UDim2.fromScale(0.5, 1)
	subtitle.Size = UDim2.new(1, -LAYOUT.ScreenMargin * 2, 0, SUBTITLE_HEIGHT)
	subtitle.TextXAlignment = Enum.TextXAlignment.Center
	subtitle.TextScaled = true
	local subtitleBounds = Instance.new("UITextSizeConstraint")
	subtitleBounds.MaxTextSize = TEXT.Large
	subtitleBounds.MinTextSize = TEXT.Small
	subtitleBounds.Parent = subtitle

	-- ── the cleared card ──
	local cleared = Widgets.frame(group, "Cleared", COLOR.Background, 1)
	cleared.AnchorPoint = Vector2.new(0.5, 0.5)
	cleared.Position = CENTRE
	cleared.Size = UDim2.fromScale(1, 1)
	cleared.ZIndex = 3

	local waveTitle = Widgets.label(cleared, "Wave", FONT.Display, TEXT.Display, COLOR.TextPrimary)
	waveTitle.AnchorPoint = Vector2.new(0.5, 0.5)
	waveTitle.TextXAlignment = Enum.TextXAlignment.Center
	local waveScale = Instance.new("UIScale")
	waveScale.Parent = waveTitle

	--[[ CLEARED: the stencil word in a 2 px line with round corners, both in the
	     accent, tipped StampRotation degrees the way a rubber stamp never quite
	     lands level. Its width is the word's, measured once. ]]
	local stampWidth = textWidth("CLEARED", FONT.Stencil, TEXT.Heading) + STAMP_PAD * 2
	local stamp = Widgets.frame(cleared, "Stamp", COLOR.Background, 1)
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	stamp.Size = UDim2.fromOffset(stampWidth, TEXT.Heading + 8)
	stamp.Rotation = WAVE.StampRotation
	local stampStroke = Widgets.edge(stamp, UITheme.Shape.Row, COLOR.Accent, 2)
	local stampText = Widgets.label(stamp, "Word", FONT.Stencil, TEXT.Heading, COLOR.Accent)
	stampText.Size = UDim2.fromScale(1, 1)
	stampText.TextXAlignment = Enum.TextXAlignment.Center
	stampText.Text = "CLEARED"
	local stampScale = Instance.new("UIScale")
	stampScale.Parent = stamp

	local kills = Widgets.label(cleared, "Kills", FONT.Numeric, TEXT.Large, COLOR.TextPrimary)
	kills.AnchorPoint = Vector2.new(0.5, 0.5)
	kills.TextXAlignment = Enum.TextXAlignment.Right

	local money = Widgets.label(cleared, "Money", FONT.Numeric, TEXT.Large, COLOR.Accent)
	money.AnchorPoint = Vector2.new(0.5, 0.5)
	money.TextXAlignment = Enum.TextXAlignment.Left

	-- A step dimmer than the kills and the money: not banked until the round ends. See the header.
	local xp = Widgets.label(cleared, "Xp", FONT.Numeric, TEXT.Large, COLOR.TextSecondary)
	xp.AnchorPoint = Vector2.new(0.5, 0.5)
	xp.TextXAlignment = Enum.TextXAlignment.Left
	xp.Visible = false

	local down = Widgets.label(cleared, "Down", FONT.Stencil, TEXT.Heading, COLOR.AccentBright)
	down.AnchorPoint = Vector2.new(0.5, 0.5)
	down.TextXAlignment = Enum.TextXAlignment.Center
	local downScale = Instance.new("UIScale")
	downScale.Parent = down

	--[[ ── the Last Light lockup ──
	     The menu's FADING / LIGHT, side by side: LAST in white, LIGHT in the
	     accent, both in the stencil face, with the wave's word under them in
	     red. Sizes and places are set per lockup, for the screen it lands on. ]]
	local lockup = Widgets.frame(group, "Lockup", COLOR.Background, 1)
	lockup.AnchorPoint = Vector2.new(0.5, 0.5)
	lockup.Position = CENTRE
	lockup.Size = UDim2.fromScale(1, 1)
	lockup.ZIndex = 3
	lockup.Visible = false

	local lockLast = Widgets.label(lockup, "Last", FONT.Stencil, TEXT.Title, COLOR.TextPrimary)
	lockLast.AnchorPoint = Vector2.new(0.5, 0.5)
	lockLast.TextXAlignment = Enum.TextXAlignment.Center
	lockLast.Text = "LAST"

	local lockLight = Widgets.label(lockup, "Light", FONT.Stencil, TEXT.Title, COLOR.Accent)
	lockLight.AnchorPoint = Vector2.new(0.5, 0.5)
	lockLight.TextXAlignment = Enum.TextXAlignment.Center
	lockLight.Text = "LIGHT"

	local lockWord = Widgets.label(lockup, "Word", FONT.Stencil, TEXT.Heading, COLOR.Danger)
	lockWord.AnchorPoint = Vector2.new(0.5, 0.5)
	lockWord.TextXAlignment = Enum.TextXAlignment.Center
	local wordScale = Instance.new("UIScale")
	wordScale.Parent = lockWord

	--[[ The spark lives in the layer itself rather than in either card: it
	     leaves the focal point and lands in the round block at the top of the
	     screen, and only the layer contains both. Over everything here. ]]
	local spark = Widgets.frame(root, "WaveSpark", COLOR.AccentBright, 0)
	spark.AnchorPoint = Vector2.new(0.5, 0.5)
	spark.Size = UDim2.fromOffset(WAVE.SparkSize, WAVE.SparkSize)
	spark.ZIndex = 4
	spark.Visible = false
	Widgets.round(spark)

	local outCubic = UiMotion.ease.outCubic
	parts = {
		root = root,
		group = group,
		slab = slab,
		tapes = tapes,
		poster = poster,
		posterScale = posterScale,
		title = title,
		subtitle = subtitle,
		cleared = cleared,
		waveTitle = waveTitle,
		stamp = stamp,
		stampStroke = stampStroke,
		stampText = stampText,
		stampScale = stampScale,
		stampWidth = stampWidth,
		kills = kills,
		money = money,
		xp = xp,
		down = down,
		spark = spark,
		posterJolt = UiMotion.Shake.new(),
		clearedJolt = UiMotion.Shake.new(),
		wavePunch = UiMotion.Punch.new(waveScale),
		downPunch = UiMotion.Punch.new(downScale),
		killsLoud = UiMotion.CountUp.new(kills, killsText, { tick = CUE.CountTick, ease = outCubic }),
		killsQuiet = UiMotion.CountUp.new(kills, killsText, { ease = outCubic }),
		moneyLoud = UiMotion.CountUp.new(money, moneyText, { tick = CUE.CountTick, ease = outCubic }),
		moneyQuiet = UiMotion.CountUp.new(money, moneyText, { ease = outCubic }),
		xpCount = UiMotion.CountUp.new(xp, xpText, { ease = outCubic }),
		focusY = focusY,
		lockup = lockup,
		lockLast = lockLast,
		lockLight = lockLight,
		lockWord = lockWord,
		wordPunch = UiMotion.Punch.new(wordScale),
	}
end

-- The clears that get the whole ceremony. See UITheme.WaveFx.FullClears.
function WaveFx.isFullClear(index: number): boolean
	return table.find(WAVE.FullClears, index) ~= nil
end

--[[ A wave has started: open its books. Called for every wave start, whether or
     not a poster gets to show, because the tally at the end of it needs the
     baseline either way. ]]
function WaveFx.beginWave(index: number)
	ledger.index = index
	ledger.open = true
	ledger.baseline = nil
	ledger.xpBase = nil
	ledger.wantBaseline = true
	ledger.earned = 0
	table.clear(ledger.downed)
	ledger.downs = 0
end

--[[ A StatsUpdated snapshot: {[playerName] = {kills = n, ...}}, the shape
     StatsService:snapshot builds. The first after a wave starts is its
     baseline; the first after its breather is its end.

     The XP is read off the same two rows through ProgressionConfig.fieldXp,
     the function the round's payout uses, with no waves in it (0): the
     difference is the wave's kills, specials, bosses, headshots and revives,
     and the wave's own WaveReached is added once on top, because reaching it is
     what that part of the payout pays for. Taken only where a kill count is,
     so the two always come from one pair of snapshots. ]]
function WaveFx.noteStats(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local row = payload[player.Name]
	local total = if typeof(row) == "table" then tonumber(row.kills) else nil
	if ledger.wantBaseline then
		ledger.wantBaseline = false
		ledger.baseline = total
		ledger.xpBase = if total then ProgressionConfig.fieldXp(row, 0) else nil
	end
	if card.kind == "cleared" and card.killsWanted then
		card.killsWanted = false
		local baseline = card.baseline
		if total and baseline then
			card.kills = math.max(math.floor(total - baseline), 0)
			local xpBase = card.xpBase
			if xpBase then
				card.xp = math.max(ProgressionConfig.fieldXp(row, 0) - xpBase, 0)
					+ (if card.paysWave == false then 0 else ProgressionConfig.Xp.WaveReached)
			end
		end
	end
end

--[[ Money arriving: ProfileController.earned's amount. If the tally is already
     rolling, the roll bends toward the new total; if it has finished, the new
     total simply lands. ]]
function WaveFx.noteEarned(amount: number)
	if typeof(amount) ~= "number" or amount <= 0 then
		return
	end
	ledger.earned += amount
	local p = parts
	local count = card.moneyCount
	if p and card.kind == "cleared" and card.tallying and count then
		count:retarget(ledger.earned)
		local text = moneyText(ledger.earned)
		if text ~= card.moneyText then
			card.moneyText = text
			layoutTally(p)
		end
	end
end

--[[ A SurvivorStateChanged payload, {player, state, previousState}. Anybody
     going down, over the edge or out between the wave starting and its
     breather is counted, once however many times it happens to them. ]]
function WaveFx.noteSurvivorState(payload: any)
	if not ledger.open or typeof(payload) ~= "table" then
		return
	end
	local who = payload.player
	local now = payload.state
	if typeof(who) ~= "Instance" then
		return
	end
	if
		now == Enums.SurvivorState.Incapacitated
		or now == Enums.SurvivorState.LedgeHanging
		or now == Enums.SurvivorState.Dead
	then
		if not ledger.downed[who] then
			ledger.downed[who] = true
			ledger.downs += 1
		end
	end
end

--[[
	TAPE SLAM. `tone` is "boss" for a wave with bosses in it — red tape, red
	title — and anything else for the yellow. Returns whether the poster is
	showing, which is what tells WaveController to cut the countdown.
]]
function WaveFx.slam(title: string, subtitle: string, tone: string): boolean
	local p = parts
	if not p or title == "" then
		return false
	end
	finish(p)
	if not claim(WAVE.StartTotal) then
		return false
	end
	local boss = tone == "boss"
	local reduced = UiMotion.isReduced()
	table.clear(written)

	card.kind = "slam"
	card.clock = 0
	card.outAt = WAVE.StartTotal - WAVE.TapeOut
	card.outTime = MOTION.FastOut
	card.tapeOut = WAVE.TapeOut
	card.endAt = math.max(WAVE.StartTotal, card.outAt + MOTION.FastOut)
	card.jolt = 0
	card.landed = false
	card.boss = boss
	card.folded = false

	p.title.Text = string.upper(title)
	-- The longest of them ran under the pad's first button on a phone.
	local screen = TouchLayout.now()
	local _, _, half = TouchLayout.stripFloor(screen)
	local pad = screen.short and screen.touch
	p.title.TextScaled = not pad
	if pad then
		p.title.TextSize = TouchLayout.fitText(p.title.Text, FONT.Display, half * 2, TEXT.Display, TEXT.Body)
	end
	p.title.TextColor3 = if boss then COLOR.Danger else COLOR.TextPrimary
	p.title.TextTransparency = 1
	local line = string.upper(subtitle)
	p.subtitle.Text = line
	p.subtitle.Visible = line ~= ""
	-- Put back every poster: the last one may have folded a boss line in its tier's colour.
	p.subtitle.TextColor3 = COLOR.TextSecondary
	p.subtitle.TextTransparency = 1
	p.subtitle.MaxVisibleGraphemes = 0
	card.typed = utf8.len(line) or #line
	card.typeAt = WAVE.SubtitleAt
	p.posterScale.Scale = if reduced then 1 else WAVE.TitleFrom
	p.poster.Position = CENTRE
	p.poster.Visible = true
	p.cleared.Visible = false
	p.lockup.Visible = false

	--[[ On a phone the tape is shorter and thinner: 640 pixels of it runs off
	     both sides of a screen that is only about a thousand wide. ]]
	local compact = Stage.isCompact()
	local tapeWidth = if compact then WAVE.TapeWidthCompact else WAVE.TapeWidth
	local tapeHeight = if compact then WAVE.TapeHeightCompact else WAVE.TapeHeight
	for _, tape in p.tapes do
		tape.holder.Size = UDim2.fromOffset(tapeWidth, tapeHeight)
		tape.band = if boss then tape.danger else tape.caution
		tape.caution.Visible = not boss
		tape.danger.Visible = boss
		tape.x = math.huge
		tape.alpha = -1
		drawTape(tape, 0, reduced)
		tape.holder.Visible = true
	end
	p.slab.Size = UDim2.new(1, 0, 0, CARD_HEIGHT + tapeHeight * 2)
	p.slab.BackgroundTransparency = 1
	p.slab.Visible = true
	p.group.Visible = true
	return true
end

--[[
	MARQUEE's fold: the boss card's line, said by the poster instead.

	A boss wave releases its first boss on the poster's own frame (RoundService's
	_enterWave), so the boss card would land on top of a poster that is already
	shouting about that boss — the same news twice, in two places, at once. So
	the poster takes it. Its subtitle is re-typed from its first letter as
	`text` ("TANK · BURN IT AND KEEP SHOOTING."), in `color`, the boss's tier colour,
	and MarqueeController shows no card.

	Only a boss poster, only inside Marquee.FoldWindow of it going up, once a
	poster, and never one that has been cut or has started to leave: a line
	typed into a poster on its way out is a line nobody reads, and the card can
	still say it properly. The Last Light lockup is not a poster and never takes
	one. Returns whether the line was taken.
]]
function WaveFx.foldBossLine(text: string, color: Color3): boolean
	local p = parts
	if not p or card.kind ~= "slam" or not card.boss or card.folded or text == "" then
		return false
	end
	if card.clock > MARQUEE.FoldWindow or card.clock >= card.outAt then
		return false
	end
	if Stage.state(card.ticket) ~= "go" then
		return false
	end
	card.folded = true
	local line = string.upper(text)
	p.subtitle.Text = line
	p.subtitle.TextColor3 = color
	p.subtitle.Visible = true
	p.subtitle.MaxVisibleGraphemes = 0
	card.typed = utf8.len(line) or #line
	--[[ Typed from now if the old line had already started, or at SubtitleAt if
	     it had not — a fold on the poster's first frame, which is when a boss
	     wave's first boss lands, looks as if the poster had always said it. ]]
	card.typeAt = math.max(card.clock, WAVE.SubtitleAt)
	return true
end

--[[
	CLEAR STAMP for wave `index`. `full` is the whole ceremony (see
	isFullClear). Returns whether the card is showing.

	`personal` false is a card with no books on it: WAVE N, CLEARED and the
	spark into the tube, and no tally, no money and no verdict. WaveController
	passes it for a viewer on the infected side in Versus, for whom the
	survivors' kills are not theirs and NO ONE DOWN is their own side failing.
	Left out, it is true.

	The wave's books close here whether or not it is, and the downs are frozen:
	somebody going down in the breather is next wave's news.
]]
function WaveFx.cleared(index: number, full: boolean, personal: boolean?, paysWave: boolean?): boolean
	local seen = ledger.open and ledger.index == index
	ledger.open = false
	ledger.wantBaseline = false
	local books = personal ~= false

	local p = parts
	if not p then
		return false
	end
	finish(p)
	local hold = if full then WAVE.ClearedHold else WAVE.ClearedHoldShort
	if not claim(hold + MOTION.FastOut) then
		-- No card, so no spark: the tube it would have lit comes on as it stands.
		WaveTubes.settle()
		return false
	end
	table.clear(written)

	card.kind = "cleared"
	card.clock = 0
	card.index = index
	-- Whether the round pays this wave's WaveReached: not in Campaign's overtime, whose stage stays put.
	card.paysWave = paysWave ~= false
	card.full = full
	card.tally = books
	card.outAt = hold
	card.outTime = MOTION.FastOut
	card.tapeOut = MOTION.FastOut
	card.endAt = hold + MOTION.FastOut
	card.jolt = 0
	--[[ The slab goes down only where the card would land on the TopStack —
	     the boss bar, the objective, the event strip and a spectator's card,
	     drawn on the HUD's layer under this one, which WAVE 9 and its stamp
	     print straight through with nothing between them. That is a question
	     about where the stack ends as the card goes up, not about the screen
	     being a phone: boss bar, objective and event together run to 215,
	     the card's top is 0.30 of the height less half the card, and the two
	     meet on every screen under about 883 — of which the phone test only
	     slabbed the ones under 620. Asked once, here, so a card never grows
	     a slab halfway through its hold; a layer with no size yet gets one.
	     Nothing on this card is sized for a phone, so its sizes do not move
	     with it. ]]
	local height = p.root.AbsoluteSize.Y / ScaleLayer.getFactor()
	card.slabbed = height <= 0 or p.focusY * height - CARD_HEIGHT / 2 < TopStack.bottom()
	card.impact = false
	card.spark = "waiting"
	card.baseline = if seen and books then ledger.baseline else nil
	card.xpBase = if seen and books then ledger.xpBase else nil
	card.killsWanted = card.baseline ~= nil
	card.kills = nil
	card.xp = nil
	card.downs = if seen and books then ledger.downs else -1
	card.tallying = false
	card.killsCount = nil
	card.moneyCount = nil
	card.downShown = false

	-- WAVE N and the stamp beside it, centred together as one line.
	local heading = string.format("WAVE %d", index)
	local titleWidth = textWidth(heading, FONT.Display, TEXT.Display)
	local left = -(titleWidth + STAMP_GAP + p.stampWidth) / 2
	p.waveTitle.Text = heading
	p.waveTitle.TextTransparency = 1
	p.waveTitle.Size = UDim2.fromOffset(titleWidth, TITLE_HEIGHT)
	p.waveTitle.Position = UDim2.new(0.5, left + titleWidth / 2, 0, TITLE_HEIGHT / 2)
	if full then
		p.wavePunch:kick(WAVE.ClearedTitleFrom, WAVE.ClearedTitleTime)
	else
		p.wavePunch:settle()
	end

	p.stamp.Position = UDim2.new(0.5, left + titleWidth + STAMP_GAP + p.stampWidth / 2, 0, TITLE_HEIGHT / 2)
	p.stampText.TextTransparency = 1
	p.stampStroke.Transparency = 1
	p.stampScale.Scale = if full then WAVE.StampFrom else WAVE.StampFromShort

	p.kills.TextTransparency = 1
	p.kills.Visible = false
	p.xp.TextTransparency = 1
	p.xp.Visible = false
	p.money.TextTransparency = 1

	--[[ The verdict's words are known now, so the tally line can be laid out
	     around them before it starts rolling; it is revealed at NoneDownAt. ]]
	local none = card.downs == 0
	p.down.Text = if card.downs < 0
		then ""
		elseif none then "NO ONE DOWN"
		else string.format("%d DOWN", card.downs)
	p.down.Font = if none then FONT.Stencil else FONT.Heading
	p.down.TextSize = if none then TEXT.Heading else TEXT.Small
	p.down.TextColor3 = if none then COLOR.AccentBright else COLOR.TextSecondary
	p.down.TextTransparency = 1
	p.down.Visible = false
	p.downPunch:settle()

	p.cleared.Position = CENTRE
	p.cleared.Visible = true
	p.poster.Visible = false
	p.lockup.Visible = false
	for _, tape in p.tapes do
		tape.holder.Visible = false
	end
	-- No tape on this one, and the slab only where the card would otherwise print over the TopStack.
	p.slab.Size = UDim2.new(1, 0, 0, CARD_HEIGHT)
	p.slab.BackgroundTransparency = 1
	p.slab.Visible = card.slabbed
	p.spark.Visible = false
	p.group.Visible = true
	return true
end

--[[
	LAST LIGHT: the last wave's lockup, in the poster's place. `word` is the
	wave's announcement — SURVIVE — and `clearTop` the round block's bottom edge
	in reference px, which the slab must never reach. Returns whether the
	lockup is showing, which is what tells WaveController to cut the countdown.

	Holds Focus at LastLight priority for LockupTotal, cutting anything below
	it. If Stage will not give it the band — only another lockup could be
	holding it — the pips still settle into the last wave's dim row, so the
	fuse is the one thing lit in the row either way. A boss poster's fold never
	lands here: this card's kind is not a slam.
]]
function WaveFx.lockup(word: string, clearTop: number): boolean
	local p = parts
	if not p then
		return false
	end
	finish(p)
	if not claim(WAVE.LockupTotal, MOMENT.Priority.LastLight) then
		WaveTubes.chain(true)
		return false
	end
	table.clear(written)

	card.kind = "lockup"
	card.clock = 0
	card.outAt = WAVE.LockupHold
	card.outTime = WAVE.LockupFade
	card.tapeOut = WAVE.LockupFade
	card.endAt = WAVE.LockupTotal
	card.jolt = 0
	card.boss = false
	card.folded = false
	card.heard = 0
	card.chained = false
	card.worded = false
	-- No dip until LOCKUP_DIP_AT, on the lockup's own clock. See that constant.
	lockFlicker.endsAt = 0
	lockFlicker.nextAt = LOCKUP_DIP_AT

	--[[ The slab: LockupSlab tall, but never so tall that it reaches the round
	     block above it — 2 x (0.30 x 520 - 94 - 4) = 116 on a 520 px phone.
	     Worked out on every screen; anything taller than a phone simply comes
	     out at the full 140. The type is sized to whatever slab it gets. ]]
	local slab = WAVE.LockupSlab
	local height = p.root.AbsoluteSize.Y / ScaleLayer.getFactor()
	if height > 0 then
		slab = math.clamp(2 * (p.focusY * height - clearTop - LOCKUP_CLEARANCE), 0, WAVE.LockupSlab)
	end
	local largest = if Stage.isCompact() then TEXT.Display else TEXT.Title
	local titleSize = math.clamp(math.floor(slab * LOCKUP_TITLE_SHARE), TEXT.Large, largest)
	local wordSize = math.clamp(math.floor(slab * LOCKUP_WORD_SHARE), TEXT.Small, TEXT.Heading)

	-- The logo and the word under it, centred together on the focal point.
	local line = string.upper(word)
	local total = titleSize + (if line ~= "" then LOCKUP_GAP + wordSize else 0)
	local titleY = -total / 2 + titleSize / 2
	local wordY = -total / 2 + titleSize + LOCKUP_GAP + wordSize / 2

	-- LAST and LIGHT side by side, the pair centred, each as wide as its own word.
	local lastWidth = textWidth("LAST", FONT.Stencil, titleSize)
	local lightWidth = textWidth("LIGHT", FONT.Stencil, titleSize)
	local across = lastWidth + titleSize * LOCKUP_SPACE + lightWidth
	p.lockLast.TextSize = titleSize
	p.lockLast.Size = UDim2.fromOffset(lastWidth, titleSize)
	p.lockLast.Position = UDim2.new(0.5, -across / 2 + lastWidth / 2, 0.5, titleY)
	p.lockLast.TextTransparency = 1
	p.lockLight.TextSize = titleSize
	p.lockLight.Size = UDim2.fromOffset(lightWidth, titleSize)
	p.lockLight.Position = UDim2.new(0.5, across / 2 - lightWidth / 2, 0.5, titleY)
	p.lockLight.TextTransparency = 1

	p.lockWord.Text = line
	p.lockWord.TextSize = wordSize
	p.lockWord.Size = UDim2.new(1, -LAYOUT.ScreenMargin * 2, 0, wordSize)
	p.lockWord.Position = UDim2.new(0.5, 0, 0.5, wordY)
	p.lockWord.TextTransparency = 1
	p.lockWord.Visible = line ~= ""
	p.wordPunch:settle()

	p.lockup.Visible = true
	p.poster.Visible = false
	p.cleared.Visible = false
	for _, tape in p.tapes do
		tape.holder.Visible = false
	end
	p.slab.Size = UDim2.new(1, 0, 0, slab)
	p.slab.BackgroundTransparency = 1
	p.slab.Visible = true
	p.spark.Visible = false
	p.group.Visible = true
	return true
end

--[[ Advances whichever card is up. Returns whether one is: WaveController's
     countdown waits for this to be false before it takes the focal point. ]]
function WaveFx.step(dt: number): boolean
	local p = parts
	if not p or card.kind == "none" then
		return false
	end
	local answer = Stage.state(card.ticket)
	if answer == "wait" then
		return true
	end
	if answer ~= "go" and answer ~= "cut" then
		-- Dropped, or Stage took the band back after Grace: gone, now.
		finish(p)
		return false
	end
	if answer == "cut" and card.outAt > card.clock then
		-- Something that outranks this has the band. Out within FastOut.
		card.outAt = card.clock
		card.outTime = MOTION.FastOut
		card.tapeOut = MOTION.FastOut
		card.endAt = card.clock + MOTION.FastOut
	end
	card.clock += dt
	if card.kind == "slam" then
		stepSlam(p, dt)
	elseif card.kind == "lockup" then
		stepLockup(p, dt)
	else
		stepCleared(p, dt)
	end
	if card.clock >= card.endAt then
		finish(p)
		return false
	end
	return true
end

-- The frame the card that is up is drawn in, or nil while none is. See WaveController:getCardBand.
function WaveFx.getCard(): Frame?
	local p = parts
	return if p and card.kind ~= "none" and p.group.Visible then p.group else nil
end

--[[ Takes down whatever is up, at once, and gives the band back. For the
     cinematic, since the end of a round takes the whole screen in one frame, and
     for the main menu, under which a card would only be heard. ]]
function WaveFx.clear()
	local p = parts
	if p then
		finish(p)
	end
end

return WaveFx
