--!nonstrict
--[[
	BossBarController — how much is left of the thing in front of you.

	A Common dies in one shot and a special dies in a magazine, so neither needs
	a number: you find out by shooting it. A Tank does not work that way. Four
	thousand health is thirty seconds of a whole team's output, and the finale's
	Apex Tank is twelve thousand — a minute and a half in which the only feedback
	the game gave was that it had not fallen over yet.

	That is the difference between a hard fight and an unreadable one. A team
	that cannot see progress cannot make the decision the fight is actually
	about: keep shooting, or break off and pick somebody up. So this draws the
	one bar, and only for the one creature that has earned it.

	── ONLY TANKS ──────────────────────────────────────────────────────────────
	Not the Witch, deliberately, even though she is also flagged isBoss. A Witch
	is a hazard you are supposed to walk around, and the whole tension of one is
	not knowing whether you have already woken her; a health bar hanging over
	her the moment she exists announces her, and answers the question the
	encounter is made of. The Tank has no such secret — it is a Tank, it is
	coming, and the only open question is how much of it is left.

	── AND ONLY THE NEAREST ONE ────────────────────────────────────────────────
	Waves can put two on the map. Two bars would be two things to read in the
	one moment nobody has time to read anything, so the bar follows whichever is
	closest to you — which, when there are two Tanks in a round, is the one
	actually about to hit you.

	── IT COSTS NO NETWORK ─────────────────────────────────────────────────────
	FL_Health and FL_MaxHealth are already written on the model by
	InfectedService and already replicate. The bar reads those. It does not ask
	the server anything and it does not add a remote. (It does LISTEN to two
	remotes that already exist, below: HitConfirmed for your own hits, and
	RoundEnded to tidy up.)

	── BREAK THE TANK ──────────────────────────────────────────────────────────
	The bar used to be switched on with gui.Enabled and off the same way, and in
	between it only ever got shorter. The fight it measures has beats, though: a
	boss arriving, a rocket landing, a quarter gone, the enrage, the kill. Now
	the bar has one for each, and every one of them happens inside the bar's own
	rectangle.

	  * IT STRIKES ON. A fresh boss's bar lights the way the title's
	    fluorescent tube does: UiMotion's strike, with a TubeStrike tick on each
	    on-edge. Then the name types on, the fill floods up to the health, and
	    the count rolls up beside it. If the boss card holds the strip (Stage's
	    Top lane, which on a phone also covers the poster and the countdown),
	    or is queued for it, or the Last Light lockup holds the screen, the
	    bar claims its slot and waits there dark — under a card that is up
	    for at most UITheme.BossBreak.IntroMaxWait, and never longer than
	    INTRO_HOLD_LIMIT in all. When the card leaves, the bar lights in the
	    same place. The two never call each other; Stage is the only thing
	    they share.
	  * A HIT LEAVES A TRAIL. The slice a hit took stays on the bar for half a
	    second as a pale chunk, then slides away (UiMotion.Trail). It flashes
	    white only when a hit lands after a quiet gap, so a team on full auto
	    never makes it strobe.
	  * YOUR OWN ROUNDS LIGHT THE EDGE. HitConfirmed goes only to the shooter,
	    so the white tick on the fill's leading edge belongs to you alone. It is
	    how you tell your damage from the team's.
	  * THE QUARTERS CRACK. At 75 and 50 per cent the notch flashes, chips fly
	    (UI/BossBreak), the count punches and the metal cracks. At 25 per cent,
	    which is the enrage, the crack is bigger and the block jolts, on the same
	    frame the fill turns hot.
	  * THE KILL BREAKS IT. The bar flashes white and shatters into slices that
	    cool to the boss's colour. The name is struck through, and the slot is
	    held for SlotHold so the strip below does not jump on the same frame. If
	    a second Tank is about, it takes the bar over at once instead, and the
	    slices fly on over it.

	follow() is the only thing that shows the bar, hides it or claims its slot.
	The exceptions are the hold after a kill, which the frame loop releases
	when it runs out, and the main menu and the takeover cards (setVisible,
	setCinematic), which take the bar, its slot and its shards off the screen
	and give them back lit. No other module writes the bar.

	REDUCE MOTION keeps the information and drops the movement. The trail, the
	edge, the notch flash and every sound stay. There are no shards, no jolt and
	no strike: the intro is one plain fade to the final values, and a kill fades
	the bar out.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Device = require(Shared.Util.Device)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BossBreak = require(script.Parent.BossBreak)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TopStack = require(script.Parent.TopStack)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local TEXT = UITheme.TextSize
local BREAK = UITheme.BossBreak
local FEEL = UITheme.Feel
local MARQUEE = UITheme.Marquee
local MOMENT = UITheme.Moment
local UI = AudioConfig.UI
local IA = Attributes.Infected

local player = Players.LocalPlayer

local BAR_WIDTH = 420
local BAR_HEIGHT = 10
local LABEL_HEIGHT = TEXT.Small + 2
local BLOCK_HEIGHT = LABEL_HEIGHT + LAYOUT.ElementGap + BAR_HEIGHT

--[[ The name's share of the block's width; the count has the rest. The line a
     kill draws through the name is measured to the name's own text, and never
     runs past this. ]]
local NAME_SHARE = 0.6

--[[ The track at rest: a dark well under the fill, faint enough for the world
     to show through. It is named because the strike, the flash and the fade
     all need to know what "lit" means for it. ]]
local TRACK_ALPHA = 0.25

-- The quarter notches: a hairline at rest, three pixels wide while one flashes.
local NOTCH_WIDTH = 1
local NOTCH_FLASH_WIDTH = 3

--[[ Which Tank the bar is following is re-decided on a throttle, not per frame.
     Nothing about the answer changes in a sixtieth of a second, and the test
     walks every live boss. The FILL still moves every frame — that is the part
     a player is actually watching. ]]
local PICK_INTERVAL = 0.25

--[[ How fast the fill chases the truth, as a fraction of the gap per second.
     A bar that snaps reads as a bug when a rocket lands; a bar that eases makes
     the same rocket feel like it did something. Fast enough that it has caught
     up before the player looks back at it. ]]
local FILL_CHASE = 9

--[[ Below this fraction the bar goes hot, and below this fraction a boss
     enrages — see Specials/Tank's ENRAGE_FRACTION, which is deliberately the
     same number. It used to be only the readout admitting the fight was nearly
     over; now it is the warning that the last quarter is the hardest one, and
     the two agreeing is what makes it a warning rather than a surprise. It is
     also the notch that jolts: every notch at or below it is the enrage crack. ]]
local NEARLY_DEAD = 0.25

--[[ The exposed window. The Metallic opens one on itself after a charge (see
     Specials/Metallic) and it is the only way the fight is winnable in the time
     a wave allows — so it cannot be a thing a player has to notice from the
     model. The bar pulses and says so. ]]
local EXPOSED_PULSE = 7 -- radians a second
local EXPOSED_COLOR = COLOR.AccentBright

--[[ A boss at least this whole gets the strike-on. One that is already hurt
     when the bar finds it, such as a second Tank the team has been shooting,
     snaps on as before: flooding a fill up to 40% would pretend the Tank was
     fresh. ]]
local INTRO_FULL = 0.99

--[[ The shortest time a new bar sits dark before it decides nothing is on the
     Top lane. The boss card is requested because of the same spawn that put
     this Tank in the folder. A remote and a replicated child arrive within a
     few frames of each other, in no promised order. Without this beat the bar
     could strike on the frame before the card took the strip. The card would
     then cover a bar that was already lit: the hand-over would fail, and
     nothing would say so. A tenth of a second is too short to read as a
     wait. ]]
local INTRO_MIN_WAIT = 0.1

--[[ The longest a new bar ever sits dark, from the frame it found its boss,
     whatever the strip's queue is doing. The wait starts over while the Last
     Light lockup holds the screen and while a card is queued behind a poster
     or the lockup (see stepIntro), so IntroMaxWait alone no longer bounds it.
     A queued card is dropped at Marquee.MaxWait, and IntroMaxWait is the most
     a card that is UP may hold the bar dark: together they are the ceiling.
     The finale — the 2.5 s lockup, then a Harbinger's 2.35 s card — is lit
     well inside it. ]]
local INTRO_HOLD_LIMIT = MARQUEE.MaxWait + BREAK.IntroMaxWait

--[[ Reduce Motion's kill: no flash, no shards and no strike-through. The bar
     fades over this long and then gives back its slot. ]]
local REDUCED_KILL_FADE = 0.3

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 100)

--[[ A phone gets the smaller of each pair. Device.pick gives a tablet the same,
     because a tablet falls back to Mobile. The tables are built once, here, so
     a crack allocates nothing. ]]
local CRACK_SHARDS = table.freeze({ Mobile = BREAK.CrackShardsMobile })
local ENRAGE_SHARDS = table.freeze({ Mobile = BREAK.EnrageShardsMobile })
local KILL_SHARDS = table.freeze({ Mobile = BREAK.KillShardsMobile })
local ENRAGE_JOLT = table.freeze({ Mobile = BREAK.EnrageJoltMobile })

local BossBarController = {}

local trove = Trove.new()
local folderTrove = Trove.new()
local targetTrove = Trove.new()

local gui: ScreenGui
--[[ FL_BossBreak, the shards' layer: kept so a menu or a takeover card can
     take it off the screen with the bar. ]]
local breakGui: ScreenGui? = nil
local block: Frame
local nameLabel: TextLabel
local countLabel: TextLabel
local barTrack: Frame
local barFill: Frame
local trackStroke: UIStroke
-- The pale chunk a hit leaves behind, drawn under the fill.
local trailFrame: Frame
-- The white tick on the fill's leading edge, lit by your own rounds.
local edgeFrame: Frame
-- The line a kill draws through the name.
local strikeFrame: Frame
local notchFrames: { Frame } = {}

local bosses: { [Model]: true } = {}

local state = {
	model = nil :: Model?,
	fraction = 1,
	shown = 0, -- what the bar is actually drawing, easing toward `fraction`
	pickAt = 0,
	inset = 0,
	vulnerable = 1,
	maximum = 1, -- FL_MaxHealth, for the count line
	whole = 0, -- the health on the count line: rounded up, as it always was
	--[[ Notch crossings are measured DOWN from here. It only ever falls, so a
	     notch cracks once, and follow() puts it back on every snap. ]]
	notchBase = 1,
	top = 0, -- the block's resting y: TopStack.top("Boss") when last claimed
	jolt = 0, -- the block's x offset from there, as last written
	--[[ Whether the bar may be on screen at all: false under the main menu
	     (setVisible, from MainMenuController's pushSuppression) and under
	     OverlayController's takeover cards (setCinematic). ]]
	visible = true,
	cinematic = false,
}

--[[ What each animated property was last set to, so that a frame where nothing
     changed writes nothing. ]]
local drawn = {
	housing = -1,
	fill = -1,
	name = -1,
	count = -1,
	fillSize = -1,
	fillColor = nil :: Color3?,
	trail = -1,
	trailAlpha = -1,
	edgeAlpha = -1,
	edgeAt = -1,
	strikeWidth = -1,
	strikeAlpha = -1,
}

--[[ The strike-on, in four phases. "wait": dark with the slot held, until the
     Top lane is free. "strike": the housing flickers on and the name types.
     "flood": the fill rises and the count rolls. "settle": the fill cools to
     its own colour. "none" when no intro is running. ]]
local intro = {
	phase = "none",
	began = 0, -- os.clock() when follow() began it, for INTRO_HOLD_LIMIT
	--[[ When the wait for the strip last started over, for IntroMaxWait: when
	     follow() began it, or the last frame the Last Light lockup held the
	     screen or a card was queued behind a moment on the Focus band. ]]
	since = 0,
	age = 0, -- seconds since the strike began
	litAt = 0, -- `age` when the strike finished and the flood began
	heard = 0, -- on-edges already ticked
	letters = 0, -- the name's length, for the typewriter
	typed = false,
	reduced = false, -- Reduce Motion as it was when the strike began
}

-- A kill, while the broken bar holds its slot.
local outro = {
	active = false,
	startedAt = 0,
	untilAt = 0, -- os.clock() at which the slot is given back
	reduced = false,
	flashed = false,
	shattered = true,
	accent = COLOR.Danger, -- the dead boss's colour, which its slices cool to
	count = 0,
	width = 0, -- the strike-through at full length
}

local fx = {
	lastDropAt = -math.huge,
	flashUntil = 0, -- the end of the trail's one opaque beat
	edge = 0, -- 1 on the frame your round lands, fading at EdgeDecay a second
	notchUntil = {} :: { number },
	notchLit = {} :: { boolean },
}

-- A crack's chips: white, and the boss's own colour. One table, refilled per crack.
local crackColors: { Color3 } = { COLOR.TextPrimary, COLOR.Danger }

local trail = UiMotion.Trail.new(BREAK.TrailDelay, BREAK.TrailChase)
local jolt = UiMotion.Shake.new()
local countPunch -- a UiMotion.Punch on the count's UIScale, made in build()
local countRoll -- a UiMotion.CountUp on the count line, made in build()

-- ── helpers ─────────────────────────────────────────────────────────────────

--[[ What this boss is called. An Apex is called an Apex: a team that reads
     "TANK" on the finale brings the plan that worked on wave 5, and for the
     same reason a Metallic must never read "TANK" either. ]]
local function titleFor(model: Model): string
	local kind = Attributes.get(model, IA.Kind, "") :: string
	local definition = InfectedConfig.get(kind)
	local name = if definition then definition.displayName else kind
	local elite = InfectedConfig.elite(Attributes.get(model, IA.Elite, "") :: string)
	if elite then
		name = elite.titlePrefix .. " " .. name
	end
	return string.upper(name)
end

--[[ Its damage multiplier right now, defaulting to 1 for every boss that never
     writes the attribute. The Metallic writes it from its overheat and the Tank
     from a swing that hit nobody; the Bacteria Monster has no window and does
     not. Read generically on purpose — the two that do write it are not the two
     it will always be. ]]
local function vulnerabilityOf(model: Model): number
	local value = tonumber(Attributes.get(model, IA.Vulnerable, 1))
	if not value or value ~= value then
		return 1
	end
	return value
end

local function accentFor(model: Model): Color3
	local elite = InfectedConfig.elite(Attributes.get(model, IA.Elite, "") :: string)
	return if elite then elite.outlineColor else COLOR.Danger
end

--[[ Claim the top strip while the bar is up, and give it back when it is not.

     This used to reach into HudController and push a pixel inset at it by hand,
     which worked for the objective line and for nothing else: the clue counter
     and the event banner draw in the same strip and never heard about it. The
     boss now claims a SLOT and everything below it is told, so a Tank arriving
     moves all three instead of one.

     Released rather than remembered, as before — a fault that leaves this module
     wedged must not leave the rest of the HUD permanently indented. ]]
local function pushInset(extra: number)
	if state.inset == extra then
		return
	end
	state.inset = extra
	TopStack.set("Boss", extra)
end

local function healthOf(model: Model): (number, number)
	local maximum = math.max(tonumber(Attributes.get(model, IA.MaxHealth, 0)) or 0, 1)
	local current = math.clamp(tonumber(Attributes.get(model, IA.Health, 0)) or 0, 0, maximum)
	return current, maximum
end

local function isLive(model: Model): boolean
	if not model.Parent then
		return false
	end
	if Attributes.get(model, IA.IsDead, false) == true then
		return false
	end
	local current = healthOf(model)
	return current > 0
end

--[[ Whether `model` went DOWN, rather than away. The server raises FL_IsDead
     before it writes the zero. A body removed at the end of a round is
     destroyed with its health still on it, and that must not shatter anything,
     because nobody killed it. A body with no health attribute at all counts as
     alive for the same reason: a bar that breaks over a despawn is a lie. ]]
local function wasKilled(model: Model): boolean
	if Attributes.get(model, IA.IsDead, false) == true then
		return true
	end
	local health = tonumber(Attributes.get(model, IA.Health, math.huge))
	return health ~= nil and health <= 0
end

-- ── choosing the boss ───────────────────────────────────────────────────────

local function localPosition(): Vector3?
	local character = player.Character
	local root = if character then RigUtil.getRoot(character) else nil
	return if root then root.Position else nil
end

local function pickBoss(): Model?
	local origin = localPosition()
	local best: Model? = nil
	local bestDistance = math.huge
	for model in bosses do
		if not isLive(model) then
			continue
		end
		--[[ With no character to measure from — dead, spectating, mid-respawn —
		     any live Tank is better than none. The bar is still worth reading
		     from the floor: it is how you know whether the people still up are
		     winning. ]]
		if not origin then
			return model
		end
		local root = RigUtil.getRoot(model)
		if not root then
			continue
		end
		local distance = (root.Position - origin).Magnitude
		if distance < bestDistance then
			bestDistance = distance
			best = model
		end
	end
	return best
end

-- ── drawing ─────────────────────────────────────────────────────────────────

local function placeBlock()
	block.Position = UDim2.new(0.5, state.jolt, 0, state.top)
end

--[[ Under the wave clock, and re-read rather than cached: the block above this
     one is sized from the wave COUNT, so a schedule change moves it. Read when
     the controller starts and again every time the bar claims its slot, which
     is the moment a stale number would show. ]]
local function reposition()
	if block then
		state.top = TopStack.top("Boss")
		placeBlock()
	end
end

--[[ How lit the bar is, in the four parts that do not always light together:
     the housing (track, stroke and notches), the fill, the name and the count.
     1 is the bar as it rests and 0 is dark. Each part is written only when its
     level moves. ]]
local function paint(housing: number, fill: number, name: number, count: number)
	if drawn.housing ~= housing then
		drawn.housing = housing
		barTrack.BackgroundTransparency = 1 - housing * (1 - TRACK_ALPHA)
		trackStroke.Transparency = 1 - housing
		for _, notch in notchFrames do
			notch.BackgroundTransparency = 1 - housing
		end
	end
	if drawn.fill ~= fill then
		drawn.fill = fill
		barFill.BackgroundTransparency = 1 - fill
	end
	if drawn.name ~= name then
		drawn.name = name
		nameLabel.TextTransparency = 1 - name
	end
	if drawn.count ~= count then
		drawn.count = count
		countLabel.TextTransparency = 1 - count
	end
end

local function drawFill(fraction: number)
	local width = math.max(fraction, 0)
	if drawn.fillSize ~= width then
		drawn.fillSize = width
		barFill.Size = UDim2.fromScale(width, 1)
	end
end

local function colorFill(color: Color3)
	if drawn.fillColor ~= color then
		drawn.fillColor = color
		barFill.BackgroundColor3 = color
	end
end

--[[ The trail and the edge, which show only on a bar that is fully lit; (0, 1,
     1) hides both. The trail is drawn from the left edge UNDER the fill, so the
     fill covers all of it except the slice between the fill's edge and where
     the bar stood a moment ago. One write a frame instead of two. ]]
local function drawMarks(trailValue: number, trailAlpha: number, edgeAlpha: number)
	local width = math.max(trailValue, 0)
	if drawn.trail ~= width then
		drawn.trail = width
		trailFrame.Size = UDim2.fromScale(width, 1)
	end
	if drawn.trailAlpha ~= trailAlpha then
		drawn.trailAlpha = trailAlpha
		trailFrame.BackgroundTransparency = trailAlpha
	end
	if drawn.edgeAlpha ~= edgeAlpha then
		drawn.edgeAlpha = edgeAlpha
		edgeFrame.BackgroundTransparency = edgeAlpha
	end
	-- It rides the fill's leading edge, and is only moved while it can be seen.
	if edgeAlpha < 1 and drawn.edgeAt ~= state.shown then
		drawn.edgeAt = state.shown
		edgeFrame.Position = UDim2.new(state.shown, 0, 1, -BAR_HEIGHT / 2)
	end
end

--[[ Each quarter notch, flashing or at rest, as its own clock says: white and
     NOTCH_FLASH_WIDTH wide for NotchFlash after a crack, a Background hairline
     otherwise. Written only when one changes over. ]]
local function drawNotches(now: number)
	for index, notch in notchFrames do
		local lit = now < fx.notchUntil[index]
		if fx.notchLit[index] ~= lit then
			fx.notchLit[index] = lit
			notch.BackgroundColor3 = if lit then COLOR.TextPrimary else COLOR.Background
			notch.Size = UDim2.new(0, if lit then NOTCH_FLASH_WIDTH else NOTCH_WIDTH, 1, 0)
		end
	end
end

--[[ The fill's colour at rest, chosen the way the frame loop always chose it.
     The window outranks the nearly-dead tint. Both are "commit now", but only
     one of them is a door that shuts again. ]]
local function restingColor(model: Model, now: number): Color3
	if state.vulnerable > 1 then
		local pulse = 0.5 + 0.5 * math.sin(now * EXPOSED_PULSE)
		return accentFor(model):Lerp(EXPOSED_COLOR, pulse)
	elseif state.shown <= NEARLY_DEAD then
		return COLOR.AccentBright
	end
	return accentFor(model)
end

--[[ Whether the bar is allowed on screen: not under the main menu, and not
     under a takeover card. Asked wherever the bar would light, claim its
     slot, throw shards or make a sound — none of which a player can see or
     place while one of those is up. ]]
local function shown(): boolean
	return state.visible and not state.cinematic
end

--[[ The bar on screen with its slot claimed, and the bar gone with its slot
     given back. follow() calls both. The hold after a kill calls
     releaseSlot, from the frame loop, when the hold runs out, and applyShown
     calls them for the menu and the takeover cards. Nothing else in the game
     shows this bar, hides it or indents the strip for it. ]]
local function claimSlot()
	reposition()
	--[[ Hidden, it claims neither: no layer, and no slot for the strip below
	     to keep empty for a bar nobody can see. applyShown claims both the
	     moment it may show again. ]]
	if not shown() then
		return
	end
	if not gui.Enabled then
		gui.Enabled = true
	end
	-- The height only. TopStack owns the gap between slots now.
	pushInset(BLOCK_HEIGHT)
end

local function releaseSlot()
	if gui.Enabled then
		gui.Enabled = false
	end
	pushInset(0)
end

-- ── health and name ─────────────────────────────────────────────────────────

-- The count line. The intro's roll writes it in these same words.
local function formatCount(value: number): string
	return string.format("%d / %d", value, state.maximum)
end

local function refreshHealth()
	local model = state.model
	if not model then
		return
	end
	local current, maximum = healthOf(model)
	local fraction = current / maximum
	local now = os.clock()

	--[[ The trail's flash. A drop that comes after a quiet gap is a HIT, and the
	     slice it took flashes white for a beat. A drop inside the gap is more of
	     the same fire, and does not. The gap is measured from the last drop
	     rather than the last flash, so while a whole team empties magazines into
	     a Tank the gap stays shut and the trail never strobes. ]]
	if fraction < state.fraction then
		if now - fx.lastDropAt >= BREAK.TrailFlashGap then
			fx.flashUntil = now + BREAK.TrailFlashTime
		end
		fx.lastDropAt = now
	end

	state.fraction = fraction
	state.maximum = maximum
	state.whole = math.ceil(current)
	trail:push(now, fraction)

	--[[ While the intro's count is rolling up, a hit changes where the roll is
	     going rather than writing over it. Writes resume once the roll lands. ]]
	if countRoll:isRunning() then
		countRoll:retarget(state.whole)
	else
		countLabel.Text = formatCount(state.whole)
	end
end

--[[ Redraws the name line. The window is stated in words as well as colour: a
     pulse alone is a thing you learn by dying to it, and the whole point of the
     window is that a first-time team can be told about it in the moment. ]]
local function refreshVulnerable()
	local model = state.model
	if not model then
		state.vulnerable = 1
		return
	end
	state.vulnerable = vulnerabilityOf(model)
	if state.vulnerable > 1 then
		nameLabel.Text = titleFor(model) .. "  —  EXPOSED"
		nameLabel.TextColor3 = EXPOSED_COLOR
	else
		nameLabel.Text = titleFor(model)
		nameLabel.TextColor3 = accentFor(model)
	end
end

--[[ How wide the name's text is, for the strike-through. Everything here
     lives inside a ScaleLayer, so the label's TextSize is already in reference
     space and this measures in the space the bar is laid out in. ]]
local function nameWidth(): number
	local text = nameLabel.Text
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, TEXT.Small, FONT.Heading, MEASURE_BOUND)
	end)
	--[[ A generous estimate if the service refuses. Oswald runs under 0.6em a
	     glyph, so this errs long, and the clamp keeps it inside the label. ]]
	local width = if ok and typeof(bounds) == "Vector2" then bounds.X else #text * TEXT.Small * 0.6
	return math.min(width, BAR_WIDTH * NAME_SHARE)
end

-- ── the intro ───────────────────────────────────────────────────────────────

--[[ Ends the strike-on wherever it has got to, and leaves the bar exactly as a
     snap would: lit, the whole name, the fill on its value and the count on
     its number. Every intro ends here, whether it finished or was cut short by
     a new target, a kill or the end of the round. ]]
local function finishIntro()
	if intro.phase == "none" then
		return
	end
	intro.phase = "none"
	if countRoll:isRunning() then
		countRoll:finish()
	end
	if nameLabel.MaxVisibleGraphemes ~= -1 then
		nameLabel.MaxVisibleGraphemes = -1
	end
	state.shown = state.fraction
	--[[ The notches count from here. Whatever the boss lost during the intro was
	     shown by the flood, which read the live health on every frame. ]]
	state.notchBase = state.fraction
	trail:snap(state.fraction)
	fx.flashUntil = 0
	paint(1, 1, 1, 1)
	drawFill(state.shown)
end

--[[ Puts the bar in its slot, dark: the track, its stroke, the fill and the
     notches clear, and the two lines of text hidden. The frame loop lights it
     once the Top lane is free. ]]
local function beginIntro(now: number)
	intro.phase = "wait"
	intro.began = now
	intro.since = now
	intro.age = 0
	intro.heard = 0
	intro.typed = false
	paint(0, 0, 0, 0)
	drawFill(0)
	drawMarks(0, 1, 1)
	--[[ A notch the last boss cracked just before it died is still white and
	     wide. The frame loop that would put it back does not run until the
	     intro is over, so it goes back here, before the housing strikes on. ]]
	drawNotches(now)
end

-- ── the kill ────────────────────────────────────────────────────────────────

--[[ The bar's own rectangle, broken into `count` slices that cool from white to
     `accent`. The coordinates are BossBreak's: x from the centre of the screen,
     where the bar hangs, and y from the top. ]]
local function shatterBar(accent: Color3, count: number)
	-- Nothing flies over a menu or a takeover card: the slices would land on the HUD after it.
	if not shown() then
		return
	end
	BossBreak.shatter(
		state.jolt - BAR_WIDTH / 2,
		state.top + BLOCK_HEIGHT - BAR_HEIGHT,
		BAR_WIDTH,
		BAR_HEIGHT,
		COLOR.TextPrimary,
		accent,
		count
	)
end

--[[ The boss the bar was following has died. `replacement` is what it follows
     next. Another Tank takes the bar at once: the slices fly now, over the new
     bar, with no strike-through and no hold. With nothing to follow, the bar is
     held in its slot. It flashes white, breaks, and the name is struck through
     until SlotHold has passed. ]]
local function breakBar(previous: Model, replacement: Model?, now: number)
	local accent = accentFor(previous)
	local count = Device.pick(KILL_SHARDS, BREAK.KillShards)
	if replacement then
		shatterBar(accent, count)
		return
	end
	--[[ A kill nobody can see holds no slot and breaks nothing: follow() gives
	     the slot straight back, the way a despawn does. ]]
	if not shown() then
		return
	end

	local reduced = UiMotion.isReduced()
	outro.active = true
	outro.startedAt = now
	outro.untilAt = now + (if reduced then REDUCED_KILL_FADE else BREAK.SlotHold)
	outro.reduced = reduced
	outro.flashed = false
	outro.shattered = reduced -- Reduce Motion has nothing to shatter
	outro.accent = accent
	outro.count = count
	drawMarks(0, 1, 1)
	--[[ The threat is over, and red means only danger, so the name goes to the
	     secondary colour. That is also what lets the red strike read against
	     it. ]]
	nameLabel.TextColor3 = COLOR.TextSecondary
	if not reduced then
		outro.width = nameWidth()
		drawn.strikeWidth = 0
		drawn.strikeAlpha = 0
		strikeFrame.Size = UDim2.fromOffset(0, BREAK.StrikeLine)
		strikeFrame.BackgroundTransparency = 0
		strikeFrame.Visible = true
	end
end

--[[ Ends the hold, wherever it has got to. A shatter still waiting for the
     flash to finish goes now: the Tank is dead whatever comes next, and the
     slices fly on their own layer. ]]
local function endOutro()
	if not outro.active then
		return
	end
	outro.active = false
	if not outro.shattered then
		outro.shattered = true
		shatterBar(outro.accent, outro.count)
	end
	barTrack.BackgroundColor3 = COLOR.Panel
	drawn.housing = -1 -- the flash wrote the track behind paint's back
	strikeFrame.Visible = false
end

--[[ The broken bar while it holds its slot. Released here, when the hold runs
     out, rather than from follow(): by then there is no target left for
     follow() to be told about.

     t 0      the bar flashes white (KillFlash)
     t 0.06   it shatters, and only the text is left
     t 0-0.10 the strike wipes in from the left
     t 0.70   the name, the count and the strike fade
     t 0.90   the slot is given back, and the strip below closes up ]]
local function stepOutro(now: number)
	if not outro.active then
		return
	end
	if now >= outro.untilAt then
		endOutro()
		if not state.model then
			releaseSlot()
		end
		return
	end

	local t = now - outro.startedAt
	if outro.reduced then
		local level = 1 - UiMotion.alpha(t, REDUCED_KILL_FADE)
		paint(level, level, level, level)
		return
	end

	if t < BREAK.KillFlash then
		if not outro.flashed then
			outro.flashed = true
			barTrack.BackgroundColor3 = COLOR.TextPrimary
			barTrack.BackgroundTransparency = 0
			for _, notch in notchFrames do
				notch.BackgroundTransparency = 1
			end
			colorFill(COLOR.TextPrimary)
			drawn.housing = -1
		end
	elseif not outro.shattered then
		outro.shattered = true
		barTrack.BackgroundColor3 = COLOR.Panel
		shatterBar(outro.accent, outro.count)
	end

	local fadeFrom = BREAK.StrikeWipe + BREAK.StrikeHoldName
	local fade = UiMotion.alpha(t - fadeFrom, BREAK.SlotHold - fadeFrom)
	if outro.shattered then
		paint(0, 0, 1 - fade, 1 - fade)
	end
	local width = outro.width * UiMotion.alpha(t, BREAK.StrikeWipe)
	if drawn.strikeWidth ~= width then
		drawn.strikeWidth = width
		strikeFrame.Size = UDim2.fromOffset(width, BREAK.StrikeLine)
	end
	if drawn.strikeAlpha ~= fade then
		drawn.strikeAlpha = fade
		strikeFrame.BackgroundTransparency = fade
	end
end

-- ── following a boss ────────────────────────────────────────────────────────

local function follow(model: Model?)
	if state.model == model then
		return
	end
	local previous = state.model
	local now = os.clock()
	local holding = outro.active
	targetTrove:clean()
	state.model = model

	--[[ An intro still running belongs to the target being left. It ends lit,
	     so whatever happens to the bar next happens to a whole bar. ]]
	finishIntro()

	--[[ Decided by the boss being LEFT, not the one arriving, and only for a
	     death. FL_IsDead or no health: a Tank despawned with health still on it
	     goes quietly. ]]
	if previous and wasKilled(previous) then
		breakBar(previous, model, now)
	end

	if not model then
		if not outro.active then
			releaseSlot()
		end
		return
	end

	--[[ A boss that turns up during the hold takes the bar back at once, and the
	     last one's slices fly on over it. ]]
	endOutro()
	colorFill(accentFor(model))
	refreshVulnerable()

	--[[ Snapped rather than eased on a change of target. Easing from the last
	     Tank's remaining health would show the new one at whatever the old one
	     was down to, which is a lie in the direction that gets people killed. ]]
	refreshHealth()
	state.shown = state.fraction
	--[[ Everything that measures CHANGE starts again from this boss. Otherwise
	     a snap to a second Tank already at 40% would crack the 75 and 50
	     notches, and would trail and flash the gap between two different
	     bosses' health as if it were a hit. ]]
	state.notchBase = state.fraction
	trail:snap(state.fraction)
	fx.lastDropAt = -math.huge
	fx.flashUntil = 0
	fx.edge = 0
	for index in fx.notchUntil do
		fx.notchUntil[index] = 0
	end

	targetTrove:connect(model:GetAttributeChangedSignal(IA.Health), refreshHealth)
	targetTrove:connect(model:GetAttributeChangedSignal(IA.MaxHealth), refreshHealth)
	targetTrove:connect(model:GetAttributeChangedSignal(IA.Vulnerable), refreshVulnerable)

	claimSlot()

	--[[ A boss that has just arrived gets the strike-on. A re-target, a return
	     to a damaged boss, or a boss arriving during a hold snaps on as it
	     always did — and so does one found while the bar is hidden, since a
	     strike-on nobody can see would still be heard ticking. ]]
	if previous == nil and not holding and state.fraction >= INTRO_FULL and shown() then
		beginIntro(now)
	else
		paint(1, 1, 1, 1)
		drawFill(state.shown)
	end
end

-- ── the folder ──────────────────────────────────────────────────────────────

local function considerModel(child: Instance)
	if not child:IsA("Model") then
		return
	end
	--[[ Not every isBoss kind. The Witch is one and deliberately has no bar: a
	     health bar turns a creature into a fight with a number attached, and she
	     is meant to be a thing you tiptoe past. See InfectedConfig.PeakBosses. ]]
	if not InfectedConfig.PeakBosses[Attributes.get(child, IA.Kind, "") :: string] then
		return
	end
	bosses[child] = true
end

local function forgetModel(child: Instance)
	if child:IsA("Model") then
		bosses[child :: Model] = nil
		if state.model == child then
			follow(nil)
		end
	end
end

local function watchFolder(folder: Instance)
	folderTrove:clean()
	table.clear(bosses)
	for _, child in folder:GetChildren() do
		considerModel(child)
	end
	folderTrove:connect(folder.ChildAdded, considerModel)
	folderTrove:connect(folder.ChildRemoved, forgetModel)
end

-- ── the frame ───────────────────────────────────────────────────────────────

--[[ A notch the fill has just passed. It flashes and widens, chips fly out of
     it, the count punches, and the metal cracks. The enrage notch throws more
     chips and jolts the block too; that jolt needs screen shake, which
     UiMotion.Shake asks about itself. ]]
local function crack(index: number, notch: number, model: Model, now: number)
	--[[ Hidden, the quarter still goes — stepBar has moved notchBase past it,
	     so it never cracks late — but nothing flies, punches or sounds. ]]
	if not shown() then
		return
	end
	fx.notchUntil[index] = now + BREAK.NotchFlash
	local enrage = notch <= NEARLY_DEAD
	crackColors[2] = accentFor(model)
	BossBreak.burst(
		state.jolt + notch * BAR_WIDTH - BAR_WIDTH / 2,
		state.top + BLOCK_HEIGHT - BAR_HEIGHT / 2,
		if enrage
			then Device.pick(ENRAGE_SHARDS, BREAK.EnrageShards)
			else Device.pick(CRACK_SHARDS, BREAK.CrackShards),
		crackColors,
		state.top + BLOCK_HEIGHT + BREAK.ShardFloor
	)
	countPunch:kick(BREAK.CountPunch, BREAK.CountPunchTime)
	UiSound.play(UI.BossBarCrack)
	if enrage then
		jolt:kick(Device.pick(ENRAGE_JOLT, BREAK.EnrageJolt), BREAK.JoltTime)
	end
end

--[[ The strike-on, one frame of it. The fill's chase is held while it runs.
     Health that moves during the intro is shown by the flood, which reads the
     live fraction on every frame. ]]
local function stepIntro(dt: number, now: number, model: Model)
	state.shown = state.fraction

	if intro.phase == "wait" then
		--[[ Dark while the card holds the strip, and while one is still queued
		     for it (Stage.pending): a card waiting out a wave poster leaves the
		     strip free, and a bar that lit then would be covered a moment later
		     by the card it was meant to take over from.

		     The Last Light lockup holds it dark as well (Stage.goingAt Focus at
		     LastLight priority). It takes the middle of the screen for 2.5 s on
		     the very frame the finale's boss spawns, with LIGHT and the pips
		     striking on under it, and a fourth tube ticking in the top strip
		     would be the same sample talking over the logo.

		     IntroMaxWait is how long the bar sits dark under a card that is UP.
		     The lockup, and a card queued behind a moment on the Focus band — a
		     poster, the cleared card, the lockup — have not used any of it, so
		     they start the wait over: those moments end, and the card goes up
		     the moment they do. A card queued behind the countdown does not. Where
		     Top is Focus (Stage.sharesTop: below Moment.ShareHeight, a phone or a
		     short tablet or window) the countdown is the same band, it has no
		     end, and the card is simply dropped at Marquee.MaxWait, so the bar
		     waits it out under the old cap rather than for the card's whole
		     MaxWait and then the cap again. With nothing queued the timing is exactly what it always
		     was, and INTRO_HOLD_LIMIT is the ceiling, so no queue can keep the
		     bar dark for good. ]]
		local lockup = Stage.goingAt("Focus", MOMENT.Priority.LastLight)
		local queued = lockup or (Stage.pending("Top") and Stage.goingAt("Focus", MOMENT.Priority.Wave))
		if queued then
			intro.since = now
		end
		local waited = now - intro.since
		if
			now - intro.began < INTRO_HOLD_LIMIT
			and waited < BREAK.IntroMaxWait
			and (queued or waited < INTRO_MIN_WAIT or Stage.busy("Top") or Stage.pending("Top"))
		then
			return
		end
		--[[ The strip is free, or the bar has waited as long as it will. ]]
		intro.phase = "strike"
		intro.age = 0
		intro.heard = 0
		intro.reduced = UiMotion.isReduced()
		intro.letters = utf8.len(nameLabel.ContentText) or 0
	else
		intro.age += dt
	end

	if intro.phase == "strike" then
		local lit, done = UiMotion.strikeAt(intro.age, FEEL.StrikeFast)
		intro.heard = UiMotion.strikeTicks(intro.age, FEEL.StrikeFast, UI.TubeStrike, intro.heard)
		if intro.reduced then
			--[[ Reduce Motion: the strike is one plain fade (strikeAt says so), and
			     what fades in is already the finished bar. ]]
			drawFill(state.fraction)
			colorFill(restingColor(model, now))
			paint(lit, lit, lit, lit)
			if done then
				finishIntro()
			end
			return
		end
		--[[ StrikeFast on a 420-pixel bar, past the 200-pixel line Feel draws for
		     it, deliberately. The rule exists for AREA that flashes, and this is
		     a ten-pixel housing of dark track and stroke — Feel's own example of
		     what StrikeFast is for is "a bar's stroke". ]]
		paint(lit, 0, 1, 0)
		if not intro.typed then
			intro.typed =
				UiMotion.typeOn(nameLabel, intro.age, intro.letters / BREAK.IntroType, intro.letters)
		end
		if not done then
			return
		end
		intro.phase = "flood"
		intro.litAt = intro.age
		colorFill(COLOR.AccentBright)
		countRoll:run(0, state.whole, BREAK.IntroFlood)
		paint(1, 1, 1, 1)
	end

	if not intro.typed then
		intro.typed = UiMotion.typeOn(nameLabel, intro.age, intro.letters / BREAK.IntroType, intro.letters)
	end
	local since = intro.age - intro.litAt
	if since > 0 then
		countRoll:step(dt)
	end

	if intro.phase == "flood" then
		local a = UiMotion.alpha(since, BREAK.IntroFlood)
		drawFill(state.fraction * UiMotion.ease.outQuad(a))
		if a < 1 then
			return
		end
		intro.phase = "settle"
	end

	drawFill(state.fraction)
	local a = UiMotion.alpha(since - BREAK.IntroFlood, BREAK.IntroSettle)
	colorFill(COLOR.AccentBright:Lerp(restingColor(model, now), a))
	if a >= 1 then
		finishIntro()
	end
end

--[[ The lit bar, one frame of it: the fill chasing the truth, the notches,
     the colour, the trail, the edge and the notch flashes. ]]
local function stepBar(dt: number, now: number, model: Model)
	local gap = state.fraction - state.shown
	if math.abs(gap) > 0.0005 then
		state.shown += gap * math.clamp(FILL_CHASE * dt, 0, 1)
	else
		state.shown = state.fraction
	end
	drawFill(state.shown)

	--[[ The notches crack as the DRAWN fill passes them, not the health, so the
	     crack lands where the player is looking at the moment the fill reaches
	     it. They are measured down from notchBase, which only falls, so each
	     notch cracks once per boss. A rocket that takes two quarters at once
	     cracks both on the same frame. ]]
	if state.shown < state.notchBase then
		for index, notch in BREAK.Notches do
			if state.shown <= notch and notch < state.notchBase then
				crack(index, notch, model, now)
			end
		end
		state.notchBase = state.shown
	end

	--[[ After the notches, so the enrage crack and the fill turning hot land on
	     the same frame. ]]
	colorFill(restingColor(model, now))

	--[[ Drawn before it decays, so the frame your round lands on shows the edge
	     fully lit. ]]
	drawMarks(trail:step(dt, now), if now < fx.flashUntil then 0 else BREAK.TrailAlpha, 1 - fx.edge)
	fx.edge = math.max(fx.edge - BREAK.EdgeDecay * dt, 0)

	drawNotches(now)
end

local function step(dt: number)
	--[[ First, so the slices a kill throws further down this frame are drawn
	     exactly over the bar they came from, before their first step moves
	     them. ]]
	BossBreak.step(dt)

	local now = os.clock()

	--[[ Death is checked EVERY frame, not on the pick throttle below. The kill
	     is shared with the server's "TANK DOWN" notice and its sting, which
	     arrive on the frame the health does. Waiting up to a quarter of a
	     second for the throttle put the bar's break a beat behind the words
	     announcing it. Forcing the pick now runs follow() on this frame. ]]
	if state.model and not isLive(state.model) then
		state.pickAt = 0
	end

	if now >= state.pickAt then
		state.pickAt = now + PICK_INTERVAL
		local chosen = pickBoss()
		--[[ A dead Tank stops being a target the frame its health reaches zero,
		     which is before the corpse leaves the folder. Waiting for ChildRemoved
		     would leave an empty bar hanging over a body on the ground. ]]
		if state.model and not isLive(state.model) then
			bosses[state.model] = nil
		end
		follow(chosen)
	end

	--[[ What carries on with or without a boss under the bar: the count's
	     punch, the block's jolt settling back onto its spot, and the hold after
	     a kill. The hold is released here, BEFORE the early return below: once
	     the dead Tank has been let go there is no model for that return to wait
	     on. ]]
	countPunch:step(dt)
	local offset = jolt:step(dt)
	if offset ~= state.jolt then
		state.jolt = offset
		placeBlock()
	end
	stepOutro(now)

	local model = state.model
	if not model then
		return
	end
	if intro.phase ~= "none" then
		stepIntro(dt, now, model)
	else
		stepBar(dt, now, model)
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_BossBar"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ The HUD layer. It is HUD — it is read while shooting — and it must go
	     under every menu and under the incap overlay, both of which are things
	     that have already taken the player out of the fight. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")

	block = Instance.new("Frame")
	block.Name = "Boss"
	block.BackgroundTransparency = 1
	block.BorderSizePixel = 0
	block.AnchorPoint = Vector2.new(0.5, 0)
	block.Size = UDim2.fromOffset(BAR_WIDTH, BLOCK_HEIGHT)
	block.Parent = layer

	nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.BackgroundTransparency = 1
	nameLabel.BorderSizePixel = 0
	nameLabel.Font = FONT.Heading
	nameLabel.TextSize = TEXT.Small
	nameLabel.TextColor3 = COLOR.Danger
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Size = UDim2.new(NAME_SHARE, 0, 0, LABEL_HEIGHT)
	nameLabel.Text = ""
	nameLabel.Parent = block
	-- The bar has a housing and the two lines over it have nothing behind them.
	Widgets.outlined(nameLabel)

	--[[ The strike-through: Danger, StrikeLine thick, wiped in from the left
	     edge of the text. It is a child of the label so it sits on the words,
	     and it stays hidden until a kill. ]]
	strikeFrame = Instance.new("Frame")
	strikeFrame.Name = "Strike"
	strikeFrame.BackgroundColor3 = COLOR.Danger
	strikeFrame.BorderSizePixel = 0
	strikeFrame.AnchorPoint = Vector2.new(0, 0.5)
	strikeFrame.Position = UDim2.fromScale(0, 0.5)
	strikeFrame.Size = UDim2.fromOffset(0, BREAK.StrikeLine)
	strikeFrame.Visible = false
	strikeFrame.Parent = nameLabel

	countLabel = Instance.new("TextLabel")
	countLabel.Name = "Count"
	countLabel.BackgroundTransparency = 1
	countLabel.BorderSizePixel = 0
	countLabel.Font = FONT.Numeric
	countLabel.TextSize = TEXT.Small
	countLabel.TextColor3 = COLOR.TextSecondary
	countLabel.TextXAlignment = Enum.TextXAlignment.Right
	--[[ Anchored at the middle of its right edge rather than the top, so a
	     crack's punch swells the number where it stands instead of dropping it
	     toward the bar. At rest it covers the same rectangle as before. ]]
	countLabel.AnchorPoint = Vector2.new(1, 0.5)
	countLabel.Position = UDim2.new(1, 0, 0, LABEL_HEIGHT / 2)
	countLabel.Size = UDim2.new(1 - NAME_SHARE, 0, 0, LABEL_HEIGHT)
	countLabel.Text = ""
	countLabel.Parent = block
	Widgets.outlined(countLabel)

	local countScale = Instance.new("UIScale")
	countScale.Parent = countLabel
	countPunch = UiMotion.Punch.new(countScale)
	countRoll = UiMotion.CountUp.new(countLabel, formatCount)

	barTrack = Instance.new("Frame")
	barTrack.Name = "Track"
	barTrack.BackgroundColor3 = COLOR.Panel
	barTrack.BackgroundTransparency = TRACK_ALPHA
	barTrack.BorderSizePixel = 0
	barTrack.AnchorPoint = Vector2.new(0, 1)
	barTrack.Position = UDim2.fromScale(0, 1)
	barTrack.Size = UDim2.new(1, 0, 0, BAR_HEIGHT)
	barTrack.Parent = block

	trackStroke = Instance.new("UIStroke")
	trackStroke.Color = COLOR.Border
	trackStroke.Thickness = LAYOUT.BorderThickness
	trackStroke.Parent = barTrack

	--[[ Created before the fill, and one ZIndex under it, so the fill covers the
	     whole trail except the slice a hit has just taken off. ]]
	trailFrame = Instance.new("Frame")
	trailFrame.Name = "Trail"
	trailFrame.BackgroundColor3 = COLOR.TextPrimary
	trailFrame.BackgroundTransparency = 1
	trailFrame.BorderSizePixel = 0
	trailFrame.Size = UDim2.fromScale(0, 1)
	trailFrame.ZIndex = 1
	trailFrame.Parent = barTrack

	barFill = Instance.new("Frame")
	barFill.Name = "Fill"
	barFill.BackgroundColor3 = COLOR.Danger
	barFill.BorderSizePixel = 0
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.ZIndex = 2
	barFill.Parent = barTrack

	--[[ The quarters, cut into the fill: created after it and drawn over it, in
	     the colour of the screen behind everything. They are what makes "a
	     quarter gone" readable at a glance, and they crack when the fill passes
	     them. ]]
	for index, at in BREAK.Notches do
		local notch = Instance.new("Frame")
		notch.Name = "Notch"
		notch.BackgroundColor3 = COLOR.Background
		notch.BorderSizePixel = 0
		notch.AnchorPoint = Vector2.new(0.5, 0)
		notch.Position = UDim2.fromScale(at, 0)
		notch.Size = UDim2.new(0, NOTCH_WIDTH, 1, 0)
		notch.ZIndex = 3
		notch.Parent = barTrack
		notchFrames[index] = notch
		fx.notchUntil[index] = 0
		fx.notchLit[index] = false
	end

	--[[ On the block rather than the track, so it can stand EdgeProud above and
	     below the bar. It is a sibling of the track at a higher ZIndex, so it
	     draws over everything in the track. ]]
	edgeFrame = Instance.new("Frame")
	edgeFrame.Name = "Edge"
	edgeFrame.BackgroundColor3 = COLOR.TextPrimary
	edgeFrame.BackgroundTransparency = 1
	edgeFrame.BorderSizePixel = 0
	edgeFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	edgeFrame.Position = UDim2.new(1, 0, 1, -BAR_HEIGHT / 2)
	edgeFrame.Size = UDim2.fromOffset(BREAK.EdgeWidth, BAR_HEIGHT + BREAK.EdgeProud * 2)
	edgeFrame.ZIndex = 2
	edgeFrame.Parent = block
end

-- ── showing and hiding ──────────────────────────────────────────────────────

--[[
	Takes the bar off the screen, or puts it back, for setVisible and
	setCinematic.

	Off: whatever is moving ends where it was going — an intro ends lit, the
	hold after a kill lets go without breaking, the shards in the air go, and
	the jolt and the count's punch settle — and then the bar's layer, the
	shards' layer and the slot all go, so nothing in the strip below keeps a
	gap for a bar nobody can see. The boss is still followed underneath and
	the fill keeps chasing its health, so the bar that comes back is the true
	one.

	On: the shards' layer comes back, and the bar and its slot with it if there
	is a boss to show — at once and lit. A strike-on is an arrival, and a menu
	closing is not one.
]]
local function applyShown()
	if not gui then
		return
	end
	local on = shown()
	local shards = breakGui
	if shards and shards.Enabled ~= on then
		shards.Enabled = on
	end
	if on then
		if state.model then
			claimSlot()
		end
		return
	end
	finishIntro()
	if outro.active then
		outro.shattered = true
		endOutro()
	end
	BossBreak.clear()
	jolt:settle()
	if state.jolt ~= 0 then
		state.jolt = 0
		placeBlock()
	end
	countPunch:settle()
	releaseSlot()
end

--[[ False while the main menu is up (MainMenuController's pushSuppression).
     The menu's layer covers the HUD's already; the bar goes as well so that
     nothing is left half-finished under it — a strike-on ticking, slices in
     the air, a kill still holding the strip — and so the strip's slot is
     given back while there is nobody to read it. ]]
function BossBarController:setVisible(value: boolean)
	state.visible = value ~= false
	applyShown()
end

--[[ True while OverlayController shows a takeover card. Everything in flight
     ends on this frame rather than under the card, the same as for the menu. ]]
function BossBarController:setCinematic(value: boolean)
	state.cinematic = value == true
	applyShown()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function BossBarController:init()
	build()
	--[[ After build(), so FL_BossBreak is created after FL_BossBar. Same
	     DisplayOrder, later ScreenGui: the shards draw over the bar they came
	     out of, and under the wave poster. ]]
	local shards = BossBreak.build(player:WaitForChild("PlayerGui"))
	breakGui = shards
	trove:add(shards)
	-- A menu or a card that arrived before init: start hidden with it.
	applyShown()
end

function BossBarController:start()
	reposition()
	--[[ And again whenever the strip moves under it: the wave block above it
	     grows as Campaign's finale brings its clock in, with a bar maybe up. ]]
	trove:add(TopStack.onChanged(reposition))

	local existing = Workspace:FindFirstChild("Infected")
	if existing then
		watchFolder(existing)
	else
		--[[ The folder is made by InfectedService on the first spawn, which on a
		     fresh server is after the client has booted. One connection, dropped
		     the moment it fires. ]]
		local connection: RBXScriptConnection
		connection = Workspace.ChildAdded:Connect(function(child: Instance)
			if child.Name == "Infected" then
				connection:Disconnect()
				watchFolder(child)
			end
		end)
		trove:add(connection)
	end

	--[[ The edge, for your own rounds. HitConfirmed is sent to the shooter and
	     nobody else, and carries isBoss on every hit, but a Witch is a boss
	     too. So the hit must also land within EdgeRange of the boss the bar is
	     following. Otherwise a round into a Witch would light the Tank's bar. A
	     blast reports a point on the line between its centre and the root, so
	     your own rocket counts too. ]]
	trove:connect(Remotes.Event.HitConfirmed.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or payload.isBoss ~= true then
			return
		end
		local model = state.model
		local position = payload.position
		if not model or intro.phase ~= "none" or typeof(position) ~= "Vector3" then
			return
		end
		local root = RigUtil.getRoot(model)
		if root and (root.Position - position).Magnitude <= BREAK.EdgeRange then
			fx.edge = 1
		end
	end)

	--[[ The round is over. Nothing breaks on the way out: the shards in the air
	     go, an intro ends lit, and a hold gives its slot straight back. The
	     Tanks themselves are despawned with their health on them, and a despawn
	     never shatters. ]]
	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, function()
		finishIntro()
		if outro.active then
			outro.shattered = true
			endOutro()
			if not state.model then
				releaseSlot()
			end
		end
		BossBreak.clear()
	end)

	trove:connect(RunService.RenderStepped, step)
end

function BossBarController:destroy()
	targetTrove:destroy()
	folderTrove:destroy()
	trove:destroy()
	table.clear(bosses)
end

Registry.register("BossBarController", BossBarController)

return BossBarController
