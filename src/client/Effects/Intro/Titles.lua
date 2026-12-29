--!nonstrict
--[[
	Titles — everything of THE LAST QUIET NIGHT that is drawn on the glass and not filmed: the
	black, the letterbox, the time typed in the corner, who says what, what to press, SKIP, and
	the game's own title at the end.

	── THE LAYERS ──────────────────────────────────────────────────────────────
	One ScreenGui over everything the game has. From the back: the black, the letterbox and the
	words on the picture, the title, and SKIP over all of it, because the title can be skipped
	too. The black goes past the safe area to the edges of the glass, and the
	letterbox with it; nothing that is read or pressed does (UI/SafeArea).

	The black is there whole from the first frame. It is what the room is built under.

	── WORDS ───────────────────────────────────────────────────────────────────
	Every line that is spoken stands at the foot of the picture with who says it in front,
	large enough for a phone at arm's length, on a dark plate, so it reads over a white TV as
	well as over a dark street. Two rows at the most. A line that is broken off goes in one
	frame, like the voice.

	── WHAT TO PRESS ───────────────────────────────────────────────────────────
	SKIP and TURN ON THE TV show the key, the button or the finger of whatever is in the
	player's hands at that moment, and change with it. SKIP is held on a key or a button, which
	fills the line under it, and only touched with a finger. A key let go too soon says HOLD.
	For somebody in their first round it can be a large one (IntroConfig.FirstRound): in the
	loud button's amber, at the top on the right, where there are no words of the film's to give
	way to and none of it is under a thumb that only rests there.

	── THE TITLE ───────────────────────────────────────────────────────────────
	The main menu's own two words, and they come on as they do there: FADING drops onto its
	line, LIGHT strikes like a tube that will not quite catch and goes on being one
	(UI/TitleFlicker). Under them where this is, and what the round is about.

	`step` draws the whole of it from the film's time, so it can start anywhere.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)
local UITheme = require(Shared.Config.UITheme)

local UI = script.Parent.Parent.Parent.UI
local KeyCap = require(UI.KeyCap)
local SafeArea = require(UI.SafeArea)
local ScaleLayer = require(UI.ScaleLayer)
local TitleFlicker = require(UI.TitleFlicker)
local TouchLayout = require(UI.TouchLayout)
local UiMotion = require(UI.UiMotion)
local Widgets = require(UI.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local FACE = UITheme.Face
local FEEL = UITheme.Feel
local WORDS = IntroConfig.Words

local function shot(name: string): any
	for _, each in IntroConfig.Shots do
		if each.name == name then
			return each
		end
	end
	return nil
end
local FIRST, BLACK, TITLE = shot("Street"), shot("Black"), shot("Title")

-- ── the times ───────────────────────────────────────────────────────────────

local OPENS = 0.9 -- how long the first picture comes up out of the black
local TYPED = 0.9 -- the time in the corner
local TYPE_RATE = 14
local NIGHT_AFTER = 0.75 -- and under it what night it is

local SLAM_FROM = 1.34
local SLAM = 0.16
local FADING_AT = TITLE.from + 0.2
local LIGHT_AT = TITLE.from + 0.6
local PLACE_AT = TITLE.from + 1.35
local MODE_AT = TITLE.from + 1.6
local RISE = 0.3

local strikes = {}
do
	local at = LIGHT_AT
	for index, seconds in FEEL.StrikeSafe do
		if index % 2 == 1 then
			table.insert(strikes, at)
		end
		at += seconds
	end
	table.insert(strikes, at)
end

local Titles = {}
Titles.__index = Titles

-- When the title is to be heard (Intro/Sounds): FADING landing, and each time LIGHT comes on.
Titles.Beats = table.freeze({ Fading = FADING_AT + SLAM * 0.8, Strikes = table.freeze(strikes) })

-- ── the sizes, in reference px ──────────────────────────────────────────────

-- The picture between the bars is about this many times as wide as it is high...
local PICTURE = 2.2
-- ...and a bar is never less, or more, than this of the screen.
local BAR_LEAST, BAR_MOST = 0.075, 0.15
local MARGIN = 24
local SAY = 26
local SAY_ROOM = 700
local PLATE_X, PLATE_Y = 16, 9
local CAP = 42
-- A finger's button is no smaller than Roblox's own, whatever a phone scales it to.
local TOUCH_TALL, TOUCH_WIDE = 60, 132
-- The large SKIP: its cap, its word, how tall it is, how wide for a finger, and what is left free round what is on it.
local BIG = table.freeze({ cap = 52, say = 42, tall = 84, touch = 220, pad = 18 })

-- What stands on the cap for "whatever you like" and for SKIP, by what is in the player's hands.
local PRESS_SIGN = {
	Desktop = { words = "CLICK", round = false },
	Gamepad = { words = "A", round = true },
	Touch = { words = "TAP", round = false },
}
local SKIP_SIGN = {
	Desktop = { words = "SPACE", round = false },
	Gamepad = { words = "B", round = true },
}

local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

local function set(object: any, property: string, value: any)
	if object[property] ~= value then
		object[property] = value
	end
end

local function black(parent: Instance, name: string, layer: number): Frame
	local frame = Widgets.frame(parent, name, Color3.new(0, 0, 0), 0)
	frame.ZIndex = layer
	return frame
end

-- A full-size clear layer, so that what is on it can be shown and hidden as one.
local function layer(parent: Instance, name: string, order: number): Frame
	local frame = Widgets.frame(parent, name, nil, 1)
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = order
	return frame
end

-- ── building ────────────────────────────────────────────────────────────────

--[[ The screen, black. The rest of it is put on by `build`, a moment later: this is called in
     the frame the menu goes, and has to be nothing but black. ]]
function Titles.new(playerGui: Instance, order: number)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_Intro"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local night = black(gui, "Black", 5)
	night.Size = UDim2.fromScale(1, 1)
	gui.Parent = playerGui
	SafeArea.cover(night)
	local self = setmetatable({
		black = night,
		built = false,
		scheme = "",
		said = nil,
		flicker = TitleFlicker.new(),
		opened = 0,
		hold = 0,
		nudge = 0,
		skipped = false,
	}, Titles)
	-- By itself and not in the table: scripts/screen_edges.py follows what is on it from here.
	self.gui = gui
	return self
end

function Titles:_words()
	-- The picture's own words. Under the black.
	local film = layer(self.scaled, "Film", 2)
	self.film = film
	self.top = black(film, "Top", 1)
	self.bottom = black(film, "Bottom", 1)
	self.top.Size = UDim2.new(1, 0, 0, 40)
	self.bottom.Size = UDim2.new(1, 0, 0, 40)
	self.bottom.AnchorPoint = Vector2.new(0, 1)
	self.bottom.Position = UDim2.fromScale(0, 1)

	self.time = Widgets.label(film, "Time", FONT.Stencil, 40, COLOR.TextPrimary)
	self.time.Text = WORDS.Time
	self.night = Widgets.label(film, "Night", FONT.Stencil, 22, COLOR.Accent)
	self.night.Text = WORDS.Night
	for _, label in { self.time, self.night } do
		label.AnchorPoint = Vector2.new(0, 1)
		label.ZIndex = 3
		label.Size = UDim2.fromOffset(460, label.TextSize + 6)
		Widgets.outlined(label)
	end

	local plate = Widgets.frame(film, "Say", COLOR.Background, 0.28)
	plate.AnchorPoint = Vector2.new(0.5, 1)
	plate.ZIndex = 3
	plate.Visible = false
	Widgets.round(plate, UITheme.Shape.Tile)
	self.plate = plate
	local say = Widgets.label(plate, "Words", FONT.Body, SAY, COLOR.TextPrimary)
	say.RichText = true
	say.TextWrapped = true
	say.TextXAlignment = Enum.TextXAlignment.Center
	say.Position = UDim2.fromOffset(PLATE_X, PLATE_Y)
	say.Size = UDim2.new(1, -PLATE_X * 2, 1, -PLATE_Y * 2)
	self.say = say

	-- TURN ON THE TV.
	local press = Widgets.frame(film, "Press", COLOR.Background, 0.2)
	press.AnchorPoint = Vector2.new(0.5, 0.5)
	press.ZIndex = 4
	press.Visible = false
	Widgets.edge(press, UITheme.Shape.Tile, COLOR.AccentBright)
	self.press = press
	self.pressCap = KeyCap.new(press, CAP)
	self.pressSay = Widgets.label(press, "Words", FONT.Heading, 30, COLOR.TextPrimary)
	self.pressSay.Text = WORDS.Press
	local pulse = Instance.new("UIScale")
	pulse.Parent = press
	self.pulse = pulse
end

function Titles:_title(place: string, mode: string)
	local title = layer(self.scaled, "Title", 6)
	title.Visible = false
	self.title = title
	self.fading = Widgets.label(title, "Fading", FONT.Stencil, UITheme.TextSize.Title, COLOR.TextPrimary)
	self.fading.Text = "FADING"
	self.light = Widgets.label(title, "Light", FONT.Stencil, UITheme.TextSize.Title, COLOR.Accent)
	self.light.Text = "LIGHT"
	self.slam = Instance.new("UIScale")
	self.slam.Parent = self.fading
	-- The glow a lit tube throws round its letters, as in the menu.
	local halo = Instance.new("UIStroke")
	halo.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	halo.Color = COLOR.Accent
	halo.Thickness = UITheme.Cinema.HalationThickness
	halo.LineJoinMode = Enum.LineJoinMode.Round
	halo.Transparency = 1
	halo.Parent = self.light
	self.halo = halo
	self.rule = Widgets.frame(title, "Rule", COLOR.Accent, 0)
	self.rule.Size = UDim2.fromOffset(0, 2)
	self.rule.AnchorPoint = Vector2.new(0.5, 0.5)
	self.place = Widgets.label(title, "Place", FONT.Heading, 34, COLOR.TextPrimary)
	self.place.FontFace = FACE.Headline
	self.place.Text = string.upper(place)
	self.mode = Widgets.label(title, "Mode", FONT.Body, 22, COLOR.TextSecondary)
	self.mode.FontFace = FACE.Credit
	self.mode.Text = mode
	for _, label in { self.fading, self.light, self.place, self.mode } do
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.TextXAlignment = Enum.TextXAlignment.Center
	end
end

function Titles:_skip(onSkip: () -> ())
	local skip = Widgets.button(self.scaled, "Skip")
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.ZIndex = 8
	-- Pressed by key and button on their own: a pad's highlight has no business on a film.
	skip.Selectable = false
	skip.Active = true
	-- It is gone with the press, and the film with it.
	Widgets.still(skip)
	Widgets.silent(skip)
	Widgets.round(skip, UITheme.Shape.Tile)
	self.skip = skip
	self.skipEdge = if self.big
		then Widgets.stroke(skip, COLOR.AccentBright, 2)
		else Widgets.stroke(skip, COLOR.BorderBright, 1)
	self.skipCap = KeyCap.new(skip, if self.big then BIG.cap else 34)
	self.skipSay =
		Widgets.label(skip, "Words", FONT.Heading, if self.big then BIG.say else 24, COLOR.TextPrimary)
	self.skipSay.Text = WORDS.Skip
	self.skipBar = Widgets.frame(skip, "Held", COLOR.AccentBright, 0)
	self.skipBar.AnchorPoint = Vector2.new(0, 1)
	self.skipBar.Visible = false
	Widgets.round(self.skipBar)
	--[[ InputBegan and not Activated: a finger that lands on it has skipped, and one that
	     slides off as it lifts has too. ]]
	self.pressed = skip.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			onSkip()
		end
	end)
end

--[[ The rest of it, still under the black. `place` and `mode` are what stands under the title, `big` is the large SKIP. ]]
function Titles:build(place: string, mode: string, onSkip: () -> (), big: boolean?)
	self.big = big == true
	self.scaled = ScaleLayer.new(self.gui, "Scaled")
	self.scaled.ZIndex = 6
	self:_words()
	self:_title(place, mode)
	self:_skip(onSkip)
	SafeArea.cover(self.top, { left = true, right = true, top = true })
	SafeArea.cover(self.bottom, { left = true, right = true, bottom = true })
	self.moved = SafeArea.changed:connect(function()
		self:_place()
	end)
	self.built = true
	self:_place()
	self:_dress("Desktop")
	self.film.Visible = false
	self.skip.Visible = false
end

-- ── placing ─────────────────────────────────────────────────────────────────

--[[ Everything by the size of the screen: on a tall one the words sit in and over the wide
     bars, on a phone the bars are thin and the words stand on the picture. ]]
function Titles:_place()
	if not self.built then
		return
	end
	local wide, high = SafeArea.usable(self.gui)
	if wide < 10 or high < 10 then
		return
	end
	local inset = SafeArea.read()
	local short = TouchLayout.isShort(high)
	local bar = math.floor(math.clamp((high - wide / PICTURE) / 2, high * BAR_LEAST, high * BAR_MOST))
	local side = math.max(MARGIN, inset.titleSafeX)
	local foot = math.max(bar + 12, inset.titleSafeY)
	self.wide, self.high, self.bar, self.side, self.foot = wide, high, bar, side, foot
	-- The covered bars keep their own sizes past the glass, so they are given theirs by a frame inside.
	self.top.BackgroundTransparency, self.bottom.BackgroundTransparency = 1, 1
	for _, each in { { self.top, "In", 0 }, { self.bottom, "In", 1 } } do
		local inside = each[1]:FindFirstChild("In") or black(each[1], "In", 1)
		inside.AnchorPoint = Vector2.new(0, each[3])
		inside.Position = UDim2.fromScale(0, each[3])
		-- 40 is what the bar itself was made at; the rest hangs out of it into the picture.
		inside.Size = UDim2.new(1, 0, 1, bar - 40)
	end

	self.time.Position = UDim2.new(0, side, 1, -foot - 30)
	self.night.Position = UDim2.new(0, side, 1, -foot)
	self.press.Position = UDim2.new(0.5, 0, 1, -foot - (if short then 40 else 60))

	local middle = high / 2
	local size = if short then 72 else UITheme.TextSize.Title + 12
	local line = size + 4
	self.fading.TextSize, self.light.TextSize = size, size
	local top = middle - line - (if short then 34 else 44)
	self.fading.Size, self.light.Size = UDim2.fromOffset(700, line), UDim2.fromOffset(700, line)
	self.fading.Position = UDim2.new(0.5, 0, 0, top + line / 2)
	self.light.Position = UDim2.new(0.5, 0, 0, top + line * 1.5)
	local under = top + line * 2 + 16
	self.rule.Position = UDim2.new(0.5, 0, 0, under)
	self.place.Size = UDim2.fromOffset(wide - side * 2, 40)
	self.place.Position = UDim2.new(0.5, 0, 0, under + 34)
	self.mode.Size = UDim2.fromOffset(wide - side * 2, 28)
	self.mode.Position = UDim2.new(0.5, 0, 0, under + 68)
	self.said = nil
	if self.scheme ~= "" then
		self:_dress(self.scheme)
	end
end

-- The two caps, for what is in the player's hands.
function Titles:_dress(scheme: string)
	self.scheme = scheme
	local sign = PRESS_SIGN[scheme] or PRESS_SIGN.Desktop
	local cap = self.pressCap:show(sign)
	local words = TouchLayout.textWidth(WORDS.Press, 30, FONT.Heading)
	self.pressCap.frame.Position = UDim2.new(0, 14, 0.5, 0)
	self.pressSay.Position = UDim2.fromOffset(14 + cap + 12, 0)
	self.pressSay.Size = UDim2.new(0, words + 8, 1, 0)
	self.press.Size = UDim2.fromOffset(14 + cap + 12 + words + 20, CAP + 22)

	local touch = scheme == "Touch"
	if self.big then
		self:_dressBig(touch, scheme)
		return
	end
	local said = TouchLayout.textWidth(WORDS.Skip, 24, FONT.Heading)
	self.skip.BackgroundColor3 = COLOR.Background
	self.skip.BackgroundTransparency = if touch then 0.35 else 0.55
	self.skipEdge.Enabled = touch
	self.skipCap.frame.Visible = not touch
	if touch then
		self.skipSay.Position = UDim2.fromScale(0, 0)
		self.skipSay.Size = UDim2.fromScale(1, 1)
		self.skipSay.TextXAlignment = Enum.TextXAlignment.Center
		self.skipWide, self.skipTall = TOUCH_WIDE, TOUCH_TALL
	else
		local wide = self.skipCap:show(SKIP_SIGN[scheme] or SKIP_SIGN.Desktop)
		self.skipCap.frame.Position = UDim2.new(0, 10, 0.5, 0)
		self.skipSay.Position = UDim2.fromOffset(10 + wide + 10, 0)
		self.skipSay.Size = UDim2.new(0, math.max(said, 56) + 6, 1, 0)
		self.skipSay.TextXAlignment = Enum.TextXAlignment.Left
		self.skipWide, self.skipTall = 10 + wide + 10 + math.max(said, 56) + 14, 50
	end
	self.skip.Size = UDim2.fromOffset(self.skipWide, self.skipTall)
	local down = if self.high and self.foot then math.max(10, (self.bar - self.skipTall) / 2) else 10
	self.skip.Position = UDim2.new(1, -(self.side or MARGIN), 1, -down)
	self.skipBar.Position = UDim2.new(0, 10, 1, -4)
end

--[[ The large SKIP. A finger touches it and a mouse clicks it; on a key or a button it says from the start that it is
     held. The film's words have the whole width under it. ]]
function Titles:_dressBig(touch: boolean, scheme: string)
	self.skip.BackgroundColor3 = COLOR.AccentDim
	self.skip.BackgroundTransparency = 0
	self.skipEdge.Enabled = true
	self.skipCap.frame.Visible = not touch
	local words = if touch then WORDS.Skip else WORDS.SkipHeld
	self.skipSay.Text = words
	local ink = TouchLayout.textWidth(words, BIG.say, FONT.Heading) + 6
	if touch then
		self.skipSay.Position = UDim2.fromScale(0, 0)
		self.skipSay.Size = UDim2.fromScale(1, 1)
		self.skipSay.TextXAlignment = Enum.TextXAlignment.Center
		self.skipWide = math.max(BIG.touch, ink + BIG.pad * 2)
	else
		local wide = self.skipCap:show(SKIP_SIGN[scheme] or SKIP_SIGN.Desktop)
		self.skipCap.frame.Position = UDim2.new(0, BIG.pad, 0.5, 0)
		self.skipSay.Position = UDim2.fromOffset(BIG.pad + wide + 14, 0)
		self.skipSay.Size = UDim2.new(0, ink, 1, 0)
		self.skipSay.TextXAlignment = Enum.TextXAlignment.Left
		self.skipWide = BIG.pad + wide + 14 + ink + BIG.pad
	end
	self.skipTall = BIG.tall
	self.skip.Size = UDim2.fromOffset(self.skipWide, self.skipTall)
	self.skip.AnchorPoint = Vector2.new(1, 0)
	self.skip.Position =
		UDim2.new(1, -(self.side or MARGIN), 0, if self.foot then math.min(self.foot, 40) else MARGIN)
	self.skipBar.Position = UDim2.new(0, 10, 1, -6)
end

-- ── what is said ────────────────────────────────────────────────────────────

function Titles:_line(line: any)
	if self.said == line then
		return
	end
	self.said = line
	self.plate.Visible = line ~= nil
	if not line then
		return
	end
	local who = line.who .. "  "
	-- Somebody who hears no voice has to see that the speaker is cut off, and that no word is missing.
	local said = line.text .. (if line.cut then "—" else "")
	--[[ Beside SKIP and never under it, on both sides, because it stands in the middle. ]]
	local beside = if self.big then 0 else self.skipWide + 14
	local room = math.min(SAY_ROOM, self.wide - (self.side + beside) * 2 - PLATE_X * 2)
	local plain = who .. said
	local across = TouchLayout.textWidth(plain, SAY, FONT.Body) + 10
	local rows = if across > room then math.max(TouchLayout.textRows(plain, SAY, FONT.Body, room), 2) else 1
	if rows > 1 then
		-- Two rows of about one length, and no last word by itself. (Words that are a few px too long for one row with
		-- its margin are still set in one here, and are narrowed until they are two like the others.)
		while room > 240 and TouchLayout.textRows(plain, SAY, FONT.Body, room - 12) <= rows do
			room -= 12
		end
		-- And a little over: a line is not set on every machine exactly as wide as it was measured.
		room += 22
		across = room
	end
	self.say.Text = string.format(
		'<font color="%s">%s</font>%s',
		hex(if line.who == "TV" then COLOR.TextSecondary else COLOR.AccentBright),
		who,
		said
	)
	self.plate.Size = UDim2.fromOffset(across + PLATE_X * 2, rows * (SAY + 5) + PLATE_Y * 2)
	self.plate.Position = UDim2.new(0.5, 0, 1, -math.max(self.foot - 4, 16))
end

-- Whether a click or a finger came down on SKIP, which is then not a press on the remote.
function Titles:isOnSkip(input: any): boolean
	if not self.built or not self.skip.Visible then
		return false
	end
	local kind = input.UserInputType
	if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then
		return false
	end
	-- Both in real px. Whether each of them counts from the top of the glass or from under the top bar is Roblox's
	-- affair, so that much is let go by above and below.
	local bar = GuiService:GetGuiInset().Y
	local at = self.skip.AbsolutePosition
	local size = self.skip.AbsoluteSize
	local x, y = input.Position.X, input.Position.Y
	return x >= at.X and x <= at.X + size.X and y >= at.Y - bar and y <= at.Y + size.Y + bar
end

-- ── every frame ─────────────────────────────────────────────────────────────

local function rising(t: number, at: number, seconds: number): number
	return math.clamp((t - at) / seconds, 0, 1)
end

function Titles:_drawTitle(t: number)
	local on = t >= TITLE.from
	set(self.title, "Visible", on)
	if not on then
		return
	end
	local reduced = UiMotion.isReduced()
	local landed = rising(t, FADING_AT, if reduced then FEEL.ReducedFade else SLAM)
	set(self.fading, "TextTransparency", 1 - math.min(landed * 2, 1))
	set(
		self.slam,
		"Scale",
		if reduced then 1 else SLAM_FROM + (1 - SLAM_FROM) * UiMotion.ease.outCubic(landed)
	)

	local lit, done = UiMotion.strikeAt(t - LIGHT_AT, FEEL.StrikeSafe)
	if t < LIGHT_AT then
		lit, done = 0, false
	end
	local dim = 1 - lit * 0.98
	if done and not reduced then
		dim = self.flicker:alphaAt(t)
	end
	set(self.light, "TextTransparency", dim)
	set(self.halo, "Transparency", 1 - (1 - dim) * (1 - UITheme.Cinema.HalationTransparency))
	set(self.rule, "BackgroundTransparency", dim)
	local drawn = if reduced then 1 else UiMotion.ease.outCubic(rising(t, LIGHT_AT, 0.5))
	set(self.rule, "Size", UDim2.fromOffset(math.floor(300 * drawn), 2))
	set(self.place, "TextTransparency", 1 - rising(t, PLACE_AT, RISE))
	set(self.mode, "TextTransparency", 1 - rising(t, MODE_AT, RISE))
end

-- SKIP. The bar fills while it is held; let go early, it says to hold it.
function Titles:_drawSkip(dt: number, howFar: number)
	set(self.skip, "Visible", true)
	local held = math.clamp(howFar, 0, 1)
	if held < self.hold and held == 0 and self.hold < 1 then
		self.nudge = 1.4
	end
	self.hold = held
	self.nudge = math.max(self.nudge - dt, 0)
	set(
		self.skipSay,
		"Text",
		if self.big
			then self.skipSay.Text
			elseif (held > 0 or self.nudge > 0) and self.scheme ~= "Touch" then "HOLD"
			else WORDS.Skip
	)
	set(self.skipBar, "Visible", held > 0)
	if held > 0 then
		self.skipBar.Size =
			UDim2.fromOffset(math.floor((self.skipWide - 20) * held), if self.big then 4 else 3)
	end
end

--[[ Nothing to see yet: only the black, and SKIP on it once that has gone on for a moment. ]]
function Titles:waiting(dt: number, scheme: string, howFar: number)
	self.opened += dt
	if self.opened < 0.7 then
		return
	end
	if scheme ~= self.scheme then
		self:_dress(scheme)
	end
	self:_drawSkip(dt, howFar)
end

--[[ The film is at `t`. `now` is { line, scheme, waiting, waited, held }: the line being
     spoken, what is in the player's hands, whether the remote is waited for and since when, and
     how far SKIP has been held, 0 to 1. ]]
function Titles:step(t: number, dt: number, now: any)
	if not self.built then
		return
	end
	if now.scheme ~= self.scheme then
		self:_dress(now.scheme)
		self.said = nil
	end
	local dark = t >= BLACK.from
	set(self.film, "Visible", not dark)
	local open = if dark then 0 else rising(t, 0, OPENS)
	set(self.black, "BackgroundTransparency", open * open * (3 - 2 * open))

	local corner = t < FIRST.to + 0.6
	set(self.time, "Visible", corner)
	set(self.night, "Visible", corner)
	if corner then
		UiMotion.typeOn(self.time, t - TYPED, TYPE_RATE, #WORDS.Time)
		UiMotion.typeOn(self.night, t - TYPED - NIGHT_AFTER, TYPE_RATE * 1.4, #WORDS.Night)
		local reduced = UiMotion.isReduced()
		local gone = rising(t, FIRST.to, 0.6)
		set(self.time, "TextTransparency", if reduced and t < TYPED then 1 else gone)
		set(self.night, "TextTransparency", if reduced and t < TYPED + NIGHT_AFTER then 1 else gone)
	end

	self:_line(if dark then nil else now.line)

	set(self.press, "Visible", now.waiting == true)
	if now.waiting and not UiMotion.isReduced() then
		self.pulse.Scale = 1 + 0.025 * math.sin(now.waited * 5)
	end

	self:_drawSkip(dt, now.held or 0)
	self:_drawTitle(t)
end

--[[ The film is over. Nothing is left but the black, whole, for whoever lifts it off. `keep`
     leaves the title standing on it, to go with it. ]]
function Titles:close(keep: boolean)
	self.black.BackgroundTransparency = 0
	if self.pressed then
		self.pressed:Disconnect()
		self.pressed = nil
	end
	if self.built then
		self.film.Visible = false
		self.skip.Visible = false
		if not keep then
			self.title.Visible = false
		end
	end
end

-- What is still on the black, for the fade: each with the property that clears it.
function Titles:fades(): { { any } }
	local list = { { self.black, "BackgroundTransparency" } }
	if self.built and self.title.Visible then
		for _, label in { self.fading, self.light, self.place, self.mode } do
			table.insert(list, { label, "TextTransparency" })
		end
		table.insert(list, { self.halo, "Transparency" })
		table.insert(list, { self.rule, "BackgroundTransparency" })
	end
	return list
end

function Titles:destroy()
	if self.moved then
		self.moved:disconnect()
		self.moved = nil
	end
	if self.pressed then
		self.pressed:Disconnect()
		self.pressed = nil
	end
	self.gui:Destroy()
end

return Titles
