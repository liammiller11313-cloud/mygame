--!strict
--[[
	KillConfirm — CRIT & CONFIRM: what a kill that EARNED it looks like.

	A special going down used to look exactly like a Common going down: the same
	X, the same tick, for the Hunter that had a teammate pinned and for the
	three-hundredth shambler of the wave. KillFeedback.Weight already knew the
	difference — it grows the X, holds it longer and shakes the camera — but a
	bigger X is still an X, and nothing on screen ever said WHAT had died.

	Two marks, and only for a kill whose weight is above zero, so the floor
	stays flat: a Common gets neither, ever.

	  THE DIAMOND  a square turned 45 degrees to match the kill X, drawn as a
	               stroke, leaving the crosshair: RingFrom to RingTo over
	               RingTime while the stroke fades out. In the kill's colour —
	               the red, or the headshot gold.
	  THE TAG      the dead thing's name in capitals with a line wiped through
	               it: HUNTER, crossed out. It holds, then rises and fades.

	And one that has nothing to do with weight:

	  SLIDE KILL   the two words on a small round plate, for a kill made in a
	               slide, a Common's included: it paid a little more
	               (EconomyConfig.SlideKillBonus) and this is why. In the accent
	               and with no line through it, because it is not the name of
	               anything dead. One of them, however many the slide gets:
	               another kill keeps it up.
	  A FINISHER   HEAD OFF, CUT IN HALF, SLICED or CRUSHED on the same plate, for a
	               melee kill from behind or on one that was staggering. It pays
	               nothing: it names what the player just saw. Where bodies stay
	               whole (GoreConfig.staysWhole) it is SNEAK KILL, SLASHED or SMASHED.

	── WHAT DOES NOT GET THEM ──────────────────────────────────────────────────
	The PeakBosses. A Tank going down already has the loudest moment in the
	game — its bar shatters, and the bar strikes its name through itself — and
	a second crossed-out name plus a ring at the crosshair would only be the
	same sentence said twice, smaller. The Witch is a boss with no bar, so she
	gets both.

	── WHERE THEY DRAW ─────────────────────────────────────────────────────────
	The diamond is centred on the crosshair, like the X. At RingTo its
	half-diagonal is 59 reference pixels, so it ends before THE RUN's rail
	begins at 64 and never reaches it.

	The tag goes where the body is — HitmarkerController's screenPointFor —
	unless that is the crosshair's own space. And for a gun it always is: a
	bullet's hit point IS the reticle, so for nearly every kill in the game "on
	the body" means "on the crosshair", and a name parked over the middle of the
	screen for three quarters of a second is a reticle the player cannot aim
	through while the next thing comes at them. So a box around the crosshair is
	kept clear — from where the diamond ends on the left to past the far end of
	the rail on the right, RailBand above and below the crosshair's line — and a
	tag that would reach into it is set down on its LEFT, its right edge where
	the diamond ends. That makes it the rail's mirror: what you killed on the
	left, how many in a row on the right, the reticle clear between them.
	Anywhere else — a pipe bomb's kill across the street — the name is on the
	body. Either way it never touches the rail.

	Two tags that would land on each other stack instead, the newer one under
	the older, so a pipe bomb that takes out a Boomer and a Hunter names both.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	No diamond: a ring flying out of the crosshair is exactly what the setting
	is for. The tag stays, because it is information — what died — but it fades
	where it stands rather than rising, and its line is drawn whole rather than
	wiped. The colours never change.

	── ONE SET OF FRAMES, STEPPED BY ITS OWNER ─────────────────────────────────
	Two pools of KillConfirm.Pool, built once inside HitmarkerController's scale
	layer on FL_Hitmarkers and stepped from that controller's one frame loop. A
	fourth kill inside the same breath reuses the oldest. The slide's words have a
	tag of their own after the pool's, so no name takes their place. Nothing here owns a
	RenderStepped or creates an instance after build, a frame with nothing
	showing writes nothing, and nothing is written unless it changed. No sound:
	the kill cue has already said it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InfectedConfig = require(Shared.Config.InfectedConfig)
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local CONFIRM = UITheme.KillConfirm
local FONT = UITheme.Font
local MARK = UITheme.Hitmarker
local RUN = UITheme.KillRun
local TEXT = UITheme.TextSize

--[[ One line of Small, with room above and below it for the text stroke. ]]
local TAG_HEIGHT = TEXT.Small + 4
--[[ The same weight of outline the run's count carries, and for the same
     reason: the name is read over whatever the scene is doing behind it, and
     that is a lit sky as often as a dark corridor. ]]
local TAG_STROKE = 0.35
--[[ How far the line runs past the first and the last letter, each side. A
     line that stops exactly at the ends of the word reads as an underline
     drawn in the wrong place; a little past them reads as a hand crossing it
     out. ]]
local STRIKE_OVERHANG = 2
--[[ What a kill made in a slide says, and the plate it says it on: a chip like the
     HUD's others, soft enough that the street still shows through it. Up a little
     longer than a name, which only has to be recognised where this is read. ]]
local SLIDE_WORDS = "SLIDE KILL"
local SLIDE_HOLD = 0.9
-- The words a melee finisher can earn (GoreConfig.Melee.Words and WholeWords), on a plate like the slide's.
local FINISH_HOLD = 1.1
local PLATE_PAD = 9
local PLATE_CORNER = 7
local PLATE_FADE = 0.2
local EDGE_WIDTH = 1.5
local EDGE_FADE = 0.35
--[[ Above everything else on the layer — the marks, the rail and the damage
     numbers all sit at the default of 1. Whatever else the kill set off, the
     name is what has to be legible. ]]
local TAG_Z = 2

--[[
	The crosshair's keep-out box, in reference pixels from the centre of the
	screen.

	Its left edge is where the diamond ends. RingTo is the full side of a square
	turned 45 degrees, so its reach along the axes is RingTo / sqrt 2 — 59.4,
	and 60 once rounded up. That also clears the crosshair at full spread (53)
	and every size the kill X is drawn at.

	Its right edge is past the far end of THE RUN's rail by the same margin the
	rail keeps on its near side: RailClear is how close to the rail anything
	may come, so RailOffset - RailClear is that margin. The far end is where
	the rail reaches at its furthest, which is while it slides in from
	SlideFrom on the run's third kill — the kill a tag can arrive with — so
	the box ends at 144. Above and below, RailBand of the crosshair's own line.
]]
local RETICLE_CLEAR = math.ceil(CONFIRM.RingTo * math.sqrt(0.5))
local ZONE_RIGHT = math.max(RUN.RailOffset, RUN.SlideFrom)
	+ RUN.RailWidth
	+ (RUN.RailOffset - CONFIRM.RailClear)

-- Never nearer the edge of the screen than this.
local SCREEN_MARGIN = 8
-- Between two tags stacked one under the other, the edge of the slide's plate outside its box.
local TAG_GAP = 4

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 100)
--[[ A glyph's width in ems if TextService will not answer. Oswald capitals run
     under this, so the guess errs wide: a line slightly past the word, never
     a word sticking out past its line. ]]
local GLYPH_GUESS = 0.6

--[[ The screen when there is no camera yet, which is only ever a frame or two
     at boot. The same stand-in HitmarkerController's screenPointFor uses, so
     the two agree on where the middle is. ]]
local FALLBACK_WIDTH = 1920
local FALLBACK_HEIGHT = 1080

type Ring = {
	frame: Frame,
	stroke: UIStroke,
	live: boolean,
	startedAt: number,
	-- What is drawn, so each property is written only when it changes.
	size: number,
	fade: number,
	color: Color3,
}

type Tag = {
	label: TextLabel,
	strike: Frame,
	live: boolean,
	startedAt: number,
	--[[ Reduce Motion as it stood when the tag went up. A tag that changed its
	     mind halfway through would drop back the distance it had risen. ]]
	still: boolean,
	struck: boolean, -- a name, with a line to go through it
	edge: UIStroke?, -- the edge of its plate, for the one that has a plate
	hold: number, -- seconds before it starts to go
	pad: number, -- what its box has past the words, each side
	-- Where it rests, in layer pixels from the top left, and how wide it is.
	left: number,
	top: number,
	width: number,
	-- What is drawn.
	strikeWidth: number,
	fade: number,
	rise: number,
	color: Color3,
}

local KillConfirm = {}

local rings: { Ring } = {}
local tags: { Tag } = {} -- the pool, and after it the slide's and the finisher's
local ringCursor = 0
local tagCursor = 0

--[[ "HUNTER", and how wide it is at Small, by kind. Worked out the first time
     each kind dies and never again: a dozen strings for the life of the
     client, rather than one upper-casing and one text measurement per kill. ]]
local names: { [string]: string } = {}
local widths: { [string]: number } = {}

-- ── construction ────────────────────────────────────────────────────────────

local function newRing(parent: Instance, index: number): Ring
	local frame = Instance.new("Frame")
	frame.Name = "Diamond" .. index
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(CONFIRM.RingFrom, CONFIRM.RingFrom)
	--[[ The kill X's own turn, so the ring reads as the X's echo rather than
	     as a second shape. ]]
	frame.Rotation = MARK.RotationOnKill
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Visible = false

	--[[ Only an outline: the middle of the crosshair stays open while it flies.
	     Its points are as round as every small sign's on this HUD. ]]
	Widgets.round(frame, UITheme.Shape.Piece)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = CONFIRM.RingStroke
	stroke.Color = MARK.KillColor
	stroke.Transparency = 0
	stroke.Parent = frame

	frame.Parent = parent
	return {
		frame = frame,
		stroke = stroke,
		live = false,
		startedAt = 0,
		size = CONFIRM.RingFrom,
		fade = 0,
		color = MARK.KillColor,
	}
end

local function newTag(parent: Instance, index: number | string): Tag
	--[[ The label IS the tag: its box is the word plus the overhang, sized
	     when it goes up, so the line under it runs from its left edge to its
	     right and nothing has to work out where the letters start. Oswald
	     rather than the stencil face, which is unreadable at Small. Never
	     Active: nothing here may take a touch from the thumb that is aiming. ]]
	local label = Instance.new("TextLabel")
	label.Name = "KillTag" .. index
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = FONT.Heading
	label.TextSize = TEXT.Small
	label.TextColor3 = COLOR.TextPrimary
	label.TextStrokeColor3 = COLOR.Background
	label.TextStrokeTransparency = TAG_STROKE
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Size = UDim2.fromOffset(0, TAG_HEIGHT)
	label.ZIndex = TAG_Z
	label.Text = ""
	label.Visible = false

	--[[ The line through it: StrikeThickness, through the middle of the
	     capitals, wiped in from the left. A child of the label so it draws on
	     the words — the same construction as the boss bar's strike-through,
	     which is the other name in this game that gets crossed out. ]]
	local strike = Instance.new("Frame")
	strike.Name = "Strike"
	strike.AnchorPoint = Vector2.new(0, 0.5)
	strike.Position = UDim2.fromScale(0, 0.5)
	strike.Size = UDim2.fromOffset(0, CONFIRM.StrikeThickness)
	strike.BackgroundColor3 = MARK.KillColor
	strike.BackgroundTransparency = 0
	strike.BorderSizePixel = 0
	strike.Visible = false
	Widgets.round(strike)
	strike.Parent = label

	label.Parent = parent
	return {
		label = label,
		strike = strike,
		live = false,
		startedAt = 0,
		still = false,
		struck = true,
		edge = nil,
		hold = CONFIRM.TagHold,
		pad = STRIKE_OVERHANG,
		left = 0,
		top = 0,
		width = 0,
		strikeWidth = 0,
		fade = 0,
		rise = 0,
		color = MARK.KillColor,
	}
end

-- ── the name ────────────────────────────────────────────────────────────────

local function widthOf(text: string): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, TEXT.Small, FONT.Heading, MEASURE_BOUND)
	end)
	return math.ceil(
		if ok and typeof(bounds) == "Vector2"
			then bounds.X
			else (utf8.len(text) or #text) * TEXT.Small * GLYPH_GUESS
	)
end

--[[ The tag's text and its width at Small, for a kind. Its definition's
     displayName where there is one — "Tongue", not some internal id — and the
     kind itself for anything the roster does not know yet. ]]
local function nameFor(kind: string): (string, number)
	local cached = names[kind]
	if cached then
		return cached, widths[kind] or 0
	end
	local definition = InfectedConfig.get(kind)
	local name = string.upper(if definition then definition.displayName else kind)
	local width = widthOf(name)
	names[kind] = name
	widths[kind] = width
	return name, width
end

-- ── placing a tag ───────────────────────────────────────────────────────────

--[[ Whether a tag resting at (left, top), `width` across, would reach into the
     crosshair's keep-out box at (cx, cy) at any point in its life — the rise
     at the end of it included. ]]
local function inZone(left: number, top: number, width: number, cx: number, cy: number): boolean
	return left < cx + ZONE_RIGHT
		and left + width > cx - RETICLE_CLEAR
		and top - CONFIRM.TagRise < cy + CONFIRM.RailBand
		and top + TAG_HEIGHT > cy - CONFIRM.RailBand
end

--[[ The first other tag on screen that a box at (left, top), `width` across,
     would sit on. ]]
local function blockerOf(tag: Tag, left: number, top: number, width: number): Tag?
	for _, other in tags do
		if
			other ~= tag
			and other.live
			and left < other.left + other.width
			and left + width > other.left
			and top < other.top + TAG_HEIGHT
			and top + TAG_HEIGHT > other.top
		then
			return other
		end
	end
	return nil
end

--[[
	Where a tag `width` across goes for a body at (x, y), all in layer pixels.
	Returns its resting left and top.

	Centred on the body and on the screen; out of the crosshair's box to the
	left of it if it would reach in; and clear of any tag it would land on.
	The last two take turns, because stacking under a tag can move a name
	back into the box — a handful of passes at most, with three tags in the
	pool.

	Stacking goes DOWN, unless a full pool of names would not fit below this
	one, in which case it goes up: a burst at the bottom of a phone screen
	would otherwise stack off the edge and be clamped straight back on top of
	the name above it.
]]
local function place(tag: Tag, width: number, x: number, y: number): (number, number)
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	local screenWidth = (if camera then camera.ViewportSize.X else FALLBACK_WIDTH) / factor
	local screenHeight = (if camera then camera.ViewportSize.Y else FALLBACK_HEIGHT) / factor
	local cx, cy = screenWidth * 0.5, screenHeight * 0.5

	--[[ The screen, the rise included. The far bounds are floored at the near
	     ones, so a viewport that has not been measured yet clamps to the
	     corner instead of handing math.clamp a range that ends before it
	     begins. ]]
	local lowest = SCREEN_MARGIN + CONFIRM.TagRise
	local highest = math.max(lowest, screenHeight - SCREEN_MARGIN - TAG_HEIGHT)
	local rightmost = math.max(SCREEN_MARGIN, screenWidth - SCREEN_MARGIN - width)

	local left = math.clamp(x - width * 0.5, SCREEN_MARGIN, rightmost)
	local top = math.clamp(y - TAG_HEIGHT * 0.5, lowest, highest)
	local down = top + (#tags - 1) * (TAG_HEIGHT + TAG_GAP) <= highest
	for _ = 1, #tags + 1 do
		if inZone(left, top, width, cx, cy) then
			left = cx - RETICLE_CLEAR - width
		end
		local other = blockerOf(tag, left, top, width)
		if not other then
			break
		end
		top = if down then other.top + TAG_HEIGHT + TAG_GAP else other.top - TAG_HEIGHT - TAG_GAP
	end
	return math.clamp(left, SCREEN_MARGIN, rightmost), math.clamp(top, lowest, highest)
end

-- ── the diamond ─────────────────────────────────────────────────────────────

local function endRing(ring: Ring)
	ring.live = false
	ring.frame.Visible = false
end

local function startRing(color: Color3, now: number)
	ringCursor = ringCursor % #rings + 1
	local ring = rings[ringCursor]
	if not ring then
		return
	end
	ring.live = true
	ring.startedAt = now
	if ring.size ~= CONFIRM.RingFrom then
		ring.size = CONFIRM.RingFrom
		ring.frame.Size = UDim2.fromOffset(CONFIRM.RingFrom, CONFIRM.RingFrom)
	end
	if ring.fade ~= 0 then
		ring.fade = 0
		ring.stroke.Transparency = 0
	end
	if ring.color ~= color then
		ring.color = color
		ring.stroke.Color = color
	end
	ring.frame.Visible = true
end

--[[ RingFrom to RingTo on outQuad — out fast, slowing as it goes, the way a
     shockwave does — while the stroke fades on inQuad, so it is still strong
     through the first half of the flight and gone by the end of it. ]]
local function stepRing(ring: Ring, now: number, still: boolean)
	local a = UiMotion.alpha(now - ring.startedAt, CONFIRM.RingTime)
	if still or a >= 1 then
		-- Reduce Motion switched on mid-flight takes the ring at once.
		endRing(ring)
		return
	end
	local size = UiMotion.lerp(CONFIRM.RingFrom, CONFIRM.RingTo, UiMotion.ease.outQuad(a))
	if ring.size ~= size then
		ring.size = size
		ring.frame.Size = UDim2.fromOffset(size, size)
	end
	local fade = UiMotion.ease.inQuad(a)
	if ring.fade ~= fade then
		ring.fade = fade
		ring.stroke.Transparency = fade
	end
end

-- ── the tag ─────────────────────────────────────────────────────────────────

local function endTag(tag: Tag)
	tag.live = false
	tag.label.Visible = false
end

local function startTag(
	tag: Tag,
	name: string,
	textWidth: number,
	color: Color3,
	x: number,
	y: number,
	now: number
)
	local width = textWidth + tag.pad * 2
	local left, top = place(tag, width, x, y)

	tag.live = true
	tag.startedAt = now
	tag.still = UiMotion.isReduced()
	tag.left = left
	tag.top = top
	tag.width = width
	tag.strikeWidth = 0
	tag.fade = 0
	tag.rise = 0

	local label = tag.label
	label.Text = name
	label.Size = UDim2.fromOffset(width, TAG_HEIGHT)
	label.Position = UDim2.fromOffset(left, top)
	label.TextTransparency = 0
	label.TextStrokeTransparency = TAG_STROKE
	if tag.edge then
		label.BackgroundTransparency = PLATE_FADE
		tag.edge.Transparency = EDGE_FADE
	end

	local strike = tag.strike
	strike.Size = UDim2.fromOffset(0, CONFIRM.StrikeThickness)
	strike.BackgroundTransparency = 0
	strike.Visible = false
	if tag.color ~= color then
		tag.color = color
		strike.BackgroundColor3 = color
	end

	label.Visible = true
end

--[[
	One tag's frame, at `now` seconds on the clock its start was stamped with.

	  t 0            the name, whole, at full strength
	  t StrikeDelay  the line starts across it, left to right, over StrikeTime;
	                 not across the slide's words, which are nobody's name
	  t hold         it rises TagRise and fades, over TagFade; TagHold for a name
	  t hold+TagFade gone, and back in the pool

	Under Reduce Motion the line is simply there from StrikeDelay, and the
	fade happens where the tag stands.
]]
local function stepTag(tag: Tag, now: number)
	local t = now - tag.startedAt
	if t >= tag.hold + CONFIRM.TagFade then
		endTag(tag)
		return
	end

	local wipe = 0
	if tag.struck and t >= CONFIRM.StrikeDelay then
		wipe = if tag.still then 1 else UiMotion.alpha(t - CONFIRM.StrikeDelay, CONFIRM.StrikeTime)
	end
	local strikeWidth = tag.width * wipe
	if tag.strikeWidth ~= strikeWidth then
		tag.strikeWidth = strikeWidth
		tag.strike.Size = UDim2.fromOffset(strikeWidth, CONFIRM.StrikeThickness)
		local visible = strikeWidth > 0
		if tag.strike.Visible ~= visible then
			tag.strike.Visible = visible
		end
	end

	local fade = UiMotion.alpha(t - tag.hold, CONFIRM.TagFade)
	if tag.fade ~= fade then
		tag.fade = fade
		tag.label.TextTransparency = fade
		tag.label.TextStrokeTransparency = UiMotion.lerp(TAG_STROKE, 1, fade)
		tag.strike.BackgroundTransparency = fade
		if tag.edge then
			tag.label.BackgroundTransparency = UiMotion.lerp(PLATE_FADE, 1, fade)
			tag.edge.Transparency = UiMotion.lerp(EDGE_FADE, 1, fade)
		end
	end

	local rise = if tag.still then 0 else CONFIRM.TagRise * UiMotion.ease.outQuad(fade)
	if tag.rise ~= rise then
		tag.rise = rise
		tag.label.Position = UDim2.fromOffset(tag.left, tag.top - rise)
	end
end

-- One of the two that have a plate and no line through them.
local function newPlate(parent: Instance, name: string, hold: number): Tag
	local plate = newTag(parent, name)
	plate.struck = false
	plate.hold = hold
	plate.pad = PLATE_PAD
	plate.label.TextColor3 = COLOR.Accent
	plate.label.BackgroundColor3 = COLOR.Panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, PLATE_CORNER)
	corner.Parent = plate.label
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Thickness = EDGE_WIDTH
	edge.Color = COLOR.Accent
	edge.Transparency = EDGE_FADE
	edge.Parent = plate.label
	plate.edge = edge
	return plate
end

--[[ In the middle of the screen, which `startTag` then keeps clear of the crosshair like any
     other: these are about the player and not about the body. ]]
local function startPlate(tag: Tag, words: string, now: number)
	local camera = Workspace.CurrentCamera
	local factor = ScaleLayer.getFactor()
	local x = (if camera then camera.ViewportSize.X else FALLBACK_WIDTH) / factor * 0.5
	local y = (if camera then camera.ViewportSize.Y else FALLBACK_HEIGHT) / factor * 0.5
	startTag(tag, words, widthOf(words), MARK.KillColor, x, y, now)
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ Builds both pools, hidden, inside `parent`: HitmarkerController's scale
     layer on FL_Hitmarkers. Called before the marks are built, so the
     diamonds draw under the X — the X is the fact, the ring its echo — while
     the tags sit on their own ZIndex above the lot. Once, at init. ]]
function KillConfirm.build(parent: Instance)
	for index = 1, CONFIRM.Pool do
		rings[index] = newRing(parent, index)
	end
	for index = 1, CONFIRM.Pool do
		tags[index] = newTag(parent, index)
	end
	tags[CONFIRM.Pool + 1] = newPlate(parent, "Slide", SLIDE_HOLD)
	tags[CONFIRM.Pool + 2] = newPlate(parent, "Finisher", FINISH_HOLD)
end

--[[ Whether a kill of `kind`, weighing `weight` (HitmarkerController's
     killWeight), gets the diamond and the tag: anything KillFeedback weighs
     above zero, except the bosses whose bar shatters for them. Asked before
     the body's screen point is worked out, so a Common kill — three hundred a
     round — costs one comparison here and nothing else. ]]
function KillConfirm.earns(kind: string?, weight: number): boolean
	return weight > 0 and typeof(kind) == "string" and InfectedConfig.PeakBosses[kind] ~= true
end

--[[
	A kill that earns it (see earns): the diamond at the crosshair — not under
	Reduce Motion — and the tag at (x, y), the body's point in layer pixels
	from HitmarkerController's screenPointFor. `now` is os.clock(), the clock
	step is given.

	Both are the headshot gold on a headshot, the same as the X, the
	crosshair and the damage number for the same kill: one moment, one
	colour.
]]
function KillConfirm.onKill(kind: string, isHeadshot: boolean, x: number, y: number, now: number)
	local color = if isHeadshot then MARK.HeadshotKillColor else MARK.KillColor
	if not UiMotion.isReduced() then
		startRing(color, now)
	end
	tagCursor = tagCursor % CONFIRM.Pool + 1
	--[[ The oldest, which may still be showing. blockerOf skips it, so a name
	     never stacks under the tag it is about to replace. ]]
	local tag = tags[tagCursor]
	if tag then
		local name, width = nameFor(kind)
		startTag(tag, name, width, color, x, y, now)
	end
end

--[[ Another player beaten, in EVERY MAN FOR THEMSELVES: the same diamond and their name
     crossed out, in the pool the zombies' names are in. ]]
function KillConfirm.onRival(name: string, isHeadshot: boolean, x: number, y: number, now: number)
	local color = if isHeadshot then MARK.HeadshotKillColor else MARK.KillColor
	if not UiMotion.isReduced() then
		startRing(color, now)
	end
	tagCursor = tagCursor % CONFIRM.Pool + 1
	local tag = tags[tagCursor]
	if tag then
		local words = string.upper(name)
		startTag(tag, words, widthOf(words), color, x, y, now)
	end
end

-- A kill made in a slide.
function KillConfirm.onSlideKill(now: number)
	local tag = tags[CONFIRM.Pool + 1]
	if not tag then
		return
	end
	if tag.live then
		tag.startedAt = now
		return
	end
	startPlate(tag, SLIDE_WORDS, now)
end

--[[ A melee finisher: from behind, or on one that was staggering. The word says what
     became of it, and the next one takes its place. ]]
function KillConfirm.onFinisher(word: string, now: number)
	local tag = tags[CONFIRM.Pool + 2]
	if tag then
		startPlate(tag, word, now)
	end
end

--[[ One frame, from HitmarkerController's loop. Costs eight boolean reads when
     nothing is showing, which is nearly always. ]]
function KillConfirm.step(now: number)
	local still = UiMotion.isReduced()
	for _, ring in rings do
		if ring.live then
			stepRing(ring, now, still)
		end
	end
	for _, tag in tags do
		if tag.live then
			stepTag(tag, now)
		end
	end
end

--[[ Everything off, at once: the end of a round, and a takeover card. A name
     still crossing out under YOU HELD OUT is a name nobody is reading. ]]
function KillConfirm.flush()
	for _, ring in rings do
		if ring.live then
			endRing(ring)
		end
	end
	for _, tag in tags do
		if tag.live then
			endTag(tag)
		end
	end
end

return KillConfirm
