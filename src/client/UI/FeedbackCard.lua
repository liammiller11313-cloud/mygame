--!nonstrict
--[[
	FeedbackCard — the paper UI/FeedbackController asks on: HOW WAS THAT ROUND? with Wally's three faces, his THANKS,
	and the sheet a line is written on.

	It only draws. What stands on it, and when it comes and goes, is the controller's.

	── ONE SHEET, FOUR KINDS ────────────────────────────────────────────────────
	  Ask      the question, three faces, NOT NOW
	  Thanks   the face they pressed, grown, and WANT TO SAY WHY?
	  Write    a box of ruled paper, SEND and CLOSE; the faces too for somebody who came by TELL SPACECASE201
	  Sent     THANKS, once a line has gone through

	Ask, Thanks and Sent lie on the main menu and take nothing from it: no sheet of glass behind them, so whatever is
	beside them can be pressed as ever. Write is a page, with the dark behind it that every page here has.

	── ABOVE THE KEYBOARD ───────────────────────────────────────────────────────
	A phone's keyboard takes the lower half of the glass. `place` is told how far down there is room, and where the
	page as it is does not go into that, it is laid out again as a strip: the paper on the left, SEND and CLOSE on the
	right, beside Roblox's own two buttons and not under them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeedbackConfig = require(Shared.Config.FeedbackConfig)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local Paper = require(script.Parent.Gunsmith.Paper)
local TouchLayout = require(script.Parent.TouchLayout)
local TourFace = require(script.Parent.TourFace)
local Widgets = require(script.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

-- Wally's moods in the order of FeedbackConfig.Faces.
local MOODS = table.freeze({ "Good", "Ok", "Sad" })
-- What a word of the typewriter is lowered by to stand in the middle of its line (Gunsmith/Paper says so too).
local SITS = 0.1
local PAD = 14
-- The most and the least his heads are across on the question, and what the word under each has.
local HEAD_MOST = 88
local HEAD_LEAST = 58
local WORD = 22
-- The largest and the smallest a line is written in. On a phone the smallest is still twelve points.
local INK_MOST = 21
local INK_LEAST = 16
local LINE = 1.28
-- How far the sheet falls as it comes, and how long it takes.
local DROP = 26
local COMES = 0.28
local SCRIM = 0.42

local FeedbackCard = {}
FeedbackCard.__index = FeedbackCard

FeedbackCard.Moods = MOODS

local function word(parent: Instance, name: string, font: Enum.Font, size: number, color: Color3): TextLabel
	local label = Widgets.label(parent, name, font, size, color)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.None
	return label
end

local function put(object: GuiObject, x: number, y: number, wide: number, tall: number)
	object.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	object.Size = UDim2.fromOffset(math.floor(wide), math.floor(tall))
end

-- A line of the typewriter, as large as it may be and as small as it must.
local function set(label: TextLabel, x: number, y: number, wide: number, size: number, least: number?)
	label.TextSize = TouchLayout.fitText(label.Text, label.Font, wide, size, least or 12)
	put(label, x, y + size * SITS, wide, size + 4)
end

-- ── building ────────────────────────────────────────────────────────────────

local function buildFace(self: any, index: number)
	local button = Widgets.button(self.sheet, "Face" .. index)
	local plate = Widgets.frame(button, "Plate", SMITH.Tape, 0.55)
	plate.Size = UDim2.fromScale(1, 1)
	Widgets.round(plate, 10)
	local ring = Widgets.stroke(plate, SMITH.Ink, 2)
	ring.Transparency = 0.82
	local wally = TourFace.new(button, HEAD_MOST)
	wally:mood(MOODS[index])
	wally.frame.AnchorPoint = Vector2.new(0.5, 0)
	local label = Paper.centred(button, "Word", FONT.Stencil, WORD - 4, SMITH.Ink)
	label.Text = FeedbackConfig.Faces[index]
	local row = {
		button = button,
		plate = plate,
		ring = ring,
		wally = wally,
		label = label,
		over = false,
		down = false,
	}
	self.trove:connect(button.MouseEnter, function()
		row.over = true
		self:paint()
	end)
	self.trove:connect(button.MouseLeave, function()
		row.over = false
		self:paint()
	end)
	Widgets.press(self.trove, button, function(down: boolean)
		row.down = down
		self:paint()
	end)
	self.trove:connect(button.Activated, function()
		self.calls.face(index)
	end)
	self.faces[index] = row
end

local function buildBox(self: any)
	local paper = Widgets.frame(self.sheet, "Paper", Color3.fromRGB(240, 233, 214), 0)
	Widgets.round(paper, 5)
	paper.ClipsDescendants = true
	local edge = Widgets.stroke(paper, SMITH.InkSoft, 2)
	edge.Transparency = 0.45
	local rules = {}
	for index = 1, 12 do
		local rule = Widgets.frame(paper, "Rule", SMITH.Rule, 0.45)
		rules[index] = rule
	end
	-- The red line down the side of a schoolbook's page.
	local margin = Widgets.frame(paper, "Margin", SMITH.Label, 0.62)
	margin.Position = UDim2.fromOffset(12, 0)
	margin.Size = UDim2.new(0, 2, 1, 0)

	local box = Instance.new("TextBox")
	box.Name = "Input"
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Font = FONT.Stencil
	box.TextSize = INK_MOST
	box.TextColor3 = SMITH.Ink
	box.TextWrapped = true
	box.LineHeight = LINE
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.PlaceholderColor3 = Color3.fromRGB(126, 112, 86)
	-- A new TextBox holds the word "TextBox".
	box.Text = ""
	box.ClearTextOnFocus = false
	-- One that was built with this off shows no keyboard on a phone, whatever it is set to later.
	box.TextEditable = true
	-- (RETURN is then the end of the line, and what they wrote goes: there are no line breaks in it anyway.)
	box.MultiLine = false
	box.Parent = paper
	GamepadFocus.field(box)
	self.paper, self.edge, self.rules, self.box = paper, edge, rules, box
end

--[[ `calls` is what the presses lead to: face(index), why(), leave(), send() and away(), the last for a press on the
     dark behind the page. ]]
function FeedbackCard.new(layer: Frame, trove: any, calls: any): any
	local self: any =
		setmetatable({ trove = trove, calls = calls, faces = {}, view = nil, at = 0 }, FeedbackCard)
	self.scrim = Widgets.scrim(layer, SCRIM)
	self.scrim.Visible = false
	trove:connect(self.scrim.Activated, calls.away)

	-- A button for one reason: a press on the paper beside a face must not reach what is under the paper.
	local sheet = Widgets.button(layer, "Sheet")
	sheet.Selectable = false
	sheet.Visible = false
	self.sheet = sheet
	self.shadow = Paper.shadow(sheet, 0, 7)
	Widgets.round(self.shadow, 8)
	local ground = Widgets.frame(sheet, "Ground", SMITH.Paper, 0)
	ground.Size = UDim2.fromScale(1, 1)
	Widgets.round(ground, 7)
	Paper.aged(ground, Color3.fromRGB(214, 200, 172))
	-- Two strips of tape hold it to the wall.
	self.tapes = {}
	for index, turn in { -7, 5 } do
		local tape = Widgets.frame(sheet, "Tape", SMITH.Tape, 0.12)
		tape.AnchorPoint = Vector2.new(0.5, 0.5)
		tape.Size = UDim2.fromOffset(62, 18)
		tape.Rotation = turn
		tape.Position = UDim2.new(if index == 1 then 0.16 else 0.84, 0, 0, -1)
		Paper.aged(tape, SMITH.TapeFoot)
		self.tapes[index] = tape
	end

	self.title = word(sheet, "Title", FONT.Stencil, 26, SMITH.Ink)
	self.line = word(sheet, "Line", FONT.Body, 16, SMITH.InkSoft)
	self.line.TextWrapped = true
	self.line.TextYAlignment = Enum.TextYAlignment.Top
	-- What came back from the server, or when the next round takes them.
	self.say = word(sheet, "Say", FONT.Heading, 18, SMITH.Worse)
	self.say.TextWrapped = true
	self.say.TextYAlignment = Enum.TextYAlignment.Center
	self.count = word(sheet, "Count", FONT.Body, 15, SMITH.InkSoft)
	self.count.TextXAlignment = Enum.TextXAlignment.Right

	for index = 1, #MOODS do
		buildFace(self, index)
	end
	-- He as he always is, for a line that was sent without a face.
	self.wally = TourFace.new(sheet, HEAD_MOST)
	buildBox(self)

	self.why = Paper.tape(sheet, "Why", 19, -1.4, trove, calls.why)
	self.leave = Paper.tape(sheet, "Leave", 17, 1.2, trove, calls.leave)
	self.send = Paper.tape(sheet, "Send", 22, -1.2, trove, calls.send)
	return self
end

-- ── how it looks ────────────────────────────────────────────────────────────

function FeedbackCard.paint(self: any)
	local view = self.view
	if not view then
		return
	end
	local asked = view.kind == "Ask" or view.kind == "Write"
	for index, row in self.faces do
		local picked = view.face == index
		local plain = view.kind == "Thanks"
			or view.kind == "Sent"
			or (view.kind == "Write" and not view.faces)
		row.plate.Visible = not plain
		row.plate.BackgroundColor3 = if picked and asked then SMITH.TapeOpen else SMITH.Tape
		row.plate.BackgroundTransparency = if picked
			then 0.15
			elseif row.down then 0.1
			elseif row.over then 0.3
			else 0.55
		row.ring.Transparency = if picked then 0.1 elseif row.over or row.down then 0.45 else 0.82
		row.wally.frame.Position = UDim2.new(0.5, 0, 0, if plain then 0 elseif row.down then 7 else 4)
	end
	self.edge.Color = if view.typing then SMITH.TapeOpen else SMITH.InkSoft
	self.edge.Transparency = if view.typing then 0 else 0.45
end

local function headOf(self: any, view: any): any
	return if view.face then self.faces[view.face].wally else self.wally
end

-- The question. `region` is the ground on the menu that nothing else needs, or nil for the middle of the glass.
local function layAsk(self: any, view: any): (number, number)
	local region, tap = view.region, view.tap
	local wide = math.clamp(if region then region.wide else view.wide - 24, 300, 400)
	local gap = 8
	local cell = math.floor((wide - PAD * 2 - gap * 2) / 3)
	local foot = tap + 6
	local head = math.min(cell - 12, HEAD_MOST)
	if region then
		head = math.min(head, region.tall - PAD - 30 - WORD - 12 - foot)
	end
	head = math.max(head, HEAD_LEAST)
	self.title.Text = "HOW WAS THAT ROUND?"
	self.title.TextXAlignment = Enum.TextXAlignment.Center
	set(self.title, PAD, PAD - 2, wide - PAD * 2, 26)
	local top = PAD + 32
	for index, row in self.faces do
		put(row.button, PAD + (index - 1) * (cell + gap), top, cell, head + WORD + 8)
		row.wally:resize(head)
		put(row.label, 0, head + 5, cell, WORD)
	end
	local tall = top + head + WORD + 8 + foot
	self.leave:set("NOT NOW", nil, "plain", 30, nil, 110)
	self.leave.holder.Size = UDim2.fromOffset(150, tap)
	self.leave.holder.Position = UDim2.fromOffset(wide / 2, tall - foot / 2 + 1)
	return wide, tall
end

-- His thanks: his head on the left, and what he says beside it.
local function layThanks(self: any, view: any): (number, number)
	local tap = view.tap
	local region = view.region
	local wide = math.clamp(if region then region.wide else view.wide - 24, 300, 400)
	local offers = view.kind == "Thanks" and view.box
	local tall = if offers then PAD + 34 + tap * 2 + 14 else 118
	if region and offers then
		tall = math.min(tall, math.max(region.tall, PAD + 28 + tap * 2 + 4))
	end
	local head = math.min(tall - 34, wide * 0.36, 124)
	local wally = headOf(self, view)
	wally:resize(head)
	local x = PAD + 2
	if view.face then
		put(self.faces[view.face].button, x, (tall - head) / 2, head, head)
	else
		wally.frame.Position = UDim2.fromOffset(x, (tall - head) / 2)
	end
	local left = x + head + 14
	local room = wide - left - PAD
	self.title.Text = "THANKS."
	self.title.TextXAlignment = Enum.TextXAlignment.Left
	if offers then
		set(self.title, left, PAD, room, 30)
		local middle = left + room / 2
		local step = (tall - PAD - 34 - 6) / 2
		self.why:set("WANT TO SAY WHY?", nil, "open", 36, math.min(room, 210))
		self.why.holder.Size = UDim2.fromOffset(room, math.min(step, tap))
		self.why.holder.Position = UDim2.fromOffset(middle, PAD + 34 + step / 2)
		self.leave:set("NOT NOW", nil, "plain", 28, nil, 100)
		self.leave.holder.Size = UDim2.fromOffset(room, math.min(step, tap))
		self.leave.holder.Position = UDim2.fromOffset(middle, PAD + 34 + step * 1.5)
	else
		set(self.title, left, tall / 2 - 32, room, 32)
		self.line.Text = if view.kind == "Sent" and view.told
			then "SPACECASE201 READS EVERY ONE OF THESE."
			else "THAT HELPS TO MAKE IT BETTER."
		self.line.TextSize = 17
		put(self.line, left, tall / 2 + 6, room, 42)
	end
	return wide, tall
end

-- How large what they wrote can be, so that all of it is in the box.
local function inkFor(text: string, wide: number, tall: number): number
	local size = INK_MOST
	while size > INK_LEAST do
		-- (A wrapped line loses the rest of its last word, and one more line than counted is what that comes to.)
		local rows = TouchLayout.textRows(text, size, FONT.Stencil, wide - 6)
		if rows * size * LINE <= tall then
			break
		end
		size -= 1
	end
	return size
end

local function layPaper(self: any, view: any, x: number, y: number, wide: number, tall: number)
	put(self.paper, x, y, wide, tall)
	local inWide, inTall = wide - 22 - 10, tall - 12
	put(self.box, 22, 7, inWide, inTall)
	local size = inkFor(view.text, inWide, inTall)
	self.box.TextSize = size
	self.box.PlaceholderText = view.hint
	for index, rule in self.rules do
		local down = 7 + index * size * LINE
		rule.Visible = down < tall - 5
		rule.Position = UDim2.fromOffset(0, math.floor(down))
		rule.Size = UDim2.new(1, 0, 0, 1)
	end
end

-- The page, whole.
local function layWrite(self: any, view: any): (number, number)
	local tap, wide = view.tap, math.min(view.wide - 24, 580)
	local inner = wide - PAD * 2
	local sendWide, leaveWide = 150, 104
	self.title.TextXAlignment = Enum.TextXAlignment.Left
	set(self.title, PAD + 2, PAD + 2, inner - leaveWide - 14, 28, 18)
	self.leave:set("CLOSE", nil, "plain", 32, nil, 88)
	self.leave.holder.Size = UDim2.fromOffset(leaveWide, tap)
	self.leave.holder.Position = UDim2.fromOffset(wide - PAD - leaveWide / 2, PAD - 8 + tap / 2)
	self.line.TextSize = 16
	local lineWide = inner - leaveWide - 12
	local rows = TouchLayout.textRows(self.line.Text, 16, FONT.Body, lineWide)
	put(self.line, PAD + 2, PAD + 36, lineWide, rows * 18 + 2)
	local y = math.max(PAD + 40 + rows * 18, PAD - 2 + tap)
	if view.faces then
		local cell = math.min(math.floor((inner - 16) / 3), 132)
		local left = (wide - cell * 3 - 16) / 2
		local head = 58
		for index, row in self.faces do
			put(row.button, left + (index - 1) * (cell + 8), y, cell, head + 26)
			row.wally:resize(head)
			put(row.label, 0, head + 3, cell, 20)
		end
		y += head + 26 + 10
	end
	if view.box then
		local tall = math.min(132, view.tall - y - tap - 22)
		layPaper(self, view, PAD, y, inner, tall)
		y += tall + 8
	end
	local say = inner - sendWide - 12
	local head = 0
	if view.face and not view.faces then
		-- The face they gave looks on while they say why.
		head = math.min(tap, 56)
		put(self.faces[view.face].button, PAD + 2, y + (tap - head) / 2, head, head)
		self.faces[view.face].wally:resize(head)
		head += 10
	end
	put(self.say, PAD + 2 + head, y + 2, say - 54 - head, tap - 4)
	put(self.count, PAD + say - 56, y + 2, 56, tap - 4)
	self.send.holder.Position = UDim2.fromOffset(wide - PAD - sendWide / 2, y + tap / 2)
	self.sendWide = sendWide
	return wide, y + tap + 8
end

-- The same as a strip over a phone's keyboard.
local function layStrip(self: any, view: any): (number, number)
	local tap = view.tap
	local wide = math.min(view.strip, 860)
	local tall = math.max(math.min(view.tall - 12, 236), tap * 2 + 22)
	local side = 148
	local left = wide - PAD - side
	local paper = left - PAD - 12
	local first = view.said == nil
	self.title.TextXAlignment = Enum.TextXAlignment.Left
	set(self.title, PAD + 2, 9, paper - 60, 22, 14)
	self.title.Visible = first
	put(self.say, PAD + 2, 6, paper - 60, 28)
	put(self.count, PAD + paper - 58, 8, 56, 24)
	layPaper(self, view, PAD, 38, paper, tall - 38 - 10)
	local step = (tall - 14) / 2
	self.leave:set("CLOSE", nil, "plain", 32, nil, 100)
	self.leave.holder.Size = UDim2.fromOffset(side, tap)
	self.leave.holder.Position = UDim2.fromOffset(left + side / 2, 7 + step / 2)
	self.send.holder.Position = UDim2.fromOffset(left + side / 2, 7 + step * 1.5)
	self.sendWide = side
	return wide, tall
end

--[[ `view` is all there is to know: kind, face, faces (whether they can be pressed), box (whether there is something
     to write with), text, hint, typing, sending, ready, said and loud (what stands beside SEND), about (the line
     under the title), tap, wide and tall (the room there is, from the top of the glass to its foot or to the
     keyboard), top (the foot of Roblox's own bar), strip (how much is to the right of its buttons), region, paged (thanks in the middle, with the dark behind). ]]
function FeedbackCard.place(self: any, view: any)
	local kind = view.kind
	self.view = view
	local writes = kind == "Write"
	self.title.Visible = true
	self.line.Visible = writes or kind == "Sent" or (kind == "Thanks" and not view.box)
	self.say.Visible, self.count.Visible = writes, writes and view.box
	self.paper.Visible = writes and view.box
	self.why:show(kind == "Thanks" and view.box)
	self.leave:show(kind ~= "Sent" and not (kind == "Thanks" and not view.box))
	self.send:show(writes)
	self.wally.frame.Visible = kind == "Sent" and view.face == nil
	self.scrim.Visible = writes or view.paged

	local wide, tall, x, y
	if writes then
		self.title.Text = view.title
		self.line.Text = view.about
		self.say.Text = view.said or ""
		self.say.TextColor3 = if view.loud then SMITH.Label else SMITH.InkSoft
		self.count.Text = string.format("%d/%d", view.letters, FeedbackConfig.Letters)
		self.count.TextColor3 = if view.letters >= FeedbackConfig.Letters then SMITH.Label else SMITH.InkSoft
		local least = if view.faces then 330 else 244
		-- The strip only while there are keys up: without them a phone has room for the whole page.
		local strip = view.keys and view.box and view.tall - view.top < least + view.tap
		for index, row in self.faces do
			row.button.Visible = (view.faces or view.face == index) and not strip
		end
		if strip then
			wide, tall = layStrip(self, view)
			x, y = view.wide - wide - 6, 6
			if view.strip > wide + 6 then
				x = view.wide - view.strip + (view.strip - wide) / 2
			end
			self.line.Visible = false
		else
			local room = view.tall - view.top
			wide, tall = layWrite(self, table.clone(view))
			x = (view.wide - wide) / 2
			y = if view.keys
				then view.top + math.max((room - tall) / 2, 2)
				else math.max((view.tall - tall) / 2, math.min(view.top + 4, view.tall - tall - 6))
			self.title.Visible = true
		end
		self.send:set(
			if view.sending then "SENDING" else "SEND",
			nil,
			if view.ready and not view.sending then "open" else "far",
			44,
			self.sendWide
		)
		self.send.holder.Size = UDim2.fromOffset(self.sendWide, view.tap)
	else
		for index, row in self.faces do
			row.button.Visible = kind == "Ask" or view.face == index
			row.label.Visible = kind == "Ask"
		end
		if kind == "Ask" then
			wide, tall = layAsk(self, view)
		else
			wide, tall = layThanks(self, view)
		end
		local region = view.region
		if region then
			x = region.x + (region.wide - wide) / 2
			y = region.y + math.max((region.tall - tall) / 2, 0)
		else
			x = (view.wide - wide) / 2
			y = if view.paged then (view.tall - tall) / 2 else math.min(view.top + 8, view.tall - tall - 8)
		end
	end
	for _, row in self.faces do
		row.label.Visible = kind == "Ask" or (writes and view.faces)
	end
	self.shadow.Size = UDim2.new(1, 2, 1, 2)
	self.home = Vector2.new(math.floor(x), math.floor(y))
	self.sheet.Size = UDim2.fromOffset(math.floor(wide), math.floor(tall))
	self:paint()
	self:settle()
end

-- Where it is on its way down.
function FeedbackCard.settle(self: any)
	local left = 1 - math.clamp(self.at / COMES, 0, 1)
	self.sheet.Position = UDim2.fromOffset(self.home.X, self.home.Y - math.floor(DROP * left * left * left))
end

function FeedbackCard.show(self: any, on: boolean, reduced: boolean?)
	if on and not self.sheet.Visible then
		self.at = if reduced then COMES else 0
		if self.home then
			self:settle()
		end
	end
	self.sheet.Visible = on
	if not on then
		-- A finger that is lifted never leaves what it was on, and what is under it is somewhere else the next time.
		for _, row in self.faces do
			row.over, row.down = false, false
		end
		self.scrim.Visible = false
	end
end

function FeedbackCard.step(self: any, dt: number)
	if not self.sheet.Visible or not self.view then
		return
	end
	if self.at < COMES then
		self.at += dt
		self:settle()
	end
	for index, row in self.faces do
		if row.button.Visible then
			row.wally:step(dt)
		end
	end
	if self.wally.frame.Visible then
		self.wally:step(dt)
	end
end

function FeedbackCard.answer(self: any, face: number?)
	local wally = if face then self.faces[face].wally else self.wally
	if face == #MOODS then
		wally:droop()
	else
		wally:hop()
	end
end

-- Where the words stop, for anybody who has to stay clear of it. In real px.
function FeedbackCard.rect(self: any): (Vector2, Vector2)
	return self.sheet.AbsolutePosition, self.sheet.AbsoluteSize
end

-- What a controller's highlight begins on.
function FeedbackCard.first(self: any): GuiButton | TextBox
	local view = self.view
	if view and view.kind == "Write" then
		return if view.box then self.box else self.faces[1].button
	elseif view and view.kind == "Thanks" and view.box then
		return self.why.holder
	end
	return self.faces[1].button
end

return FeedbackCard
