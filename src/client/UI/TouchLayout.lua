--!strict
--[[
	TouchLayout — where the in-round interface stands on a phone, on a tablet,
	and round a thumb.

		local screen = TouchLayout.now()           -- the screen, in reference px
		TouchLayout.panelFoot(screen)              -- where the health bars stop
		TouchLayout.countdown(screen.height, ...)  -- where the big number goes
		TouchLayout.onChanged(relayout)            -- a resize, or another input

	── WHY ONE MODULE ──────────────────────────────────────────────────────────
	A dozen controllers draw during a round and each knew its own numbers. On a
	desktop there is room for that. On an iPhone, 520 reference pixels tall, the
	health bars were lifted off the thumbstick by one file, straight into the
	ability cards another file drew, which stood on the clue card a third one
	placed; the prompt lay over a button only the pad knew about. Every one of
	those was a number that was right in its own file.

	So the numbers two files have to agree on are here: where the thumbstick
	ends, where the pad's buttons are, how the left column shares its height,
	what the middle of the screen has room for. scripts/touch_hud.py lays every
	piece out from these same rules on every phone, tablet and desktop size it
	knows and fails if two of them touch.

	── SHORT, AND TOUCH ────────────────────────────────────────────────────────
	Two different questions. `short` is a screen under Moment.CompactHeight in
	reference px, which is every phone and no tablet: there is less room, so
	pieces are smaller, whatever is driving. `touch` is a thumb: there is a
	stick and a pad to stay off, whatever the size. A phone with a controller
	clipped to it is short and not touch.

	── REFERENCE PX, FROM THE EDGE A PIECE HANGS FROM ──────────────────────────
	Everything in and out is in reference px (UI/ScaleLayer), except what is
	handed to stick(). The pad's and the health bars' feet are distances up from
	the bottom edge, because they and the hotbar all hang from there; everything
	else is a depth down from the top.

	Pure apart from now(), which asks the camera, Roblox's top bar and
	InputController, and remembers its last answer so that a caller in a frame
	loop allocates nothing. It owns no loop and no Instance.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlayerListConfig = require(Shared.Config.PlayerListConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)

local CROSSHAIR = UITheme.Crosshair
local LAYOUT = UITheme.Layout
local TEXT = UITheme.TextSize

local MARGIN = LAYOUT.ScreenMargin
local GAP = LAYOUT.ElementGap
local STROKE = LAYOUT.BorderThickness

-- The least clear space between two pieces that do not belong together.
local CLEAR = 4

-- How far the crosshair's ticks stand from the middle at full spread.
local REACH = CROSSHAIR.MaxGap + CROSSHAIR.Length

-- A fingertip, in real px.
local FINGER = 44

export type Screen = {
	-- The device-safe picture, in reference px.
	width: number,
	height: number,
	-- Under Moment.CompactHeight: a phone, or a window about as short.
	short: boolean,
	-- The Touch scheme is driving: the pad is up and so is Roblox's thumbstick.
	touch: boolean,
	-- The foot of Roblox's own top bar.
	topbar: number,
	-- How far in from the left its buttons run along it. 0 where Roblox does not say.
	chrome: number,
	-- How far up from the foot the resting thumbstick's ring reaches, and how far in from the left. 0 without touch.
	stickTop: number,
	stickRight: number,
	-- The least across, either way, that a fingertip can be asked to hit.
	tap: number,
}

local TouchLayout = {}

-- ── the screen ──────────────────────────────────────────────────────────────

function TouchLayout.isShort(height: number): boolean
	return height < UITheme.Moment.CompactHeight
end

--[[
	Roblox's movement thumbstick at rest: how far up from the foot of the screen
	its ring reaches and how far in from the left, in reference px, from REAL px
	in.

	It is not ours and it does not scale with our layer, so these are its own
	numbers: the dynamic thumbstick rests its ring at 3.3 ring sizes out and 2.8
	up, 3.7 across, and draws a ring size of 20 on a phone and 40 where the
	shorter side of the screen under the top bar is over 500. Measured on the
	tester's two pictures as well: an iPhone 14 has it at 66 and 56, radius 37,
	and an iPad at 131 and 113, radius 74.
]]
local STICK_SPLIT = 500
local STICK_SMALL = table.freeze({ out = 66, up = 56, radius = 37 })
local STICK_BIG = table.freeze({ out = 132, up = 112, radius = 74 })

function TouchLayout.stick(width: number, height: number, topbar: number, factor: number): (number, number)
	local big = math.min(width, height - topbar) > STICK_SPLIT
	local rest = if big then STICK_BIG else STICK_SMALL
	return (rest.up + rest.radius) / factor, (rest.out + rest.radius) / factor
end

--[[ Whether a finger is driving. Asked rather than remembered: a controller
     paired in the middle of a round changes it. ]]
local function touchDriving(): boolean
	local input = Registry.find("InputController")
	if not input or typeof(input.getScheme) ~= "function" then
		return false
	end
	local ok, scheme = pcall(input.getScheme, input)
	return ok and scheme == "Touch"
end

local lastScreen: Screen? = nil
local lastSize = Vector2.zero
local lastInset = -1

--[[ The screen as it is now. The same table until something about it changes,
     so ask as often as you like and never write to it. A camera that has no
     size yet, the first frame or two of a client, is answered as the desktop
     everything was drawn for. ]]
function TouchLayout.now(): Screen
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.zero
	local inset = GuiService:GetGuiInset().Y
	local touch = touchDriving()
	local last = lastScreen
	if last and size == lastSize and inset == lastInset and touch == last.touch then
		return last
	end
	lastSize = size
	lastInset = inset

	local factor = math.max(ScaleLayer.getFactor(), 0.01)
	local known = size.X > 0 and size.Y > 0
	local height = if known then size.Y / factor else UITheme.Scale.ReferenceHeight
	local stickTop, stickRight = 0, 0
	if touch and known then
		stickTop, stickRight = TouchLayout.stick(size.X, size.Y, inset, factor)
	end
	local screen: Screen = table.freeze({
		width = if known then size.X / factor else height * 16 / 9,
		height = height,
		short = TouchLayout.isShort(height),
		touch = touch,
		topbar = inset / factor,
		chrome = if known then SafeArea.read().left else 0,
		stickTop = stickTop,
		stickRight = stickRight,
		tap = math.ceil(FINGER / factor),
	})
	lastScreen = screen
	return screen
end

-- Roblox's row of buttons can grow with nothing now() compares having moved, so it is asked again after this.
SafeArea.changed:connect(function()
	lastScreen = nil
end)

type Callback = () -> ()

--[[ Calls `fn` whenever now() may answer differently: the screen changing size,
     Roblox's top bar moving, or the player picking up another input. Returns
     the function that stops it, which is what a Trove wants. Ask from start(),
     when InputController is certain to be there. ]]
function TouchLayout.onChanged(fn: Callback): Callback
	local resized = SafeArea.changed:connect(function()
		fn()
	end)
	local input = Registry.find("InputController")
	local swapped = if input and input.schemeChanged
		then input.schemeChanged:connect(function()
			fn()
		end)
		else nil
	return function()
		resized:disconnect()
		if swapped then
			swapped:disconnect()
		end
	end
end

-- ── type ────────────────────────────────────────────────────────────────────

--[[ The smallest type anything read in a fight is set in. TextSize.Tiny is 12,
     which a phone draws at its 0.75 floor as nine points, and a tablet is held
     at arm's length: both get TextSize.Small. ]]
function TouchLayout.smallText(screen: Screen): number
	return if screen.touch or screen.short then TEXT.Small else TEXT.Tiny
end

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local ONE_LINE = Vector2.new(9999, 200)
-- Ems a character if TextService will not answer: wider than either face sets.
local GUESS = 0.6

-- How wide `text` sets on one line, in the px `size` is in.
function TouchLayout.textWidth(text: string, size: number, font: Enum.Font): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, ONE_LINE)
	end)
	return if ok and typeof(bounds) == "Vector2" then bounds.X else (utf8.len(text) or #text) * size * GUESS
end

-- How many lines `text` takes in a box `wide` across, breaking at its spaces.
function TouchLayout.textRows(text: string, size: number, font: Enum.Font, wide: number): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, Vector2.new(wide, ONE_LINE.X))
	end)
	return if ok and typeof(bounds) == "Vector2"
		then math.max(math.round(bounds.Y / size), 1)
		else math.ceil(TouchLayout.textWidth(text, size, font) / wide)
end

--[[ The size `text` is set in to fit `room`: `largest` if it fits, else as much
     smaller as it needs, never under `smallest`. Measured, and not TextScaled
     under a UITextSizeConstraint: a constraint is in REAL px whatever scale
     layer it is in, so on a phone a MinTextSize of 12 is 16 of ours and a long
     name ran out of its box instead of shrinking into it. ]]
function TouchLayout.fitText(
	text: string,
	font: Enum.Font,
	room: number,
	largest: number,
	smallest: number
): number
	local size = largest
	while size > smallest and TouchLayout.textWidth(text, size, font) > room do
		size -= 1
	end
	return size
end

-- `text` as much of it as `room` holds at that size, with three dots for the rest. Whole letters, whatever alphabet.
function TouchLayout.cutText(text: string, font: Enum.Font, size: number, room: number): string
	local cut = text
	local letters = utf8.len(text) or 0
	while letters > 1 and TouchLayout.textWidth(cut, size, font) > room do
		letters -= 1
		cut = string.sub(text, 1, (utf8.offset(text, letters + 1) or 1) - 1) .. "…"
	end
	return cut
end

-- ── the left column ─────────────────────────────────────────────────────────
--[[
	From the top: Roblox's own buttons, the orders card, the clue card, the
	survivors' health bars, the thumbstick. On a phone that is more than 520 px
	can hold, so on a short screen the orders card is its header alone, the
	teammates' bars are slim, and the column starts right under the buttons. The
	health bars never give way: your own is full size at the bottom of the stack
	on every screen.
]]

-- Between the thumbstick's ring and your own health bar.
local STICK_CLEAR = 8
-- A teammate's bar on a short screen: the name at TextSize.Small, and a thin bar under it.
local SLIM_PANEL = 28
local MAX_PANELS = 4

local CARD_WIDTH = 208
--[[ Half the boss bar (UI/BossBarController, 420 across), its border, the
     card's margin and border, and the gap between the two. On the narrowest
     phones the bar's left end reaches the card, so the card gives it room. ]]
local CARD_KEEP_OUT = 210 + STROKE + MARGIN + STROKE + CLEAR

--[[ Who stands at the foot of the left column, and what each is asked for the
     top of what it draws there, in our px from the top of the screen or nil. ]]
local COLUMN = table.freeze({
	table.freeze({ "HudController", "getPanelTop" }),
	table.freeze({ "AbilityController", "getCardTop" }),
})

--[[ How far down the screen the cards of the left column may come: to the
     survivors' health bars, or to the ability cards over them where those are
     drawn. The foot of the screen when neither is up. Asked, because how many
     bars there are is the roster's business. ]]
function TouchLayout.columnFloor(): number
	local floor = TouchLayout.now().height
	for _, entry in COLUMN do
		local controller = Registry.find(entry[1])
		if controller and typeof(controller[entry[2]]) == "function" then
			local ok, top = pcall(controller[entry[2]], controller)
			if ok and typeof(top) == "number" then
				floor = math.min(floor, top)
			end
		end
	end
	return floor
end

-- Where the left column starts, under Roblox's buttons.
function TouchLayout.cardTop(screen: Screen): number
	local margin = if screen.short then 0 else MARGIN
	return math.floor(margin + screen.topbar + GAP + 0.5)
end

-- How wide the orders card and the clue card under it are.
function TouchLayout.cardWidth(screen: Screen): number
	return if screen.short
		then math.min(CARD_WIDTH, math.floor(screen.width / 2 - CARD_KEEP_OUT))
		else CARD_WIDTH
end

-- How far up from the foot the bottom health bar stops.
function TouchLayout.panelFoot(screen: Screen): number
	return if screen.touch then math.ceil(screen.stickTop) + STICK_CLEAR else MARGIN
end

function TouchLayout.panelHeight(screen: Screen, mine: boolean): number
	return if screen.short and not mine then SLIM_PANEL else LAYOUT.SurvivorPanelHeight
end

-- How tall a stack of `count` health bars is, yours included.
function TouchLayout.stackHeight(screen: Screen, count: number): number
	if count <= 0 then
		return 0
	end
	return TouchLayout.panelHeight(screen, true)
		+ (count - 1) * (TouchLayout.panelHeight(screen, false) + LAYOUT.SurvivorPanelGap)
end

--[[ How far up from the foot the ability cards stop: over a full team's health
     bars, whoever is in it. Only drawn without touch; with it the pad's own
     buttons do the job. A phone with a controller clipped to it has the clue
     card right over them, so there the air between the two is all it can be. ]]
function TouchLayout.abilityFoot(screen: Screen): number
	local air = if screen.short then 8 else 14
	return TouchLayout.panelFoot(screen) + TouchLayout.stackHeight(screen, MAX_PANELS) + air
end

-- ── the pad ─────────────────────────────────────────────────────────────────

export type Spot = { x: number, y: number, size: number }

--[[ The ring is the whole of a circular button's edge, so it carries more of the
     read than a square one's border does and is drawn a little heavier. Drawn
     OUTSIDE the button (a UIStroke's border is), so it counts as space. ]]
TouchLayout.RingIdle = 2
TouchLayout.RingHeld = 3

--[[
	Where each button sits, as an offset from the pad's bottom-right corner.
	TouchController draws them and says why each is where it is; they are here
	because the prompt, the kill feed and the strip under the wave clock all have
	to know where the pad ends.

	Every gap is 10: two rings held at once and the 4 px that must still be clear
	between them.

	Ping's place is only ever used on a tablet: see pingApart. HEAL is next to it there,
	at the inside end of that row and no farther in than MELEE under it, so nothing that
	keeps off the pad has to move for it. On a phone it is the next one along from the
	abilities a player has, which is as near to the thumb as there is a place. Either way
	it is up from the arc a thumb rests in, with the gap the abilities have under them.
]]
TouchLayout.Pad = table.freeze({
	Fire = { x = 0, y = 0, size = 86 } :: Spot,
	Jump = { x = 96, y = 0, size = 80 } :: Spot,
	Aim = { x = 186, y = 0, size = 64 } :: Spot,
	Reload = { x = 260, y = 0, size = 60 } :: Spot,
	Shove = { x = 22, y = 96, size = 64 } :: Spot,
	Crouch = { x = 96, y = 96, size = 64 } :: Spot,
	Interact = { x = 170, y = 96, size = 64 } :: Spot,
	Melee = { x = 250, y = 96, size = 64 } :: Spot,
	Ability1 = { x = 22, y = 190, size = 64 } :: Spot,
	Ability2 = { x = 96, y = 190, size = 64 } :: Spot,
	Ping = { x = 170, y = 190, size = 64 } :: Spot,
	Heal = { x = 250, y = 190, size = 64 } :: Spot,
})

--[[ How far past its edge a button still takes a finger: half of a gap, so one that
     comes down between two of them is on one of them. It went to the world behind the
     pad, and a JUMP pressed a millimeter off did nothing at all. The abilities have
     none of it, being the two nobody should press by accident. ]]
TouchLayout.PadReach = 5

--[[ The button furthest in of each of the two rows that are always there, the upper
     one first: where the pad ends, for whatever has to stay beside it. ]]
TouchLayout.PadEnds = table.freeze({ "Melee", "Reload" })

--[[ Whether PING has a place of its own, over USE at the end of the abilities'
     row. A tablet has the room. On a phone that row runs into the pause button,
     so there it stays on USE's button, which is PING whenever there is nothing
     to use (TouchController). ]]
function TouchLayout.pingApart(screen: Screen): boolean
	return screen.touch and not screen.short
end

--[[ How far up from the foot the pad stands: over the hotbar and the ammo panel,
     and on a tall screen over the wallet's line as well. On a short one the
     wallet is in the ammo panel's empty corner (HudController), and the pad has
     its strip. ]]
function TouchLayout.padFoot(screen: Screen): number
	local foot = MARGIN + LAYOUT.HotbarSlotHeight + GAP + LAYOUT.AmmoPanelHeight + GAP
	return if screen.short then foot else foot + LAYOUT.WalletHeight + GAP
end

--[[ A button's right edge from the screen's, its foot from the screen's, and its
     size. The abilities' row comes down on the shortest phones, where it would
     run into the pause button in the corner above it. `abilities` is how many of those
     are up, which only HEAL's place goes by. ]]
local HEAL_ON_A_PHONE = table.freeze({ "Ability1", "Ability2", "Ping" })
function TouchLayout.button(screen: Screen, name: string, abilities: number?): (number, number, number)
	local at = name
	if name == "Heal" and not TouchLayout.pingApart(screen) then
		at = HEAL_ON_A_PHONE[math.min((abilities or 2) + 1, #HEAL_ON_A_PHONE)]
	end
	local spot = (TouchLayout.Pad :: any)[at] :: Spot
	local foot = TouchLayout.padFoot(screen)
	local pause = MARGIN + LAYOUT.PauseButtonSize + STROKE + CLEAR
	local highest = screen.height - pause - TouchLayout.RingHeld - spot.size
	return MARGIN + spot.x, math.min(foot + spot.y, highest), spot.size
end

--[[ How far in from the left anything may reach that stands between these two heights,
     for the pad to be beside it and not on top of it: the left end of whatever rows of
     the pad cross them, or no limit where there is no pad. A row counts with every place it
     has, HEAL's too, so that nothing jumps as a button comes and goes. Asked for every mark
     every frame, so where the buttons are is worked out once for each screen. ]]
local padScreen: Screen? = nil
local padBoxes: { { left: number, top: number, bottom: number } } = {}

function TouchLayout.padLeft(screen: Screen, top: number, bottom: number): number
	if padScreen ~= screen then
		padScreen = screen
		table.clear(padBoxes)
		for name in if screen.touch then TouchLayout.Pad else {} do
			local edge, foot, size = TouchLayout.button(screen, name)
			local low = screen.height - foot
			table.insert(padBoxes, {
				left = screen.width - edge - size - TouchLayout.RingHeld,
				top = low - size - TouchLayout.RingHeld,
				bottom = low + TouchLayout.RingHeld,
			})
		end
	end
	local left = math.huge
	for _, box in padBoxes do
		if top < box.bottom and bottom > box.top then
			left = math.min(left, box.left)
		end
	end
	return left
end

--[[ How far in from the margin the buttons in the top right corner reach: PAUSE, and under a thumb the one with the
     people on it (UI/PlayerListController) to the left of it, whose key a keyboard and a controller have. The two
     stand on one line at their feet, which is what the pad's top row has to stay under (button). ]]
function TouchLayout.corner(screen: Screen): number
	return LAYOUT.PauseButtonSize
		+ (if screen.touch and PlayerListConfig.Enabled then GAP + PlayerListConfig.ButtonSize else 0)
end

--[[ How many rows of the kill feed clear the top of the pad: the ability row
     while one of its buttons is up or PING is on it, the row under it
     otherwise. ]]
function TouchLayout.feedRows(screen: Screen, abilities: boolean, rowHeight: number, most: number): number
	local third = abilities or TouchLayout.pingApart(screen)
	local _, foot, size = TouchLayout.button(screen, if third then "Ability1" else TouchLayout.PadEnds[1])
	local top = screen.height - foot - size - TouchLayout.RingHeld
	return math.clamp(math.floor((top - CLEAR - MARGIN) / rowHeight), 1, most)
end

--[[ How wide a row of the feed may run before it reaches the middle: the wave
     block's label and clock over the first rows, its row of pips once the feed
     is deep enough to pass it, or `beside`, half of the widest thing in the strip
     the feed comes down next to (TopStack.beside). Campaign hangs its strip high
     enough for that, and so does a boss bar beside a long feed. `most` on every
     desktop, which has the room for all of it. ]]
local CLOCK_HALF = 60
local PIPS_HALF = 132
local PIPS_AT = 58 -- under the block's top (WaveController: its label, a gap, its clock)

function TouchLayout.feedWidth(
	screen: Screen,
	rows: number,
	rowHeight: number,
	most: number,
	beside: number
): number
	local deep = MARGIN + rows * rowHeight > TouchLayout.blockTop(screen) + PIPS_AT
	local half = math.max(if deep then PIPS_HALF else CLOCK_HALF, beside)
	local right = MARGIN + TouchLayout.corner(screen) + GAP
	return math.min(most, math.floor(screen.width / 2 - half - GAP - right))
end

-- ── the middle ──────────────────────────────────────────────────────────────

--[[ Where the wave block hangs from the top. A short screen gives the strip
     under it every pixel it can: the block is in the middle, clear of Roblox's
     buttons and of the pause button. ]]
function TouchLayout.blockTop(screen: Screen): number
	return if screen.short then LAYOUT.PanelPadding else MARGIN
end

--[[ Where a piece of the strip `across` wide starts, if `top` is where it hangs
     from what is over it: there, unless Roblox's buttons are, and then under
     their bar, whose foot they stop just short of. The wave block is deeper
     than the bar, so this is only about Campaign, whose block is its label alone
     until POWER ON (WaveController), and only on the narrowest phones, where a
     boss bar is wide enough to reach the buttons from the middle. ]]
function TouchLayout.stripTop(screen: Screen, top: number, across: number): number
	if screen.width / 2 - across / 2 - STROKE >= screen.chrome + CLEAR then
		return top
	end
	return math.max(top, math.floor(screen.topbar))
end

--[[ What the strip under the wave clock has to clear on its way down, as three
     depths from the top: the crosshair at full spread, and on touch the pad's
     tallest inner button, which only stops what is wider than `half` either
     side of the middle. ]]
function TouchLayout.stripFloor(screen: Screen): (number, number, number)
	local floor = screen.height / 2 - REACH - CLEAR
	if not screen.touch then
		return floor, math.huge, math.huge
	end
	local right, foot, size = TouchLayout.button(screen, TouchLayout.PadEnds[1])
	local shoulder = screen.height - foot - size - TouchLayout.RingHeld - CLEAR
	local half = screen.width / 2 - right - size - TouchLayout.RingHeld - CLEAR
	return floor, shoulder, half
end

--[[ The HUD's short warning, foot at NoticeY of the height, on every screen but
     a phone (HudController.placeNotice, which puts a phone's in the strip). ]]
TouchLayout.NoticeY = 0.42
TouchLayout.NoticeHeight = TEXT.Heading + 6

--[[ Where a line standing over the crosshair has its foot: `wanted`, or as far
     above that as the crosshair's top tick is at full spread. Only a screen
     lower than any desktop's is short enough for the second. ]]
function TouchLayout.overCrosshair(height: number, wanted: number): number
	return math.min(wanted, height / 2 - REACH)
end

--[[ How low the middle of the screen reaches before it is somebody else's: the
     crosshair at full spread, or the middle itself with no crosshair up, and
     the notice's line where that stands over it. ]]
local function bandFoot(height: number, armed: boolean): number
	local foot = height / 2 - (if armed then REACH else 0)
	if not TouchLayout.isShort(height) then
		local notice = TouchLayout.overCrosshair(height, height * TouchLayout.NoticeY)
		foot = math.min(foot, notice - TouchLayout.NoticeHeight)
	end
	return foot
end

--[[
	The countdown: the caption and the number under it.

	It belongs at Focus of the height, and that is where it stands whenever it
	clears the strip above it and what is under it, which is every desktop and
	tablet with an ordinary strip. It is pushed down by a tall strip, and where
	the two leave it less room than its type needs it is laid out to the room
	instead: the gap between the lines goes first, then the number shrinks, then
	the caption goes, and with no room left for a number anybody could read it is
	not drawn at all (`largest` 0). The strip always wins: it says what is
	happening, and then the line over the wave clock says the seconds
	(WaveController).

	Measured by its ink, not by its boxes. The digits of FONT.Numeric fill 0.184
	to 0.791 of their line, so a box 84 tall has fifteen empty pixels over the
	number and seventeen under it, and counting those would throw away a third of
	what a phone has.
]]
TouchLayout.Focus = 0.3
local CAPTION_LINE = TEXT.Small
local CAPTION_BOX = TEXT.Small + GAP
local NUMBER_BOX = TEXT.Title
local COUNTDOWN_BOX = CAPTION_BOX + NUMBER_BOX
local DIGIT_TOP = 0.184
local DIGIT_FOOT = 0.791
local DIGITS = DIGIT_FOOT - DIGIT_TOP

-- From the top of the ordinary box: the caption's line, and the foot of a number at full size.
local INK_TOP = (CAPTION_BOX - CAPTION_LINE) / 2
local INK_FOOT = CAPTION_BOX + NUMBER_BOX * DIGIT_FOOT
-- Between the caption's line and the number's ink, at its closest.
local TIGHT = 4
-- The smallest number still worth shouting.
local SMALLEST = 40

export type Countdown = {
	-- The middle of its frame, from the top of the screen, and the frame's height.
	centre: number,
	height: number,
	-- From the frame's top: the caption's box, and the middle of the number's line.
	caption: number,
	number: number,
	-- The largest the number may be set; 0 is no room at all.
	largest: number,
	-- Whether there is room for the caption over it.
	captioned: boolean,
	-- How far the whole of it may swell on a tick without leaving its place.
	swell: number,
}

--[[ `above` is the foot of the strip over it. `armed` is whether there is a
     crosshair to keep off: watching a teammate there is none, and it may come
     down to the middle of the screen, which is where the card of somebody dead
     starts at the highest (statusRoom). ]]
function TouchLayout.countdown(height: number, above: number, armed: boolean): Countdown
	local top = above + GAP
	local foot = bandFoot(height, armed) - CLEAR
	local room = foot - top

	if room >= INK_FOOT - INK_TOP then
		local half = COUNTDOWN_BOX / 2
		local centre =
			math.max(top - INK_TOP + half, math.min(height * TouchLayout.Focus, foot - INK_FOOT + half))
		local rise = (centre - above - STROKE) / (half - INK_TOP)
		local fall = (foot + CLEAR - centre) / (INK_FOOT - half)
		return {
			centre = centre,
			height = COUNTDOWN_BOX,
			caption = 0,
			number = CAPTION_BOX + NUMBER_BOX / 2,
			largest = NUMBER_BOX,
			captioned = true,
			swell = math.min(rise, fall) - 1,
		}
	end

	local captioned = room >= CAPTION_LINE + TIGHT + SMALLEST * DIGITS
	local space = if captioned then room - CAPTION_LINE - TIGHT else room
	local largest = math.min(math.floor(space / DIGITS), NUMBER_BOX)
	if largest < SMALLEST then
		largest = 0
	end
	return {
		centre = top + math.max(room, 0) / 2,
		height = math.max(room, 0),
		caption = -INK_TOP,
		number = room - (DIGIT_FOOT - 0.5) * largest,
		largest = largest,
		captioned = captioned,
		swell = CLEAR * 2 / math.max(room, 1),
	}
end

--[[ How wide a line of the strip may be with its foot at `foot`: `most`, and on a
     short screen what is between the cards down the left, and between the pad's
     buttons as well once the line hangs as low as they reach. ]]
function TouchLayout.stripRoom(screen: Screen, foot: number, most: number): number
	if not screen.short then
		return most
	end
	local _, shoulder, half = TouchLayout.stripFloor(screen)
	local side = screen.width / 2 - MARGIN - TouchLayout.cardWidth(screen) - STROKE - GAP
	return 2 * (if foot > shoulder then math.min(side, half) else side)
end

--[[ The IN THE LIGHT box round a countdown centred at `centre`, as wide and as
     tall as it may be: `width` by `height`, or what fits between the strip and
     whatever is under the middle, and between the pad's buttons on a phone narrow
     enough for the box to come down beside them. ]]
function TouchLayout.lightBox(
	screen: Screen,
	above: number,
	centre: number,
	width: number,
	height: number
): (number, number)
	local foot = bandFoot(screen.height, true)
	local tall = math.max(math.min(height, 2 * math.min(centre - above - STROKE, foot - STROKE - centre)), 0)
	local _, shoulder, half = TouchLayout.stripFloor(screen)
	return if centre + tall / 2 > shoulder then math.min(width, 2 * half) else width, tall
end

-- ── the prompt ──────────────────────────────────────────────────────────────

--[[ A thumb's height, and what it keeps off: 12 px from the nearest button and
     from the left column, border to border. A tap meant for RELOAD that lands on
     TAKE is a gun on the floor. ]]
TouchLayout.PromptHeight = 56
local PROMPT_Y = 0.63
local PROMPT_CLEAR = 12

--[[ The middle of something `width` wide that has to stand between `left` and `right`:
     the screen's own if it fits there, and otherwise as near it as it goes.

     Not math.clamp, which raises an error when its two ends cross. They cross by
     rounding alone for something exactly as wide as its room, and a window that has
     not been measured yet is one pixel wide and has less room than none. Two screens
     broke on that as the game started, and stayed broken for the whole visit. ]]
function TouchLayout.middle(screen: Screen, left: number, right: number, width: number): number
	return math.max(left + width / 2, math.min(screen.width / 2, right - width / 2))
end

--[[ The room the prompt has, and an ability's placement when that is in its
     place: a left limit, a right limit, and a top. The buttons it could reach are
     the two at the pad's end, whose left edges are within 6 px of each other. On a
     short screen it hangs right under the crosshair's reach, because the subtitles want
     what is below it; there it holds for a controller as well, which has no pad
     to keep off. ]]
function TouchLayout.promptRoom(screen: Screen): (number, number, number)
	-- Its own border is drawn outside it, as theirs are.
	local clear = PROMPT_CLEAR + STROKE
	local left = MARGIN + LAYOUT.SurvivorPanelWidth + STROKE + clear
	local right = screen.width - left
	if screen.touch then
		for _, name in TouchLayout.PadEnds do
			local edge, _, size = TouchLayout.button(screen, name)
			right = math.min(right, screen.width - edge - size - TouchLayout.RingHeld - clear)
		end
	end
	local top = screen.height * PROMPT_Y - TouchLayout.PromptHeight / 2
	if screen.short then
		top = math.max(top, screen.height / 2 + REACH + GAP)
	end
	return left, right, top
end

--[[ Where the placement's bar starts while a hold has the prompt in that place:
     right under it, border to border as far off as either keeps from the pad. Nil
     on a short screen, where the subtitles are right under it and the bar waits
     for the hold to end (AbilityController). ]]
function TouchLayout.underPrompt(screen: Screen): number?
	if screen.short then
		return nil
	end
	local _, _, top = TouchLayout.promptRoom(screen)
	return top + TouchLayout.PromptHeight + PROMPT_CLEAR + STROKE * 2
end

-- ── the round-start picker ──────────────────────────────────────────────────

-- The bar along the picker's top edge, which runs down with its clock.
TouchLayout.PickerBar = 3

export type Loadout = {
	left: number,
	top: number,
	width: number,
	height: number,
	-- The heading's row and the line under the cards; 0 where there is no room for it.
	header: number,
	footer: number,
	-- The cards, from the picker's own top, and the space round them and between them.
	cardTop: number,
	cardWidth: number,
	cardHeight: number,
	gap: number,
	-- How wide EDIT's own cell is at the end of their row; 0 where it is a word in the heading.
	edit: number,
	-- On a card: down to its first line, then what its name, the weapon and each line under that take.
	first: number,
	title: number,
	weapon: number,
	other: number,
}

local PICKER = table.freeze({ Width = 720, Height = 168, Edit = 60 })
--[[ The pistol and the melee are on one line, or have one each on a phone, whose
     cards are too narrow for both. ]]
local PICKER_FULL = table.freeze({
	header = 30,
	footer = 26,
	gap = 10,
	first = 4,
	title = 19,
	weapon = 22,
	other = 17,
	others = 1,
})
local PICKER_SHORT = table.freeze({
	header = 24,
	footer = 20,
	gap = 6,
	first = 3,
	title = 16,
	weapon = 18,
	other = 16,
	others = 2,
})
-- Two lines of subtitles, up from the foot (SubtitleController).
local SUBTITLES = MARGIN + LAYOUT.ItemSlotSize + GAP * 3 + TEXT.Body * 2

--[[
	PICK A LOADOUT, which comes up over a round that is getting ready
	(LoadoutController), `count` cards in a row. Nobody can use or read what it is
	on, and for as long as it is up that must be nothing they need: not the pad,
	not the prompt, not the crosshair and not the seconds to the start.

	Under the prompt's place, and over the subtitles, on a computer and a tablet.
	A phone has no such room: there the pad and the thumbstick have the lower half
	between them, and it goes up on the left, from under the strip down to the
	health bars and across to the crosshair. The orders card and the clue card
	are behind it, which say nothing anybody needs before the first wave.

	`above` is the foot of what hangs in the strip as low as the picker starts, or
	0 with nothing there, and `below` is where the left column must end
	(columnFloor). Both move, and on a phone it goes by them. The cards come
	first, then the heading, then the line under them.
]]
function TouchLayout.loadout(screen: Screen, count: number, above: number, below: number): Loadout
	local shape = if screen.short then PICKER_SHORT else PICKER_FULL
	local gap = shape.gap
	local left, right, prompt = TouchLayout.promptRoom(screen)
	local top = prompt + TouchLayout.PromptHeight + PROMPT_CLEAR + STROKE * 2
	local foot = screen.height - SUBTITLES - GAP - STROKE
	-- Lower than the prompt it is beside the thumbstick, which is wider than the left column on a small tablet.
	left = math.max(left, screen.stickRight + GAP + STROKE)
	if screen.short then
		left, right = MARGIN, screen.width / 2 - REACH - CLEAR - STROKE
		top = math.max(TouchLayout.cardTop(screen), above + GAP + STROKE)
		foot = math.min(below - GAP, prompt - PROMPT_CLEAR - STROKE) - STROKE
	end
	local width = math.min(PICKER.Width, right - left)

	-- What a card is worth before the heading is: a fingertip, or with nobody's finger on it three lines, or at worst two.
	local three = shape.first + shape.title + shape.weapon + shape.other
	local least = if screen.touch then screen.tap else three
	local worst = if screen.touch then screen.tap else three - shape.other
	local height = math.clamp(foot - top, TouchLayout.PickerBar + worst, PICKER.Height)
	local spare = math.max(height - TouchLayout.PickerBar - least, 0)
	local header = if spare >= shape.header + gap then shape.header else 0
	local cards = height - TouchLayout.PickerBar - header - gap
	local whole = three + shape.other * (shape.others - 1)
	local footer = if header > 0 and cards - shape.footer >= whole then shape.footer else 0
	-- With no room for a heading there is hardly any for the space round the cards either.
	local over = if header > 0 then header else math.min(gap, spare / 2)
	local under = if header > 0 then gap + footer else over

	-- A word in the heading is nothing a finger can hit.
	local edit = if screen.touch or header == 0 then math.max(PICKER.Edit, screen.tap) else 0
	local row = width - gap * (count + 1) - (if edit > 0 then edit + gap else 0)
	return {
		-- Not a clamp, which throws where its two ends come out a hair the wrong way round: they are one number here.
		left = math.max(math.min((screen.width + width) / 2, right) - width, left),
		top = top,
		width = width,
		height = height,
		header = header,
		footer = footer,
		cardTop = TouchLayout.PickerBar + over,
		cardWidth = math.floor(row / count),
		cardHeight = height - TouchLayout.PickerBar - over - under,
		gap = gap,
		edit = edit,
		first = shape.first,
		title = shape.title,
		weapon = shape.weapon,
		other = shape.other,
	}
end

-- ── the card of somebody who is down ────────────────────────────────────────

-- Its middle on a screen with room to spare, and half of its height there.
local STATUS_Y = 0.58
local STATUS_HALF = 60

--[[ The room OverlayController's card has while this player is down, hanging or
     dead: a left limit, a right limit and a top, as promptRoom's are. On touch
     and on every phone it is the prompt's own place, which is empty whenever the
     card is up: nobody on the floor can pick anything up. That keeps its words
     off the pad, and leaves what is over it to the countdown, which a dead player
     watches with no crosshair under it and so may use the middle of the screen
     (bandFoot). Everywhere else it is where it always was, just under the middle
     and never over it. ]]
function TouchLayout.statusRoom(screen: Screen): (number, number, number)
	if screen.touch or screen.short then
		return TouchLayout.promptRoom(screen)
	end
	return MARGIN, screen.width - MARGIN, math.max(screen.height * STATUS_Y - STATUS_HALF, screen.height / 2)
end

return TouchLayout
