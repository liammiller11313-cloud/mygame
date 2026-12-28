--!nonstrict
--[[
	DialBoard — TUNE THE SIGNAL: a radio with one round knob and a small screen, and a
	station somewhere on the band to be found (server Level/Generators/Dial).

	GeneratorController opens this in its own panel like its other boards, steps it from
	its own loop, and sends what `answer` gives once the last station is locked.

	── WARMER AND COLDER ───────────────────────────────────────────────────────
	Away from a station the screen has snow on it. Within `reach` of one a wave comes up
	out of the snow, and the nearer the knob is, the higher and the cleaner it stands,
	with five bars beside it that fill, and less hiss and more of the station to be heard.
	On it the wave is still snowless, the word on the screen says VOICE and LOCK lights
	up. The false one of the later levels is a low wave of square teeth, and has MUSIC on
	it: LOCK there says WRONG STATION. So it is told by shape, by word and by ear, and
	never by color alone.

	── ROUND THE KNOB, OR NOT ──────────────────────────────────────────────────
	A finger or the mouse goes round the knob and may leave it while it does: what holds
	it is the press and not the place. Two and three quarter turns are the whole band.
	Whoever would rather not has the two arrows (a tap is a small step, held it runs),
	Q and E or the arrow keys, the wheel, and on a gamepad the right stick or the D-pad.
	Not A and D and not the left stick: those walk, and the panel stops nobody from
	walking off. LOCK is the only thing there for a gamepad to stand on, so A always
	locks and left and right always tune.

	`progress` is how far somebody got (`station`, `at`, `locked`, `misses`), kept by the
	panel through a closed board and a phone that turns.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BoardPieces = require(script.Parent.BoardPieces)
local BoardSigns = require(script.Parent.BoardSigns)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local CUE = AudioConfig.TowerBoard
local HOT = BoardSigns.Hot
local GOOD = BoardSigns.Good

local DialBoard = {}
DialBoard.__index = DialBoard

-- The panel this wants, in reference pixels.
DialBoard.Width = 660
DialBoard.Height = 500

-- Degrees the knob goes for one place on the band.
local TURN = 0.99
-- A tap of an arrow, in places, and how fast one runs that is held: after a moment, slow, then quicker.
local TAP = 5
local HOLD_AFTER = 0.3
local HOLD_SLOW, HOLD_FAST, HOLD_GAIN = 70, 260, 160
-- A notch of the wheel, and the sticks.
local WHEEL = 6
local STICK_DEAD = 0.22
local STICK_SLOW, STICK_FAST = 14, 260
-- A click of the knob every so many places, and never oftener than this many seconds.
local CLICK = 25
local CLICK_GAP = 0.07

-- Seconds: a station locked and shown, a wrong LOCK, and all done; and how long the hand waits.
local LOCKED = 1.0
local WRONG = 0.9
local DONE = 1.1
-- And how much of the first two has to be waited for.
local SEEN = 0.35
local HAND_AFTER = 1.0

-- The trace: how thick, how often it is drawn again, how much of the screen's height the wave has. And the snow's flakes.
local FLAKES = 34
local THICK = 3
local DRAW_EVERY = 1 / 30
local TALL = 0.36
-- The false one: how near it is heard, how near LOCK takes it for one, and how high it stands.
local FALSE_REACH = 95
local FALSE_HALF = 20
local FALSE_TALL = 0.5

local GLASS = Color3.fromRGB(9, 18, 13)
local GRID = Color3.fromRGB(30, 52, 38)
local SNOW = Color3.fromRGB(116, 128, 118)
local STRIP = 46

-- What the scale has written on it, end to end.
local BAND_FROM, BAND_TO = 88, 108

--[[ The snow, once for all: a row of numbers from -1 to 1 that is read from another
     place each frame, and with Reduce Motion from the place the knob is at. ]]
local NOISE = table.create(257, 0)
do
	local random = Random.new(79)
	for index = 1, #NOISE do
		NOISE[index] = random:NextNumber(-1, 1)
	end
end

-- A sound that runs as long as the board is up, silent until it is turned up. One Roblox refuses is simply not heard.
local function loop(row: any): Sound
	local sound = Instance.new("Sound")
	sound.Name = "FL_Dial"
	sound.SoundId = row.id
	sound.Looped = true
	sound.Volume = 0
	sound.PlaybackSpeed = row.pitchMin
	sound.Parent = SoundService
	sound:Play()
	return sound
end

function DialBoard.new(parent: Instance, options: BoardSigns.Options)
	local challenge = options.challenge
	local progress = options.progress
	local stations = challenge.stations
	progress.station = math.clamp(progress.station or 1, 1, #stations)
	progress.at = progress.at or challenge.start
	progress.locked = progress.locked or {}

	local face = BoardSigns.face(parent, options, #stations)
	local sheet = face.sheet
	local self = setmetatable({
		span = challenge.span,
		reach = challenge.reach,
		stations = stations,
		decoy = challenge.decoy,
		progress = progress,
		accepting = options.accepting,
		touch = options.touch,
		face = face,
		sheet = sheet,
		trove = Trove.new(),
		phase = "seek",
		clock = 0,
		time = 0,
		finished = false,
		grip = nil :: any, -- the finger or the mouse button that has the knob, and where it was, in degrees
		held = 0, -- which way an arrow or a key is held
		holder = nil :: any,
		heldFor = 0,
		stick = 0,
		clicked = progress.at // CLICK,
		clickedAt = 0,
		waited = 0,
		on = nil :: string?, -- "station", "false" or nothing: what LOCK would find
		strength = 0,
	}, DialBoard)
	self.trove:add(sheet.frame)

	local gap = sheet:px(BoardPieces.Gap)
	local foot = sheet:px(BoardSigns.Button)
	local high = sheet.height - face.top - gap - foot
	local left = math.round(sheet.width * 0.57)
	local strip = sheet:px(STRIP)
	self:_screen(0, face.top, left, high - strip - gap)
	self:_scale(0, face.top + high - strip, left, strip)
	self:_knob(left + gap, face.top, sheet.width - left - gap, high)

	local arrow = sheet:px(112)
	self:_arrow("Left", -1, 0, arrow, foot, options.keyboard)
	self:_arrow("Right", 1, sheet.width - arrow, arrow, foot, options.keyboard)
	local lock =
		sheet:key(self.trove, "Lock", arrow + gap, sheet.height - foot, sheet.width - (arrow + gap) * 2, foot)
	lock.label.Text = "LOCK"
	lock.label.TextSize = TEXT.Heading * sheet.unit
	if options.keyboard then
		BoardSigns.keyCap(sheet, lock.face, "ENTER")
	end
	self.lock = lock
	self.trove:connect(lock.button.Activated, function()
		self:_lock()
	end)
	lock.button.NextSelectionLeft = lock.button
	lock.button.NextSelectionRight = lock.button
	lock.button.NextSelectionDown = lock.button
	lock.button.NextSelectionUp = options.close or lock.button

	self.hand = BoardSigns.hand(sheet)
	self.hiss = self.trove:add(loop(CUE.Hiss))
	self.music = self.trove:add(loop(CUE.Music))
	self.beepAt = 0
	self.trove:connect(UserInputService.InputChanged, function(input: InputObject)
		self:_moved(input)
	end)
	self.trove:connect(UserInputService.InputEnded, function(input: InputObject)
		self:_ended(input)
	end)

	if progress.won then
		self:_won(DONE)
	else
		self:_seek()
	end
	self:_tune(0)
	return self
end

-- ── what it is made of ──────────────────────────────────────────────────────

-- The screen: dark glass in a metal frame, a grid, the trace, a word on the left and five bars on the right.
function DialBoard._screen(self: any, x: number, y: number, w: number, h: number)
	local sheet = self.sheet
	local case =
		sheet:box("Screen", x, y, w, h, BoardPieces.MetalDark:Lerp(COLOR.PanelRaised, 0.5), SHAPE.Tile)
	sheet:edge(case, SHAPE.Tile)
	local rim = sheet:px(7)
	local glass = sheet:box("Glass", rim, rim, w - rim * 2, h - rim * 2, GLASS, SHAPE.Row, case)
	glass.ClipsDescendants = true
	Widgets.stroke(glass, BoardPieces.Hollow, sheet:px(2))
	local wide, tall = w - rim * 2, h - rim * 2
	for line = 1, 7 do
		sheet:box("Grid", math.round(wide * line / 8), 0, sheet:px(1), tall, GRID, nil, glass)
	end
	for line = 1, 3 do
		sheet:box("Grid", 0, math.round(tall * line / 4), wide, sheet:px(1), GRID, nil, glass)
	end

	local pieces = {}
	local thick = sheet:even(THICK)
	local inset = sheet:px(10)
	-- Side by side, as many as go across: any fewer, and a level stretch of it is a dotted line.
	for index = 1, (wide - inset * 2) // thick do
		local at = inset + thick // 2 + (index - 1) * thick
		pieces[index] = sheet:box("Trace", at - thick // 2, tall // 2, thick, thick, SNOW, nil, glass)
	end
	self.trace = pieces
	local flakes = {}
	for index = 1, FLAKES do
		local across = sheet:px(if index % 3 == 0 then 4 else 3)
		flakes[index] = sheet:box("Flake", 0, 0, across, across, SNOW, nil, glass)
	end
	self.flakes, self.glassWide, self.glassTall = flakes, wide, tall
	self.traceMiddle = math.round(tall * 0.56)
	self.traceTall = tall * TALL
	self.traceThick = thick

	local word = sheet:label(glass, "Found", FONT.Heading, TEXT.Large, SNOW)
	word.Position = UDim2.fromOffset(sheet:px(12), sheet:px(6))
	word.Size = UDim2.fromOffset(wide // 2, sheet:px(TEXT.Large + 6))
	word.TextXAlignment = Enum.TextXAlignment.Left
	self.word = word

	local bars = {}
	local each, apart = sheet:even(7), sheet:px(4)
	for index = 1, 5 do
		local tallest = sheet:px(5 + index * 4)
		bars[index] = sheet:box(
			"Strength",
			wide - sheet:px(12) - each - (5 - index) * (each + apart),
			sheet:px(8) + sheet:px(25) - tallest,
			each,
			tallest,
			GRID,
			3,
			glass
		)
	end
	self.bars = bars
end

-- The scale under it: the whole band, a hand that runs along it, and a check where a station has been locked.
function DialBoard._scale(self: any, x: number, y: number, w: number, h: number)
	local sheet = self.sheet
	local case = sheet:box("Scale", x, y, w, h, BoardPieces.Hollow, SHAPE.Tile)
	sheet:edge(case, SHAPE.Tile)
	local inset = sheet:px(20)
	self.scaleFrom, self.scaleLong = inset, w - inset * 2
	for tick = 0, 20 do
		local long = tick % 5 == 0
		local at = inset + math.round(self.scaleLong * tick / 20)
		sheet:box(
			"Tick",
			at,
			h - sheet:px(if long then 16 else 11),
			sheet:px(if long then 2 else 1),
			sheet:px(if long then 11 else 6),
			if long then COLOR.TextSecondary else COLOR.Border,
			nil,
			case
		)
		if long then
			local label = sheet:label(case, "Number", FONT.Numeric, TEXT.Tiny, COLOR.TextSecondary)
			label.Size = UDim2.fromOffset(sheet:px(36), sheet:px(TEXT.Tiny + 4))
			label.Position = UDim2.fromOffset(at - sheet:px(18), sheet:px(8))
			label.Text = tostring(BAND_FROM + (BAND_TO - BAND_FROM) * tick // 20)
		end
	end
	self.scaleCase, self.scaleHigh = case, h
	local pointer = sheet:even(6)
	self.pointer =
		sheet:box("Pointer", 0, sheet:px(5), pointer, h - sheet:px(5) * 2, COLOR.AccentBright, nil, case)
	self.pointer.ZIndex = 3
	Widgets.stroke(self.pointer, COLOR.Background, sheet:px(2))
	for _, at in self.progress.locked do
		self:_flag(at)
	end
end

-- Where a place on the band is on the scale.
function DialBoard._along(self: any, at: number): number
	return self.scaleFrom + math.round(self.scaleLong * at / self.span)
end

function DialBoard._flag(self: any, at: number)
	local sheet = self.sheet
	local x, y = self:_along(at), sheet:px(14)
	-- Not over half of a number.
	for _, number in self.scaleCase:GetChildren() do
		if
			number.Name == "Number"
			and math.abs(number.Position.X.Offset + sheet:px(18) - x) < sheet:px(20)
		then
			number.Visible = false
		end
	end
	sheet:disc("Locked", x, y, sheet:even(20), GOOD, self.scaleCase).ZIndex = 4
	local mark = Widgets.frame(self.scaleCase, "Check", COLOR.Panel, 1)
	mark.Size = UDim2.fromScale(1, 1)
	mark.ZIndex = 4
	BoardSigns.check(sheet, x, y, sheet:px(12), BoardPieces.Hollow, mark)
end

--[[ The knob on its plate: a skirt with studs round its edge and a bright mark, which
     turn, and a cap in the middle of it that stays, as the light on it would. ]]
function DialBoard._knob(self: any, x: number, y: number, w: number, h: number)
	local sheet = self.sheet
	local plate = BoardSigns.metal(sheet, "Radio", x, y, w, h)
	local across = (math.min(w - sheet:px(30) * 2, h - sheet:px(24) * 2)) // 2 * 2
	local cx, cy = w // 2, h // 2

	-- The marks on the plate round it.
	local out = across // 2 + sheet:px(12)
	for mark = 0, 23 do
		local angle = math.rad(mark * 15)
		sheet:disc(
			"Mark",
			math.round(cx + math.sin(angle) * out),
			math.round(cy - math.cos(angle) * out),
			sheet:even(if mark % 6 == 0 then 6 else 4),
			if mark % 6 == 0 then COLOR.TextSecondary else COLOR.Border,
			plate
		)
	end

	local button = Widgets.button(plate, "Knob")
	button.Position = UDim2.fromOffset(cx - across // 2, cy - across // 2)
	button.Size = UDim2.fromOffset(across, across)
	button.Selectable = false
	-- It turns and has a light of its own under it, and clicks as it goes.
	Widgets.still(button)
	Widgets.silent(button)
	Widgets.round(button)
	-- Under the knob: a soft edge of light while it is held, and its shade.
	local hold = sheet:disc("Hold", across // 2, across // 2, across + sheet:px(6) * 2, COLOR.Accent, button)
	hold.BackgroundTransparency = 1
	sheet:disc("Shade", across // 2, across // 2 + sheet:px(5), across, BoardPieces.Hollow, button)
	local skirt = sheet:disc("Skirt", across // 2, across // 2, across, Color3.fromRGB(58, 55, 47), button)
	Widgets.stroke(skirt, BoardPieces.Hollow, sheet:px(2))
	local turned = Widgets.frame(skirt, "Turned", COLOR.Panel, 1)
	turned.Size = UDim2.fromScale(1, 1)
	local middle = across // 2
	local rim = middle - sheet:px(9)
	for stud = 1, 23 do
		local angle = math.rad(stud * 15)
		sheet:disc(
			"Stud",
			math.round(middle + math.sin(angle) * rim),
			math.round(middle - math.cos(angle) * rim),
			sheet:even(7),
			Color3.fromRGB(28, 26, 21),
			turned
		)
	end
	local points = sheet:even(9)
	BoardSigns.stroke(sheet, {
		Vector2.new(middle, sheet:px(10)),
		Vector2.new(middle, math.round(across * 0.24)),
	}, points, COLOR.AccentBright, turned)
	local cap = sheet:disc("Cap", middle, middle, math.round(across * 0.5), Color3.fromRGB(82, 78, 68), skirt)
	Widgets.stroke(cap, Color3.fromRGB(36, 34, 28), sheet:px(2))
	local inner = math.round(across * 0.5) // 2 * 2
	sheet:disc("Dish", inner // 2, inner // 2, math.round(inner * 0.76), Color3.fromRGB(70, 66, 57), cap)

	self.knob = { button = button, turned = turned, hold = hold, x = x + cx, y = y + cy, across = across }
	self.trove:connect(button.InputBegan, function(input: InputObject)
		local kind = input.UserInputType
		if self.grip or (kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1) then
			return
		end
		self.grip = { input = input, mouse = kind == Enum.UserInputType.MouseButton1, angle = nil }
		self:_aim(input.Position)
		hold.BackgroundTransparency = 0.45
	end)
end

function DialBoard._arrow(
	self: any,
	name: string,
	way: number,
	x: number,
	w: number,
	h: number,
	keyboard: boolean
)
	local sheet = self.sheet
	local key = sheet:key(self.trove, name, x, sheet.height - h, w, h)
	key.button.Selectable = false
	Widgets.silent(key.button)
	BoardSigns.arrow(sheet, w // 2, (h - sheet:px(3)) // 2, sheet:px(26), way, COLOR.TextPrimary, key.face)
	if keyboard then
		BoardSigns.keyCap(sheet, key.face, if way < 0 then "Q" else "E")
	end
	self.trove:connect(key.button.InputBegan, function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			self:_hold(way, input)
		end
	end)
end

-- ── turning it ──────────────────────────────────────────────────────────────

--[[ Turns the knob by so many places, never past either end of the band. What a LOCK gave
     has been seen soon enough: whoever turns on is not kept waiting for it. ]]
function DialBoard._tune(self: any, by: number)
	local progress = self.progress
	if by ~= 0 and self.clock >= SEEN and (self.phase == "locked" or self.phase == "wrong") then
		self:_on()
	end
	if self.phase == "seek" and self.accepting() then
		progress.at = math.clamp(progress.at + by, 0, self.span)
	end
	if by ~= 0 then
		progress.known = true
		self.waited = 0
		self.hand.show()
	end
	self.knob.turned.Rotation = (progress.at - self.span / 2) * TURN
	self.pointer.Position = UDim2.fromOffset(
		self:_along(progress.at) - self.pointer.Size.X.Offset // 2,
		self.pointer.Position.Y.Offset
	)
	local click = progress.at // CLICK
	if click ~= self.clicked then
		self.clicked = click
		if self.time - self.clickedAt >= CLICK_GAP then
			self.clickedAt = self.time
			UiSound.play(CUE.Click)
		end
	end
end

--[[ Where the finger is round the knob's middle, and how far that has gone since: by the
     short way round, so that the place just under the knob is no edge. Too near the
     middle it says nothing. ]]
function DialBoard._aim(self: any, position: Vector3)
	local button = self.knob.button
	local middle = button.AbsolutePosition + button.AbsoluteSize / 2
	local off = Vector2.new(position.X, position.Y) - middle
	if off.Magnitude < button.AbsoluteSize.X * 0.12 then
		self.grip.angle = nil
		return
	end
	local angle = math.deg(math.atan2(off.X, -off.Y))
	local before = self.grip.angle
	self.grip.angle = angle
	if before then
		self:_tune(((angle - before + 180) % 360 - 180) / TURN)
	end
end

-- An arrow or a key goes down: one small step at once, and it runs once it has been held a moment.
function DialBoard._hold(self: any, way: number, holder: any)
	self.held = way
	self.holder = holder
	self.heldFor = 0
	self:_tune(way * TAP)
end

function DialBoard._moved(self: any, input: InputObject)
	local grip = self.grip
	if
		grip
		and (input == grip.input or (grip.mouse and input.UserInputType == Enum.UserInputType.MouseMovement))
	then
		self:_aim(input.Position)
	elseif input.UserInputType == Enum.UserInputType.MouseWheel then
		self:_tune((if input.Position.Z > 0 then 1 else -1) * WHEEL)
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		self.stick = if math.abs(input.Position.X) > STICK_DEAD then input.Position.X else 0
	end
end

function DialBoard._ended(self: any, input: InputObject)
	local grip = self.grip
	if
		grip
		and (input == grip.input or (grip.mouse and input.UserInputType == Enum.UserInputType.MouseButton1))
	then
		self.grip = nil
		self.knob.hold.BackgroundTransparency = 1
	end
	local holder = self.holder
	if
		holder
		and (
			input == holder
			or (
				typeof(holder) ~= "EnumItem"
				and holder.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseButton1
			)
		)
	then
		self.holder = nil
		self.held = 0
	end
end

-- ── stations ────────────────────────────────────────────────────────────────

function DialBoard._seek(self: any)
	self.phase = "seek"
	self.clock = 0
	for index in self.stations do
		self.face.step(
			index,
			if index < self.progress.station
				then "won"
				elseif index == self.progress.station then "now"
				else "open"
		)
	end
end

-- On from what the last LOCK gave: to the next station, or back to looking for this one.
function DialBoard._on(self: any)
	if self.phase == "locked" then
		self.progress.station += 1
	end
	self:_seek()
end

--[[ How well something is heard at the place the knob is at: 1 on it, and less down to
     nothing `reach` away. ]]
local function heard(off: number, half: number, reach: number): number
	return math.clamp(1 - (math.abs(off) - half) / (reach - half), 0, 1)
end

function DialBoard._lock(self: any)
	if self.phase ~= "seek" or not self.accepting() then
		return
	end
	local progress = self.progress
	self.waited = 0
	progress.known = true
	self.hand.show()
	if self.on ~= "station" then
		progress.misses += 1
		self.phase = "wrong"
		self.clock = 0
		self.face.say(
			if self.on == "false" then "WRONG STATION. KEEP TURNING" else "NO SIGNAL. KEEP TURNING",
			"bad"
		)
		self.face.shake()
		UiSound.play(AudioConfig.Generator.Fault)
		return
	end
	-- A whole number, and still inside: the knob goes by parts of one.
	local station = self.stations[progress.station]
	local at = math.clamp(math.round(progress.at), station.at - station.half, station.at + station.half)
	progress.at = at
	table.insert(progress.locked, at)
	self:_flag(at)
	self.face.step(progress.station, "won")
	UiSound.play(CUE.Right)
	if progress.station < #self.stations then
		self.phase = "locked"
		self.clock = 0
		self.face.say("LOCKED! FIND THE NEXT", "good")
	else
		self:_won(0)
	end
end

function DialBoard._won(self: any, clock: number)
	self.progress.won = true
	self.phase = "won"
	self.clock = clock
	for index in self.stations do
		self.face.step(index, "won")
	end
	self.face.say("SIGNAL LOCKED", "good")
end

-- ── each frame ──────────────────────────────────────────────────────────────

function DialBoard.step(self: any, dt: number)
	self.clock += dt
	self.time += dt
	self.face.move(dt)

	local by = 0
	if self.held ~= 0 then
		self.heldFor += dt
		if self.heldFor > HOLD_AFTER then
			by += self.held * math.min(HOLD_SLOW + (self.heldFor - HOLD_AFTER) * HOLD_GAIN, HOLD_FAST) * dt
		end
	end
	if self.stick ~= 0 then
		local push = math.abs(self.stick)
		by += math.sign(self.stick) * (STICK_SLOW + (STICK_FAST - STICK_SLOW) * push * push * push) * dt
	end
	if by ~= 0 then
		self:_tune(by)
	end

	if
		(self.phase == "locked" and self.clock >= LOCKED) or (self.phase == "wrong" and self.clock >= WRONG)
	then
		self:_on()
	elseif self.phase == "won" then
		self.finished = self.clock >= DONE
	end

	self:_listen()
	if self.time - (self.drawnAt or -1) >= DRAW_EVERY then
		self.drawnAt = self.time
		self:_draw()
	end
	self:_hear(dt)
	if self.phase == "seek" and not self.progress.known then
		self:_teach(dt)
	end
end

-- What the knob is on, how strong it is there, and what the board says about it.
function DialBoard._listen(self: any)
	local progress = self.progress
	local station = self.stations[progress.station]
	local real = heard(progress.at - station.at, station.half, self.reach)
	local other = if self.decoy then heard(progress.at - self.decoy, FALSE_HALF, FALSE_REACH) else 0
	self.falseOne = other > real
	self.strength = math.max(real, other)
	self.on = if self.strength < 1 then nil elseif self.falseOne then "false" else "station"

	if self.phase == "seek" then
		if self.on == "station" then
			self.face.say("CLEAN! PRESS LOCK", "go")
		elseif self.strength > 0 then
			self.face.say(if self.falseOne then "THAT IS ONLY MUSIC" else "CLOSER. SLOW NOW")
		else
			self.face.say("TURN UNTIL A WAVE COMES")
		end
	end
	local ready = self.phase == "seek" and self.on == "station"
	if ready ~= self.ready then
		self.ready = ready
		self.lock.paint(if ready then GOOD else COLOR.Border)
		self.lock.label.TextColor3 = if ready then GOOD else COLOR.TextPrimary
	end

	local good = self.on == "station" or self.phase == "locked" or self.phase == "won"
	self.good = good
	local word, tone
	if good then
		word, tone = "VOICE", GOOD
	elseif self.strength <= 0 then
		word, tone = "NO SIGNAL", SNOW
	elseif self.falseOne then
		word, tone = "MUSIC", COLOR.AccentBright
	else
		word, tone = "WEAK", HOT
	end
	self.word.Text = word
	self.word.TextColor3 = tone
	local full = if good then 5 else math.ceil(self.strength * 5 - 0.001)
	if self.falseOne and not good then
		full = math.min(full, 3)
	elseif not good then
		full = math.min(full, 4)
	end
	for index, bar in self.bars do
		bar.BackgroundColor3 = if index <= full then tone else GRID
	end
end

--[[ The trace: the station's wave as strong as it is heard, and snow for the rest. Each
     piece reaches from where the last one was to where it is, so that together they are
     one line however steep it goes. ]]
function DialBoard._draw(self: any)
	local still = UiMotion.isReduced()
	local progress = self.progress
	local strength = if self.good then 1 else self.strength
	local snow = 1 - strength
	local time = if still then 0 else self.time
	-- Another picture of it twenty times a second, or, standing still, one for each place of the knob.
	local from = if still then math.floor(progress.at) else math.floor(self.time * 20) * 37
	local waves = 2 + progress.station
	local tone = if self.good
		then GOOD
		elseif self.falseOne then SNOW:Lerp(COLOR.AccentBright, strength)
		else SNOW:Lerp(HOT, strength)
	local middle, tall, thick = self.traceMiddle, self.traceTall, self.traceThick
	local before
	local last = #self.trace - 1
	for index, piece in self.trace do
		local along = (index - 1) / last
		local wave
		if self.falseOne and not self.good then
			-- Teeth, straight up and down.
			wave = (if (along * 9 + time * 0.8) % 1 < 0.5 then 1 else -1) * FALSE_TALL
		else
			local slow = 0.72 + 0.28 * math.sin(along * 5 + time * 2.1)
			wave = math.sin((along * waves - time * 0.9) * math.pi * 2) * slow
		end
		local value = wave * strength + NOISE[(from + index // 2 * 3) % #NOISE + 1] * snow * 0.8
		local y = math.round(middle - value * tall)
		local was = before or y
		before = y
		local top = math.min(y, was)
		piece.Position = UDim2.fromOffset(piece.Position.X.Offset, top - thick // 2)
		piece.Size = UDim2.fromOffset(thick, math.abs(y - was) + thick)
		piece.BackgroundColor3 = tone
	end
	self:_flakes(from, snow)
end

-- The snow round it: flakes somewhere else each time, fewer the nearer a station is, and none on it.
function DialBoard._flakes(self: any, from: number, snow: number)
	local count = math.ceil(FLAKES * snow - 0.01)
	for index, flake in self.flakes do
		local shown = index <= count
		flake.Visible = shown
		if shown then
			local x = NOISE[(from + index * 7) % #NOISE + 1] * 0.5 + 0.5
			local y = NOISE[(from + index * 11 + 5) % #NOISE + 1] * 0.5 + 0.5
			flake.Position = UDim2.fromOffset(
				math.round(x * (self.glassWide - flake.Size.X.Offset)),
				math.round(y * (self.glassTall - flake.Size.Y.Offset))
			)
			flake.BackgroundTransparency = 0.35 + 0.1 * (index % 5)
		end
	end
end

-- Hiss where there is nothing, the station's beeps through it the nearer it is, and the false one's tune.
function DialBoard._hear(self: any, dt: number)
	local strength = if self.good then 1 else self.strength
	self.hiss.Volume = CUE.Hiss.volume * (1 - strength) ^ 1.5
	self.music.Volume = if self.falseOne and not self.good then CUE.Music.volume * strength else 0
	self.beepAt -= dt
	if self.beepAt <= 0 and not self.falseOne and strength > 0.25 and self.phase ~= "won" then
		self.beepAt = 0.85 - strength * 0.35
		UiSound.play(CUE.Station, nil, strength)
	end
end

--[[ The hand, for somebody who has not touched the knob: it takes it by the edge and goes
     a third of the way round and back. With Reduce Motion it stands at the edge. ]]
function DialBoard._teach(self: any, dt: number)
	self.waited += dt
	local at = self.waited - HAND_AFTER
	if at < 0 then
		return
	end
	local knob = self.knob
	local swing = if UiMotion.isReduced() then 0 else math.sin(at * 2.2)
	local angle = math.rad(40 + swing * 62)
	local out = knob.across * 0.4
	self.hand.show(knob.x + math.sin(angle) * out, knob.y - math.cos(angle) * out, true, knob.button)
	-- The knob goes with it, a little, and is where it was once it is touched.
	knob.turned.Rotation = (self.progress.at - self.span / 2) * TURN + swing * 62
end

-- ── what the panel asks ─────────────────────────────────────────────────────

-- The answer, once the last station is locked: where each one was, and how many wrong LOCKs there were.
function DialBoard.answer(self: any): { number }?
	if self.phase ~= "won" then
		return nil
	end
	local answer = table.clone(self.progress.locked)
	table.insert(answer, self.progress.misses)
	return answer
end

function DialBoard.busy(self: any): boolean
	return self.phase == "won" and not self.finished
end

function DialBoard.first(self: any): GuiButton
	return self.lock.button
end

local WAYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.Left] = -1,
	[Enum.KeyCode.Q] = -1,
	[Enum.KeyCode.DPadLeft] = -1,
	[Enum.KeyCode.Right] = 1,
	[Enum.KeyCode.E] = 1,
	[Enum.KeyCode.DPadRight] = 1,
}

function DialBoard.key(self: any, key: Enum.KeyCode, began: boolean)
	local way = WAYS[key]
	if way and began then
		self:_hold(way, key)
	elseif way and self.holder == key then
		self.holder = nil
		self.held = 0
	elseif began and (key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter) then
		self:_lock()
	end
end

function DialBoard.say(self: any, text: string, tone: string?)
	self.face.say(text, tone)
end

function DialBoard.destroy(self: any)
	self.trove:destroy()
end

return DialBoard
