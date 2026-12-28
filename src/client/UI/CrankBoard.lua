--!nonstrict
--[[
	CrankBoard — START THE GENERATOR: a cord to pull, a needle that swings over a gauge
	while it is held, and a green stretch to let it go in (server Level/Generators/Crank).

	GeneratorController opens this in its own panel like its other boards, steps it from
	its own loop, and sends what `answer` gives once the engine runs.

	── HOLD, AND LET GO ────────────────────────────────────────────────────────
	The whole foot of the board is the cord's handle: a thumb, the mouse, the E key or
	a gamepad's A goes down on it and stays, the needle swings up and back over the gauge, and
	where the needle is when that is let go is the pull. In the green the handle says LET
	GO and goes green itself. A short tap is somebody who took it for a button: the board
	says HOLD IT DOWN, and that counts as nothing.

	A good pull turns the engine over a little more than the one before it, one more of
	its lamps comes on, and the last one starts it. A miss is a cough and a puff of smoke,
	TOO SOON or TOO LATE, and takes nothing away.

	── THE SLOW WAY ────────────────────────────────────────────────────────────
	With Reduce Motion, and once somebody has missed three times running, the needle goes
	in ten clear steps with more than half a second on each, and three of them are green.
	It stays so until the board is done. Nobody is kept out of a tower by their reflexes.

	`progress` is how far somebody got (`pulls`, `misses`, `row`, `slow`), kept by the
	panel through a closed board and a phone that turns.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local CrankBoard = {}
CrankBoard.__index = CrankBoard

-- The panel this wants, in reference pixels.
CrankBoard.Width = 660
CrankBoard.Height = 500

-- Degrees the needle travels, up from the left and over to the right, and where it starts.
local SWING = 250
local SWING_START = -SWING / 2
local FACE = Color3.fromRGB(24, 23, 18)
local TRACK = 22

-- Seconds. A tap shorter than this is no pull at all. Then: a good pull, a miss, all done.
local TAP = 0.16
local GOOD_FOR = 0.95
local MISS_FOR = 0.95
local DONE = 1.3
-- The slow way: on each of the needle's steps this long, after so many misses in a row.
local STEP_TIME = 0.55
local SLOW_AFTER = 3
local HAND_AFTER = 0.9
local HAND_BEAT = 2.2

-- The engine's wheel: how fast a pull spins it, one more so much more, how soon that is spent, and running.
local SPIN, SPIN_MORE, SPIN_LOSS = 500, 170, 1.5
local SPIN_RUNNING = 760
local PUFFS = 5
local PUFF_TIME = 0.9

local PAINT = Color3.fromRGB(196, 78, 40)
local PAINT_DARK = Color3.fromRGB(128, 48, 26)
local IRON = Color3.fromRGB(64, 61, 54)
local IRON_DARK = Color3.fromRGB(42, 40, 34)
local SMOKE_BAD = Color3.fromRGB(70, 66, 60)
local SMOKE_GOOD = Color3.fromRGB(176, 170, 158)

function CrankBoard.new(parent: Instance, options: BoardSigns.Options)
	local challenge = options.challenge
	local progress = options.progress
	local pulls = challenge.pulls
	progress.pulls = progress.pulls or {}
	progress.row = progress.row or 0

	local face = BoardSigns.face(parent, options, #pulls)
	local sheet = face.sheet
	local self = setmetatable({
		span = challenge.span,
		steps = challenge.steps,
		pulls = pulls,
		progress = progress,
		accepting = options.accepting,
		face = face,
		sheet = sheet,
		trove = Trove.new(),
		phase = "ready",
		clock = 0,
		finished = false,
		needle = 0,
		way = 1,
		holder = nil :: any, -- what holds the cord: a finger, the mouse, a key
		spin = 0,
		angle = 0,
		puffAt = math.huge,
		puffColor = SMOKE_GOOD,
		waited = 0,
		lamps = {},
	}, CrankBoard)
	self.trove:add(sheet.frame)

	local gap = sheet:px(BoardPieces.Gap)
	local foot = sheet:px(BoardSigns.Button + 4)
	local high = sheet.height - face.top - gap - foot
	local left = math.round(sheet.width * 0.5)
	self:_gauge(0, face.top, left, high)
	self:_engine(left + gap, face.top, sheet.width - left - gap, high)
	self:_handle(foot, options)

	self.hand = BoardSigns.hand(sheet)
	self.trove:connect(UserInputService.InputEnded, function(input: InputObject)
		self:_ended(input)
	end)
	if progress.won then
		self:_won(DONE)
		self.spin = SPIN_RUNNING
	else
		self:_ready()
	end
	return self
end

-- ── what it is made of ──────────────────────────────────────────────────────

function CrankBoard._gauge(self: any, x: number, y: number, w: number, h: number)
	local sheet = self.sheet
	local plate = BoardSigns.metal(sheet, "Gauge", x, y, w, h)
	local across = (math.min(w - sheet:px(16) * 2, h - sheet:px(8) * 2)) // 2 * 2
	local rim = sheet:px(6)
	sheet:disc("Shade", w // 2, h // 2 + sheet:px(3), across, BoardPieces.Hollow, plate)
	sheet:disc("Rim", w // 2, h // 2, across, BoardPieces.MetalDark, plate)
	local inner = across - rim * 2
	local dial = sheet:disc("Dial", w // 2, h // 2, inner, FACE, plate)
	local middle = inner // 2
	local track = sheet:even(TRACK)
	local radius = middle - sheet:px(18)
	sheet:ring("Track", middle, middle, radius * 2, track, BoardPieces.Hollow, dial)

	local most = 0
	for _, pull in self.pulls do
		most = math.max(most, pull.easyHigh - pull.easyLow, pull.high - pull.low)
	end
	local green = sheet:arc(middle, middle, radius, track, most / self.span * SWING, GOOD, FACE, dial)
	self.green = function(low: number, high: number)
		green(SWING_START + SWING * low / self.span, SWING_START + SWING * high / self.span)
	end
	for mark = 0, 10 do
		local angle = math.rad(SWING_START + SWING * mark / 10)
		local out = radius - track // 2 - sheet:px(10)
		sheet:disc(
			"Mark",
			math.round(middle + math.sin(angle) * out),
			math.round(middle - math.cos(angle) * out),
			sheet:even(if mark % 5 == 0 then 7 else 4),
			COLOR.TextDim,
			dial
		)
	end
	-- In the middle of the foot of it, what the needle is doing: a word nobody needs and everybody understands.
	local word = sheet:label(dial, "Word", FONT.Heading, TEXT.Large, COLOR.TextDim)
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Position = UDim2.fromOffset(middle, middle + math.round(radius * 0.72))
	word.Size = UDim2.fromOffset(inner, sheet:px(TEXT.Large + 6))
	self.word = word

	-- Two needles, one of them bright, for a needle is made once: the bright one is shown in the green.
	local function needle(color: Color3)
		local holder = Widgets.frame(dial, "Swing", COLOR.Panel, 1)
		holder.Size = UDim2.fromScale(1, 1)
		local turn = sheet:needle(
			middle,
			middle,
			sheet:px(10),
			radius + track // 2 - sheet:px(1),
			sheet:even(8),
			color,
			holder
		)
		return { holder = holder, turn = turn }
	end
	self.plain, self.bright = needle(COLOR.TextPrimary), needle(HOT)
	self.bright.holder.Visible = false
	sheet:disc("Hub", middle, middle, sheet:even(36), BoardPieces.MetalDark, dial)
	sheet:disc("Hub", middle, middle, sheet:even(26), BoardPieces.Metal, dial)
	sheet:disc("Hub", middle, middle, sheet:even(8), BoardPieces.Hollow, dial)
end

--[[ The engine, from the side: a painted tank on a block with fins, the wheel the cord
     turns, a pipe that smokes, and a lamp for every pull it takes. Everything that
     moves with it hangs in `body`. ]]
function CrankBoard._engine(self: any, x: number, y: number, w: number, h: number)
	local sheet = self.sheet
	local plate = BoardSigns.metal(sheet, "Engine", x, y, w, h)
	-- Drawn for 300 by 250, and as large as it fits.
	local unit = math.min((w - sheet:px(14) * 2) / 300, (h - sheet:px(10) * 2) / 250)
	local ox, oy = math.round((w - 300 * unit) / 2), math.round((h - 250 * unit) / 2)
	local function px(length: number): number
		return math.max(math.round(length * unit), 1)
	end
	local body = Widgets.frame(plate, "Body", COLOR.Panel, 1)
	body.Position = UDim2.fromOffset(ox, oy)
	body.Size = UDim2.fromOffset(px(300), px(250))
	self.body, self.bodyAt = body, Vector2.new(ox, oy)
	local function box(
		name: string,
		bx: number,
		by: number,
		bw: number,
		bh: number,
		color: Color3,
		round: number?,
		parent: Instance?
	): Frame
		return sheet:box(name, px(bx), px(by), px(bw), px(bh), color, round, parent or body)
	end

	-- The smoke first: it comes up from behind the pipe.
	self.puffs = {}
	local mouth = Vector2.new(px(262), px(36))
	for index = 1, PUFFS do
		local puff = sheet:disc("Puff", mouth.X, mouth.Y, px(28), SMOKE_GOOD, body)
		puff.Visible = false
		self.puffs[index] = puff
	end
	self.mouth, self.puffWide = mouth, px(28)

	-- The frame it stands in, and its feet.
	box("Rail", 8, 214, 284, 14, IRON, 6)
	box("Foot", 30, 226, 34, 12, IRON_DARK, 5)
	box("Foot", 236, 226, 34, 12, IRON_DARK, 5)
	-- The pipe.
	box("Pipe", 254, 44, 16, 96, BoardPieces.MetalDark, 6)
	box("Mouth", 248, 36, 28, 12, BoardPieces.Metal, 5)
	-- The block with its fins, and the tank on it.
	box("Block", 142, 96, 126, 122, IRON, 8)
	for fin = 0, 5 do
		box("Fin", 152, 108 + fin * 17, 106, 8, IRON_DARK, nil)
	end
	box("Neck", 172, 82, 60, 20, IRON_DARK, 4)
	local tank = box("Tank", 34, 30, 202, 58, PAINT, 14)
	Widgets.stroke(tank, PAINT_DARK, px(3))
	box("Shine", 48, 38, 128, 7, PAINT:Lerp(HOT, 0.38), nil)
	box("Cap", 60, 18, 40, 14, BoardPieces.MetalDark, 5)
	box("Bolt", 206, 52, 14, 14, PAINT_DARK, nil)

	-- The wheel the cord is wound on, over the front of it.
	local cx, cy = px(94), px(152)
	local across = px(128) // 2 * 2
	sheet:disc("Shade", cx, cy + px(4), across, IRON_DARK, body)
	local wheel = sheet:disc("Wheel", cx, cy, across, BoardPieces.MetalDark, body)
	Widgets.stroke(wheel, IRON_DARK, px(3))
	local turned = Widgets.frame(wheel, "Turned", COLOR.Panel, 1)
	turned.Size = UDim2.fromScale(1, 1)
	local middle = across // 2
	for hole = 0, 5 do
		local angle = math.rad(hole * 60)
		sheet:disc(
			"Hole",
			math.round(middle + math.sin(angle) * middle * 0.62),
			math.round(middle - math.cos(angle) * middle * 0.62),
			px(24) // 2 * 2,
			-- One of them is painted, so that it can be seen to turn.
			if hole == 0 then COLOR.AccentBright else IRON_DARK,
			turned
		)
	end
	sheet:disc("Hub", middle, middle, px(40) // 2 * 2, BoardPieces.Metal, wheel)
	sheet:disc("Hub", middle, middle, px(18) // 2 * 2, IRON_DARK, wheel)
	self.wheel = turned
	-- Where the cord leaves it, on the sheet.
	self.cordAt = Vector2.new(x + ox + cx, y + oy + cy + across // 2 - px(6))

	-- A lamp for every pull, along the rail.
	local count = #self.pulls
	for index = 1, count do
		local lx = px(204) + math.round((index - (count + 1) / 2) * px(22))
		self.lamps[index] = sheet:lamp("Pull" .. index, lx, px(221), 11, COLOR.AccentBright, body)
	end
end

--[[ The cord's handle: all of the board's foot is the button and stays where it is, and
     the grip on it, with the cord that runs up to the wheel, is what goes down. ]]
function CrankBoard._handle(self: any, high: number, options: BoardSigns.Options)
	local sheet = self.sheet
	local top = sheet.height - high
	-- The cord goes over the boards' metal and under the handle.
	local cord = sheet:box("Cord", 0, 0, sheet:even(7), 1, Color3.fromRGB(214, 200, 168), nil)
	Widgets.stroke(cord, COLOR.Background, sheet:px(2))
	cord.ZIndex = 4
	self.cord = cord

	local button = Widgets.button(sheet.frame, "Cord")
	button.Position = UDim2.fromOffset(0, top)
	button.Size = UDim2.fromOffset(sheet.width, high)
	button.BackgroundTransparency = 0
	button.BackgroundColor3 = BoardPieces.Hollow
	button.ZIndex = 5
	-- Its grip goes down, and what is heard is the wheel.
	Widgets.still(button)
	Widgets.silent(button)
	local line = sheet:edge(button, SHAPE.Tile)
	local give = sheet:px(7)
	local inset = sheet:px(4)
	local grip = sheet:box(
		"Grip",
		inset,
		inset,
		sheet.width - inset * 2,
		high - inset * 2 - give,
		PAINT,
		SHAPE.Tile - 2,
		button
	)
	-- Ridges on either end of it, for the fingers.
	for _, side in { 0, 1 } do
		for ridge = 0, 3 do
			local rx = sheet:px(16) + ridge * sheet:px(12)
			local wide = sheet:even(6)
			sheet:box(
				"Ridge",
				if side == 0 then rx else sheet.width - inset * 2 - rx - wide,
				sheet:px(10),
				wide,
				high - inset * 2 - give - sheet:px(10) * 2,
				PAINT_DARK,
				nil,
				grip
			)
		end
	end
	local label = sheet:label(grip, "Label", FONT.Heading, TEXT.Heading, HOT)
	self.handle =
		{ button = button, line = line, grip = grip, label = label, inset = inset, give = give, top = top }
	if options.keyboard then
		-- Beside the ridges and not over them.
		local cap = BoardSigns.keyCap(sheet, grip, "E")
		cap.AnchorPoint = Vector2.new(0, 0.5)
		cap.Position = UDim2.new(0, sheet:px(74), 0.5, 0)
	end
	button.NextSelectionUp = options.close or button
	button.NextSelectionLeft = button
	button.NextSelectionRight = button
	button.NextSelectionDown = button

	self.trove:connect(button.InputBegan, function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			self:_hold(input)
		end
	end)
	-- A gamepad's A, whether or not it tells the button: with the handle selected it is ours.
	self.trove:connect(UserInputService.InputBegan, function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.ButtonA and GuiService.SelectedObject == button then
			self:_hold(input)
		end
	end)
	self:_grip(false)
end

-- The handle up or down, and the cord between it and the wheel.
function CrankBoard._grip(self: any, down: boolean)
	local handle, sheet = self.handle, self.sheet
	local y = handle.inset + (if down then handle.give else 0)
	handle.grip.Position = UDim2.fromOffset(handle.inset, y)
	local from = self.cordAt
	self.cord.Position = UDim2.fromOffset(from.X - self.cord.Size.X.Offset // 2, from.Y)
	self.cord.Size = UDim2.fromOffset(self.cord.Size.X.Offset, handle.top + y - from.Y + sheet:px(8))
end

-- ── a pull ──────────────────────────────────────────────────────────────────

-- Whether the needle goes in steps for this player.
function CrankBoard._slow(self: any): boolean
	return self.progress.slow == true or UiMotion.isReduced()
end

-- The pull that is next, and its green: the wide one on the slow way.
function CrankBoard._now(self: any): (any, number, number)
	local pull = self.pulls[math.min(#self.progress.pulls + 1, #self.pulls)]
	if self:_slow() then
		return pull, pull.easyLow, pull.easyHigh
	end
	return pull, pull.low, pull.high
end

function CrankBoard._ready(self: any)
	self.phase = "ready"
	self.clock = 0
	self.waited = 0
	self.needle = 0
	self.way = 1
	local won = #self.progress.pulls
	for index in self.pulls do
		self.face.step(index, if index <= won then "won" elseif index == won + 1 then "now" else "open")
		self.lamps[index](index <= won)
	end
	local _, low, high = self:_now()
	self.green(low, high)
	self.wasSlow = self:_slow()
	self.face.say(if self.progress.slow then "SLOWER NOW. TAKE YOUR TIME" else "HOLD. LET GO IN GREEN")
	self:_look(false)
end

-- The words on the handle and the gauge, and the needle's light; `inside` is whether it is in the green.
function CrankBoard._look(self: any, inside: boolean)
	local handle = self.handle
	local pulling = self.phase == "pull"
	local lit = pulling and inside
	self.bright.holder.Visible = lit
	self.plain.holder.Visible = not lit
	handle.label.Text = if lit
		then "LET GO!"
		elseif pulling then "KEEP HOLDING"
		elseif self.phase == "won" then "RUNNING"
		else "HOLD"
	handle.grip.BackgroundColor3 = if lit then Color3.fromRGB(58, 150, 52) else PAINT
	handle.line.Color = if lit then GOOD elseif pulling then COLOR.AccentBright else COLOR.Border
	self.word.Text = if lit then "NOW" else ""
	self.word.TextColor3 = GOOD
end

function CrankBoard._hold(self: any, holder: any)
	if self.holder ~= nil or self.phase == "pull" or self.phase == "won" or not self.accepting() then
		return
	end
	if self.phase ~= "ready" then
		self:_ready() -- straight on after the last one: how that went has been said
	end
	self.holder = holder
	self.progress.known = true
	self.hand.show()
	self.phase = "pull"
	self.clock = 0
	self.needle = if self:_slow() then self.span / self.steps / 2 else 0
	self.way = 1
	self:_grip(true)
	self:_look(false)
	self.face.say("LET GO IN THE GREEN", "go")
	UiSound.play(AudioConfig.Generator.Press)
end

--[[ What held it is up. A finger Roblox takes away (a call, the home bar) is nobody
     letting go: that pull is as if it had not been. ]]
function CrankBoard._ended(self: any, input: InputObject)
	local holder = self.holder
	if holder == nil or typeof(holder) == "EnumItem" then
		return
	end
	local same = input == holder
		or (holder.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)
		or (holder.KeyCode == Enum.KeyCode.ButtonA and input.KeyCode == Enum.KeyCode.ButtonA)
	if same then
		self:_release(input.UserInputState == Enum.UserInputState.Cancel)
	end
end

function CrankBoard._release(self: any, taken: boolean)
	self.holder = nil
	self:_grip(false)
	if self.phase ~= "pull" then
		return
	end
	if taken or not self.accepting() then
		self:_ready()
		return
	end
	if self.clock < TAP then
		self:_ready()
		self.face.say("HOLD IT DOWN", "bad")
		return
	end

	local progress = self.progress
	local _, low, high = self:_now()
	local at = math.round(self.needle)
	self.clock = 0
	if at >= low and at <= high then
		table.insert(progress.pulls, at)
		progress.row = 0
		local won = #progress.pulls
		self.face.step(won, "won")
		self.lamps[won](true)
		self.spin = SPIN + SPIN_MORE * won
		self:_puff(SMOKE_GOOD)
		if won < #self.pulls then
			self.phase = "good"
			self.face.say("GOOD PULL!", "good")
			UiSound.play(CUE.Turn, nil, won / #self.pulls)
		else
			self:_won(0)
			UiSound.play(CUE.Start)
		end
		self:_look(false)
		return
	end

	progress.misses += 1
	progress.row += 1
	if progress.row >= SLOW_AFTER then
		progress.slow = true
	end
	self.phase = "miss"
	-- Before the green on its way to it, or past it: whichever way the needle was going.
	local early = if self.way > 0 then at < low else at > high
	self.face.say(if early then "TOO SOON" else "TOO LATE", "bad")
	self.face.shake()
	self.spin = SPIN * 0.3
	self:_puff(SMOKE_BAD)
	self:_look(false)
	UiSound.play(CUE.Cough)
end

function CrankBoard._won(self: any, clock: number)
	self.progress.won = true
	self.phase = "won"
	self.clock = clock
	for index in self.pulls do
		self.face.step(index, "won")
		self.lamps[index](true)
	end
	self.face.say("IT IS RUNNING!", "good")
	self:_look(false)
end

-- ── each frame ──────────────────────────────────────────────────────────────

function CrankBoard.step(self: any, dt: number)
	self.clock += dt
	self.face.move(dt)
	local phase = self.phase
	if phase == "ready" and self.wasSlow ~= self:_slow() then
		self:_ready() -- Reduce Motion went on or off meanwhile
	elseif phase == "pull" then
		self:_swing(dt)
	elseif phase == "good" and self.clock >= GOOD_FOR then
		self:_ready()
	elseif phase == "miss" and self.clock >= MISS_FOR then
		self:_ready()
	elseif phase == "won" then
		self.finished = self.clock >= DONE
	end

	-- Let go, the needle stands where it was for as long as the board says how that was, and then goes back.
	local degrees = SWING_START + SWING * self.needle / self.span
	if degrees ~= self.degrees then
		self.degrees = degrees
		self.plain.turn(degrees)
		self.bright.turn(degrees)
	end
	self:_run(dt)
	self:_smoke(dt)
	if self.phase == "ready" and not self.progress.known then
		self:_teach(dt)
	end
end

function CrankBoard._swing(self: any, dt: number)
	local pull, low, high = self:_now()
	local span = self.span
	if self:_slow() then
		-- 1 to `steps` and back again, the ends once each.
		local steps = self.steps
		local beat = self.clock // STEP_TIME % (steps * 2 - 2)
		local step = if beat < steps then beat else steps * 2 - 2 - beat
		self.way = if beat < steps - 1 then 1 else -1
		local at = (step + 0.5) * span / steps
		if at ~= self.needle then
			UiSound.play(CUE.Click)
		end
		self.needle = at
	else
		self.needle += self.way * pull.sweep * span * dt
		if self.needle >= span then
			self.needle, self.way = span * 2 - self.needle, -1
		elseif self.needle <= 0 then
			self.needle, self.way = -self.needle, 1
		end
	end
	self:_look(self.needle >= low and self.needle <= high)
end

-- The wheel, and the engine that shakes with it. With Reduce Motion it stands, and its lamps say it.
function CrankBoard._run(self: any, dt: number)
	if self.phase == "won" then
		self.spin = SPIN_RUNNING
	else
		self.spin *= math.exp(-SPIN_LOSS * dt)
	end
	local still = UiMotion.isReduced()
	if not still and self.spin > 4 then
		self.angle = (self.angle + self.spin * dt) % 360
		self.wheel.Rotation = self.angle
	end
	local shake = if still or not UiMotion.shakeAllowed() then 0 else math.min(self.spin / 700, 1) * 1.6
	local off = if shake > 0.2 then math.round(math.sin(self.clock * 70) * shake) else 0
	if off ~= self.shook then
		self.shook = off
		self.body.Position = UDim2.fromOffset(self.bodyAt.X, self.bodyAt.Y + off)
	end
end

function CrankBoard._puff(self: any, color: Color3)
	self.puffAt = 0
	self.puffColor = color
end

-- Smoke out of the pipe: a few round clouds that rise, grow and thin out. With Reduce Motion one that stands.
function CrankBoard._smoke(self: any, dt: number)
	self.puffAt += dt
	if self.phase == "won" and self.puffAt > PUFF_TIME * 1.1 then
		self:_puff(SMOKE_GOOD)
	end
	local still = UiMotion.isReduced()
	for index, puff in self.puffs do
		local age = (self.puffAt - (index - 1) * 0.09) / PUFF_TIME
		local shown = age >= 0 and age < 1 and (not still or index == 1)
		puff.Visible = shown
		if shown then
			local grown = if still then 1 else 0.6 + age * 1.1
			local across = math.round(self.puffWide * grown) // 2 * 2
			local rise = if still then self.puffWide * 0.4 else self.puffWide * (0.2 + age * 1.5)
			local drift = if still then 0 else (index % 3 - 1) * age * self.puffWide * 0.7
			puff.Size = UDim2.fromOffset(across, across)
			puff.Position = UDim2.fromOffset(
				math.round(self.mouth.X + drift) - across // 2,
				math.round(self.mouth.Y - rise) - across // 2
			)
			puff.BackgroundColor3 = self.puffColor
			puff.BackgroundTransparency = 0.25 + age * 0.75
		end
	end
end

--[[ The hand, for somebody who has never held the cord: it goes down on the handle and
     stays, the needle comes up into the green, and it lets go. The same needle, so the
     whole of it is shown once; nothing of that counts. ]]
function CrankBoard._teach(self: any, dt: number)
	self.waited += dt
	local at = self.waited - HAND_AFTER
	if at < 0 then
		return
	end
	local handle = self.handle
	local _, low, high = self:_now()
	local still = UiMotion.isReduced()
	local beat = at % (HAND_BEAT + 0.8)
	local down = still or (beat > 0.3 and beat < HAND_BEAT)
	local green = (low + high) / 2
	if not still then
		self.needle = if down
			then green * UiMotion.ease.outQuad(math.clamp((beat - 0.3) / (HAND_BEAT - 0.7), 0, 1))
			elseif beat <= 0.3 then 0
			else green
	end
	self:_grip(down)
	self.hand.show(
		self.sheet.width * 0.74,
		handle.top + self.sheet:px(6) + (if down then handle.give else -self.sheet:px(6)),
		down,
		handle.button
	)
end

-- ── what the panel asks ─────────────────────────────────────────────────────

-- The answer, once it runs: where the needle was at each good pull, and how many were missed.
function CrankBoard.answer(self: any): { number }?
	if self.phase ~= "won" then
		return nil
	end
	local answer = table.clone(self.progress.pulls)
	table.insert(answer, self.progress.misses)
	return answer
end

function CrankBoard.busy(self: any): boolean
	return self.phase == "won" and not self.finished
end

function CrankBoard.first(self: any): GuiButton
	return self.handle.button
end

-- E, held, is the cord: the key that opened the box. Not the space bar, which jumps.
function CrankBoard.key(self: any, key: Enum.KeyCode, began: boolean)
	if key ~= Enum.KeyCode.E then
		return
	end
	if began then
		self:_hold(key)
	elseif self.holder == key then
		self:_release(false)
	end
end

function CrankBoard.say(self: any, text: string, tone: string?)
	self.face.say(text, tone)
end

function CrankBoard.destroy(self: any)
	self.trove:destroy()
end

return CrankBoard
