--!strict
--[[
	MenuIntro — LIGHTS ON: the title switches on.

	The menu is the first thing anybody sees and it used to appear in a single
	frame: the splash lifted off a poster that was simply already there, under a
	bulb that had been burning the whole time. The game is called Fading Light,
	its title is a tube that will not quite catch, and the one moment it could
	have shown that — the lights coming on — it skipped.

	So now they come on. The bulb behind the menu (UI/MenuBackdrop) is held in
	the dark while the splash is up, gives two discrete flicks, and catches;
	the letterbox closes in round the picture, FADING slams down onto its line
	as the bulb catches, LIGHT strikes on with the signature, and PLAY and the
	nav row arrive under it. Everything is at rest by about 1.45 s (1.67 once
	the NOW SHOWING sheet's photograph is passed in, which strikes on last),
	and a press at any point finishes it on that frame.

	── THE BEATS ───────────────────────────────────────────────────────────────
	From UITheme.MenuFeel. t = 0 is the first frame nothing covers the menu (see
	HELD, below); until then this holds frame 0 — the bulb at IntroHold, and the
	title, kicker, rule, PLAY's chrome and the nav row all dark. PLAY stays
	Visible and selectable the whole time, so a pad's focus lands on it from t 0.

	    0.02         the cold start's generator is due (see THE FRAME)
	    0.12, 0.34   the two flicks from IntroFlicks, UI.TubeStrike on each.
	                 Two flicks, not a strobe
	    0.30-0.80    the letterbox closes in from the edges over BarsTime on
	                 outCubic, and the gate in its corners fades in with it
	    0.40         the kicker types on over KickerTime
	    0.55         ON. The bulb ramps to full over IntroRamp. FADING slams from
	                 FadingFrom to 1 over FadingTime — UI.Slam as it lands, at
	                 0.69 — and LIGHT strikes on with Feel.StrikeSafe, because it
	                 is large type, UI.TubeStrike on every on-edge
	    0.70         the title rule draws over RuleTime
	    0.80         PLAY: the word slides in from PlaySlide on a spring with one
	                 overshoot, the bar fills top to bottom over PlayBarTime, the
	                 brackets snap from BracketInset to the corners with a
	                 BracketOvershoot overshoot over BracketTime
	    0.95-1.45    the seven nav cells rise NavRiseFrom and fade up, NavStagger
	                 apart, NavTime each; the hairlines between them come up
	                 with the first, and CAREER's dot on a phone with
	                 CAREER's own cell. No flicks
	    0.95-1.67    the NOW SHOWING sheet's photograph strikes on at ArtAt with
	                 Feel.StrikeSafe, silently, when the menu passes its handle

	Tonight's sheet, all of it but its photograph, and the nameplate are not
	animated: they are reference, and they are there over the dark from t 0.

	── THE FRAME ───────────────────────────────────────────────────────────────
	The letterbox (UI/MenuCinema) and the NOW SHOWING sheet's photograph
	(UI/MenuTonight) are timed here and drawn there. Each gives the
	menu a small table, its handle, and this writes only numbers into it,
	every frame it draws, frame 0 of a hold included: the cinema's bars and
	gate (0 to 1, how closed and how inked), the sheet's art (0 to 1, how lit).
	It never touches an instance of either; they turn the numbers into pixels
	on their own step. Both are optional: without a handle the title still
	switches on, with no frame round it.

	The cinema's handle also carries `generator`, the zombie-vibe addendum's
	cold open: a generator coughs and catches just before the two flicks. This
	raises it to 1 on the first frame of a cold start, calm or not, that is at
	least UITheme.Outbreak.GeneratorAt in, or in finish() if a press ends the
	cold start before that. It never lowers it and a return never touches it,
	so it rises once a session; the cinema plays the sound when it sees it.

	── HELD ────────────────────────────────────────────────────────────────────
	The intro is there to be watched, so it waits until it can be. It holds
	frame 0, the bulb at IntroHold and not a sound, while anything is over the
	menu:

	    the splash     while it runs, and then while its black lifts. isRunning
	                   goes false on the first frame of the splash's fade-out,
	                   which put both flicks behind 69% and 26% black, so t 0
	                   waits for SplashController:getCover to come under
	                   SPLASH_CLEAR instead, about 0.45 s into that fade
	    a vote         while its card is up (UI/Covering's voteUp: the map vote's card
	                   on screen, the result's hold included). It covers the
	                   menu for a whole lobby countdown on a fresh server and
	                   after a wipe, and for the first seconds of the menu after
	                   a victory; the intro starts the frame it goes

	Neither can hold it for good. Every vote the server opens ends in a result,
	the card closes RESULT_HOLD after one on its own, and it carries its own ×
	and MAIN MENU besides, either of which ends the hold that frame. A cap would
	only start the intro, sounds and all, under a card that is still up — the
	one thing this waits to avoid.

	── THE RETURN ──────────────────────────────────────────────────────────────
	Coming back from a round is not a cold start and does not get one. The
	title is already there and the letterbox already closed; the bulb gives
	one flick (ReturnFlick) and comes on, LIGHT and its rule going with it
	through the backdrop coupling, while PLAY and the nav row run their arrival
	squeezed into ReturnLength. The sheet's photograph lights with ON, over
	ReturnLength from RETURN_ON, and the return waits for it to land rather
	than snapping its last few percent. MainMenuController
	passes "boot" to the first open and "return" to every one after, and open()
	returns early while the menu is up, so closing the shop, the settings or the
	pause menu never plays any of it again.

	Unless the cold start never got out of its hold. A player who joins under a
	map vote can have the round start, and the menu close, while the title is
	still dark behind the card; their first "return" is the first time anybody
	shows them the title switching on, so it is the cold start.

	── SKIP ────────────────────────────────────────────────────────────────────
	Any press — a click, a tap, a key, a pad button — finishes the intro on the
	frame it happens, and nothing here sinks it: it still lands on whatever it
	hit, so a tap on PLAY at t 0.2 is a tap on PLAY. A press while the splash is
	still up skips the splash, not this, and one while the map vote's card is up
	is the vote's. One while the splash's black is lifting is the menu's — the
	splash's click sink went the moment its fade began, so that press has
	already landed on whatever it hit — and it finishes this as a press at t 0.2
	would. The press that skipped the splash is not one of those: it arrives
	before any frame has seen the splash end.

	── ONE FIXTURE ─────────────────────────────────────────────────────────────
	LIGHT and the rule under it are one tube, and MainMenuController's
	updateFlicker is the only thing that writes either. It asks fixture() for
	both, which folds three things together: this intro while it plays,
	TitleFlicker's dips after it, and the bulb —

	    opacity = base x (ChromeFloor + (1 - ChromeFloor) x MenuBackdrop:getLevel())

	— so a brown-out takes the fixture down with the room. UI/MenuFeel gives PLAY's
	bar and brackets and the nav underlines the same coupling. The words never
	dim: FADING, PLAY and the nav labels are read, not lit.

	At the hand-over LIGHT waits, lit, for any dip TitleFlicker is already in the
	middle of, so a tube that has just struck on does not drop out the instant it
	is handed back.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	The bulb is told to hold steady (MenuBackdrop:setSteady), and the whole intro
	is one ReducedFade fade: everything at its final place and size, fading up
	together while the bulb comes up smoothly under it, with no flicks and no
	sounds. The letterbox and its gate are at rest from frame 0, and the
	sheet's photograph fades with the rest. LIGHT rests at LIGHT_REST instead
	of flickering. If Reduce Motion is switched on mid-intro, the intro ends
	there.

	── THE PHONE ───────────────────────────────────────────────────────────────
	The intro moves nothing layoutColumns writes. It animates transparency, the
	kicker's graphemes, FADING's UIScale, the rule's width and, through MenuFeel,
	child offsets, sizes and scales — so the compact layout is the same intro on
	a smaller poster, and every tap target is where it always was.

	── PURE ────────────────────────────────────────────────────────────────────
	No ScreenGui and no loop. MainMenuController steps step(dt) from its one
	RenderStepped while the menu is open; the only things made here are a spring
	and a few numbers. At rest, a frame is a sample of the bulb and one test.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local Spring = require(Shared.Util.Spring)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Covering)
local MenuFeel = require(script.Parent.MenuFeel)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)

local FEEL = UITheme.Feel
local LAYOUT = UITheme.Layout
local LIGHTS = UITheme.MenuFeel
local MOTION = UITheme.Motion

local CUE = AudioConfig.UI

local ease = UiMotion.ease
local lerp = UiMotion.lerp
local alpha = UiMotion.alpha

-- ── tuning that is this module's own ────────────────────────────────────────

--[[ FADING's ink as it slams: there almost at once, so the word is seen coming
     down rather than appearing on the line. ResultsReveal's outcome uses the
     same. ]]
local SLAM_FADE = 0.06

-- PLAY's words as they start to slide: in quickly, behind the movement.
local LABEL_FADE = MOTION.FastIn

--[[ LIGHT under Reduce Motion: TitleFlicker's floor plus half its breath,
     which is where the tube sits between dips. ]]
local LIGHT_REST = 0.05

--[[ The bulb's level is sampled in hundredths. Its breath moves it every frame,
     and a write per frame per piece of chrome for a change nobody can see is
     the exact cost the HUD's loop is written to avoid. ]]
local LEVEL_STEPS = 100

--[[ How much of the splash may still be over the screen when the cold start
     begins. Its black lifts on a Quad Out over FADE_OUT (0.7 s), so it is down
     to this about 0.45 s into the fade, with its mark already under 1%, and
     the first flick 0.12 s later shows through 4% of it rather than the 69%
     it used to. Waiting for none at all would add a quarter of a second of a
     dark menu fading out from under a black nobody can see any more. ]]
local SPLASH_CLEAR = 0.13

--[[ The return, inside ReturnLength. The flick ends at 0.11; the bulb catches
     just after it; PLAY lands as it brightens; the nav cascade starts behind it
     and its stagger is solved so the last cell lands exactly on ReturnLength. ]]
local RETURN_FLICKS = table.freeze({ LIGHTS.ReturnFlick })
local RETURN_ON = 0.14
local RETURN_PLAY = 0.18
local RETURN_NAV = 0.26

--[[
	outBack's constant for a peak exactly BracketOvershoot past the corner.

	outBack(t, s) peaks 4s^3 / 27(s + 1)^2 past its end, which has no tidy
	inverse, so it is solved once here by bisection rather than typed in as a
	number nobody could check: about 1.28 for six percent, against the 1.70158
	that gives ten.
]]
local BRACKET_BACK = (function(): number
	local low, high = 0, 5
	for _ = 1, 48 do
		local mid = (low + high) / 2
		if 4 * mid ^ 3 / (27 * (mid + 1) ^ 2) < LIGHTS.BracketOvershoot then
			low = mid
		else
			high = mid
		end
	end
	return low
end)()

-- ── types ───────────────────────────────────────────────────────────────────

export type Kind = "boot" | "return"

-- What is still over the menu while the intro holds. See heldBy.
type Hold = "splash" | "vote" | "lifting"

export type Refs = {
	kicker: TextLabel,
	fading: TextLabel,
	--[[ FADING's slam. Made in MainMenuController's buildTitle, written only
	     here. ]]
	fadingScale: UIScale,
	-- The rule under the title: its width is drawn here, its transparency is updateFlicker's.
	rule: Frame,
	ruleWidth: number,
	-- The nav row's own hairline, which arrives with its first cell.
	navRule: Frame?,
	feel: MenuFeel.MenuFeel,
	play: MenuFeel.Handle?,
	nav: { MenuFeel.Handle },
	--[[ UI/MenuCinema's handle: the letterbox's numbers, written here, drawn
	     there. See THE FRAME. ]]
	cinema: { intro: { bars: number, gate: number, generator: number } }?,
	-- UI/MenuTonight's handle: how lit the sheet's photograph is.
	tonight: { intro: { art: number } }?,
	--[[ The hairlines between the nav cells, written with the nav rule's ink
	     so they come up with the row rather than sitting lit in the dark at
	     boot, and their resting transparency once it has arrived. ]]
	navSeparators: { Frame }?,
	navSeparatorRest: number?,
	--[[ The dots at CAREER's word and at INVENTORY's, for the same reason: each
	     inked with its own cell (one of `nav`), the cell it rides on, and solid
	     once the row is up. Without the cell it goes with the first, as the
	     rule does. Whether one shows at all is MainMenuController's. ]]
	navPips: { { pip: Frame, cell: MenuFeel.Handle? } }?,
}

local MenuIntro = {}
MenuIntro.__index = MenuIntro

export type MenuIntro = typeof(setmetatable(
	{} :: {
		refs: Refs,
		phase: "idle" | "hold" | "play",
		kind: Kind,
		--[[ Held for nothing but the splash's black lifting: a press now has
		     landed on the menu, so it finishes the intro. ]]
		lifting: boolean,
		--[[ The cold start has got out of its hold — the title has been seen
		     switching on, or brought up whole by a press — so a return can be
		     a return. ]]
		booted: boolean,
		-- The Reduce Motion fade rather than the beats. Decided at t 0.
		calm: boolean,
		t: number,
		length: number,
		playAt: number,
		navAt: number,
		navGap: number,
		kickerLength: number,
		kickerRate: number,
		flicksHeard: number,
		strikeHeard: number,
		slammed: boolean,
		sliding: boolean,
		slide: Spring.Spring<number>,
		-- The fixture's intro opacities: LIGHT's, and its rule's.
		light: number,
		ruleOn: number,
		-- LIGHT is waiting, lit, for a dip of TitleFlicker's to end before it is handed over.
		handover: boolean,
		-- The last Reduce Motion value pushed to the bulb.
		steady: boolean?,
		-- The bulb, this frame, in hundredths.
		bulb: number,
		shown: { [string]: number },
	},
	MenuIntro
))

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ Calls a method on another controller if it exists, without caring whether
     it does. A client with no backdrop still gets a title that switches on —
     every line of it still fades up; there is only no bulb behind it. ]]
local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

--[[ Asks another controller something the same way: its answer, or nil when
     it is not there or the call fails. A client with no splash and no vote
     simply has nothing to wait for. ]]
local function ask(name: string, method: string): any
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller)
		if ok then
			return answer
		end
	end
	return nil
end

--[[ What is still over the menu, if anything — see HELD in the header — in
     the order a press goes to it: the running splash takes it as its skip,
     the vote's card takes it on its own scrim, and only a press while the
     splash's black is lifting reaches the menu. ]]
local function heldBy(): Hold?
	if ask("SplashController", "isRunning") == true then
		return "splash"
	end
	if Covering.voteUp() then
		return "vote"
	end
	local cover = ask("SplashController", "getCover")
	if typeof(cover) == "number" and cover > SPLASH_CLEAR then
		return "lifting"
	end
	return nil
end

-- The bulb's level, in hundredths, or full when there is no bulb.
local function sampleBulb(): number
	local backdrop = Registry.find("MenuBackdrop")
	if backdrop and typeof(backdrop.getLevel) == "function" then
		local ok, level = pcall(backdrop.getLevel, backdrop)
		if ok and typeof(level) == "number" and level == level then
			return math.floor(math.clamp(level, 0, 1) * LEVEL_STEPS + 0.5) / LEVEL_STEPS
		end
	end
	return 1
end

-- Hundredths: a transparency is not worth writing more finely than that.
local function hundredth(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

local function changed(self: MenuIntro, key: string, value: number): boolean
	if self.shown[key] == value then
		return false
	end
	self.shown[key] = value
	return true
end

-- Reduce Motion reaches the bulb whether or not anything is playing.
local function pushSteady(self: MenuIntro)
	local reduced = UiMotion.isReduced()
	if self.steady ~= reduced then
		self.steady = reduced
		callController("MenuBackdrop", "setSteady", reduced)
	end
end

local function showWhole(label: TextLabel)
	if label.MaxVisibleGraphemes ~= -1 then
		label.MaxVisibleGraphemes = -1
	end
end

-- ── drawing ─────────────────────────────────────────────────────────────────

--[[ The title at this frame: the kicker, FADING, the rule's width, and the
     intro's share of LIGHT and the rule, which updateFlicker writes. ]]
local function drawTitle(self: MenuIntro)
	local refs = self.refs
	local t = self.t

	local kicker, fading, scale = 1, 1, 1
	local light, ruleOn, ruleDraw = 1, 1, 1
	if self.calm then
		local a = alpha(t, LIGHTS.ReducedFade)
		kicker, fading, light, ruleOn = a, a, a, a
		showWhole(refs.kicker)
	elseif self.kind == "boot" then
		UiMotion.typeOn(refs.kicker, t - LIGHTS.KickerAt, self.kickerRate, self.kickerLength)
		local on = t - LIGHTS.IntroOnAt
		if on < 0 then
			fading, scale, light = 0, LIGHTS.FadingFrom, 0
		else
			fading = alpha(on, SLAM_FADE)
			-- inQuad: it accelerates into the line, and the Slam is the impact.
			scale = lerp(LIGHTS.FadingFrom, 1, ease.inQuad(alpha(on, LIGHTS.FadingTime)))
			light = UiMotion.strikeAt(on, FEEL.StrikeSafe)
		end
		local drawn = t - LIGHTS.RuleAt
		ruleOn = if drawn >= 0 then 1 else 0
		ruleDraw = ease.outQuad(alpha(drawn, LIGHTS.RuleTime))
	else
		-- The return: the title is already up. LIGHT comes on with the bulb.
		showWhole(refs.kicker)
	end
	self.light = light
	self.ruleOn = ruleOn

	local kickerInk = 1 - kicker
	if changed(self, "kicker", kickerInk) then
		refs.kicker.TextTransparency = kickerInk
	end
	local fadingInk = 1 - fading
	if changed(self, "fading", fadingInk) then
		refs.fading.TextTransparency = fadingInk
	end
	if changed(self, "scale", scale) then
		refs.fadingScale.Scale = scale
	end
	local width = math.floor(refs.ruleWidth * ruleDraw + 0.5)
	if changed(self, "rule", width) then
		refs.rule.Size = UDim2.new(0, width, 0, LAYOUT.BorderThickness)
	end
end

--[[ PLAY and the nav row: only numbers, into each MenuFeel handle's `intro`.
     MenuFeel composes them with focus and the bulb and does the writing. ]]
local function drawButtons(self: MenuIntro)
	local refs = self.refs
	local t = self.t
	local calm = self.calm
	local fade = alpha(t, LIGHTS.ReducedFade)

	local play = refs.play
	if play then
		local intro = play.intro
		if calm then
			intro.slide, intro.text, intro.fill, intro.spread, intro.chrome = 0, fade, 1, 1, fade
		else
			local since = t - self.playAt
			if since < 0 then
				intro.slide, intro.text, intro.fill, intro.spread, intro.chrome =
					-LIGHTS.PlaySlide, 0, 0, 0, 0
			else
				intro.slide = self.slide.position
				intro.text = alpha(since, LABEL_FADE)
				intro.fill = ease.outQuad(alpha(since, LIGHTS.PlayBarTime))
				intro.spread = ease.outBack(alpha(since, LIGHTS.BracketTime), BRACKET_BACK)
				intro.chrome = 1
			end
		end
	end

	local first = 1
	for index, handle in refs.nav do
		local intro = handle.intro
		local a = fade
		if calm then
			intro.rise = 0
		else
			a = ease.outQuad(alpha(t - UiMotion.stagger(index, self.navGap, self.navAt), LIGHTS.NavTime))
			intro.rise = LIGHTS.NavRiseFrom * (1 - a)
		end
		intro.text = a
		if index == 1 then
			first = a
		end
	end

	local navRule = refs.navRule
	if navRule then
		local ink = 1 - first
		if changed(self, "navRule", ink) then
			navRule.BackgroundTransparency = ink
		end
	end
	--[[ The hairlines between the cells take the rule's share of the first
	     cell, up to their own resting ink. One key for all of them: they are
	     always the same value. ]]
	local separators = refs.navSeparators
	if separators then
		local ink = 1 - (1 - (refs.navSeparatorRest or 0)) * first
		if changed(self, "navSeparators", ink) then
			for _, separator in separators do
				separator.BackgroundTransparency = ink
			end
		end
	end
	--[[ A dot comes up with its own cell, CAREER's being the fifth, which arrives
	     four staggers after the first: lit with the first, it sat solid on a
	     cell that was still dark and low. ]]
	for index, each in refs.navPips or {} do
		local cell = each.cell
		local ink = 1 - (if cell then cell.intro.text else first)
		if changed(self, "navPip" .. index, ink) then
			each.pip.BackgroundTransparency = ink
		end
	end
end

--[[
	The frame round the picture, into the handles the menu passed: the
	letterbox and its gate (UI/MenuCinema) and the NOW SHOWING sheet's
	photograph (UI/MenuTonight). Numbers only; see THE FRAME in the header.

	    cold start   the bars close from BarsAt over BarsTime on outCubic,
	                 open (0) until then, and the gate inks with them; the
	                 photograph strikes on at ArtAt with Feel.StrikeSafe
	    return       the bars and the gate closed from frame 0; the photograph
	                 comes up with ON, over ReturnLength from RETURN_ON
	    calm         the bars and the gate closed from frame 0; the photograph
	                 fades with everything else over ReducedFade
]]
local function drawFrame(self: MenuIntro)
	local refs = self.refs
	local cinema = refs.cinema
	local tonight = refs.tonight
	if not cinema and not tonight then
		return
	end
	local t = self.t
	local bars, art = 1, 1
	if self.calm then
		art = alpha(t, LIGHTS.ReducedFade)
	elseif self.kind == "boot" then
		bars = ease.outCubic(alpha(t - LIGHTS.BarsAt, LIGHTS.BarsTime))
		art = UiMotion.strikeAt(t - LIGHTS.ArtAt, FEEL.StrikeSafe)
	else
		art = ease.outQuad(alpha(t - RETURN_ON, LIGHTS.ReturnLength))
	end

	if cinema then
		local intro = cinema.intro
		intro.bars = bars
		intro.gate = bars
		--[[ The generator, once the hold is over and the cold start is
		     GeneratorAt in. Raised and never lowered: see THE FRAME. ]]
		if self.kind == "boot" and self.phase == "play" and t >= UITheme.Outbreak.GeneratorAt then
			intro.generator = 1
		end
	end
	if tonight then
		tonight.intro.art = art
	end
end

--[[ The intro's sounds: a tick on each flick of the bulb, a tick on each of
     LIGHT's on-edges, and the Slam as FADING lands. Each is heard exactly once
     whatever the frame rate, and none of them under Reduce Motion. ]]
local function sound(self: MenuIntro)
	if self.calm then
		return
	end
	local t = self.t
	local boot = self.kind == "boot"
	local flicks = if boot then LIGHTS.IntroFlicks else RETURN_FLICKS
	while self.flicksHeard < #flicks and t >= flicks[self.flicksHeard + 1][1] do
		self.flicksHeard += 1
		UiSound.play(CUE.TubeStrike)
	end
	if boot then
		local on = t - LIGHTS.IntroOnAt
		if on >= 0 then
			self.strikeHeard = UiMotion.strikeTicks(on, FEEL.StrikeSafe, CUE.TubeStrike, self.strikeHeard)
		end
		if not self.slammed and on >= LIGHTS.FadingTime then
			self.slammed = true
			UiSound.play(CUE.Slam)
		end
	end
end

local function draw(self: MenuIntro)
	drawTitle(self)
	drawButtons(self)
	drawFrame(self)
end

--[[ t = 0: nothing is over the menu any more, or nothing ever was. The bulb is
     given its script here — the strike, or under Reduce Motion one smooth
     ignite — on the same frame the clock starts, so the two run in step. ]]
local function begin(self: MenuIntro)
	self.phase = "play"
	self.t = 0
	self.lifting = false
	self.booted = true
	self.calm = UiMotion.isReduced()
	--[[ The sheet's photograph is the last thing either kind of intro draws,
	     so it sets the length when the menu has passed one: ArtAt and a
	     StrikeSafe on a cold start (1.67 s), RETURN_ON and ReturnLength on a
	     return. Without it nothing is waiting on the art, and holding the
	     intro open for it would only keep isPlaying true for nothing (LAST
	     TEN leaves the lights alone while it is). ]]
	local art = self.refs.tonight ~= nil
	if self.calm then
		self.length = LIGHTS.ReducedFade
		callController("MenuBackdrop", "ignite", LIGHTS.ReducedFade)
	elseif self.kind == "boot" then
		self.length = math.max(
			UiMotion.stagger(#self.refs.nav, self.navGap, self.navAt) + LIGHTS.NavTime,
			LIGHTS.IntroOnAt + UiMotion.strikeLength(FEEL.StrikeSafe),
			if art then LIGHTS.ArtAt + UiMotion.strikeLength(FEEL.StrikeSafe) else 0
		)
		callController("MenuBackdrop", "strike", LIGHTS.IntroFlicks, LIGHTS.IntroOnAt, LIGHTS.IntroRamp)
	else
		self.length = math.max(LIGHTS.ReturnLength, if art then RETURN_ON + LIGHTS.ReturnLength else 0)
		callController("MenuBackdrop", "strike", RETURN_FLICKS, RETURN_ON, LIGHTS.IntroRamp)
	end
end

--[[ Everything to where it rests. `lightsOn` also brings the bulb up — a skip,
     or Reduce Motion arriving mid-intro; an intro that simply ran to its end
     left the bulb on already. ]]
local function finish(self: MenuIntro, lightsOn: boolean)
	self.phase = "idle"
	-- A press during the splash's lift lands here without a begin: the title is up now all the same.
	self.lifting = false
	self.booted = true
	self.calm = false
	self.sliding = false
	self.slide:reset(0)
	local refs = self.refs
	showWhole(refs.kicker)
	if changed(self, "kicker", 0) then
		refs.kicker.TextTransparency = 0
	end
	if changed(self, "fading", 0) then
		refs.fading.TextTransparency = 0
	end
	if changed(self, "scale", 1) then
		refs.fadingScale.Scale = 1
	end
	if changed(self, "rule", refs.ruleWidth) then
		refs.rule.Size = UDim2.new(0, refs.ruleWidth, 0, LAYOUT.BorderThickness)
	end
	local navRule = refs.navRule
	if navRule and changed(self, "navRule", 0) then
		navRule.BackgroundTransparency = 0
	end
	local separators = refs.navSeparators
	if separators then
		local rest = refs.navSeparatorRest or 0
		if changed(self, "navSeparators", rest) then
			for _, separator in separators do
				separator.BackgroundTransparency = rest
			end
		end
	end
	for index, each in refs.navPips or {} do
		if changed(self, "navPip" .. index, 0) then
			each.pip.BackgroundTransparency = 0
		end
	end
	--[[ The frame at rest. A cold start ending here, even on a press while
	     the splash's black was still lifting and before GeneratorAt came
	     round, has still started the generator. ]]
	local cinema = refs.cinema
	if cinema then
		cinema.intro.bars = 1
		cinema.intro.gate = 1
		if self.kind == "boot" then
			cinema.intro.generator = 1
		end
	end
	local tonight = refs.tonight
	if tonight then
		tonight.intro.art = 1
	end
	self.light = 1
	self.ruleOn = 1
	self.handover = true

	local play = refs.play
	if play then
		local intro = play.intro
		intro.slide, intro.text, intro.fill, intro.spread, intro.chrome = 0, 1, 1, 1, 1
	end
	for _, handle in refs.nav do
		handle.intro.rise = 0
		handle.intro.text = 1
	end

	refs.feel:setQuiet(false)
	refs.feel:wake()
	if lightsOn then
		--[[ Not an instant jump from the dark to full: a quick ignite still
		     reads as "now", and under Reduce Motion it is the calm fade. ]]
		callController(
			"MenuBackdrop",
			"ignite",
			if UiMotion.isReduced() then LIGHTS.ReducedFade else MOTION.FastIn
		)
	end
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ Takes the title's pieces as MainMenuController built them. Writes nothing:
     the menu stays exactly as built until the first play(). ]]
function MenuIntro.new(refs: Refs): MenuIntro
	local text = refs.kicker.Text
	local length = utf8.len(text) or #text
	return setmetatable({
		refs = refs,
		phase = "idle",
		kind = "boot",
		lifting = false,
		booted = false,
		calm = false,
		t = 0,
		length = 0,
		playAt = LIGHTS.PlayAt,
		navAt = LIGHTS.NavAt,
		navGap = LIGHTS.NavStagger,
		kickerLength = length,
		kickerRate = length / LIGHTS.KickerTime,
		flicksHeard = 0,
		strikeHeard = 0,
		slammed = false,
		sliding = false,
		slide = UiMotion.spring(0, LIGHTS.SpringSpeed, LIGHTS.SpringDamping),
		light = 1,
		ruleOn = 1,
		handover = false,
		steady = nil,
		bulb = 1,
		shown = {},
	}, MenuIntro) :: any
end

--[[
	Starts the intro from frame 0. "boot" for the first time the menu opens,
	"return" for every time after.

	Frame 0 is drawn now, on the call, and so is the bulb's hold: the menu that
	opens this frame has to render dark the first time it renders, not one frame
	late. While anything is over the menu it stays on frame 0 (HELD, in the
	header); t = 0 is the first frame nothing is.
]]
function MenuIntro.play(self: MenuIntro, kind: Kind)
	-- Nobody has seen the title switch on yet: see THE RETURN.
	if kind == "return" and not self.booted then
		kind = "boot"
	end
	self.kind = kind
	self.phase = "hold"
	self.t = 0
	self.flicksHeard = 0
	self.strikeHeard = 0
	self.slammed = false
	self.sliding = false
	self.handover = false
	self.slide:reset(-LIGHTS.PlaySlide)
	self.calm = UiMotion.isReduced()
	if kind == "boot" then
		self.playAt, self.navAt, self.navGap = LIGHTS.PlayAt, LIGHTS.NavAt, LIGHTS.NavStagger
	else
		self.playAt, self.navAt = RETURN_PLAY, RETURN_NAV
		self.navGap = (LIGHTS.ReturnLength - RETURN_NAV - LIGHTS.NavTime) / math.max(#self.refs.nav - 1, 1)
	end

	-- A hover sound for the focus that lands as the menu opens would be noise.
	self.refs.feel:setQuiet(true)
	self.refs.feel:reset()
	pushSteady(self)
	callController("MenuBackdrop", "hold", LIGHTS.IntroHold)
	self.bulb = sampleBulb()

	local held = heldBy()
	self.lifting = held == "lifting"
	if not held then
		begin(self)
	end
	draw(self)
end

--[[ One frame, from the menu's RenderStepped while it is open — whether or not
     the intro is playing, because the bulb's level and Reduce Motion are read
     here for the whole menu. ]]
function MenuIntro.step(self: MenuIntro, dt: number)
	pushSteady(self)
	self.bulb = sampleBulb()

	if self.phase == "idle" then
		return
	end
	if self.phase == "hold" then
		local held = heldBy()
		self.lifting = held == "lifting"
		if held then
			return
		end
		begin(self)
		draw(self)
		return
	end

	-- Reduce Motion switched on mid-way: no more beats, everything to its end.
	if not self.calm and UiMotion.isReduced() then
		finish(self, true)
		return
	end

	self.t += dt
	local since = self.t - self.playAt
	if not self.calm and since >= 0 then
		local slide = self.slide
		if not self.sliding then
			self.sliding = true
			slide:reset(-LIGHTS.PlaySlide)
			slide.target = 0
			-- Only the part of this frame that came after the beat.
			UiMotion.springStep(slide, math.min(since, dt))
		else
			UiMotion.springStep(slide, dt)
		end
	end

	draw(self)
	sound(self)

	--[[ On the last beat. PLAY's spring is within a tenth of a pixel of rest by
	     then at any frame rate — 0.07 at 240 fps on the return, the tightest
	     case — so finish putting it there is not a movement anybody sees. ]]
	if self.t >= self.length then
		finish(self, false)
	end
end

--[[ A press: the intro ends on this frame, lights and all. Nothing while the
     splash is still up — that press was the splash's — or while the vote's
     card is, whose press it was; but a press while the splash's black lifts
     has landed on the menu, so it counts. See SKIP in the header. ]]
function MenuIntro.skip(self: MenuIntro)
	if self.phase == "play" or (self.phase == "hold" and self.lifting) then
		finish(self, true)
	end
end

-- While anything of the intro is still to come, every hold included.
function MenuIntro.isPlaying(self: MenuIntro): boolean
	return self.phase ~= "idle"
end

-- The bulb this frame, in hundredths: the one sample the fixture and MenuFeel share.
function MenuIntro.level(self: MenuIntro): number
	return self.bulb
end

--[[
	LIGHT's transparency and its rule's, for updateFlicker to write: the intro's
	while it plays, TitleFlicker's after (`resting` is its alphaAt, `dipping`
	whether a dip is under way), Reduce Motion's resting value instead of
	either, and all of it lit by the bulb.
]]
function MenuIntro.fixture(self: MenuIntro, resting: number, dipping: boolean): (number, number)
	local light, rule = self.light, self.ruleOn
	if self.phase == "idle" then
		local reduced = UiMotion.isReduced()
		if self.handover and (reduced or not dipping) then
			self.handover = false
		end
		if not self.handover then
			light = 1 - (if reduced then LIGHT_REST else resting)
			rule = light
		end
	end
	local lit = LIGHTS.ChromeFloor + (1 - LIGHTS.ChromeFloor) * self.bulb
	return hundredth(1 - light * lit), hundredth(1 - rule * lit)
end

--[[ Whether an input is a press, for the skip: a mouse button, a touch, a key,
     or a pad button. Not a stick, which a pad player leans on without meaning
     anything by it. ]]
function MenuIntro.isPress(input: InputObject): boolean
	local kind = input.UserInputType
	if
		kind == Enum.UserInputType.MouseButton1
		or kind == Enum.UserInputType.MouseButton2
		or kind == Enum.UserInputType.MouseButton3
		or kind == Enum.UserInputType.Touch
		or kind == Enum.UserInputType.Keyboard
	then
		return true
	end
	if string.sub(kind.Name, 1, 7) == "Gamepad" then
		local key = input.KeyCode
		return key ~= Enum.KeyCode.Thumbstick1 and key ~= Enum.KeyCode.Thumbstick2
	end
	return false
end

return MenuIntro
