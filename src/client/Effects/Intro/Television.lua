--!nonstrict
--[[
	Television: the TV in the living room of the intro, and all that is on it.

		local tv = Television.build(glass, options, breathe)
		tv:hang()                    -- puts the picture on the glass anew, over the next two frames
		tv:step(t, dt, saying)       -- from the film's one loop; `saying` is Voice:where()
		tv.brightness, tv.color      -- what it throws on the room, for Intro/Room
		tv:destroy()

	`glass` is Room's part, `options` { phone, reduced, wayOut, place, zombie }.

	── THE TUBE ────────────────────────────────────────────────────────────────
	A SurfaceGui of 1280 by 720 on the glass, unlit, and in it from the back:

	  Picture   whichever of the pictures IntroConfig.Programme says, a hair larger than the
	            glass, as a home TV shows it. Each has a file of its own (Television...).
	  News      what the news lays over its pictures, one set for all of them.
	  Snow      a dead channel, and what breaks into a live one for a moment.
	  Shutters  two black halves, for the line it opens from and falls back into.
	  Glass     the lines, the bright middle and the dark corners of a tube, the channel's
	            number, and what the room looks like in it when it is off.

	── WHERE IT HANGS ──────────────────────────────────────────────────────────
	In PlayerGui, with the glass as its Adornee, and not on the glass: Roblox draws nothing of a
	ViewportFrame whose SurfaceGui is anywhere in the Workspace, and leaves everything flat round
	it standing. That is a news without a newsreader.
	The glass has to be in the Workspace when it is named as the Adornee. So `step` names it, and
	again whenever something above the glass was put somewhere else, with one frame in between in
	which the picture is off: others found that naming it while it is on did not always draw it.
	What hangs in PlayerGui could take a finger that is meant for what is under it. This has
	nothing in it that can be pressed, is not Active, and the glass cannot be asked for (CanQuery).
	It does not go with the house any more either: `destroy` takes it, and where that fails the
	film looks for it by its name (Television.Name).

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	Everything is built once, under the black before the film. A picture that is not on is not
	Visible, and a ViewportFrame that is not Visible is not drawn, so there is never more than
	one of them. Nothing here has a loop, and nothing remembers the frame before: `step` takes
	the film's time and shows that moment, whether the screen came in at the start or late.

	── SNOW ────────────────────────────────────────────────────────────────────
	There is no picture of noise to be had without uploading one. What there is, is type: a few
	sheets of small punctuation, thousands of marks each, light and dark, thrown to
	another place sixteen times a second over gray bands that do the same. No mark is ever
	read, and moving a sheet costs one property. On the whole it is always equally bright, so
	it does not flash.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)
local UITheme = require(Shared.Config.UITheme)

local Lines = require(script.Parent.Lines)
local TelevisionAdvert = require(script.Parent.TelevisionAdvert)
local TelevisionCloset = require(script.Parent.TelevisionCloset)
local TelevisionLive = require(script.Parent.TelevisionLive)
local TelevisionNews = require(script.Parent.TelevisionNews)
local TelevisionParts = require(script.Parent.TelevisionParts)
local TelevisionStudio = require(script.Parent.TelevisionStudio)

local box, words, layer = TelevisionParts.box, TelevisionParts.words, TelevisionParts.layer
local ease, dice = TelevisionParts.ease, TelevisionParts.dice

local rgb = Color3.fromRGB
local BLACK = rgb(0, 0, 0)
local WHITE = rgb(255, 255, 255)
local MIDDLE = Vector2.new(0.5, 0.5)

local WORDS = IntroConfig.Words
local EVENTS = IntroConfig.Events
local PROGRAMME = IntroConfig.Programme

local SNOW_RATE = 16 -- new snow, times a second
local NUMBER_FOR = 1.3 -- how long a new channel's number stays
local DOT_FOR = 1.1 -- the dot on the glass after it is off
local JUMP = 0.12 -- how long a cut to another channel is broken up

--[[ Short breaks in the picture that are not in the programme: from, for how long, how strong. In the second news, and with
     Dana wherever the link to her goes and takes her voice with it. And where the closet's picture jumps. ]]
local BREAKS = { { 31.9, 0.1, 0.35 }, { 33.55, 0.12, 0.45 }, { 35.4, 0.2, 0.7 } }
for _, gap in IntroConfig.LinkBreaks do
	table.insert(BREAKS, { gap.at, gap.long, gap.tear })
end
local LOST = { IntroConfig.Lunge - 0.04, 0.16, 1 }

local FAR = 1000 -- studs from which it can still be seen: the film never goes further off than sixty

local Television = {}
Television.__index = Television

-- What its picture is called, among the screens of this player.
Television.Name = "FL_Television"

-- ── snow ────────────────────────────────────────────────────────────────────

-- (None that could be read: one shot has this glass as wide as the screen, and there a % is a %.)
local MARKS = { ".", ":", ";", "'", ",", "-", ".", "=", '"', ":", "-", ",", " ", "=", "'", '"' }

local MARKS_PHONE = { ".", ":", ";", "'", ",", "-", ".", "=", "+", "/", " ", ",", '"', ":", "~", "-" }

local function sheet(parent: Instance, seed: number, color: Color3, phone: boolean): TextLabel
	local rows, across = if phone then 52 else 58, if phone then 205 else 230
	-- (Larger marks on a phone, and none that could be read.)
	local kinds = if phone then MARKS_PHONE else MARKS
	local lines = table.create(rows)
	local random = Random.new(seed)
	for i = 1, rows do
		local marks = table.create(across)
		for k = 1, across do
			marks[k] = kinds[random:NextInteger(1, #kinds)]
		end
		lines[i] = table.concat(marks)
	end
	local made = words(
		parent,
		"Marks",
		0,
		0,
		1900,
		1000,
		table.concat(lines, "\n"),
		if phone then 26 else 23,
		color,
		Enum.Font.RobotoCondensed
	)
	made.TextXAlignment = Enum.TextXAlignment.Center
	made.LineHeight = 0.72
	return made
end

local function buildSnow(parent: Instance, options: any)
	local root = layer(parent, "Snow")
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = rgb(96, 98, 102)
	root.ClipsDescendants = true
	local bands = {}
	for i = 1, if options.phone then 10 else 18 do
		local tall = 24 + 90 * dice(i)
		local band = box(root, "Band", 0, 0, 1280, tall, if i % 2 == 0 then WHITE else BLACK, 0.8)
		TelevisionParts.fade(band, 90, { { 0, 1 }, { 0.5, 0.1 }, { 1, 1 } })
		bands[i] = band
	end
	local light = sheet(root, 11, rgb(244, 246, 250), options.phone)
	local dark = sheet(root, 23, rgb(14, 14, 18), options.phone)
	local sheets = { light, dark }
	if not options.phone then
		table.insert(sheets, sheet(root, 37, rgb(188, 192, 200), false))
	end
	-- A brighter bar that rolls up through it, once in two seconds.
	local roll = box(root, "Roll", 0, 0, 1280, 150, WHITE, 0)
	TelevisionParts.fade(roll, 90, { { 0, 1 }, { 0.5, 0.86 }, { 1, 1 } })
	local shown, clear = -1, 0
	return {
		root = root,
		-- `thin` 0 is snow and nothing else, and toward 1 it can be seen through.
		step = function(t: number, thin: number)
			root.BackgroundTransparency = thin
			roll.Position = UDim2.fromOffset(0, 720 - 435 * (t % 2))
			if thin ~= clear then
				clear = thin
				for _, one in sheets do
					one.TextTransparency = 0.7 * thin
				end
			end
			local frame = math.floor(t * (if options.reduced then 5 else SNOW_RATE))
			if frame == shown then
				return
			end
			shown = frame
			for i, one in sheets do
				one.Position = UDim2.fromOffset(
					-110 - math.floor(400 * dice(frame * 3.7 + i * 17)),
					-math.floor(270 * dice(frame * 5.3 + i * 29))
				)
			end
			for i, band in bands do
				band.Position = UDim2.fromOffset(0, math.floor(800 * dice(frame * 1.9 + i * 7) - 60))
			end
		end,
	}
end

-- ── the card ────────────────────────────────────────────────────────────────

local BARS = {
	rgb(190, 190, 186),
	rgb(190, 186, 34),
	rgb(34, 184, 188),
	rgb(32, 176, 40),
	rgb(186, 38, 180),
	rgb(182, 30, 32),
	rgb(34, 36, 178),
}

local function buildCard(parent: Instance)
	local root = layer(parent, "Card")
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = rgb(12, 12, 14)
	local wide = 1300 / #BARS
	for i, color in BARS do
		local bar = box(root, "Bar", math.floor((i - 1) * wide) - 4, -10, math.ceil(wide) + 1, 520, color)
		-- Each runs into the next a little, as they did down a long cable.
		TelevisionParts.fade(bar, 0, nil, { { 0, rgb(206, 206, 206) }, { 0.06, WHITE }, { 1, WHITE } })
		box(
			root,
			"Under",
			math.floor((i - 1) * wide) - 4,
			510,
			math.ceil(wide) + 1,
			54,
			BARS[#BARS + 1 - i]:Lerp(BLACK, if i % 2 == 1 then 0.15 else 0.92)
		)
	end
	local gray = box(root, "Steps", -4, 564, 1300, 170, WHITE)
	TelevisionParts.fade(gray, 0, nil, {
		{ 0, rgb(18, 18, 22) },
		{ 0.249, rgb(18, 18, 22) },
		{ 0.25, rgb(232, 232, 228) },
		{ 0.499, rgb(232, 232, 228) },
		{ 0.5, rgb(48, 26, 96) },
		{ 0.749, rgb(48, 26, 96) },
		{ 0.75, rgb(20, 20, 24) },
		{ 1, rgb(28, 28, 32) },
	})
	local plate = box(root, "Plate", 640, 330, 660, 208, rgb(14, 15, 20))
	plate.AnchorPoint = MIDDLE
	TelevisionParts.round(plate, 0, 12)
	TelevisionParts.edge(plate, rgb(236, 234, 224), 6)
	words(
		plate,
		"Words",
		0,
		26,
		660,
		104,
		WORDS.Card,
		88,
		rgb(244, 242, 232),
		UITheme.Face.Headline,
		Enum.TextXAlignment.Center
	)
	words(
		plate,
		"Show",
		0,
		130,
		660,
		48,
		WORDS.Show,
		36,
		rgb(176, 178, 176),
		UITheme.Face.Label,
		Enum.TextXAlignment.Center
	)
	-- A bar of shade that crawls down it.
	local hum = box(root, "Hum", 0, 0, 1300, 240, BLACK, 0)
	TelevisionParts.fade(hum, 90, { { 0, 1 }, { 0.5, 0.72 }, { 1, 1 } })
	return {
		root = root,
		brightness = 0.4,
		color = rgb(196, 206, 214),
		step = function(t: number)
			hum.Position = UDim2.fromOffset(0, -240 + 160 * ((t - 35.6) % 6))
		end,
	}
end

-- ── the glass ───────────────────────────────────────────────────────────────

local function buildGlass(parent: Instance, options: any)
	local root = layer(parent, "Glass")
	-- The lines a picture is made of, and it is just bright enough in the middle to look lit.
	local lines = layer(root, "Lines")
	for i = 0, if options.phone then 39 else 71 do
		box(
			lines,
			"Line",
			0,
			i * (if options.phone then 18 else 10),
			1280,
			if options.phone then 4 else 3,
			BLACK,
			if options.phone then 0.935 else 0.915
		)
	end
	local bloom = box(root, "Bloom", 0, 0, 1280, 720, rgb(210, 224, 255))
	TelevisionParts.fade(bloom, 90, { { 0, 1 }, { 0.3, 0.955 }, { 0.62, 0.965 }, { 1, 1 } })
	for i = 0, 3 do
		local across = i < 2
		local edge = box(root, "Edge", 0, 0, if across then 1280 else 110, if across then 80 else 720, BLACK)
		if i == 1 then
			edge.Position = UDim2.fromOffset(0, 640)
		elseif i == 3 then
			edge.Position = UDim2.fromOffset(1170, 0)
		end
		TelevisionParts.fade(
			edge,
			if i == 0 then 90 elseif i == 1 then 270 elseif i == 2 then 0 else 180,
			{ { 0, 0.45 }, { 0.4, 0.85 }, { 1, 1 } }
		)
	end
	-- The corners of a tube are round: a thick line round a rounded frame leaves them black.
	local corners = box(root, "Corners", 0, 0, 1280, 720, BLACK, 1)
	TelevisionParts.round(corners, 0, 34)
	TelevisionParts.edge(corners, BLACK, 18)
	return { root = root, lines = lines, bloom = bloom }
end

-- What the room looks like in it: the bulb over the table and the window with the street in it.
local function buildOff(parent: Instance)
	local root = layer(parent, "Off")
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = WHITE
	TelevisionParts.fade(
		root,
		60,
		nil,
		{ { 0, rgb(20, 23, 28) }, { 0.45, rgb(10, 11, 14) }, { 1, rgb(5, 5, 7) } }
	)
	local street = layer(root, "Window")
	for i = 0, 3 do
		local pane =
			box(street, "Pane", 96 + (i % 2) * 88, 214 + (i // 2) * 92, 80, 84, rgb(120, 146, 190), 0.86)
		TelevisionParts.fade(pane, 70, { { 0, 0 }, { 1, 0.6 } })
	end
	street.Rotation = -1.5
	local lamp = TelevisionParts.glow(street, "Lamp", 214, 268, 34, rgb(255, 206, 130), 0.5)
	lamp.set(0.5)
	local bulb = TelevisionParts.glow(root, "Bulb", 664, 150, 100, rgb(255, 208, 140), 0.66)
	local core = box(root, "Core", 664, 150, 15, 21, rgb(255, 236, 200), 0.1)
	core.AnchorPoint = MIDDLE
	TelevisionParts.round(core, 0.5)
	-- The back of the couch and who is on it, no more than a darker shape along the foot.
	local couch = box(root, "Couch", 640, 640, 620, 220, BLACK, 0.45)
	couch.AnchorPoint = MIDDLE
	TelevisionParts.round(couch, 0, 40)
	return {
		root = root,
		step = function(t: number)
			local dies = EVENTS.BulbDies
			local on = 1 - ease(t, dies[1], dies[2])
			bulb.set(0.55 * on)
			core.BackgroundTransparency = 1 - 0.9 * on
			core.BackgroundColor3 = rgb(255, 120, 60):Lerp(rgb(255, 236, 200), on)
			local dark = EVENTS.HousesDark
			street.Visible = t < dark[#dark]
			couch.Visible = on > 0
		end,
	}
end

-- ── putting it together ─────────────────────────────────────────────────────

function Television.build(glass: BasePart, options: any, breathe: () -> ())
	local gui = Instance.new("SurfaceGui")
	gui.Name = Television.Name
	gui.Active = false
	gui.AlwaysOnTop = false -- whoever stands in front of the TV hides it
	gui.MaxDistance = FAR
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(TelevisionParts.Width, TelevisionParts.Height)
	gui.LightInfluence = 0
	gui.Brightness = 1.15
	gui.ClipsDescendants = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local tube = layer(gui, "Tube")
	tube.BackgroundTransparency = 0
	tube.ClipsDescendants = true
	-- A hair larger than the glass on every side.
	local picture = box(tube, "Picture", 0, 0, 0, 0, BLACK, 1)
	picture.Size = UDim2.fromScale(1.012, 1.012)
	local lines = Lines.of(options.place, options.wayOut)
	breathe()

	local pictures = {}
	pictures.Advert = TelevisionAdvert.build(picture, options, breathe)
	pictures.Studio = TelevisionStudio.build(picture, options, lines, breathe)
	pictures.Live = (if options.wayOut then TelevisionCloset else TelevisionLive).build(
		picture,
		options,
		lines,
		breathe
	)
	pictures.Card = buildCard(picture)
	breathe()
	local news = TelevisionNews.build(picture, options)
	local snow = buildSnow(tube, options)
	breathe()

	-- What is lost when the picture tears: bands of it, black, that jump about.
	local tears = {}
	for i = 1, 4 do
		tears[i] =
			box(tube, "Tear", 0, 0, 1280, 10 + 14 * i, if i % 2 == 0 then rgb(200, 210, 230) else BLACK, 0.4)
	end

	local top = box(tube, "Top", 0, 0, 1280, 0, BLACK)
	local bottom = box(tube, "Bottom", 0, 720, 1280, 0, BLACK)
	bottom.AnchorPoint = Vector2.new(0, 1)
	local flash = box(tube, "Flash", 0, 0, 1280, 720, rgb(214, 228, 255), 1)
	local off = buildOff(tube)
	local over = buildGlass(tube, options)
	local lineGlow = box(tube, "LineGlow", 640, 360, 0, 60, rgb(190, 214, 255))
	lineGlow.AnchorPoint = MIDDLE
	TelevisionParts.fade(lineGlow, 90, { { 0, 1 }, { 0.5, 0.5 }, { 1, 1 } })
	local line = box(tube, "Line", 640, 360, 0, 5, WHITE)
	line.AnchorPoint = MIDDLE
	TelevisionParts.round(line, 0.5)
	local dotGlow = TelevisionParts.glow(tube, "DotGlow", 640, 360, 78, rgb(190, 214, 255), 0.6)

	local number = words(
		tube,
		"Number",
		820,
		104,
		280,
		64,
		"",
		56,
		rgb(96, 255, 116),
		Enum.Font.Arcade,
		Enum.TextXAlignment.Right
	)
	TelevisionParts.edge(number, rgb(6, 30, 8), 3)
	local none = box(tube, "NoSignal", 640, 330, 400, 100, rgb(12, 14, 26))
	none.AnchorPoint = MIDDLE
	words(
		none,
		"Words",
		0,
		0,
		400,
		100,
		WORDS.NoSignal,
		60,
		WHITE,
		UITheme.Face.Headline,
		Enum.TextXAlignment.Center
	)

	-- When each channel was last changed to, and when the last picture went.
	local rows = {}
	local channel, changed = nil, 0
	for i, row in PROGRAMME do
		if row.channel and row.channel ~= channel then
			channel, changed = row.channel, row.at
		end
		local after = PROGRAMME[i + 1]
		rows[i] = {
			at = row.at,
			to = if after then after.at else math.huge,
			show = row.show,
			channel = row.channel,
			changed = changed,
			-- Only the last of the dead ones says so: the others are gone too fast to be read.
			none = row.show == "Dead" and after ~= nil and after.channel == row.channel,
			new = row.channel ~= nil and row.at == changed,
		}
	end

	local player = Players.LocalPlayer
	local screens = player and player:FindFirstChildOfClass("PlayerGui")
	-- (Without one, which is only outside of Roblox, on the glass: there everything on it is drawn.)
	gui.Parent = screens or glass
	local self = setmetatable({
		brightness = 0,
		color = WHITE,
		_gui = gui,
		_glass = glass,
		_hang = 0,
		_options = options,
		_rows = rows,
		_picture = picture,
		_pictures = pictures,
		_news = news,
		_snow = snow,
		_tears = tears,
		_top = top,
		_bottom = bottom,
		_flash = flash,
		_off = off,
		_over = over,
		_line = line,
		_lineGlow = lineGlow,
		_dotGlow = dotGlow,
		_number = number,
		_none = none,
	}, Television)
	if screens then
		-- Until the glass is there it hangs nowhere, and nothing of it is drawn.
		gui.Enabled = false
		self:hang()
		self._moved = glass.AncestryChanged:Connect(function()
			self:hang()
		end)
	end
	return self
end

--[[ Puts the picture on the glass anew. It is off for the first of the next two steps and there from the second on,
     or as soon as the glass is in the Workspace. ]]
function Television:hang()
	if self._gui.Parent ~= self._glass then
		self._hang = 2
	end
end

local function rehang(self)
	local gui, glass = self._gui, self._glass
	if self._hang == 2 then
		gui.Enabled = false
		gui.Adornee = nil
		self._hang = 1
	elseif glass:IsDescendantOf(Workspace) then
		gui.Adornee = glass
		gui.Enabled = true
		self._hang = 0
	end
end

-- Which row of the programme is on.
local function rowAt(rows: { any }, t: number): number
	local on = 1
	for i, row in rows do
		if t >= row.at then
			on = i
		end
	end
	return on
end

--[[ The film's time, and nothing else, says what is on. Only a mouth goes by the voice, where there is one. ]]
function Television:step(t: number, _dt: number, saying: any)
	if self._hang > 0 then
		rehang(self)
	end
	local rows, options = self._rows, self._options
	local index = rowAt(rows, t)
	local row = rows[index]
	local since = t - row.at
	local show = row.show
	local reduced = options.reduced

	-- What is behind a line that closes is the last picture there was.
	local behind = show
	if show == "Close" then
		behind = rows[index - 1].show
	end
	local fallen = behind == "Fallen"
	local on = if fallen then "Live" else behind
	for name, each in self._pictures do
		each.root.Visible = name == on
	end
	local shown = self._pictures[on]
	local isNews = on == "Studio" or on == "Live"
	self._news.root.Visible = isNews

	local brightness, color = 0, WHITE
	if shown then
		shown.step(t, fallen, saying)
		brightness, color = shown.brightness, shown.color
	end
	if isNews then
		self._news.step(t, on == "Live")
	end

	-- ── snow, and what breaks up ──
	local broken = 0
	if row.new and since < JUMP then
		broken = 1 - 0.5 * since / JUMP
	end
	if options.wayOut and t >= LOST[1] and t < LOST[1] + LOST[2] then
		broken = 1
	end
	for _, each in BREAKS do
		if t >= each[1] and t < each[1] + each[2] then
			broken = math.max(broken, each[3])
		end
	end
	if reduced then
		-- One soft change in place of a jump.
		broken = math.min(broken, 0.25)
	end
	local dead = show == "Dead" or show == "Open"
	local snowing = dead or broken > 0
	self._snow.root.Visible = snowing
	if snowing then
		self._snow.step(t, if dead then 0 else 1 - 0.55 * broken)
	end
	if dead then
		brightness, color = 0.5 + 0.06 * dice(math.floor(t * 8)), rgb(206, 214, 226)
	end
	local tick = math.floor(t * 14)
	for i, tear in self._tears do
		tear.Visible = broken > 0 and not reduced and i <= math.ceil(4 * broken)
		if tear.Visible then
			tear.Position = UDim2.fromOffset(0, math.floor(700 * dice(tick * 2.3 + i * 11)))
		end
	end
	local slip = if broken > 0 and not reduced then (dice(tick * 3.1) - 0.5) * 44 * broken else 0
	self._picture.Position = UDim2.fromOffset(-7.5 + slip, -4.3 + slip * 0.12)

	-- ── the line it opens from, and falls back into ──
	local gap = 1 -- how much of the height is picture
	local width, dot = 0, 0
	local flash = 0
	if show == "Open" then
		local long = row.to - row.at
		width = ease(since, 0, long * 0.42)
		gap = ease(since, long * 0.42, long) ^ 1.6
		flash = 0.9 * (1 - ease(since, long * 0.5, long))
		brightness = 0.7 * gap + 0.12 * width
	elseif show == "Close" then
		local long = row.to - row.at
		gap = 1 - ease(since, 0, long * 0.4)
		width = 1 - ease(since, long * 0.35, long * 0.95)
		flash = 0.55 * ease(since, 0, long * 0.35)
		dot = ease(since, long * 0.4, long)
		brightness = 0.6 * gap + 0.12 * (1 - gap) * (0.4 + 0.6 * width)
	elseif show == "Off" then
		gap = 0
		if index > 1 and since < DOT_FOR then
			dot = (1 - since / DOT_FOR) ^ 1.5
			brightness = 0.05 * dot
		end
	end
	local shut = math.ceil(360 * (1 - gap))
	self._top.Size = UDim2.fromOffset(1280, shut)
	self._bottom.Size = UDim2.fromOffset(1280, shut)
	self._flash.Visible = flash > 0
	if flash > 0 then
		self._flash.BackgroundTransparency = 1 - flash
		self._flash.Position = UDim2.fromOffset(0, shut)
		self._flash.Size = UDim2.fromOffset(1280, 720 - 2 * shut)
	end
	local lined = gap < 0.5 and width > 0
	self._line.Visible = lined or dot > 0
	self._lineGlow.Visible = lined
	if self._line.Visible then
		local long = math.max(1270 * width, 11 * math.min(dot * 2, 1))
		self._line.Size = UDim2.fromOffset(long, if lined and dot <= 0 then 5 else 5 + 6 * dot)
		self._line.BackgroundTransparency = if lined then 0 else 1 - math.min(dot * 1.4, 1)
		self._lineGlow.Size = UDim2.fromOffset(long, 60)
	end
	self._dotGlow.set(0.9 * dot)

	-- ── the glass ──
	local isOff = show == "Off"
	self._off.root.Visible = isOff
	if isOff then
		self._off.step(t)
	end
	self._over.lines.Visible = not isOff
	self._over.bloom.Visible = not isOff and gap >= 1
	local label = (show == "Dead" or row.channel ~= nil) and t - row.changed < NUMBER_FOR or show == "Dead"
	self._number.Visible = label and gap >= 1
	if label and self._number.Text ~= row.channel then
		self._number.Text = row.channel
	end
	self._none.Visible = row.none and since > 0.1

	self.brightness = math.clamp(brightness, 0, 1)
	self.color = color
end

function Television:destroy()
	if self._moved then
		self._moved:Disconnect()
	end
	self._gui:Destroy()
end

return Television
