--!nonstrict
--[[
	SplashLight: the studio's picture, found in the dark by a torch, and then the power comes back.

	The game is called for light that fails, so its first picture is not faded up. Black, and a
	little dust. A torch comes on, stutters and catches, and is swept across: what it falls on
	is there, and the rest is not. It swings back and stops on the picture. A breaker goes home,
	the light stutters up behind it, and on the chime all of it is lit, swells a little and throws
	a warm glow, which breathes with dust in it for as long as the loading takes. When the screen
	leaves the lamp simply goes out, and the menu's own comes on behind it.

	UI/SplashController owns the screen, the sounds and how long it lasts. This only draws, a
	frame at a time, off a clock of its own.

	── WITHOUT KNOWING THE PICTURE ─────────────────────────────────────────────
	It may be square or wide, and on a clear ground or on a black one. So:
	  * it is fitted into a box that suits both, and nothing is measured from its shape until the
	    engine says what that is (ContentImageSize), which only makes the sweep shorter;
	  * every light lies OVER it and none behind it. A glow behind a picture with a black ground
	    would show the ground, as a black square with a glow round it. Laid over both alike it
	    makes the same haze of either, as light in dusty air does.
	If it does not come at all the studio's name stands in its place, in the type of the game's own
	title, and everything happens to that.

	── A ROUND LIGHT OUT OF TWO STRAIGHT ONES ──────────────────────────────────
	A UIGradient only runs one way, and a round soft light would be a picture to upload. But a
	bell curve across, times a bell curve down, is a round one, and exactly so: that is a frame with
	the first in a CanvasGroup with the second. It is soft to nothing at its edge, whatever size it
	is drawn at. The light falling on the picture is made the same way, and the picture itself
	stands still in it while the two curves are moved over it.

	── HOW MUCH OF IT FLICKERS ─────────────────────────────────────────────────
	Nothing here changes how bright the screen is more than three times within a second, and it is
	never near white: the brightest is a warm haze in the middle third. Both stutters are three
	changes each and more than a second apart, and what follows the last one only sinks, slowly.
	Nor does any one place of the picture, which may be white all over: the torch comes over it,
	leaves it and comes back, and that is three. So the light that has come back is wide enough to
	hold all of a square one, and when the lamp stutters it is the air round the picture that goes
	dark again and not the picture, which only ever comes up from there.
	Some people are made ill by more than that. Moving any of the times below means counting again.

	Under Reduce Motion there is no torch, no stutter, no swell and no dust: the picture comes up at
	its own size and stays, with a still glow. Somebody who asked for it in this game and not in Roblox
	has it a moment late, when the server has said what they chose: from wherever it is by then, all of
	it goes over into that in one slow change (CALM).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Device = require(Shared.Util.Device)
local UITheme = require(Shared.Config.UITheme)

local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)

local FONT = UITheme.Font

local alpha, lerp = UiMotion.alpha, UiMotion.lerp
local inOutQuad, outCubic = UiMotion.ease.inOutQuad, UiMotion.ease.outCubic

local WORDS = "BASIC INTERACTIVE"

-- ── where, as shares of the screen's height ─────────────────────────────────

-- The middle of the picture, over the middle of the screen: the bar and the tips are at the foot.
local MIDDLE = 0.42
--[[ The box the picture is fitted into: so high, and as wide as WIDE of the screen lets it be. A
     square one is as high as the box, a wide one as wide. ]]
local HIGH = 0.44
local WIDE = 0.62
-- The torch's round light, and the warmth round the picture once it is lit, from the middle out.
local TORCH = 0.36
local GLOW = 0.6
--[[ Who holds the torch stands off the screen, up on the left: in heights from its top left corner.
     Its beam is two soft strips, one over the other, narrow by the hand and wide where it lands:
     how wide each is, in the torch's radius, and where along the beam it is at its strongest. ]]
local HAND = Vector2.new(-0.16, -0.3)
local BEAMS = { { wide = 0.62, at = 0.42 }, { wide = 1.25, at = 0.74 } }

-- ── the light's colors ──────────────────────────────────────────────────────

local TORCH_COLOR = Color3.fromRGB(255, 204, 138)
local CORE_COLOR = Color3.fromRGB(255, 206, 146)
local GLOW_COLOR = Color3.fromRGB(232, 142, 56)
-- The picture by torchlight, by a lamp with too little in it, and as it is.
local FOUND_TINT = Color3.fromRGB(255, 224, 182)
local WEAK_TINT = Color3.fromRGB(255, 170, 92)
local FULL_TINT = Color3.new(1, 1, 1)
--[[ The picture before there is any light on it. A label nobody could see at all is not drawn, and
     what is not drawn has no size yet: it would come in under the torch, a moment after the light. ]]
local UNSEEN = 0.99
local DUST_COLOR = Color3.fromRGB(255, 224, 184)

-- How much of each light there is at its brightest, 0 to 1.
local TORCH_HAZE = 0.3
local BEAM_HAZE = 0.13
local CORE_HAZE = 0.2
local GLOW_HAZE = 0.3

-- ── when, in seconds ────────────────────────────────────────────────────────

--[[ The torch: on, nearly out again, and on for good. Pairs of a time and how bright it is, with
     straight lines between them. ]]
local TORCH_ON = 0.35
local TORCH_LEVEL = { { 0, 0 }, { 0.05, 0.85 }, { 0.15, 0.8 }, { 0.19, 0.2 }, { 0.31, 0.24 }, { 0.38, 1 } }
--[[ And where it points: a time, how far across (1 is the end of the picture) and how far down
     (1 is the torch's own radius). ]]
local TORCH_PATH = {
	{ 0, -1.35, 0.34 },
	{ 0.4, -1.28, 0.3 },
	{ 1.0, 1.02, -0.2 },
	{ 1.24, 1.08, -0.16 },
	{ 1.6, -0.06, 0.05 },
	{ 1.74, 0, 0 },
}
-- How far the light of it falls on the picture, in the torch's radius.
local FALLS = 1.45
--[[ The breaker, this long after the torch comes on, and the lamp behind it: a third of it, almost
     nothing, all of it. ]]
local BREAKER_AFTER = 1.74
local LAMP_LEVEL = { { 0, 0 }, { 0.05, 0.36 }, { 0.16, 0.32 }, { 0.21, 0.09 }, { 0.42, 0.15 }, { 0.5, 1 } }
local LIT_AFTER = 0.46 -- after the breaker: the chime's own frame, as the lamp is on its way up
-- The torch is put away once it is not needed.
local TORCH_AWAY = 0.7

-- The swell on the chime: how much larger, how long it takes, and how long to settle.
local SWELL, SWELL_IN, SWELL_OUT = 0.045, 0.32, 1.5
-- The glow holds at its brightest, sinks to what it rests at, and breathes there.
local BRIGHT_HOLD, BRIGHT_SINK = 0.6, 2.2
local REST = 0.52
local BREATH, BREATH_TIME = 0.09, 5.2

-- Somebody who comes back from another server: no torch, only the breaker, this soon.
local SHORT_BREAKER = 0.2

-- Under Reduce Motion.
local STILL_AT, STILL_FADE, STILL_FADE_SHORT = 0.35, 1.25, 0.6
-- And where it is only known once the torch is on: everything goes over into that in this long.
local CALM = 1.0

-- The lamp going out: most of it at once, and the last of it as a wire goes cold.
local OUT_LEVEL = { { 0, 1 }, { 0.05, 0.4 }, { 0.1, 0.32 }, { 0.28, 0 } }

-- ── dust ────────────────────────────────────────────────────────────────────

local SPECKS = { Mobile = 18, Tablet = 26, Desktop = 40 }
local SPECK_DARK = 0.1 -- how much of one is seen with no light on it
local SPECK_LIT = 0.9

-- ── pieces ──────────────────────────────────────────────────────────────────

--[[ A bell curve as a gradient: clear, solid in the middle, clear, `half` of the width from the
     middle to where nothing is left. Two keys stand at each end where it does not fill all. ]]
local STEPS = 8 -- each side of the middle: 17 keys of the 20 a sequence may have
local SHARP = 2.9
local function bell(half: number): NumberSequence
	local floor = math.exp(-SHARP)
	local keys = {}
	if half < 0.499 then
		table.insert(keys, NumberSequenceKeypoint.new(0, 1))
	end
	for step = -STEPS, STEPS do
		local x = step / STEPS
		local solid = (math.exp(-SHARP * x * x) - floor) / (1 - floor)
		local at = if half < 0.499 then 0.5 + x * half else (step + STEPS) / (2 * STEPS)
		table.insert(keys, NumberSequenceKeypoint.new(at, 1 - solid))
	end
	if half < 0.499 then
		table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	end
	return NumberSequence.new(keys)
end

local function gradient(parent: Instance, rotation: number, half: number): UIGradient
	local made = Instance.new("UIGradient")
	made.Rotation = rotation
	made.Transparency = bell(half)
	made.Parent = parent
	return made
end

local function group(parent: Instance, name: string): CanvasGroup
	local made = Instance.new("CanvasGroup")
	made.Name = name
	made.BackgroundTransparency = 1
	made.BorderSizePixel = 0
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromScale(0.5, 0.5)
	made.Size = UDim2.fromScale(1, 1)
	made.Parent = parent
	return made
end

-- A round soft light of `color`, with nothing of it to be seen yet.
local function haze(parent: Instance, name: string, color: Color3): CanvasGroup
	local round = group(parent, name)
	round.GroupTransparency = 1
	round.Visible = false
	gradient(round, 90, 0.5)
	local fill = Instance.new("Frame")
	fill.Name = "Across"
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = round
	gradient(fill, 0, 0.5)
	return round
end

-- A strip of the beam: soft on both sides, and gone at both ends.
local function beam(parent: Instance, name: string, strongest: number): CanvasGroup
	local strip = haze(parent, name, TORCH_COLOR)
	local ends = strip:FindFirstChild("Across"):FindFirstChildOfClass("UIGradient")
	local keys = {}
	for step = 0, STEPS * 2 do
		local at = step / (STEPS * 2)
		local a = if at < strongest then at / strongest else (1 - at) / (1 - strongest)
		table.insert(keys, NumberSequenceKeypoint.new(at, 1 - a * a * (3 - 2 * a)))
	end
	ends.Transparency = NumberSequence.new(keys)
	return strip
end

-- How much of a light there is, 0 to 1. One with nothing in it is not drawn at all.
local function shine(round: CanvasGroup, much: number)
	round.Visible = much > 0.003
	round.GroupTransparency = 1 - math.clamp(much, 0, 1)
end

-- The value at `t` of a list of { time, value }, straight between them.
local function along(keys: { { number } }, t: number, column: number, ease: ((number) -> number)?): number
	if t <= keys[1][1] then
		return keys[1][column]
	end
	for index = 2, #keys do
		local from, to = keys[index - 1], keys[index]
		if t < to[1] then
			local a = (t - from[1]) / (to[1] - from[1])
			return lerp(from[column], to[column], if ease then ease(a) else a)
		end
	end
	return keys[#keys][column]
end

-- ── the light ───────────────────────────────────────────────────────────────

export type Form = "whole" | "short"

local SplashLight = {}
SplashLight.__index = SplashLight

--[[ Builds it all in `parent`, which fills the screen and is black. Nothing of it can be seen
     until begin(). `image` is the studio's picture. ]]
function SplashLight.new(parent: GuiObject, image: string)
	local self = setmetatable({
		parent = parent,
		clock = 0,
		drift = 0,
		form = nil :: Form?,
		reduced = false,
		lit = false, -- all of it is on the screen
		litAt = 0,
		outAt = nil :: number?,
		calmAt = nil :: number?, -- Reduce Motion was asked for in the middle of it
		calmFrom = nil :: { number }?,
		cues = {} :: { [string]: boolean },
		onCue = nil :: ((cue: string) -> ())?,
		upTo = 0, -- how far the lamp has had the picture up
		solid = 0, -- how much of the picture is there, for getCover
		width = 0,
		height = 0,
		shape = 0, -- how many times as wide as high the picture is, or 0 for not known
		specks = {} :: { any },
	}, SplashLight)

	local function picture(under: Instance, name: string): ImageLabel
		local label = Instance.new("ImageLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Image = image
		label.ScaleType = Enum.ScaleType.Fit
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Parent = under
		return label
	end
	--[[ The picture twice: `mark` is all of it, by the lamp, and over that `found` is what the torch
	     shows of it, through the two curves. In this order, because the first weak light of the lamp
	     would otherwise lie on what the torch shows, and darken it. ]]
	self.mark = picture(parent, "Mark")
	self.mark.ImageTransparency = UNSEEN
	self.scale = Instance.new("UIScale")
	self.scale.Parent = self.mark

	self.across = group(parent, "Found")
	self.across.Visible = false
	self.down = group(self.across, "Down")
	self.acrossCurve = gradient(self.across, 0, 0.25)
	gradient(self.down, 90, 0.5)
	self.found = picture(self.down, "Picture")
	self.found.ImageColor3 = FOUND_TINT

	self.glow = haze(parent, "Glow", GLOW_COLOR)
	self.core = haze(parent, "Core", CORE_COLOR)
	self.torch = haze(parent, "Torch", TORCH_COLOR)
	self.beams = {}
	for index, look in BEAMS do
		self.beams[index] = beam(parent, "Beam" .. index, look.at)
	end

	self:layout()
	return self
end

--[[ The studio's name in the place of a picture that did not come. The labels stay where they
     are, with nothing in them, and the words lie in them: whatever moves one moves the other. ]]
function SplashLight:useWords()
	if self.words then
		return
	end
	local function write(under: ImageLabel, color: Color3): TextLabel
		under.Image = ""
		local label = Instance.new("TextLabel")
		label.Name = "Words"
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Size = UDim2.fromScale(1, 1)
		label.Font = FONT.Stencil
		label.Text = WORDS
		label.TextColor3 = color
		label.Parent = under
		return label
	end
	self.words = write(self.mark, UITheme.Color.TextPrimary)
	self.wordsFound = write(self.found, FOUND_TINT)
	self.words.TextTransparency = 1
	self.width = 0
	self:layout()
end

--[[ Puts everything where this screen has it. In real pixels: nothing here is type or is pressed,
     and it goes by the height of the glass and not by how large a player's interface is. ]]
function SplashLight:layout()
	local size = self.parent.AbsoluteSize
	local width, height = math.max(size.X, 1), math.max(size.Y, 1)
	--[[ The engine may only say it once the picture has been drawn. Not taken in any more once the
	     torch is on, which would jump. ]]
	local shape = self.shape
	if shape == 0 and self.clock < TORCH_ON then
		pcall(function()
			local real = self.mark.ContentImageSize
			if real.X > 0 and real.Y > 0 then
				shape = real.X / real.Y
			end
		end)
	end
	if self.width == width and self.height == height and self.shape == shape then
		return
	end
	self.width, self.height, self.shape = width, height, shape

	local boxWide = width * WIDE
	local boxHigh = math.min(height * HIGH, boxWide)
	-- Where the picture ends, across. A shape nobody knows yet is taken for something between.
	local reach = if self.words
		then boxWide
		elseif shape > 0 then math.min(boxHigh * shape, boxWide)
		else math.min(boxHigh * 1.5, boxWide)
	self.half = reach / 2
	self.radius = height * TORCH

	local middle = UDim2.fromScale(0.5, MIDDLE)
	local box = UDim2.fromOffset(boxWide, boxHigh)
	self.mark.Position, self.mark.Size = middle, box
	self.found.Size = box
	if self.words then
		local wide = TouchLayout.textWidth(WORDS, 100, FONT.Stencil)
		local letters = math.floor(boxWide * 0.96 / math.max(wide, 1) * 100)
		self.words.TextSize, self.wordsFound.TextSize = letters, letters
	end

	--[[ The curves' own room. Across it is the box, or both sides of the torch if that is more, and
	     the curve is moved in it. Down, the curve is moved with its group and the picture stands still
	     in that, because which way the offset of a turned gradient goes is nowhere written down. ]]
	local spread = self.radius * FALLS
	self.roomWide = math.max(boxWide, spread * 2)
	self.across.Position = middle
	self.across.Size = UDim2.fromOffset(self.roomWide, boxHigh)
	self.acrossCurve.Transparency = bell(spread / self.roomWide)
	self.down.Size = UDim2.new(1, 0, 0, spread * 2)

	self.torch.Size = UDim2.fromOffset(self.radius * 2, self.radius * 2)
	self.core.Position = middle
	self.core.Size = UDim2.fromOffset(math.max(self.half * 2.3, self.radius * 2), self.radius * 2.1)
	self.glow.Position = middle
	self.glow.Size = UDim2.fromOffset(math.max(self.half * 3.2, height * GLOW * 2), height * GLOW * 2)

	for _, speck in self.specks do
		local px = math.max(math.floor(speck.size * height / 1080 + 0.5), 1)
		speck.frame.Size = UDim2.fromOffset(px, px)
	end
end

function SplashLight:_scatter()
	local count = Device.pick(SPECKS, SPECKS.Desktop)
	local random = Random.new()
	for index = 1, count do
		local frame = Instance.new("Frame")
		frame.Name = "Speck"
		frame.BackgroundColor3 = DUST_COLOR
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
		frame.Parent = self.parent
		-- Near ones are larger, fainter and faster, as what is close to an eye is.
		local near = random:NextNumber()
		table.insert(self.specks, {
			frame = frame,
			size = lerp(2.4, 5.5, near * near),
			strength = lerp(1, 0.45, near),
			-- In heights from the middle of the picture. Spread evenly across, and then by chance.
			x = lerp(-0.95, 0.95, (index - random:NextNumber()) / count),
			y = random:NextNumber(-0.4, 0.42),
			across = random:NextNumber(-0.012, 0.012) * (0.6 + near),
			rise = random:NextNumber(0.004, 0.016) * (0.6 + near),
			sway = random:NextNumber(0.004, 0.012),
			pace = random:NextNumber(0.25, 0.6),
			turn = random:NextNumber(0, 6.28),
		})
	end
	self.width = 0
	self:layout()
end

--[[ The torch comes on a moment after this. "short" is without it. Whether things may move is
     asked here and, while they do, in every frame (step). Once still, it stays still. ]]
function SplashLight:begin(form: Form)
	if self.form then
		return
	end
	self.form = form
	self.reduced = UiMotion.isReduced()
	self.clock = 0
	if not self.reduced then
		self:_scatter()
	end
end

-- Whether it has begun, and whether the whole picture is lit.
function SplashLight:hasBegun(): boolean
	return self.form ~= nil
end

function SplashLight:isLit(): boolean
	return self.lit
end

-- How long it has been lit, in its own seconds.
function SplashLight:litFor(): number
	return if self.lit then self.clock - self.litAt else 0
end

function SplashLight:_cue(name: string)
	if not self.cues[name] then
		self.cues[name] = true
		if self.onCue then
			self.onCue(name)
		end
	end
end

-- The lamp goes out.
function SplashLight:out()
	if not self.outAt then
		self.outAt = self.clock
	end
end

function SplashLight:_light()
	self.lit = true
	self.litAt = self.clock
	self:_cue("lit")
end

--[[ From where it was when Reduce Motion came, straight to where it rests. The torch goes out where
     it points. ]]
function SplashLight:_calmed(): (number, number, number, number)
	local from = self.calmFrom
	local a = inOutQuad(alpha(self.clock - self.calmAt, CALM))
	if a >= 1 and not self.lit then
		self:_light()
	end
	return lerp(from[1], 0, a), lerp(from[2], 1, a), lerp(from[3], REST, a), lerp(from[4], 1, a)
end

-- How much there is of the torch, the lamp and the glow, and how large the picture is.
function SplashLight:_levels(): (number, number, number, number)
	if self.calmAt then
		return self:_calmed()
	end
	local t = self.clock
	if self.reduced then
		local fade = if self.form == "short" then STILL_FADE_SHORT else STILL_FADE
		local up = inOutQuad(alpha(t - STILL_AT, fade))
		if up >= 1 and not self.lit then
			self:_light()
		end
		return 0, up, up * REST, 1
	end

	local torch, breaker = 0, SHORT_BREAKER
	if self.form == "whole" then
		local on = t - TORCH_ON
		breaker = TORCH_ON + BREAKER_AFTER
		if on >= 0 then
			self:_cue("torch")
			torch = along(TORCH_LEVEL, on, 2)
		end
	end

	local since = t - breaker
	local lamp = 0
	if since >= 0 then
		self:_cue("breaker")
		lamp = along(LAMP_LEVEL, since, 2)
		if since >= LIT_AFTER and not self.lit then
			self:_light()
		end
	end
	if not self.lit then
		return torch, lamp, lamp, 1
	end

	local lit = t - self.litAt
	torch *= 1 - inOutQuad(alpha(lit, TORCH_AWAY))
	local sunk = inOutQuad(alpha(lit - BRIGHT_HOLD, BRIGHT_SINK))
	-- The breath comes in with the sinking, from its middle, so that nothing jumps.
	local breath = math.sin((lit - BRIGHT_HOLD) * 2 * math.pi / BREATH_TIME) * BREATH
	local swell = outCubic(alpha(lit, SWELL_IN)) - inOutQuad(alpha(lit - SWELL_IN, SWELL_OUT))
	return torch, lamp, lamp * (lerp(1, REST, sunk) + breath * sunk), 1 + SWELL * math.max(swell, 0)
end

-- One frame. Before begin() there is nothing to do.
function SplashLight:step(dt: number)
	if not self.form then
		return
	end
	if not self.reduced and not self.calmAt and not self.outAt and UiMotion.isReduced() then
		self.calmFrom = { self:_levels() }
		self.calmAt = self.clock
	end
	self.clock += dt
	self:layout()

	local torch, lamp, glow, size = self:_levels()
	local left = 1
	if self.outAt then
		local since = self.clock - self.outAt
		left = if self.reduced or self.calmAt then 1 - alpha(since, 0.28) else along(OUT_LEVEL, since, 2)
		torch *= left
		lamp *= left
		glow *= left
	end

	-- ── the torch, and what it falls on ─────────────────────────────────
	local across, down = 0, 0
	if torch > 0 then
		local on = (self.calmAt or self.clock) - TORCH_ON
		--[[ Past the ends by its own light, so that it comes out of the dark and not from the
		     picture's edge. ]]
		local reach = self.half + self.radius * 0.35
		across = along(TORCH_PATH, on, 2, inOutQuad) * reach
		down = along(TORCH_PATH, on, 3, inOutQuad) * self.radius
		-- And no further than it can be seen, beside a picture that is as wide as this screen lets it be.
		local edge = math.max(self.width / 2 - self.radius * 0.45, 0)
		across = math.clamp(across, -edge, edge)
		-- A hand is holding it.
		across += math.sin(on * 7.1) * self.radius * 0.012
		down += math.sin(on * 5.3 + 1) * self.radius * 0.02
		self.torch.Position = UDim2.new(0.5, math.round(across), MIDDLE, math.round(down))
		self.acrossCurve.Offset = Vector2.new(across / self.roomWide, 0)
		local low = math.round(down)
		self.down.Position = UDim2.new(0.5, 0, 0.5, low)
		self.found.Position = UDim2.new(0.5, 0, 0.5, -low)
	end
	shine(self.torch, torch * TORCH_HAZE)
	self:_aim(across, down, torch)
	--[[ What the torch shows gives way once the lamp has most of the picture up under it, and not
	     before: it is the brighter of the two until then. ]]
	local byTorch = torch * (1 - alpha(lamp - 0.6, 0.4) * 0.9)
	self.across.Visible = byTorch > 0.003
	self.across.GroupTransparency = 1 - byTorch

	-- ── the lamp ────────────────────────────────────────────────────────
	if not self.outAt then
		self.upTo = math.max(self.upTo, lamp)
	end
	local up = if self.outAt then self.upTo * left else self.upTo
	local strong = alpha(up - 0.3, 0.6)
	local tint = WEAK_TINT:Lerp(FULL_TINT, strong)
	self.mark.ImageTransparency = if self.outAt then 1 - up else math.min(1 - up, UNSEEN)
	self.mark.ImageColor3 = tint
	if self.words then
		self.words.TextTransparency = 1 - up
		self.words.TextColor3 = WEAK_TINT:Lerp(UITheme.Color.TextPrimary, strong)
	end
	self.solid = math.max(up, byTorch)
	self.scale.Scale = size
	shine(self.core, glow * CORE_HAZE)
	shine(self.glow, glow * GLOW_HAZE)

	self:_drift(dt, across, down, torch, glow, left)
end

-- Lays the beam from the hand to where the light falls.
function SplashLight:_aim(across: number, down: number, torch: number)
	if torch > 0 then
		local high = self.height
		local from = HAND * high
		local to = Vector2.new(self.width / 2 + across, high * MIDDLE + down)
		local way = to - from
		-- On past the middle of the light, into which it goes over.
		local long = way.Magnitude + self.radius * 0.4
		local middle = from + way.Unit * (long / 2)
		local turn = math.deg(math.atan2(way.Y, way.X))
		for index, strip in self.beams do
			strip.Position = UDim2.fromOffset(middle.X, middle.Y)
			strip.Size = UDim2.fromOffset(long, self.radius * BEAMS[index].wide)
			strip.Rotation = turn
		end
	end
	for _, strip in self.beams do
		shine(strip, torch * BEAM_HAZE)
	end
end

--[[ The dust: it hangs in the air and slowly turns over, and is seen where there is light on it.
     A speck that rises out of the top comes in again at the foot. ]]
function SplashLight:_drift(
	dt: number,
	across: number,
	down: number,
	torch: number,
	glow: number,
	left: number
)
	self.drift += dt
	local high = self.height
	-- And it settles, where Reduce Motion came late.
	local still = if self.calmAt then 1 - alpha(self.clock - self.calmAt, CALM) else 1
	-- It is there before the light is, just.
	local dark = SPECK_DARK * alpha(self.clock, 0.6) * left
	for _, speck in self.specks do
		speck.x += speck.across * dt
		speck.y -= speck.rise * dt
		if speck.y < -0.41 then
			speck.y = 0.42
		end
		local x = speck.x + math.sin(self.drift * speck.pace + speck.turn) * speck.sway
		local y = speck.y + math.cos(self.drift * speck.pace * 0.8 + speck.turn) * speck.sway
		local px, py = x * high, y * high
		local seen = dark
		if torch > 0 then
			local dx, dy = (px - across) / self.radius, (py - down) / self.radius
			seen += torch * math.exp(-2.6 * (dx * dx + dy * dy)) * SPECK_LIT
		end
		if glow > 0 then
			local dx, dy = x / 0.85, y / 0.45
			seen += glow * math.exp(-1.8 * (dx * dx + dy * dy)) * SPECK_LIT
		end
		-- It fades at the top and the foot of its room, where it comes and goes.
		seen *= still * alpha(speck.y + 0.41, 0.06) * alpha(0.42 - speck.y, 0.06)
		speck.frame.Position = UDim2.new(0.5, px, MIDDLE, py)
		speck.frame.BackgroundTransparency = 1 - math.min(seen, 1) * speck.strength
	end
end

-- How much of the screen the picture still holds, 0 to 1.
function SplashLight:getSolid(): number
	return self.solid
end

function SplashLight:destroy()
	for _, piece in { self.across, self.mark, self.glow, self.core, self.torch } do
		piece:Destroy()
	end
	for _, strip in self.beams do
		strip:Destroy()
	end
	for _, speck in self.specks do
		speck.frame:Destroy()
	end
	table.clear(self.specks)
end

return SplashLight
