--!nonstrict
--[[
	SheetBoard: the mission sheet of one map on its clipboard (UI/Season/Sheets).

		local board = SheetBoard.new(parent, "Clinton", 2)
		board:layout(x, y, wide, tall, "tall")    -- or "flat"
		board:draw({ Out = true }, options)
		board:stamp("Clean")                      -- a new one comes down on the paper

	── WHAT LIES ON IT ─────────────────────────────────────────────────────────
	The map's own picture and name (MapDossier, so nothing here is typed), how many of the eight there are, and a place for
	every stamp: Campaign's five and Classic's three, each under its mode, each with what one has to do under it. A bit of
	masking tape says what a stamp pays. With all eight the sheet is closed: MISSION FILE CLOSED across its head.

	`tall` is a sheet held upright, three places in a row: beside others on a wide screen, or alone on a narrow one. `flat` is
	one held sideways, for a phone: the head on the left, four places in a row beside it.

	The board and its paper stay for as long as the page does. What is written on them is written anew whenever its size or
	what is on it changes, which is a few times in an evening.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local SheetConfig = require(Shared.Config.SheetConfig)
local UITheme = require(Shared.Config.UITheme)

local ImageCheck = require(script.Parent.Parent.ImageCheck)
local MapDossier = require(script.Parent.Parent.MapDossier)
local Paper = require(script.Parent.Parent.Gunsmith.Paper)
local PicturePatches = require(script.Parent.Parent.PicturePatches)
local SheetStamp = require(script.Parent.SheetStamp)
local ShopTag = require(script.Parent.Parent.ShopTag)
local UiMotion = require(script.Parent.Parent.UiMotion)
local UiSound = require(script.Parent.Parent.UiSound)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local SIGN = ProgressionConfig.CurrencySymbol
local WHITE = Color3.new(1, 1, 1)

local SheetBoard = {}
SheetBoard.__index = SheetBoard

--[[ Each of the four lies a little differently on the wall, and so does its picture. ]]
local TILT = { -0.5, 0.4, -0.3, 0.6 }
local PHOTO_TILT = { -1.6, 1.2, 1.7, -1.1 }

-- The wood that shows round the paper, and how far the clip reaches over it.
local EDGE = 9
local HEAD = 17
local PAD = 12

local HEADING = 20
local HEADING_SIZE = 14
-- A stamp is at least so large, and what stands under it at least so much under it.
local RING_LEAST = 52
local RING_MOST = 124
local UNDER = 5

local STAMP_FROM = 2.1
local STAMP_INFO = TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

-- The words over the places, from the modes' own names, in the order of the sheet.
local function rowsOf(form: string): { { any } }
	local campaign, classic = {}, {}
	for _, stamp in SheetConfig.Stamps do
		table.insert(if stamp.mode == "Classic" then classic else campaign, stamp)
	end
	if form == "flat" then
		-- 4, and the fifth beside Classic's three.
		return {
			{ campaign[1], campaign[2], campaign[3], campaign[4] },
			{ campaign[5], classic[1], classic[2], classic[3] },
		}
	end
	return {
		{ campaign[1], campaign[2], campaign[3] },
		{ campaign[4], campaign[5], "pays" },
		{ classic[1], classic[2], classic[3] },
	}
end

local function tallOf(text: string, size: number, font: Enum.Font, width: number): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, Vector2.new(width, 1000))
	end)
	return if ok and typeof(bounds) == "Vector2"
		then bounds.Y
		else size * 1.2 * math.ceil(#text * size * 0.5 / width)
end

local function multiply(a: Color3, b: Color3): Color3
	return Color3.new(a.R * b.R, a.G * b.G, a.B * b.B)
end

function SheetBoard.new(parent: GuiObject, map: string, number: number)
	local tilt = TILT[(number - 1) % #TILT + 1]
	local holder = Widgets.frame(parent, map, SMITH.Wood, 1)
	Widgets.round(Paper.shadow(holder, tilt, 9), 10)

	local board = Widgets.frame(holder, "Board", SMITH.Wood, 0)
	board.Size = UDim2.fromScale(1, 1)
	board.Rotation = tilt
	Widgets.edge(board, 10, SMITH.WoodEdge, 2)
	local grain = Instance.new("UIGradient")
	grain.Rotation = 8
	grain.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.3, Color3.fromRGB(214, 204, 196)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(250, 246, 240)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 166, 158)),
	})
	grain.Parent = board

	-- Last night's sheet is still under this one.
	local under = Widgets.frame(board, "Under", SMITH.PaperFar, 0)
	under.Rotation = if number % 2 == 0 then -0.9 else 0.8
	local paper = Widgets.frame(board, "Paper", SMITH.Paper, 0)
	paper.ZIndex = 2
	Paper.aged(paper)
	local clip = Widgets.frame(board, "Clip", SMITH.Clip, 0)
	clip.AnchorPoint = Vector2.new(0.5, 0)
	clip.Position = UDim2.new(0.5, 0, 0, -7)
	clip.ZIndex = 4
	Widgets.edge(clip, 5, SMITH.ClipDark, 1.5)
	local steel = Instance.new("UIGradient")
	steel.Rotation = 90
	steel.Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 152, 156))
	steel.Parent = clip
	local spring = Widgets.frame(clip, "Spring", SMITH.ClipDark, 0)
	spring.AnchorPoint = Vector2.new(0.5, 0.5)
	spring.Position = UDim2.fromScale(0.5, 0.5)
	spring.Size = UDim2.new(1, -20, 0, 4)
	Widgets.round(spring)

	return setmetatable({
		map = map,
		number = number,
		holder = holder,
		board = board,
		under = under,
		paper = paper,
		clip = clip,
		-- What is written on the paper, and which of it are the prints.
		written = nil :: Frame?,
		prints = {} :: { [string]: { frame: Frame, scale: UIScale } },
		wide = 0,
		tall = 0,
		form = "tall",
		-- What it was last written for.
		key = "",
		picture = "",
	}, SheetBoard)
end

function SheetBoard.show(self, shown: boolean)
	self.holder.Visible = shown
end

function SheetBoard.layout(self, x: number, y: number, wide: number, tall: number, form: string)
	-- Rounded, so that a panel that is still growing into its size has everything written once.
	wide, tall = math.floor(wide + 0.5), math.floor(tall + 0.5)
	self.wide, self.tall, self.form = wide, tall, form
	self.holder.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	self.holder.Size = UDim2.fromOffset(wide, tall)
	self.paper.Position = UDim2.fromOffset(EDGE, HEAD)
	self.paper.Size = UDim2.new(1, -EDGE * 2, 1, -HEAD - EDGE)
	self.under.Position = self.paper.Position
	self.under.Size = self.paper.Size
	self.clip.Size = UDim2.fromOffset(math.clamp(math.floor(wide * 0.36), 96, 170), 26)
end

-- The paper's own color at `y` of it: it is darker toward its foot, and what is laid over ink has to match it.
local function paperAt(self, y: number): Color3
	local share = math.clamp(y / math.max(self.tall - HEAD - EDGE, 1), 0, 1)
	return multiply(SMITH.Paper, WHITE:Lerp(SMITH.PaperFoot, share))
end

-- ── the head ────────────────────────────────────────────────────────────────

local function photo(self, parent: Frame, x: number, y: number, wide: number, tall: number)
	local lines = MapDossier.map(self.map)
	local print = Widgets.frame(parent, "Photo", Color3.fromRGB(240, 235, 222), 0)
	print.AnchorPoint = Vector2.new(0.5, 0.5)
	print.Position = UDim2.fromOffset(x + wide / 2, y + tall / 2)
	print.Size = UDim2.fromOffset(wide, tall)
	print.Rotation = PHOTO_TILT[(self.number - 1) % #PHOTO_TILT + 1]
	Widgets.stroke(print, SMITH.Shadow, 1).Transparency = 0.6
	local ground = Widgets.frame(print, "Ground", Color3.fromRGB(38, 34, 28), 0)
	ground.Position = UDim2.fromOffset(5, 5)
	ground.Size = UDim2.new(1, -10, 1, -10)
	local none = Paper.centred(ground, "None", FONT.Stencil, 14, SMITH.PencilOld)
	none.Size = UDim2.fromScale(1, 1)
	none.Text = "NO PHOTOGRAPH ON FILE"
	none.TextWrapped = true
	local image = if lines then lines.image else nil
	if image then
		ImageCheck.verify(
			image,
			string.format("the %s mission sheet", if lines then lines.name else self.map)
		)
		local picture = Instance.new("ImageLabel")
		picture.Name = "Picture"
		picture.BackgroundTransparency = 1
		picture.BorderSizePixel = 0
		picture.Size = UDim2.fromScale(1, 1)
		picture.ScaleType = Enum.ScaleType.Crop
		picture.ImageColor3 = Color3.fromRGB(236, 226, 208)
		picture.Image = image
		picture.ZIndex = 2
		picture.Parent = ground
		PicturePatches.attach(picture, ground.BackgroundColor3)
	end
	-- Two bits of tape hold it.
	for side = 0, 1 do
		local tape = Widgets.frame(print, "Tape", SMITH.Tape, 0.12)
		tape.AnchorPoint = Vector2.new(0.5, 0.5)
		tape.Position = UDim2.new(side, if side == 0 then 6 else -6, 0, 3)
		tape.Size = UDim2.fromOffset(46, 15)
		tape.Rotation = if side == 0 then -38 else 36
		tape.ZIndex = 3
	end
end

--[[ The sheet's name, and how many are there, on two lines or on one. Answers where it ends. ]]
local function title(
	self,
	parent: Frame,
	x: number,
	y: number,
	wide: number,
	count: number,
	size: number,
	apart: boolean
)
	local lines = MapDossier.map(self.map)
	local total = #SheetConfig.Stamps
	local name = Widgets.label(parent, "Name", FONT.Stencil, size, SMITH.Ink)
	name.Text = if lines then lines.name else string.upper(self.map)
	local tally = Widgets.label(
		parent,
		"Count",
		FONT.Stencil,
		size - 4,
		if count > 0 then SMITH.Better else SMITH.Pencil
	)
	tally.Text = string.format("%d OF %d", count, total)
	local tallyWide = ShopTag.width(tally.Text, size - 4, FONT.Stencil) + 4
	name.Position = UDim2.fromOffset(x, y + 2)
	name.Size = UDim2.fromOffset(if apart then wide - tallyWide - 8 else wide, size + 4)
	name.TextSize = SheetStamp.sizeFor(name.Text, FONT.Stencil, name.Size.X.Offset, size, 14)
	local foot = y + size + 6
	local small = Widgets.label(parent, "Number", FONT.Body, 13, SMITH.InkSoft)
	small.Text = string.format("MISSION SHEET %d OF %d", self.number, #SheetConfig.Maps)
	if apart then
		tally.TextXAlignment = Enum.TextXAlignment.Right
		tally.Position = UDim2.fromOffset(x + wide - tallyWide, y + 4)
		tally.Size = UDim2.fromOffset(tallyWide, size + 2)
	else
		tally.Position = UDim2.fromOffset(x, foot)
		tally.Size = UDim2.fromOffset(wide, size)
		foot += size - 1
	end
	small.Position = UDim2.fromOffset(x, foot)
	small.Size = UDim2.fromOffset(wide, 16)
	return foot + 17
end

local function stampWords(on: boolean): string
	return if on
		then string.format("%s %d · %d WATTS", SIGN, SheetConfig.Scrip, SeasonConfig.Watts.Stamp)
		else string.format("%s %d", SIGN, SheetConfig.Scrip)
end

--[[ What it pays, on a bit of tape: the watts only while there is a season they light something in. ]]
local function pays(parent: Frame, x: number, y: number, wide: number, turn: number)
	local on = SeasonConfig.isOn(Workspace:GetServerTimeNow())
	local rows = {
		{ "EACH STAMP", 12, FONT.Body, SMITH.InkSoft },
		{ stampWords(on), 15, FONT.Stencil, SMITH.Ink },
		{ "ALL OF THEM", 12, FONT.Body, SMITH.InkSoft },
		{ string.format("%s %d ON TOP", SIGN, SheetConfig.Full), 15, FONT.Stencil, SMITH.Ink },
	}
	local tall = 78
	local note = Widgets.frame(parent, "Pays", SMITH.Tape, 0)
	note.AnchorPoint = Vector2.new(0.5, 0.5)
	note.Position = UDim2.fromOffset(x + wide / 2, y)
	note.Size = UDim2.fromOffset(wide, tall)
	note.Rotation = turn
	Paper.aged(note, SMITH.TapeFoot)
	Widgets.stroke(note, SMITH.Shadow, 1).Transparency = 0.78
	local at = 5
	for index, row in rows do
		local label = Paper.centred(note, "Line" .. index, row[3], row[2], row[4])
		label.Text = row[1]
		label.Position = UDim2.fromOffset(3, at + (if row[3] == FONT.Stencil then 1 else 0))
		label.Size = UDim2.new(1, -6, 0, row[2] + 3)
		label.TextSize = SheetStamp.sizeFor(row[1], row[3], wide - 8, row[2], 10)
		at += row[2] + 3 + (if index == 2 then 3 else 0)
	end
end

local function closed(self, parent: Frame, x: number, y: number, wide: number)
	local ink = SheetStamp.Inks.Campaign
	local tall = math.floor(math.clamp(wide * 0.2, 34, 62))
	local mark = Widgets.frame(parent, "Closed", paperAt(self, y), 0.16)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromOffset(x, y)
	mark.Size = UDim2.fromOffset(wide, tall)
	mark.Rotation = -7
	mark.ZIndex = 5
	Widgets.stroke(mark, ink, 4).Transparency = 0.06
	local line = Widgets.frame(mark, "Line", ink, 1)
	line.Position = UDim2.fromOffset(5, 5)
	line.Size = UDim2.new(1, -10, 1, -10)
	Widgets.stroke(line, ink, 1.5).Transparency = 0.15
	local word = Paper.centred(mark, "Word", FONT.Stencil, 30, ink)
	word.Text = "MISSION FILE CLOSED"
	word.Size = UDim2.new(1, -16, 1, 0)
	word.Position = UDim2.fromOffset(8, 2)
	word.TextSize = SheetStamp.sizeFor(word.Text, FONT.Stencil, wide - 26, math.floor(tall * 0.56), 12)
	return mark
end

-- ── the places ──────────────────────────────────────────────────────────────

local function heading(parent: Frame, mode: string, x: number, y: number, wide: number)
	local ink = SheetStamp.Inks[mode]
	local word = Widgets.label(parent, "Mode", FONT.Heading, HEADING_SIZE, ink)
	word.Text = string.upper(mode)
	word.Position = UDim2.fromOffset(x, y)
	local long = ShopTag.width(word.Text, HEADING_SIZE, FONT.Heading) + 3
	word.Size = UDim2.fromOffset(long, HEADING - 3)
	if wide > long + 12 then
		local rule = Widgets.frame(parent, "Rule", ink, 0.45)
		rule.Position = UDim2.fromOffset(x + long + 5, y + HEADING / 2 - 1)
		rule.Size = UDim2.fromOffset(wide - long - 5, 1)
	end
end

--[[ How large what has to be done is written, how much of it each row takes, and how large that leaves the stamps: the
     words as large as they may be while the stamps are still worth looking at. ]]
local function measure(
	rows: { { any } },
	wide: number,
	tall: number,
	most: number
): (number, { number }, number)
	local size, needs, ring = 12, {}, RING_LEAST
	local want = math.min(math.floor((wide + 8) * 0.82), RING_MOST)
	for try = most, 12, -1 do
		local sum = 0
		for index, row in rows do
			local need = 0
			for _, stamp in row do
				if stamp ~= "pays" then
					need = math.max(need, tallOf(stamp.how, try, FONT.Body, wide))
				end
			end
			needs[index] = need
			sum += need
		end
		size = try
		ring = math.floor((tall - sum) / #rows) - UNDER - 6
		-- Words of 14 are worth a somewhat smaller stamp.
		if ring >= want * (if try > 14 then 0.8 else 0.62) then
			break
		end
	end
	return size, needs, math.clamp(ring, RING_LEAST, want)
end

type Options = { dare: string?, hidden: { [string]: boolean }? }

--[[ Writes the sheet: `sheet` is what is stamped on it, `options.dare` the stamp Wally asks for tonight, `options.hidden` the
     new ones, which are drawn in pencil until `stamp` brings them down. ]]
function SheetBoard.draw(self, sheet: { [string]: boolean }, options: Options)
	local hidden = options.hidden or {}
	local count = 0
	local parts = { self.wide, self.tall, self.form, tostring(options.dare) }
	for _, stamp in SheetConfig.Stamps do
		local there = sheet[stamp.id] == true
		count += if there and not hidden[stamp.id] then 1 else 0
		table.insert(parts, if not there then "-" elseif hidden[stamp.id] then "n" else "x")
	end
	table.insert(parts, tostring(SeasonConfig.isOn(Workspace:GetServerTimeNow())))
	local key = table.concat(parts, " ")
	if self.key == key or self.wide < 120 or self.tall < 120 then
		return
	end
	self.key = key
	if self.written then
		self.written:Destroy()
	end
	table.clear(self.prints)
	local written = Widgets.frame(self.paper, "Written", SMITH.Paper, 1)
	written.Size = UDim2.fromScale(1, 1)
	self.written = written

	local wide, tall = self.wide - EDGE * 2, self.tall - HEAD - EDGE
	local flat = self.form == "flat"
	local x, y, across, foot
	local closedAt: { number }
	if flat then
		local side = math.floor(math.clamp(wide * 0.27, 150, 250))
		local high = math.floor(math.min(side * 0.62, tall * 0.42))
		photo(self, written, PAD, 18, side, high)
		local under = title(self, written, PAD, 18 + high + 8, side, count, 22, false)
		if tall - under >= 84 then
			pays(written, PAD + 8, tall - 8 - 39, side - 16, -1.5)
		end
		-- The fold down the middle.
		local fold = Widgets.frame(written, "Fold", SMITH.Rule, 0.2)
		fold.Position = UDim2.fromOffset(PAD + side + 11, 14)
		fold.Size = UDim2.new(0, 1, 1, -24)
		x, y, across, foot = PAD + side + 22, 13, wide - side - 22 - PAD * 2, tall - 4
		closedAt = { PAD + side / 2 + 4, 18 + high * 0.6, side * 1.06 }
	else
		local high = math.floor(math.clamp(tall * 0.2, 70, (wide - PAD * 2) * 0.48))
		photo(self, written, PAD + 2, 20, wide - PAD * 2 - 4, high)
		y = title(self, written, PAD, 20 + high + 9, wide - PAD * 2, count, 24, true) + 4
		x, across, foot = PAD - 4, wide - PAD * 2 + 8, tall - 6
		closedAt = { wide / 2, 20 + high * 0.55, (wide - PAD * 2) * 0.92 }
	end

	local rows = rowsOf(self.form)
	-- (Words over the first row and over Classic's; a flat sheet has them over both of its rows.)
	local headings = 2
	local cellWide = math.floor(across / #rows[1])
	local room = foot - y - headings * HEADING
	local size, needs, ring = measure(rows, cellWide - 8, room, if self.wide > 380 then 16 else 15)
	local spare = room - #rows * (ring + UNDER + 6)
	for _, need in needs do
		spare -= need
	end
	-- What is over is air between the rows.
	local air = math.clamp(math.floor(spare / #rows), 0, 40)

	local mode = nil
	for rowIndex, row in rows do
		local cellTall = ring + UNDER + 6 + needs[rowIndex] + air
		-- The words over each group of places, where a new one begins, and in a flat sheet's second row over both.
		local first = row[1]
		if first.mode ~= mode or flat then
			local from = 1
			for index = 2, #row + 1 do
				local entry = row[index]
				local last = row[from]
				if entry == nil or (entry ~= "pays" and entry.mode ~= last.mode) then
					heading(
						written,
						last.mode,
						x + (from - 1) * cellWide + 4,
						y,
						(index - from) * cellWide - (if entry == nil then 8 else 14)
					)
					from = index
				end
				mode = last.mode
			end
			y += HEADING
		end
		for index, stamp in row do
			local left = x + (index - 1) * cellWide
			local middle = y + 3 + ring / 2
			if stamp == "pays" then
				pays(written, left + 5, y + math.floor(cellTall / 2) - 4, cellWide - 6, 2.5)
				continue
			end
			local inked = sheet[stamp.id] == true and not hidden[stamp.id]
			local place = (rowIndex - 1) * #rows[1] + index + self.number * 2
			local frame =
				SheetStamp.draw(written, stamp, ring, inked, paperAt(self, middle), place, cellWide - 4)
			frame.Position = UDim2.fromOffset(left + cellWide / 2, middle)
			local scale = Instance.new("UIScale")
			scale.Parent = frame
			self.prints[stamp.id] = { frame = frame, scale = scale }
			local how =
				Paper.centred(written, "How", FONT.Body, size, if inked then SMITH.Pencil else SMITH.Ink)
			how.Text = stamp.how
			how.TextWrapped = true
			how.TextYAlignment = Enum.TextYAlignment.Top
			how.Position = UDim2.fromOffset(left + 3, y + 3 + ring + UNDER)
			how.Size = UDim2.fromOffset(cellWide - 6, needs[rowIndex] + 4)
			if options.dare == stamp.id and not inked then
				local bit = Paper.tape(written, "Tonight", 14, 8)
				bit:set("TONIGHT", nil, "open", 21, nil, 60, cellWide)
				bit.holder.Position = UDim2.fromOffset(left + cellWide / 2 + ring * 0.3, y + 10)
			end
		end
		y += cellTall
	end

	if count >= #SheetConfig.Stamps then
		closed(self, written, closedAt[1], closedAt[2], closedAt[3])
	end
end

--[[ A stamp comes down where the pencil ring was. `sheet` and `options` as for `draw`, with this one no longer hidden. ]]
function SheetBoard.stamp(self, id: string, sheet: { [string]: boolean }, options: Options)
	self:draw(sheet, options)
	local print = self.prints[id]
	UiSound.play(AudioConfig.UI.Stamp)
	if print and not UiMotion.isReduced() then
		print.frame.ZIndex = 6
		print.scale.Scale = STAMP_FROM
		TweenService:Create(print.scale, STAMP_INFO, { Scale = 1 }):Play()
	end
end

function SheetBoard.destroy(self)
	self.holder:Destroy()
end

return SheetBoard
