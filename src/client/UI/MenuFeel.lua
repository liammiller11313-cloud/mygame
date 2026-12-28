--!strict
--[[
	MenuFeel — LIGHTS ON, the half you touch: PLAY and the nav row feel like
	switches, under a mouse, a pad and a thumb alike.

	They used to be colour swaps on MouseEnter and MouseLeave, which is three
	problems at once. A pad got nothing at all — GamepadFocus's outline and
	no other sign that the thing under it was alive. A phone got WORSE than
	nothing: a tap fires MouseEnter and nothing ever fires MouseLeave, so the
	last thing touched stayed lit until something else was. And a press looked
	exactly like a hover, because nothing ever moved.

	── FOCUS: ONE IDEA, THREE WAYS IN ──────────────────────────────────────────
	A button is focused when the mouse is over it, when GuiService has it
	selected, or while a finger is down on it. MouseEnter is ignored under the
	Touch scheme, because that is the hover that sticks; selection comes from
	one shared SelectedObject connection for every button here, so D-pad focus
	is not a second system that looks a bit like hover — it IS hover. A finger
	lifting anywhere ends touch focus, so on a phone nothing stays lit after a
	tap.

	    PLAY   springs to FocusScale, its bar widens from 3 to BarFocusWidth,
	           its brackets push BracketPush out — onto GamepadFocus's outline,
	           like a target lock — and the word turns AccentBright
	    nav    the word turns AccentBright and rises NavRise, the sub-line goes
	           TextDim to TextSecondary, and an Accent underline grows from the
	           centre over UnderlineTime

	Both play UI.MenuHover as focus lands. The nav row never made a sound before.

	── PRESS AND RELEASE ───────────────────────────────────────────────────────
	A mouse button down, a finger down, or A held on the selected button: the
	button sits at PressScale. Activated is still the only thing that DOES
	anything — the menu's own handler calls release() and then acts, so nothing
	here can fire a panel. PLAY's release is the pull-chain: it pops to
	ReleaseScale, UI.PullChain plays as the menu turns its page (MenuPage), the
	brackets kick PullKick out and flash white, the bar flashes AccentBright,
	and the bulb behind the menu blinks once. A nav cell pops to
	NavReleaseScale.

	── THE HIT RECT NEVER MOVES ────────────────────────────────────────────────
	Everything a button draws sits on a face inside it — its own rectangle,
	centred on it — and every scale here is the face's, never the button's. A
	UIScale moves the rectangle input is tested against along with the picture,
	so a press that shrank the button took its edge out from under the pointer:
	a click resting in the fringe a hover had grown, or a tap near either end of
	PLAY, was let go outside the button and never fired Activated. The press
	looks exactly as it did; only the drawing moves, and a press that starts on
	a button ends on it.

	GamepadFocus's outline is drawn off the button's rectangle, which no longer
	grows with focus, so the outline is scaled here with the face: the brackets'
	push still lands on it at every scale, as it was drawn to.

	── THE CHROME IS LIT BY THE BULB ───────────────────────────────────────────
	PLAY's bar, its rule, its brackets and the nav underlines are part of the
	fixture: their opacity is multiplied by ChromeFloor + (1 - ChromeFloor) x
	the backdrop's level, the same coupling LIGHT gets, so a brown-out takes them
	down with the room. The WORDS never dim. PLAY, its line and the nav labels
	are read, not lit.

	── IDLE ────────────────────────────────────────────────────────────────────
	After SurgeIdle seconds without an input, a SurgeSize pulse of AccentBright
	climbs PLAY's bar over SurgeTime, and again every SurgeIdle while nobody
	touches anything. It is the "tap here" a phone needs and a desktop does not
	mind. Only while PLAY is on screen and the intro is over.

	── WHO WRITES WHAT ─────────────────────────────────────────────────────────
	This is the only writer of every property it touches on these buttons: the
	face's scale and the outline's size with it, the label's colour, position
	and transparency, the line's transparency (and the colour of PLAY's line,
	through setLineColor), and the bar, rule, brackets, underline and surge
	entirely. UI/MenuIntro does not write any of them; it sets each handle's
	`intro` numbers and this composes them with focus, press and the bulb.
	layoutColumns keeps PLAY's position and size, the label's size and the
	sub-line's position, none of which is touched here.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	Focus and press change colour only: no scale, no widening, no push, no rise,
	no kick, no blink. The underline appears rather than growing, and the idle
	surge becomes the bar brightening and settling, in place. The sounds stay.

	── PURE ────────────────────────────────────────────────────────────────────
	No ScreenGui and no loop. MainMenuController steps step(dt, level) from its
	one RenderStepped, while the menu is open. Every connection is made into the
	menu's trove; every instance this makes — a face and its UIScale per button,
	PLAY's surge — is made in attach. A button at rest costs a few comparisons a
	frame.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local Spring = require(Shared.Util.Spring)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local LAYOUT = UITheme.Layout
local LIGHTS = UITheme.MenuFeel

local CUE = AudioConfig.UI

local ease = UiMotion.ease
local lerp = UiMotion.lerp
local alpha = UiMotion.alpha

--[[ How finely a colour flash is drawn. Each flash is a ramp built once, so a
     frame of it is a table lookup rather than a new Color3. ]]
local FLASH_STEPS = 8

--[[ Within this of its target a spring has arrived, and is put there. A scale
     a thousandth off is not a scale anybody can see, and a spring left to
     approach forever is a property written forever. ]]
local SETTLE = 1e-3

--[[ How far a stick has to be pushed to count as somebody being there.
     GamepadFocus's own deadzone, for the same reason: a worn stick's resting
     noise is not a player. ]]
local STICK_DEADZONE = 0.25

local NO_BRACKETS: { Frame } = table.freeze({})

local function ramp(from: Color3, to: Color3): { Color3 }
	local shades = table.create(FLASH_STEPS + 1)
	for step = 0, FLASH_STEPS do
		shades[step + 1] = from:Lerp(to, step / FLASH_STEPS)
	end
	return table.freeze(shades)
end

local function shadeAt(progress: number): number
	return math.clamp(math.floor(progress * FLASH_STEPS + 0.5), 0, FLASH_STEPS) + 1
end

-- The brackets on a release: white, settling back into the orange they are.
local BRACKET_FLASH = ramp(COLOR.TextPrimary, COLOR.Accent)
-- The bar: orange at 0, AccentBright at 1 — a release, or the calm surge.
local BAR_GLOW = ramp(COLOR.Accent, COLOR.AccentBright)

-- Tenths of a pixel: as fine as a position is worth writing.
local function tenth(value: number): number
	return math.floor(value * 10 + 0.5) / 10
end

-- ── types ───────────────────────────────────────────────────────────────────

export type Kind = "Play" | "Nav"

--[[ The pieces of a button this takes over. PLAY brings its bar, its rule and
     its eight bracket bars; a nav cell brings its underline, which the menu
     builds so layoutColumns can place it. ]]
export type Parts = {
	label: TextLabel,
	line: TextLabel?,
	bar: Frame?,
	rule: Frame?,
	brackets: { Frame }?,
	underline: Frame?,
}

export type Options = {
	kind: Kind,
	--[[ Drawn, but never focused or pressed: a nav entry that is not open
	     yet. Its intro still plays. ]]
	inert: boolean?,
}

--[[
	Where UI/MenuIntro has the button, as numbers. MenuIntro writes these and
	nothing else; this composes them with focus, press and the bulb. At rest
	every one is the value below, which is what a button that has never had an
	intro looks like.
]]
export type Intro = {
	-- The words' opacity: PLAY and its line, or a nav cell's label and line.
	text: number,
	-- PLAY's bar and brackets, as an opacity.
	chrome: number,
	-- PLAY's bar, filled from the top: 0 to 1. Its rule fades up with it.
	fill: number,
	-- PLAY's brackets: 0 at BracketInset, 1 in the corners (past 1 overshoots).
	spread: number,
	-- PLAY's label, in px from its rest.
	slide: number,
	-- A nav cell, in px below its rest.
	rise: number,
}

type Tracker = {
	button: GuiButton,
	hover: boolean,
	selected: boolean,
	touch: boolean,
	mouseDown: boolean,
	padDown: boolean,
	focused: boolean,
	onFocus: ((focused: boolean) -> ())?,
}

type Bracket = {
	frame: Frame,
	cornerX: number,
	cornerY: number,
	-- Which way is in from its corner: +1 from a left or top edge, -1 from the other.
	inX: number,
	inY: number,
}

local Handle = {}
Handle.__index = Handle

export type Handle = typeof(setmetatable(
	{} :: {
		kind: Kind,
		button: GuiButton,
		tracker: Tracker,
		intro: Intro,
		label: TextLabel,
		line: TextLabel?,
		bar: Frame?,
		rule: Frame?,
		surge: Frame?,
		brackets: { Bracket },
		underline: Frame?,
		-- On the face, not the button: see THE HIT RECT NEVER MOVES.
		scale: UIScale,
		--[[ GamepadFocus's outline for this button, and where it rests, as the
		     four numbers of its Position and of its Size. ]]
		outline: GuiObject?,
		outlineAt: { number },
		outlineSize: { number },
		pop: Spring.Spring<number>,
		lean: Spring.Spring<number>,
		-- Where the label and the button rest, as the four numbers of a UDim2.
		labelRest: { number },
		buttonRest: { number },
		labelColor: Color3,
		lineAlpha: number,
		lineColor: Color3,
		lineLit: Color3,
		barWidth: number,
		reach: number,
		kickAt: number,
		surgeAt: number,
		-- A release has just put the scale on its pop, which is shown as it is for one frame.
		popped: boolean,
		shown: { [string]: any },
	},
	Handle
))

local MenuFeel = {}
MenuFeel.__index = MenuFeel

export type MenuFeel = typeof(setmetatable(
	{} :: {
		trove: Trove.Trove,
		trackers: { Tracker },
		handles: { Handle },
		quiet: boolean,
		idle: number,
		nextSurge: number,
	},
	MenuFeel
))

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ Calls a method on another controller if it exists, without caring whether
     it does — the bulb behind the menu is presentation, and a client without
     one still gets a PLAY that works. ]]
local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

local function isTouch(): boolean
	local input = Registry.find("InputController")
	if input and typeof(input.getScheme) == "function" then
		local ok, scheme = pcall(input.getScheme, input)
		return ok and scheme == "Touch"
	end
	return false
end

-- A write is owed: `value` differs from what was last written under `key`.
local function changed(handle: Handle, key: string, value: any): boolean
	local shown = handle.shown
	if shown[key] == value then
		return false
	end
	shown[key] = value
	return true
end

local function udim(values: { number }, dx: number, dy: number): UDim2
	return UDim2.new(values[1], values[2] + dx, values[3], values[4] + dy)
end

local function unpackUDim2(value: UDim2): { number }
	return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
end

--[[ Puts a spring on `value` with nothing left in it. Spring:reset would do,
     but it also moves the target, and a target is the one thing step decides. ]]
local function park(spring: Spring.Spring<number>, value: number)
	spring.position = value
	spring.velocity = 0
end

--[[ Advances a spring toward the target it has been given, and puts it on the
     target once it is there. Returns where it is. ]]
local function advance(spring: Spring.Spring<number>, dt: number): number
	if spring:isSettled(SETTLE) then
		park(spring, spring.target)
		return spring.target
	end
	return UiMotion.springStep(spring, dt)
end

-- ── focus ───────────────────────────────────────────────────────────────────

local function newTracker(button: GuiButton, onFocus: ((focused: boolean) -> ())?): Tracker
	return {
		button = button,
		hover = false,
		selected = GuiService.SelectedObject == button,
		touch = false,
		mouseDown = false,
		padDown = false,
		focused = false,
		onFocus = onFocus,
	}
end

--[[ The three per-button sources. Selection and every release are shared — see
     new — so a button costs four connections and no more. ]]
local function watch(self: MenuFeel, tracker: Tracker)
	local trove = self.trove
	local button = tracker.button
	trove:connect(button.MouseEnter, function()
		-- The hover a phone never takes back. See the header.
		if not isTouch() then
			tracker.hover = true
		end
	end)
	trove:connect(button.MouseLeave, function()
		tracker.hover = false
		-- Dragged off while held: a real button comes back up.
		tracker.mouseDown = false
	end)
	trove:connect(button.MouseButton1Down, function()
		tracker.mouseDown = true
		if isTouch() then
			tracker.touch = true
		end
	end)
	trove:connect(button.MouseButton1Up, function()
		tracker.mouseDown = false
	end)
	table.insert(self.trackers, tracker)
end

-- ── the build ───────────────────────────────────────────────────────────────

--[[
	The manager for one screen's buttons. Every connection goes into `trove`,
	which is the menu's: the shared selection watch, the releases, and the
	inputs that count as somebody being there.
]]
function MenuFeel.new(trove: Trove.Trove): MenuFeel
	local self: MenuFeel = setmetatable({
		trove = trove,
		trackers = {},
		handles = {},
		quiet = false,
		idle = 0,
		nextSurge = LIGHTS.SurgeIdle,
	}, MenuFeel) :: any

	-- One watch on the selection for every button here, rather than one each.
	trove:connect(GuiService:GetPropertyChangedSignal("SelectedObject"), function()
		local selected = GuiService.SelectedObject
		for _, tracker in self.trackers do
			tracker.selected = selected ~= nil and selected == tracker.button
		end
	end)

	trove:connect(UserInputService.InputBegan, function(input: InputObject)
		self:wake()
		-- A held on the selected button presses it; Activated still decides whether it fires.
		if input.KeyCode == Enum.KeyCode.ButtonA then
			local selected = GuiService.SelectedObject
			if selected then
				for _, tracker in self.trackers do
					if tracker.button == selected then
						tracker.padDown = true
					end
				end
			end
		end
	end)

	--[[ Every release, wherever it lands. A finger lifted off a button never
	     tells the button, and a press dragged off and let go elsewhere is
	     still over. ]]
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			for _, tracker in self.trackers do
				tracker.mouseDown = false
				tracker.touch = false
			end
		elseif input.KeyCode == Enum.KeyCode.ButtonA then
			for _, tracker in self.trackers do
				tracker.padDown = false
			end
		end
	end)

	trove:connect(UserInputService.InputChanged, function(input: InputObject)
		local kind = input.UserInputType
		if
			kind == Enum.UserInputType.MouseMovement
			or kind == Enum.UserInputType.MouseWheel
			or kind == Enum.UserInputType.Touch
		then
			self:wake()
		elseif
			(input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2)
			and input.Position.Magnitude >= STICK_DEADZONE
		then
			self:wake()
		end
	end)

	return self
end

--[[
	Takes a button over. `parts` are the pieces it already has; this moves
	everything the button draws onto a face inside it with a UIScale on that
	(THE HIT RECT NEVER MOVES) and, for PLAY, adds the idle surge inside its
	bar — the bar clips it, which is safe because nothing in it is rotated.

	Every rest value is read off the parts as they are now, so the menu builds
	them exactly as it always has and this only ever moves them away from that
	and back.
]]
function MenuFeel.attach(self: MenuFeel, button: GuiButton, parts: Parts, opts: Options): Handle
	--[[ The face is the button's own rectangle, hung from its centre so the
	     scale works about the middle, as the button's own did. A child moved
	     onto it keeps its place, because the two rectangles are one, and its
	     draw order, because they move in the order they were made. A Frame is
	     not Active, so every press still lands on the button underneath. ]]
	local drawn = button:GetChildren()
	-- It is pressed here, by its face, and has no use for the sheet every other button has.
	Widgets.still(button)
	local face = Widgets.frame(button, "Face", COLOR.Background, 1)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)
	for _, child in drawn do
		if child:IsA("GuiObject") then
			child.Parent = face
		end
	end

	local scale = Instance.new("UIScale")
	scale.Name = "Feel"
	scale.Parent = face
	local outline = button.SelectionImageObject

	local brackets: { Bracket } = {}
	for _, frame in parts.brackets or NO_BRACKETS do
		local anchor = frame.AnchorPoint
		table.insert(brackets, {
			frame = frame,
			cornerX = anchor.X,
			cornerY = anchor.Y,
			inX = if anchor.X < 0.5 then 1 else -1,
			inY = if anchor.Y < 0.5 then 1 else -1,
		})
	end

	local bar = parts.bar
	local surge: Frame? = nil
	if opts.kind == "Play" and bar then
		bar.ClipsDescendants = true
		local pulse = Widgets.frame(bar, "Surge", COLOR.AccentBright, 1)
		pulse.Size = UDim2.new(1, 0, 0, LIGHTS.SurgeSize)
		pulse.Visible = false
		surge = pulse
	end

	local line = parts.line
	local tracker = newTracker(button, nil)
	local handle: Handle = setmetatable({
		kind = opts.kind,
		button = button,
		tracker = tracker,
		intro = { text = 1, chrome = 1, fill = 1, spread = 1, slide = 0, rise = 0 },
		label = parts.label,
		line = line,
		bar = bar,
		rule = parts.rule,
		surge = surge,
		brackets = brackets,
		underline = parts.underline,
		scale = scale,
		outline = outline,
		outlineAt = if outline then unpackUDim2(outline.Position) else {},
		outlineSize = if outline then unpackUDim2(outline.Size) else {},
		pop = UiMotion.spring(1, LIGHTS.SpringSpeed, LIGHTS.SpringDamping),
		lean = UiMotion.spring(0, LIGHTS.SpringSpeed, LIGHTS.SpringDamping),
		labelRest = unpackUDim2(parts.label.Position),
		buttonRest = unpackUDim2(button.Position),
		labelColor = parts.label.TextColor3,
		lineAlpha = if line then line.TextTransparency else 0,
		lineColor = if line then line.TextColor3 else COLOR.TextDim,
		--[[ What the line turns when the button is focused. PLAY's line is the
		     invitation's to colour, not focus's; a nav sub-line lifts a step. ]]
		lineLit = if opts.kind == "Play"
			then (if line then line.TextColor3 else COLOR.TextSecondary)
			else COLOR.TextSecondary,
		barWidth = if bar then bar.Size.X.Offset else 0,
		reach = 0,
		kickAt = math.huge,
		surgeAt = -1,
		popped = false,
		shown = {},
	}, Handle) :: any

	if not opts.inert then
		watch(self, tracker)
	end
	table.insert(self.handles, handle)
	return handle
end

--[[ Focus without the feel: the source logic alone, for a button that draws
     its own hover. The mode cards and the buttons over them use it, so a pad
     walking along them lights them exactly as a mouse does.
     `onFocus` is called with every change, and UI.MenuHover plays as focus
     lands. ]]
function MenuFeel.track(self: MenuFeel, button: GuiButton, onFocus: (focused: boolean) -> ())
	watch(self, newTracker(button, onFocus))
end

--[[ Forgets every hover, touch and press. For the menu opening: a mouse that
     was over PLAY when the menu went away may be anywhere now, and a hidden
     ScreenGui does not hear it leave. Selection is read fresh. ]]
function MenuFeel.reset(self: MenuFeel)
	local selected = GuiService.SelectedObject
	for _, tracker in self.trackers do
		tracker.hover = false
		tracker.touch = false
		tracker.mouseDown = false
		tracker.padDown = false
		tracker.selected = selected ~= nil and selected == tracker.button
	end
end

--[[ No hover sound while `on`. The intro turns it on: focus lands on PLAY at
     t 0 on a pad, and a tick on top of the title switching on is a tick for
     nothing. The visuals still follow focus. ]]
function MenuFeel.setQuiet(self: MenuFeel, on: boolean)
	self.quiet = on == true
end

-- Somebody is there: the idle clock starts again.
function MenuFeel.wake(self: MenuFeel)
	self.idle = 0
	self.nextSurge = LIGHTS.SurgeIdle
end

-- ── release ─────────────────────────────────────────────────────────────────

--[[
	The visual half of a press landing, called by the menu's Activated handler
	before it acts. Activated is the only thing that does anything; this only
	shows that it happened.

	PLAY is the pull-chain: UI.PullChain (the menu's page turns beside it, MenuPage),
	a pop to ReleaseScale, the brackets kicked out and flashed, the bar flashed,
	and one blink of the bulb. A nav cell pops to NavReleaseScale. Under Reduce
	Motion only the flashes and the sound are left.
]]
function Handle.release(self: Handle)
	local tracker = self.tracker
	tracker.mouseDown = false
	tracker.padDown = false
	tracker.touch = false
	local reduced = UiMotion.isReduced()
	if self.kind == "Play" then
		UiSound.play(CUE.PullChain)
		self.kickAt = 0
		if not reduced then
			park(self.pop, LIGHTS.ReleaseScale)
			self.popped = true
			callController("MenuBackdrop", "blink", LIGHTS.PullBlink, LIGHTS.PullBlinkTime)
		end
	elseif not reduced then
		park(self.pop, LIGHTS.NavReleaseScale)
		self.popped = true
	end
end

--[[ PLAY's strapline turns AccentBright when somebody has invited the player,
     or has picked a mode before them. MainMenuController:refreshPlayLine says
     when, and it is written here so the line has one writer. ]]
function Handle.setLineColor(self: Handle, color: Color3)
	self.lineColor = color
	self.lineLit = color
end

-- ── the frame ───────────────────────────────────────────────────────────────

local function stepPlay(handle: Handle, dt: number, coupling: number, reduced: boolean, lean: number)
	local intro = handle.intro

	--[[ The release: kickAt counts up from the press landing. The flash is a
	     colour and survives Reduce Motion; the kick is a movement and does not. ]]
	local flash = 0
	local kick = 0
	if handle.kickAt < math.huge then
		--[[ Drawn where it is, THEN advanced: the first frame after a press is
		     the full kick and the full flash, whatever the frame rate. ]]
		local a = alpha(handle.kickAt, FEEL.PunchTime)
		if a >= 1 then
			handle.kickAt = math.huge
		else
			handle.kickAt += dt
			flash = 1 - a
			if not reduced then
				kick = LIGHTS.PullKick * (1 - ease.outQuad(a))
			end
		end
	end

	--[[ The idle surge: a pulse climbing the bar, or under Reduce Motion the bar
	     brightening and settling where it is. ]]
	local glow = flash
	local climb = -1
	if handle.surgeAt >= 0 then
		handle.surgeAt += dt
		local a = alpha(handle.surgeAt, LIGHTS.SurgeTime)
		if a >= 1 then
			handle.surgeAt = -1
		elseif reduced then
			glow = math.max(glow, 1 - math.abs(2 * a - 1))
		else
			climb = a
		end
	end

	-- The chrome's transparency this frame: the intro's opacity, lit by the bulb.
	local chromeFade = 1 - intro.chrome * coupling

	local bar = handle.bar
	if bar then
		-- Both asked, so neither cache is left behind when only one moved.
		local width = math.floor(lerp(handle.barWidth, LIGHTS.BarFocusWidth, lean) + 0.5)
		local widened = changed(handle, "barWidth", width)
		local filled = changed(handle, "barFill", intro.fill)
		if widened or filled then
			bar.Size = UDim2.new(0, width, intro.fill, -LAYOUT.BorderThickness * intro.fill)
		end
		local shade = shadeAt(glow)
		if changed(handle, "barShade", shade) then
			bar.BackgroundColor3 = BAR_GLOW[shade]
		end
		if changed(handle, "barAlpha", chromeFade) then
			bar.BackgroundTransparency = chromeFade
		end
	end

	local surge = handle.surge
	if surge then
		local climbing = climb >= 0
		if changed(handle, "surgeOn", climbing) then
			surge.Visible = climbing
		end
		if climbing then
			if changed(handle, "surgeAt", climb) then
				-- From just under the bar to just over it: the bar clips both ends.
				surge.Position = UDim2.new(0, 0, 1 - climb, -LIGHTS.SurgeSize * climb)
			end
			if changed(handle, "surgeAlpha", chromeFade) then
				surge.BackgroundTransparency = chromeFade
			end
		end
	end

	local rule = handle.rule
	if rule then
		local fade = 1 - math.min(intro.fill, intro.chrome) * coupling
		if changed(handle, "ruleAlpha", fade) then
			rule.BackgroundTransparency = fade
		end
	end

	--[[ The brackets: in from BracketInset to the corners on the intro's spread,
	     then out by the focus push and the release kick. All eight move as one,
	     so the frame is worked out once and written to each. ]]
	local push = tenth(LIGHTS.BracketPush * lean + kick)
	local moved = changed(handle, "push", push)
	local spread = changed(handle, "spread", intro.spread)
	local shade = shadeAt(1 - flash)
	local tinted = changed(handle, "bracketShade", shade)
	local faded = changed(handle, "bracketAlpha", chromeFade)
	if moved or spread or tinted or faded then
		local inset = LIGHTS.BracketInset * (1 - intro.spread)
		for _, bracket in handle.brackets do
			local frame = bracket.frame
			if moved or spread then
				frame.Position = UDim2.new(
					bracket.cornerX + bracket.inX * inset,
					-bracket.inX * push,
					bracket.cornerY + bracket.inY * inset,
					-bracket.inY * push
				)
			end
			if tinted then
				frame.BackgroundColor3 = BRACKET_FLASH[shade]
			end
			if faded then
				frame.BackgroundTransparency = chromeFade
			end
		end
	end
end

local function stepNav(handle: Handle, dt: number, coupling: number, reduced: boolean)
	local intro = handle.intro

	-- The cell rising into place on the intro; it carries everything in it.
	local rise = tenth(intro.rise)
	if changed(handle, "rise", rise) then
		handle.button.Position = udim(handle.buttonRest, 0, rise)
	end

	--[[ The underline, from the centre out. Linear in time and eased in width,
	     so it is quick off the mark and lands softly; it simply appears under
	     Reduce Motion. ]]
	local underline = handle.underline
	if underline then
		local goal = if handle.tracker.focused then 1 else 0
		if reduced then
			handle.reach = goal
		elseif handle.reach ~= goal then
			local stride = dt / LIGHTS.UnderlineTime
			handle.reach = if goal > handle.reach
				then math.min(handle.reach + stride, 1)
				else math.max(handle.reach - stride, 0)
		end
		local width = ease.outQuad(handle.reach)
		local shown = width > 0
		if changed(handle, "underOn", shown) then
			underline.Visible = shown
		end
		if shown then
			if changed(handle, "underWidth", width) then
				underline.Size = UDim2.new(width, 0, 0, LAYOUT.BorderThickness)
			end
			local fade = 1 - intro.text * coupling
			if changed(handle, "underAlpha", fade) then
				underline.BackgroundTransparency = fade
			end
		end
	end
end

local function stepHandle(handle: Handle, dt: number, coupling: number, reduced: boolean)
	local tracker = handle.tracker
	local focused = tracker.focused
	local pressed = tracker.touch or tracker.mouseDown or tracker.padDown
	local play = handle.kind == "Play"
	local intro = handle.intro

	--[[ The scale. Down is down at once — a press that eased in would read as
	     lag — and everything else springs: up to FocusScale, back to rest, and
	     out of the pop a release leaves it in. ]]
	local pop = handle.pop
	local scale = 1
	if reduced then
		handle.popped = false
		park(pop, 1)
		pop.target = 1
	elseif pressed then
		handle.popped = false
		local down = if play then LIGHTS.PressScale else LIGHTS.NavPressScale
		park(pop, down)
		pop.target = down
		scale = down
	else
		pop.target = if play and focused then LIGHTS.FocusScale else 1
		if handle.popped then
			--[[ The frame after a release shows the pop itself. Stepped at once,
			     a spring this stiff is more than half way home by the first
			     frame a 30 fps phone draws, and the pop is never seen. ]]
			handle.popped = false
			scale = pop.position
		else
			scale = math.floor(advance(pop, dt) * 10000 + 0.5) / 10000
		end
	end
	if changed(handle, "scale", scale) then
		handle.scale.Scale = scale
		--[[ The outline as if it hung on the face: its rest rectangle scaled by
		     the same amount about the button's centre, so a pad's focus still
		     grows it and the pushed brackets still sit on its line. ]]
		local outline = handle.outline
		if outline then
			local at, size = handle.outlineAt, handle.outlineSize
			outline.Position = UDim2.new(
				0.5 + scale * (at[1] - 0.5),
				scale * at[2],
				0.5 + scale * (at[3] - 0.5),
				scale * at[4]
			)
			outline.Size = UDim2.new(scale * size[1], scale * size[2], scale * size[3], scale * size[4])
		end
	end

	-- How far into its focused pose: 0 to 1, with the spring's one overshoot.
	local leanSpring = handle.lean
	local lean = 0
	if reduced then
		park(leanSpring, 0)
		leanSpring.target = 0
	else
		leanSpring.target = if focused then 1 else 0
		lean = advance(leanSpring, dt)
	end

	--[[ The words. Never coupled to the bulb: they are read, not lit. PLAY's
	     slides in on the intro; a nav label rises NavRise on focus. ]]
	local label = handle.label
	local dx = if play then tenth(intro.slide) else 0
	local dy = if play then 0 else tenth(-LIGHTS.NavRise * lean)
	local slid = changed(handle, "labelX", dx)
	local rose = changed(handle, "labelY", dy)
	if slid or rose then
		label.Position = udim(handle.labelRest, dx, dy)
	end
	local ink = 1 - intro.text
	if changed(handle, "labelAlpha", ink) then
		label.TextTransparency = ink
	end
	local color = if focused then COLOR.AccentBright else handle.labelColor
	if changed(handle, "labelColor", color) then
		label.TextColor3 = color
	end

	local line = handle.line
	if line then
		local lineInk = 1 - intro.text * (1 - handle.lineAlpha)
		if changed(handle, "lineAlpha", lineInk) then
			line.TextTransparency = lineInk
		end
		local lineColor = if focused then handle.lineLit else handle.lineColor
		if changed(handle, "lineColor", lineColor) then
			line.TextColor3 = lineColor
		end
	end

	if play then
		stepPlay(handle, dt, coupling, reduced, lean)
	else
		stepNav(handle, dt, coupling, reduced)
	end
end

--[[
	One frame, from the menu's RenderStepped while it is open. `level` is the
	backdrop's, already sampled for this frame (UI/MenuIntro reads it once and
	the fixture and this share it).
]]
function MenuFeel.step(self: MenuFeel, dt: number, level: number)
	local reduced = UiMotion.isReduced()
	local touch = isTouch()

	for _, tracker in self.trackers do
		local button = tracker.button
		--[[ A button that has gone away is not under anything. A hidden button
		     does not hear the mouse leave, and PLAY is hidden on the mode page. ]]
		if not button.Visible then
			tracker.hover = false
			tracker.touch = false
			tracker.mouseDown = false
			tracker.padDown = false
		end
		local focused = button.Visible
			and ((tracker.hover and not touch) or tracker.selected or tracker.touch)
		if focused ~= tracker.focused then
			tracker.focused = focused
			if focused and not self.quiet then
				UiSound.play(CUE.MenuHover)
			end
			local onFocus = tracker.onFocus
			if onFocus then
				onFocus(focused)
			end
		end
	end

	--[[ The idle surge. A long frame that skips past several marks plays one
	     surge, not a queue of them. ]]
	self.idle += dt
	if self.idle >= self.nextSurge then
		while self.idle >= self.nextSurge do
			self.nextSurge += LIGHTS.SurgeIdle
		end
		if not self.quiet then
			for _, handle in self.handles do
				if handle.kind == "Play" and handle.surge and handle.button.Visible then
					handle.surgeAt = 0
				end
			end
		end
	end

	local coupling = LIGHTS.ChromeFloor + (1 - LIGHTS.ChromeFloor) * math.clamp(level, 0, 1)
	for _, handle in self.handles do
		stepHandle(handle, dt, coupling, reduced)
	end
end

return MenuFeel
