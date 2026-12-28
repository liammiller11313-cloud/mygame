--!nonstrict
--[[
	EchoBoard — REPEAT THE SIGNAL: four lamps light up one after another, and are
	pressed in the same order (server Level/Generators/Echo).

	GeneratorController opens this in its own panel like its other boards, steps it from
	its own loop, and sends what `answer` gives once the last round is done.

	── IT PLAYS BY ITSELF FIRST ────────────────────────────────────────────────
	The board explains itself by doing it: WATCH, and the row runs over the lamps, each
	with its own color, its own shape in the glass and its own tone, so that nobody needs
	all three. Over them is the row itself, a socket for each lamp in it, which fills as
	it is shown and again as it is pressed: how long it is and how far one has come. Then
	YOUR TURN, and the first time somebody waits, a hand taps the first of them.

	A wrong lamp gets a cross and a buzz, and the same row is shown again. Nothing is
	lost but that try, SHOW AGAIN is always there and costs nothing, and there is no
	clock. A press while the row is being shown does nothing at all.

	`progress` is how far somebody got (`round`, `misses`): the panel keeps it, so that
	closing the board to deal with a zombie does not start it over, nor does a phone
	that turns.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local CUE = AudioConfig.TowerBoard
local HOT = BoardSigns.Hot

local EchoBoard = {}
EchoBoard.__index = EchoBoard

-- The panel this wants, in reference pixels.
EchoBoard.Width = 640
EchoBoard.Height = 500

-- The lamps, left to right. Their shapes are what somebody who sees no colors goes by.
local LAMPS = table.freeze({
	table.freeze({ color = Color3.fromRGB(72, 150, 240), shape = "Ring" }),
	table.freeze({ color = Color3.fromRGB(242, 204, 54), shape = "Triangle" }),
	table.freeze({ color = Color3.fromRGB(230, 74, 58), shape = "Square" }),
	table.freeze({ color = Color3.fromRGB(92, 204, 92), shape = "Bars" }),
})

-- Seconds: WATCH before the first lamp, the pause after the last, a pressed lamp's light, right, wrong, and all done.
local LEAD = 0.9
local REST = 0.25
local PRESSED = 0.24
local RIGHT = 1.0
local WRONG = 1.15
local DONE = 1.1
-- Between two lamps as they light one after another for a round that is right, and how long the hand waits.
local SWEEP = 0.09
local HAND_AFTER = 1.4
local HAND_BEAT = 1.1

local STRIP = 40

--[[ The shape in a lamp's glass, `size` across about the middle of `glass`: lines, so that
     it reads dark on a lit lamp and lit on a dark one. Returns what colors it. ]]
local function drawShape(sheet: any, glass: Frame, middle: number, size: number, shape: string)
	local wide = sheet:even(8)
	if shape == "Triangle" then
		local top, foot, half = middle - size * 0.5, middle + size * 0.36, size * 0.54
		return BoardSigns.stroke(sheet, {
			Vector2.new(middle, top),
			Vector2.new(middle + half, foot),
			Vector2.new(middle - half, foot),
			Vector2.new(middle, top),
		}, wide, COLOR.Panel, glass)
	elseif shape == "Bars" then
		local bars = {}
		local each = sheet:even(12)
		local apart = math.round(size * 0.38)
		for index = -1, 1 do
			local high = math.round(size * (0.62 + index * 0.3))
			bars[index] = sheet:box(
				"Bar",
				middle + index * apart - each // 2,
				middle + math.round(size * 0.46) - high,
				each,
				high,
				COLOR.Panel,
				nil,
				glass
			)
		end
		return function(tone: Color3)
			for _, bar in bars do
				bar.BackgroundColor3 = tone
			end
		end
	end
	local across = math.round(size * (if shape == "Ring" then 1 else 0.86)) // 2 * 2
	local box = sheet:box(
		shape,
		middle - across // 2,
		middle - across // 2,
		across,
		across,
		COLOR.Panel,
		if shape == "Ring" then nil else SHAPE.Piece,
		glass
	)
	box.BackgroundTransparency = 1
	local line = Widgets.stroke(box, COLOR.Panel, wide)
	return function(tone: Color3)
		line.Color = tone
	end
end

function EchoBoard.new(parent: Instance, options: BoardSigns.Options)
	local challenge = options.challenge
	local progress = options.progress
	local rounds = challenge.rounds
	progress.round = math.clamp(progress.round or 1, 1, #rounds)

	local face = BoardSigns.face(parent, options, #rounds)
	local sheet = face.sheet
	local self = setmetatable({
		row = challenge.row,
		rounds = rounds,
		lit = challenge.lit,
		dark = challenge.dark,
		progress = progress,
		accepting = options.accepting,
		face = face,
		sheet = sheet,
		trove = Trove.new(),
		lamps = {},
		sockets = {},
		phase = "show",
		clock = 0, -- since the phase began
		shown = 0, -- how many of the row have been lit in this showing
		pressed = 0, -- and how many of it pressed
		lights = {} :: { number }, -- by lamp: how long it still burns
		waited = 0,
		finished = false,
	}, EchoBoard)
	self.trove:add(sheet.frame)

	local gap = sheet:px(BoardPieces.Gap)
	local strip = sheet:px(STRIP)
	local foot = sheet:px(BoardSigns.Button)
	local top = face.top + strip + gap

	-- The row, a socket for every lamp in this round: built for the longest, and as many of them shown as there are.
	local tape = sheet:box("Row", 0, face.top, sheet.width, strip, BoardPieces.Hollow, SHAPE.Tile)
	sheet:edge(tape, SHAPE.Tile)
	for index = 1, rounds[#rounds] do
		local across = sheet:even(20)
		local socket = sheet:disc("Socket", 0, strip // 2, across, COLOR.PanelRaised, tape)
		local line = sheet:edge(socket)
		self.sockets[index] = { disc = socket, line = line, across = across }
	end

	local high = sheet.height - top - gap - foot
	local cells = sheet:cells(sheet.width, #LAMPS)
	for index, lamp in LAMPS do
		self:_lamp(index, lamp, cells[index], top, high, options.keyboard)
	end

	local again = sheet:key(
		self.trove,
		"Again",
		sheet.width // 4,
		sheet.height - foot,
		sheet.width - sheet.width // 4 * 2,
		foot
	)
	again.label.Text = "SHOW AGAIN"
	again.label.TextSize = TEXT.Large * sheet.unit
	self.again = again
	self.trove:connect(again.button.Activated, function()
		self:_showAgain()
	end)
	if options.keyboard then
		BoardSigns.keyCap(sheet, again.face, "R")
	end

	-- The stick goes along the lamps and down to SHOW AGAIN, and never off the board by accident.
	for index, lamp in self.lamps do
		local button = lamp.button
		button.NextSelectionLeft = self.lamps[math.max(index - 1, 1)].button
		button.NextSelectionRight = self.lamps[math.min(index + 1, #LAMPS)].button
		button.NextSelectionDown = again.button
		button.NextSelectionUp = options.close or button
	end
	again.button.NextSelectionUp = self.lamps[2].button
	again.button.NextSelectionLeft = again.button
	again.button.NextSelectionRight = again.button
	again.button.NextSelectionDown = again.button

	self.hand = BoardSigns.hand(sheet)
	if progress.won then
		self:_won(DONE)
	else
		self:_show()
	end
	return self
end

-- One lamp: a plate of the board, glass in a metal rim on it, and its shape in the glass.
function EchoBoard._lamp(
	self: any,
	index: number,
	lamp: any,
	cell: any,
	top: number,
	high: number,
	keyboard: boolean
)
	local sheet = self.sheet
	local held: (down: boolean) -> ()
	local plate = sheet:plate(
		self.trove,
		"Lamp" .. index,
		cell.at,
		top,
		cell.size,
		high,
		function(down: boolean)
			held(down)
		end
	)
	local button = plate.button
	local room = math.min(cell.size - sheet:px(16) * 2, high - sheet:px(14) * 2)
	local across = room // 2 * 2
	local x, y = cell.size // 2, high // 2

	-- Its light on the plate: three discs, so that it thins out. No further than the plate, which does not clip.
	local halo = {}
	for ring = 1, 3 do
		local wide = math.min(math.round(across * (1.08 + ring * 0.09)), cell.size, high) // 2 * 2
		halo[ring] = sheet:disc("Halo", x, y, wide, lamp.color, button)
	end
	sheet:disc("Shade", x, y + sheet:px(4), across, BoardPieces.Hollow, button)
	local rim = sheet:disc("Rim", x, y, across, BoardPieces.MetalDark, button)
	local inner = across - sheet:px(6) * 2
	local glass = sheet:disc("Glass", across // 2, across // 2, inner, lamp.color, rim)
	local core = sheet:disc("Core", inner // 2, inner // 2, math.round(inner * 0.78), lamp.color, glass)
	local shape = drawShape(sheet, glass, inner // 2, math.round(inner * 0.46), lamp.shape)
	-- What the glass gives back of a light over it.
	local gleam = sheet:box(
		"Gleam",
		inner // 2 - math.round(inner * 0.22),
		math.round(inner * 0.07),
		math.round(inner * 0.44),
		math.round(inner * 0.09),
		HOT,
		nil,
		glass
	)
	-- A wrong press, said with a mark over the lamp.
	local cross = Widgets.frame(button, "Wrong", COLOR.Panel, 1)
	cross.Size = UDim2.fromScale(1, 1)
	cross.ZIndex = 5
	BoardSigns.cross(sheet, x, y, math.round(across * 1.02), COLOR.Background, cross)
	local mark = BoardSigns.cross(sheet, x, y, math.round(across * 0.92), BoardSigns.Bad, cross)
	mark(BoardSigns.Bad)
	cross.Visible = false
	if keyboard then
		BoardSigns.keyCap(sheet, button, tostring(index))
	end

	local parts = {
		button = button,
		plate = plate,
		cross = cross,
		lit = nil :: boolean?,
		paint = nil :: any,
	}
	function parts.paint(on: boolean)
		if parts.lit == on then
			return
		end
		parts.lit = on
		glass.BackgroundColor3 = if on then lamp.color else lamp.color:Lerp(COLOR.Background, 0.78)
		core.BackgroundColor3 = if on
			then lamp.color:Lerp(HOT, 0.62)
			else lamp.color:Lerp(COLOR.Background, 0.7)
		shape(if on then lamp.color:Lerp(COLOR.Background, 0.72) else lamp.color:Lerp(COLOR.Background, 0.12))
		rim.BackgroundColor3 = if on then lamp.color:Lerp(HOT, 0.35) else BoardPieces.MetalDark
		gleam.BackgroundTransparency = if on then 0.35 else 0.86
		button.BackgroundColor3 = if on then COLOR.PanelRaised:Lerp(lamp.color, 0.2) else COLOR.PanelRaised
		for ring, disc in halo do
			disc.BackgroundTransparency = if on then 0.52 + ring * 0.1 else 1
		end
	end
	parts.paint(false)
	self.lamps[index] = parts
	self.lights[index] = 0

	local down = sheet:px(3)
	held = function(pressed: boolean)
		rim.Position = UDim2.fromOffset(
			x - across // 2,
			y - across // 2 + (if pressed and self.phase == "turn" then down else 0)
		)
	end
	self.trove:connect(button.Activated, function()
		self:_press(index)
	end)
end

-- ── the row ─────────────────────────────────────────────────────────────────

-- How many lamps this round has.
function EchoBoard._length(self: any): number
	return self.rounds[self.progress.round]
end

-- The sockets over the lamps: `filled` of them, and what those say, "shown" or "right".
function EchoBoard._tape(self: any, filled: number, how: string)
	local sheet = self.sheet
	local count = self:_length()
	local apart = sheet:px(38)
	for index, socket in self.sockets do
		socket.disc.Visible = index <= count
		local x = sheet.width // 2 + math.round((index - (count + 1) / 2) * apart)
		socket.disc.Position =
			UDim2.fromOffset(x - socket.across // 2, sheet:px(STRIP) // 2 - socket.across // 2)
		local on = index <= filled
		socket.disc.BackgroundColor3 = if not on
			then COLOR.PanelRaised
			elseif how == "right" then BoardSigns.Good
			else HOT
		socket.line.Color = if on
			then (if how == "right" then BoardSigns.Good else HOT)
			elseif index == filled + 1 and how == "right" then COLOR.AccentBright
			else COLOR.Border
	end
end

function EchoBoard._go(self: any, phase: string)
	self.phase = phase
	self.clock = 0
	self.waited = 0
	-- It is the lamps' turn to be pressed, or it is not: their edges say which.
	for _, lamp in self.lamps do
		lamp.plate.paint(if phase == "turn" then COLOR.BorderBright else COLOR.Border)
		lamp.cross.Visible = false
	end
	self.hand.show()
end

function EchoBoard._show(self: any)
	for index in self.rounds do
		self.face.step(
			index,
			if index < self.progress.round
				then "won"
				elseif index == self.progress.round then "now"
				else "open"
		)
	end
	self.shown = 0
	self.pressed = 0
	self:_go("show")
	self:_tape(0, "shown")
	self.face.say("WATCH THE LAMPS")
end

function EchoBoard._showAgain(self: any)
	if self.accepting() and (self.phase == "turn" or self.phase == "show") then
		UiSound.play(AudioConfig.Generator.Press)
		self:_show()
	end
end

function EchoBoard._light(self: any, index: number, seconds: number)
	self.lights[index] = seconds
	UiSound.play(CUE.Lamp[index])
end

-- The last round is right; `clock` into showing it.
function EchoBoard._won(self: any, clock: number)
	self.progress.won = true
	self:_go("won")
	self.clock = clock
	for index in self.rounds do
		self.face.step(index, "won")
	end
	self:_tape(self:_length(), "right")
	self.face.say("SIGNAL SENT", "good")
end

function EchoBoard._press(self: any, index: number)
	if self.phase ~= "turn" or not self.accepting() then
		return
	end
	self.waited = 0
	self.progress.known = true
	self.hand.show()
	if self.row[self.pressed + 1] ~= index then
		self.progress.misses += 1
		self:_go("wrong")
		self.lamps[index].cross.Visible = true
		self:_tape(0, "shown")
		self.face.say("WRONG LAMP. WATCH AGAIN", "bad")
		self.face.shake()
		UiSound.play(AudioConfig.Generator.Fault)
		return
	end
	self:_light(index, PRESSED)
	self.pressed += 1
	self:_tape(self.pressed, "right")
	if self.pressed < self:_length() then
		return
	end
	self.face.step(self.progress.round, "won")
	if self.progress.round < #self.rounds then
		self:_go("right")
		self.face.say("RIGHT! ONE MORE LAMP", "good")
	else
		self:_won(0)
	end
end

-- ── each frame ──────────────────────────────────────────────────────────────

function EchoBoard.step(self: any, dt: number)
	self.clock += dt
	self.face.move(dt)
	local clock, phase = self.clock, self.phase

	if phase == "show" then
		local beat = self.lit + self.dark
		local at = clock - LEAD
		local count = self:_length()
		while self.shown < count and at >= self.shown * beat do
			self.shown += 1
			self:_light(self.row[self.shown], self.lit)
			self:_tape(self.shown, "shown")
		end
		if at >= count * beat + REST then
			self:_go("turn")
			self:_tape(0, "right")
			self.face.say("NOW YOU: SAME ORDER", "go")
		end
	elseif phase == "right" then
		self:_sweep(clock - PRESSED)
		if clock >= RIGHT then
			self.progress.round += 1
			self:_show()
		end
	elseif phase == "wrong" then
		if clock >= WRONG then
			self:_show()
		end
	elseif phase == "won" then
		self:_sweep(clock - PRESSED)
		self.finished = clock >= DONE
	end

	-- After a sweep that is the end of it they stay on.
	local over = phase == "won" and clock >= PRESSED + SWEEP * #self.lamps
	for index, lamp in self.lamps do
		self.lights[index] = math.max(self.lights[index] - dt, 0)
		lamp.paint(over or self.lights[index] > 0)
	end
	if phase == "turn" then
		self:_teach(dt)
	end
end

-- All four one after another: a round is right. With Reduce Motion they come on together, once.
function EchoBoard._sweep(self: any, at: number)
	local still = UiMotion.isReduced()
	for index in self.lamps do
		local from = if still then 0 else (index - 1) * SWEEP
		if at >= from and at < from + 0.3 then
			self.lights[index] = math.max(self.lights[index], 0.05)
		end
	end
end

--[[ The hand, for somebody who has never pressed one of these lamps and waits: it taps
     the one the row begins with. Once is enough for a lifetime of the board. ]]
function EchoBoard._teach(self: any, dt: number)
	self.waited += dt
	local at = self.waited - HAND_AFTER
	if self.progress.known or at < 0 then
		return
	end
	local lamp = self.lamps[self.row[1]].button
	local beat = at % HAND_BEAT
	local down = beat > 0.45 and beat < 0.75
	local away = if UiMotion.isReduced() or down then 0 else self.sheet:px(10)
	self.hand.show(
		lamp.Position.X.Offset + lamp.Size.X.Offset / 2,
		lamp.Position.Y.Offset + lamp.Size.Y.Offset / 2 + self.sheet:px(8) + away,
		down,
		lamp
	)
end

-- ── what the panel asks ─────────────────────────────────────────────────────

-- The answer, once the last round is right: the whole row, and how many wrong lamps there were.
function EchoBoard.answer(self: any): { number }?
	if self.phase ~= "won" then
		return nil
	end
	local answer = table.clone(self.row)
	table.insert(answer, self.progress.misses)
	return answer
end

-- Whether it is still showing that it is done: good news waits for that.
function EchoBoard.busy(self: any): boolean
	return self.phase == "won" and not self.finished
end

function EchoBoard.first(self: any): GuiButton
	return self.lamps[1].button
end

-- 1 to 4 are the lamps, R shows the row again.
function EchoBoard.key(self: any, key: Enum.KeyCode, began: boolean, number: number?)
	if not began then
		return
	end
	if number and self.lamps[number] then
		self:_press(number)
	elseif key == Enum.KeyCode.R then
		self:_showAgain()
	end
end

function EchoBoard.say(self: any, text: string, tone: string?)
	self.face.say(text, tone)
end

function EchoBoard.destroy(self: any)
	self.trove:destroy()
end

return EchoBoard
