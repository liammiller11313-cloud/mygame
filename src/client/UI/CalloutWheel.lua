--!strict
--[[
	CalloutWheel — the eight lines round the middle of the screen while PING is
	held, and which of them is being pointed at.

	UI/CalloutController decides when it opens and what letting go means. This is
	how it looks and how it is steered. It has a ScreenGui of its own and no
	loop: the controller steps it.

	── THREE HANDS, ONE WHEEL ──────────────────────────────────────────────────
	  mouse   how far it has gone since the wheel opened, added up from what it
	          reports. There is no cursor in a fight, the mouse is locked to the
	          middle, and the view is held still meanwhile (CameraController's
	          holdLook) so that the same hand is not turning the player round.
	          Behind a turret, or dead and watching, there is one, and then it is
	          the cursor that points: a player who can see it takes it to the
	          plate.
	  thumb   where it is now, from where it went down on PING. The wheel stands
	          to the left of the pad, so a thumb is never on top of the line it is
	          choosing.
	  stick   which way the right one is pushed. PING is on the D-pad, so one
	          thumb holds the wheel open and the other points.

	Only the direction counts, never the distance: the plate nearest to that way
	is the one that is lit. Back in the middle nothing is, and letting go there
	says nothing.

	── WITH A REVIVE IN THE OTHER HAND ─────────────────────────────────────────
	The words of a hold that is running stay up under the wheel (PromptController's
	composeText), and the plate at the foot of it would be printed over REVIVING
	NICK. The wheel moves up to stand clear of them. Not on a phone, which has no
	room for both: there the words are away while it is up, as every other prompt is.

	── NOT BY COLOUR ALONE ─────────────────────────────────────────────────────
	The lit plate is filled with light and its words go dark, its edge is twice
	as heavy and it stands a little larger. The words in the middle change with
	it, from how to choose to what letting go will do.

	── WHILE THE NEXT LINE IS NOT READY ────────────────────────────────────────
	There are ten seconds between two lines (CalloutConfig.LineEvery). The wheel opens
	all the same, with its plates dimmed and none of them to be chosen, and the middle
	counts down to the next one. It is ready the moment the count is through, with the
	button still held: whoever has pointed at a line by then has it lit, and letting go
	says it. Nobody has to open it again, and nobody lets go into nothing unwarned.

	Under REDUCE MOTION the wheel fades in and out and nothing on it moves or
	grows.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local CalloutConfig = require(Shared.Config.CalloutConfig)
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local MOTION = UITheme.Motion
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local WHEEL = UITheme.Wheel

local PHRASES = CalloutConfig.Phrases

-- How see-through the plates and the middle are: nearly not at all, or the crosshair shows between the words.
local REST = 0.12
-- How much of a plate is there while none of them can be said.
local PLATE_OFF = 0.4
local EDGE = SHAPE.Edge
local EDGE_LIT = SHAPE.Edge * 2
-- The words in the middle: two lines, and the air round them.
local HUB_WIDTH = 140
local HUB_LEADING = 4
local HUB_PAD = 8

--[[ A pointer between two plates keeps the one it had until it is this much
     nearer the other. A thumb is never still, and without it the light would
     flicker from one to the next along every border. ]]
local KEEP = math.rad(5)

-- How to choose, by what is in the player's hand (InputController.Scheme).
local HOW: { [string]: string } = table.freeze({
	Desktop = "MOVE THE MOUSE",
	Touch = "SLIDE YOUR THUMB",
	Gamepad = "PUSH THE RIGHT STICK",
})
local CANCEL = "LET GO TO CANCEL"
local SAY = "LET GO\nTO SAY IT"
local RESTING, RESTING_ONE = "NEXT LINE\nIN %d SECONDS", "NEXT LINE\nIN 1 SECOND"

type Plate = {
	frame: Frame,
	stroke: UIStroke,
	label: TextLabel,
	scale: UIScale,
	-- From the middle of the wheel, and which way that is, clockwise from straight up.
	x: number,
	y: number,
	toward: number,
	width: number,
	-- How much of it is there, 0 to 1, and what was last written.
	alpha: number,
	shown: number,
	lit: boolean,
}

local CalloutWheel = {}

local gui: ScreenGui? = nil
local wheel: Frame
local wheelScale: UIScale
local hub: Frame
local hubLabel: TextLabel
local plates: { Plate } = {}
-- How far the plates reach either side of the wheel's middle, and under it, as large as they get.
local reachLeft, reachRight = 0, 0
local REACH_DOWN = WHEEL.RadiusY + (WHEEL.PlateHeight / 2 + EDGE_LIT) * WHEEL.LitScale

local state = {
	open = false,
	-- Anything of it still on the screen.
	up = false,
	scheme = "Desktop",
	-- The next line is not ready: it says when, in whole seconds, and offers nothing. 0 is ready.
	resting = 0,
	-- Standing clear of the words of a hold that is running.
	lifted = false,
	-- Where the thumb went down, in real px. Where the cursor was, and whether it has gone anywhere since.
	from = Vector2.zero,
	mouse = Vector2.zero,
	moved = false,
	gamepad = Enum.UserInputType.Gamepad1,
	-- Which way is being pointed, in reference px from the middle.
	pointer = Vector2.zero,
	stickFor = 0,
	lit = 0,
	-- The line just said, and how much longer its plate stays up.
	said = 0,
	saidFor = 0,
	clock = 0,
	hubAlpha = 0,
	hubShown = -1,
}

-- ── how it looks ────────────────────────────────────────────────────────────

-- One plate at how much of it is there, lit or not. Writes only what has changed.
local function paint(plate: Plate, lit: boolean)
	if plate.shown == plate.alpha and plate.lit == lit then
		return
	end
	plate.shown = plate.alpha
	plate.frame.Visible = plate.alpha > 0
	local clear = 1 - plate.alpha
	plate.frame.BackgroundTransparency = 1 - (1 - (if lit then 0 else REST)) * plate.alpha
	plate.stroke.Transparency = clear
	plate.label.TextTransparency = clear
	if plate.lit ~= lit then
		plate.lit = lit
		plate.frame.BackgroundColor3 = if lit then COLOR.Accent else COLOR.Panel
		plate.stroke.Color = if lit then COLOR.AccentBright else COLOR.BorderBright
		plate.stroke.Thickness = if lit then EDGE_LIT else EDGE
		plate.label.TextColor3 = if lit then COLOR.Background else COLOR.TextPrimary
		plate.scale.Scale = if lit and not UiMotion.isReduced() then WHEEL.LitScale else 1
		-- Over its neighbours, which it is now large enough to reach.
		plate.frame.ZIndex = if lit then 2 else 1
	end
end

local function sayHub()
	local text = if state.resting > 0
		then (if state.resting == 1 then RESTING_ONE else string.format(RESTING, state.resting))
		elseif state.lit > 0 then SAY
		else (HOW[state.scheme] or HOW.Desktop) .. "\n" .. CANCEL
	if hubLabel.Text ~= text then
		hubLabel.Text = text
	end
	-- The count is all there is to read on it then, so it is as large as the lines are. The middle has room for that.
	local size = if state.resting > 0 then TEXT.Body else TouchLayout.smallText(TouchLayout.now())
	if hubLabel.TextSize ~= size then
		hubLabel.TextSize = size
	end
end

--[[ In the middle of the screen, or as near it as the pad allows. On the
     narrowest phones there is not the room for both, and then it runs in under
     the pad's inside column rather than off the glass: it is still clear of the
     thumb, which is on PING, a column further out. And over the prompt, while
     that is saying what a hold is doing. ]]
local function placeWheel()
	local screen = TouchLayout.now()
	local x = screen.width / 2
	if screen.touch then
		local right, _, size = TouchLayout.button(screen, TouchLayout.PadEnds[1])
		x = math.min(x, screen.width - right - size - TouchLayout.RingHeld - WHEEL.Clear - reachRight)
	end
	x = math.max(x, reachLeft + WHEEL.Clear)
	local y = screen.height / 2
	if state.lifted then
		local _, _, top = TouchLayout.promptRoom(screen)
		y = math.min(y, top - WHEEL.Clear - REACH_DOWN)
	end
	wheel.Position = UDim2.fromOffset(math.floor(x), math.floor(y))

	local size = TouchLayout.smallText(screen)
	hubLabel.TextSize = size
	hub.Size = UDim2.fromOffset(HUB_WIDTH, (size + HUB_LEADING) * 2 + HUB_PAD * 2)
end

--[[ Builds it, hidden. Returns its ScreenGui, for the controller to clean up. ]]
function CalloutWheel.build(parent: Instance): ScreenGui
	local screen = Instance.new("ScreenGui")
	screen.Name = "FL_Wheel"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = UITheme.DisplayOrder.Wheel
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	screen.Parent = parent
	gui = screen

	--[[ Nothing on it is Active: it is pointed at and never touched, so a second
	     thumb goes on through it to the camera. ]]
	local layer = ScaleLayer.new(screen, "Scaled")
	wheel = Widgets.frame(layer, "Wheel", COLOR.Panel, 1)
	wheel.AnchorPoint = Vector2.new(0.5, 0.5)
	wheel.Size = UDim2.fromOffset(0, 0)
	wheelScale = Instance.new("UIScale")
	wheelScale.Parent = wheel

	hub = Widgets.frame(wheel, "Hub", COLOR.Panel, 1)
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	Widgets.round(hub, SHAPE.Tile)
	hubLabel = Widgets.label(hub, "Words", FONT.Heading, TEXT.Tiny, COLOR.TextPrimary)
	hubLabel.Size = UDim2.fromScale(1, 1)
	hubLabel.TextXAlignment = Enum.TextXAlignment.Center
	hubLabel.TextTransparency = 1

	for index, phrase in PHRASES do
		local around = (index - 1) / #PHRASES * 2 * math.pi
		local x = math.sin(around) * WHEEL.RadiusX
		local y = -math.cos(around) * WHEEL.RadiusY
		local width =
			math.ceil(TouchLayout.textWidth(phrase.label, TEXT.Body, FONT.Heading) + WHEEL.PlatePad * 2)

		local frame = Widgets.frame(wheel, "Line" .. index, COLOR.Panel, 1)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromOffset(x, y)
		frame.Size = UDim2.fromOffset(width, WHEEL.PlateHeight)
		frame.Visible = false
		Widgets.round(frame, SHAPE.Row)
		-- Not Widgets.edge: how see-through this line is, is paint's to write.
		local stroke = Widgets.stroke(frame, COLOR.BorderBright, EDGE)
		stroke.Transparency = 1
		local scale = Instance.new("UIScale")
		scale.Parent = frame
		local label = Widgets.label(frame, "Words", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextTransparency = 1
		label.Text = phrase.label

		-- As far as it goes while it is lit, which is when it is largest.
		local half = (width / 2 + EDGE_LIT) * WHEEL.LitScale
		reachLeft = math.max(reachLeft, half - x)
		reachRight = math.max(reachRight, half + x)
		plates[index] = {
			frame = frame,
			stroke = stroke,
			label = label,
			scale = scale,
			x = x,
			y = y,
			toward = math.atan2(x, -y),
			width = width,
			alpha = 0,
			shown = 0,
			lit = false,
		}
	end
	return screen
end

-- ── where it is pointed ─────────────────────────────────────────────────────

--[[ A free mouse has a cursor on the screen, and where that is on the wheel is
     where it points. Not until it has moved, for it was somewhere already when the
     wheel opened, and a line would be lit that nobody chose.

     A locked one reports only how far it went. That is multiplied by the player's
     SENSITIVITY on its way here, which is about turning round and not about this,
     so it is taken out again: a slow look would need a hand's breadth to reach the
     next plate. Where the cursor is said to be is left out of it: it jumps to the
     middle as the mouse is locked, when a dead player is brought back or somebody
     gets up from a turret, and the jump used to choose a line by itself. ]]
local function mousePointer(): Vector2
	local here = UserInputService:GetMouseLocation()
	if UserInputService.MouseBehavior == Enum.MouseBehavior.Default then
		local factor = ScaleLayer.getFactor()
		state.moved = state.moved or (here - state.mouse).Magnitude / factor >= WHEEL.DeadZone
		if not state.moved then
			return state.pointer
		end
		local middle = wheel.Position
		return here / factor - Vector2.new(middle.X.Offset, middle.Y.Offset)
	end
	state.mouse, state.moved = here, false
	local went = UserInputService:GetMouseDelta() / math.max(UserInputService.MouseDeltaSensitivity, 0.05)
	local sum = state.pointer + went
	return if sum.Magnitude > WHEEL.Throw then sum.Unit * WHEEL.Throw else sum
end

local function stickPointer(dt: number): Vector2
	local push = Vector2.zero
	for _, object in UserInputService:GetGamepadState(state.gamepad) do
		if object.KeyCode == Enum.KeyCode.Thumbstick2 then
			-- A stick's up is positive, and the screen's is not.
			push = Vector2.new(object.Position.X, -object.Position.Y)
		end
	end
	if push.Magnitude >= WHEEL.Stick then
		state.stickFor = WHEEL.StickGrace
		return push.Unit * WHEEL.Throw
	end
	state.stickFor -= dt
	return if state.stickFor > 0 then state.pointer else Vector2.zero
end

-- How far apart two directions are, either way round.
local function apart(a: number, b: number): number
	return math.abs((a - b + math.pi) % (2 * math.pi) - math.pi)
end

-- The plate the pointer is toward, or 0 in the middle.
local function pointedAt(pointer: Vector2): number
	if pointer.Magnitude < WHEEL.DeadZone then
		return 0
	end
	local way = math.atan2(pointer.X, -pointer.Y)
	local best, nearest = 0, math.huge
	for index, plate in plates do
		local off = apart(way, plate.toward)
		if off < nearest then
			best, nearest = index, off
		end
	end
	if state.lit > 0 and apart(way, plates[state.lit].toward) < nearest + KEEP then
		return state.lit
	end
	return best
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ `left` seconds until a line may be said, as the middle counts them. Never more
     than the whole wait: the hair a player's own game adds to it would begin the
     count with an 11. ]]
local function wholeSeconds(left: number): number
	local whole = if CalloutConfig.LineEvery > 0 then CalloutConfig.LineEvery else CalloutConfig.MessageWindow
	return math.clamp(math.ceil(left), 0, whole)
end

--[[ Opens it for whoever is holding PING with `scheme`. `from` is where a thumb
     went down on the button, in real px. `left` is how many seconds it is until a
     line may be said, 0 or less for now. ]]
function CalloutWheel.open(scheme: string, from: Vector2?, left: number)
	local screen = gui
	if not screen then
		return
	end
	state.open = true
	state.up = true
	state.scheme = scheme
	state.resting = wholeSeconds(left)
	state.lifted = false
	state.from = from or Vector2.zero
	state.mouse = UserInputService:GetMouseLocation()
	state.moved = false
	local last = UserInputService:GetLastInputType()
	state.gamepad = if string.find(last.Name, "Gamepad", 1, true) then last else Enum.UserInputType.Gamepad1
	state.pointer = Vector2.zero
	state.stickFor = 0
	state.lit = 0
	state.said = 0
	state.saidFor = 0
	state.clock = 0
	placeWheel()
	sayHub()
	screen.Enabled = true
end

--[[ Lets it go: `said` is the line that was chosen, whose plate stays up a
     moment longer than the rest, or nil for none. ]]
function CalloutWheel.close(said: number?)
	state.open = false
	state.said = said or 0
	state.saidFor = if said then WHEEL.Said else 0
end

-- Everything off the screen at once: a menu or a cutscene has taken it.
function CalloutWheel.clear()
	state.open = false
	state.up = false
	state.lit = 0
	state.said = 0
	for _, plate in plates do
		plate.alpha = 0
		paint(plate, false)
	end
	state.hubAlpha = 0
	if gui then
		gui.Enabled = false
	end
end

function CalloutWheel.isUp(): boolean
	return state.up
end

-- The line letting go now would say, or nil.
function CalloutWheel.choice(): number?
	return if state.open and state.lit > 0 and state.resting == 0 then state.lit else nil
end

--[[ One frame: where the hand is pointing, what is lit, and how much of it all
     is there. `touch` is the finger on PING, while there is one, and `under` is
     whether the prompt has words up that the wheel must stand clear of. Once it
     has moved for them it stays there until it is put away. `left` as in `open`. ]]
function CalloutWheel.step(dt: number, touch: InputObject?, under: boolean, left: number)
	if not state.up then
		return
	end
	if under and state.open and not state.lifted then
		state.lifted = true
		placeWheel()
		sayHub()
	end
	local resting = wholeSeconds(left)
	if state.open and state.resting ~= resting then
		state.resting = resting
		sayHub()
	end
	if state.open then
		if state.scheme == "Gamepad" then
			state.pointer = stickPointer(dt)
		elseif state.scheme == "Touch" then
			if touch then
				local at = Vector2.new(touch.Position.X, touch.Position.Y)
				state.pointer = (at - state.from) / ScaleLayer.getFactor()
			end
		else
			state.pointer = mousePointer()
		end
		local lit = if resting == 0 then pointedAt(state.pointer) else 0
		if lit ~= state.lit then
			state.lit = lit
			if lit > 0 then
				UiSound.play(AudioConfig.UI.MenuHover)
			end
			sayHub()
		end
	end

	local reduced = UiMotion.isReduced()
	state.clock += dt
	local grown = if reduced then 1 else UiMotion.ease.outQuad(UiMotion.alpha(state.clock, MOTION.FastOut))
	local scale = UiMotion.lerp(WHEEL.OpenScale, 1, grown)
	if wheelScale.Scale ~= scale then
		wheelScale.Scale = scale
	end

	local rise = dt / (if reduced then FEEL.ReducedFade else MOTION.FastIn)
	local fall = dt / (if reduced then FEEL.ReducedFade else MOTION.FastOut)
	local most = 0
	local full = if state.resting > 0 then PLATE_OFF else 1
	for index, plate in plates do
		local stays = state.open or (index == state.said and state.saidFor > 0)
		plate.alpha = math.clamp(plate.alpha + (if stays then rise else -fall), 0, full)
		most = math.max(most, plate.alpha)
		paint(plate, if state.open then index == state.lit else index == state.said)
	end
	if not state.open then
		state.saidFor -= dt
	end

	state.hubAlpha = math.clamp(state.hubAlpha + (if state.open then rise else -fall), 0, 1)
	if state.hubShown ~= state.hubAlpha then
		state.hubShown = state.hubAlpha
		hub.BackgroundTransparency = 1 - (1 - REST) * state.hubAlpha
		hubLabel.TextTransparency = 1 - state.hubAlpha
	end

	if not state.open and most <= 0 and state.hubAlpha <= 0 then
		CalloutWheel.clear()
	end
end

return CalloutWheel
