--!strict
--[[
	LightMarks — the marks that say "here": a round band of light on the
	ground, a word lying in it, and a soft column of light over it.

	Four places put them in the world: a light tower's ring and beam
	(Round/Campaign/Towers), a tower puzzle's amber search circle
	(Round/Campaign/TowerPuzzleProps.marker), Last Light's circle, EVAC, pillar
	and searchlight (Round/ExtractionService), and a lit beacon on Crossroads
	(Level/PuzzleService).

	── THE RING ────────────────────────────────────────────────────────────────
	Round Frames with UIStrokes on a SurfaceGui, on one flat invisible part. It
	replaced a CylinderHandleAdornment, which the engine draws as a polygon of
	about twenty straight sides. It is unlit, so it reads at night, and it is
	drawn on the ground rather than on the screen, so whatever stands in front
	of it hides it. Nothing takes it away with distance, but it lies flat: from
	about 150 studs a line is all there is to see of it. What has to show from
	across a map stands up: a column, a light stick.

	Its OUTER edge is the radius it is given, exactly. The thin line, the ticks
	and the glow are all inside that, so standing on any of it is standing in
	the circle.

	The part lies on its back with its Front face up, not flat with its Top up.
	A SurfaceGui on a Top face is turned a quarter from where a Decal there
	would be, and a word has to read the right way up from one side; which way
	a Front face reads, every screen in this game already relies on.

	── THE COLUMN ──────────────────────────────────────────────────────────────
	Camera-facing Beams laid over each other, all from the same foot. A Beam is
	one flat strength from side to side, so one alone is a strip of light with
	two hard edges, and four are a strip with stripes. Here there are as many as
	it takes for no edge to show: each a little narrower than the one outside it
	and each the same small step to the eye (STEPS). Further up, where nobody can
	come close enough to see them, they are taken together, two and then four at
	a time (COARSER), or a tall column would cost several times what it does.

	It comes in from nothing over its first studs, so it has no cut end: start it
	a little inside whatever makes the light.

	A shaft is the same thing the other way up: light out of a lamp, at its
	strongest in the lamp and spreading and fading as it goes.

	── CHANGING ONE ────────────────────────────────────────────────────────────
	Nothing here runs by itself: no loop, no tween, no connection. Whoever made
	a mark keeps what it was handed back and calls the setters when its state
	changes: a few property writes then, and none in between.

	Nothing runs at require time.
]]

local LightMarks = {}

-- ── the ring ────────────────────────────────────────────────────────────────

-- Canvas pixels to a stud: fine enough that the edge is smooth to somebody standing on it.
local PIXELS = 50
--[[ How far over the floor the drawing lies: clear of the floor, so the two
     never flicker into each other, and high enough to show on a floor that is
     not quite flat. The part it is drawn on is this thick. ]]
local LIFT = 0.2
local PLATE = 0.05
-- Empty canvas left outside the ring's edge, so nothing is drawn on the plate's own.
local MARGIN = 0.5

-- The thin line inside the band: this far in from it, and this wide.
local LINE_GAP = 0.45
local LINE_WIDTH = 0.12
-- The ticks, standing inward from the thin line.
local TICK_WIDTH = 0.12
local TICK_LENGTH = 0.56
--[[ The glow inside the band, fading inward from this much of the band's own
     strength to none: this many rings of light, one inside the other, each the
     same step to the eye (EYE), and this wide all together. ]]
local GLOW_RINGS = 9
local GLOW_STRENGTH = 0.28
local GLOW_WIDTH = 1.8
--[[ An eye and a screen both make more of a little light than of a lot: light
     that is this power of an even fall looks like one. ]]
local EYE = 2.2

export type RingLook = {
	radius: number, -- the outer edge, in studs
	band: number, -- how wide the band is, inward from it
	color: Color3,
	clear: number, -- how see-through the band is
	ticks: number, -- how many ticks stand round it
}

-- A ring in the world, for the setters below. It goes with the part it is drawn on.
export type Ring = {
	gui: SurfaceGui,
	lines: { { stroke: UIStroke, strength: number } }, -- each as strong as this beside the band
	ticks: { Frame },
}

--[[ The invisible part a drawing lies on, its Front face up, the top of the
     drawing the way `toward` points. ]]
local function plate(name: string, size: Vector3, center: Vector3, toward: Vector3, lift: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	local at = center + Vector3.yAxis * (lift - PLATE / 2)
	part.CFrame = CFrame.lookAt(at, at + Vector3.yAxis, toward)
	return part
end

-- One round line in the drawing, its outer edge `outer` studs from the middle.
local function lineAt(gui: SurfaceGui, name: string, outer: number, width: number): UIStroke
	--[[ A stroke is drawn outside its frame's edge (BorderStrokePosition's
	     default, Outer), so the line's outer edge is the frame's plus the
	     stroke. The frame is a whole number of pixels and the stroke takes up
	     what is left, so that edge is where it was asked for to the last digit. ]]
	local half = math.round((outer - width) * PIXELS)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(half * 2, half * 2)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = outer * PIXELS - half
	stroke.Parent = frame
	frame.Parent = gui
	return stroke
end

--[[
	A ring of light on the floor at `center`, in `parent`, shown. `toward` is the
	flat way its first tick points.
]]
function LightMarks.ring(
	name: string,
	center: Vector3,
	toward: Vector3,
	look: RingLook,
	parent: Instance
): Ring
	local across = 2 * (look.radius + MARGIN)
	local part = plate(name, Vector3.new(across, across, PLATE), center, toward, LIFT)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Ring"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = 0 -- no limit
	gui.Active = false

	local inner = look.radius - look.band
	local line = inner - LINE_GAP
	local lines = {
		{ stroke = lineAt(gui, "Band", look.radius, look.band), strength = 1 },
		{ stroke = lineAt(gui, "Line", line, LINE_WIDTH), strength = 1 },
	}
	local width = GLOW_WIDTH / GLOW_RINGS
	for index = 1, GLOW_RINGS do
		table.insert(lines, {
			stroke = lineAt(gui, "Glow " .. index, inner - width * (index - 1), width),
			strength = GLOW_STRENGTH * (1 - (index - 1) / GLOW_RINGS) ^ EYE,
		})
	end
	local ticks = {}
	local reach = line - LINE_WIDTH - TICK_LENGTH / 2
	for index = 0, look.ticks - 1 do
		local bearing = index * math.pi * 2 / look.ticks
		local tick = Instance.new("Frame")
		tick.Name = "Tick"
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Position = UDim2.new(
			0.5,
			math.round(math.sin(bearing) * reach * PIXELS),
			0.5,
			-math.round(math.cos(bearing) * reach * PIXELS)
		)
		tick.Size = UDim2.fromOffset(TICK_WIDTH * PIXELS, TICK_LENGTH * PIXELS)
		tick.Rotation = math.deg(bearing)
		tick.BorderSizePixel = 0
		tick.Parent = gui
		table.insert(ticks, tick)
	end

	local ring = { gui = gui, lines = lines, ticks = ticks }
	LightMarks.colorRing(ring, look.color, look.clear)
	gui.Parent = part
	part.Parent = parent
	return ring
end

--[[ Gives a ring its color and, when `clear` is given, how see-through its band
     is. The rest of the ring follows the band. ]]
function LightMarks.colorRing(ring: Ring, color: Color3, clear: number?)
	for _, line in ring.lines do
		line.stroke.Color = color
		if clear then
			line.stroke.Transparency = 1 - (1 - clear) * line.strength
		end
	end
	for _, tick in ring.ticks do
		tick.BackgroundColor3 = color
		if clear then
			tick.BackgroundTransparency = clear
		end
	end
end

function LightMarks.showRing(ring: Ring, shown: boolean)
	ring.gui.Enabled = shown
end

-- ── a word on the ground ────────────────────────────────────────────────────

--[[ The canvas a word is drawn on, in pixels. Its height is under the 100 that
     text can be drawn at, so the letters fill it. ]]
local WORD_CANVAS = Vector2.new(270, 90)
-- A word may lie in a ring: this much higher, so the two drawings are never in one plane.
local WORD_LIFT = LIFT + 0.03

export type WordLook = {
	across: number, -- the studs it takes up, side to side
	deep: number, -- and from the foot of its letters to their top
	color: Color3,
	clear: number, -- how see-through the letters are
}

--[[
	One word lying on the floor, in `parent`, its middle at `center`, the right
	way up for somebody walking `toward` (flat).
]]
function LightMarks.word(text: string, center: Vector3, toward: Vector3, look: WordLook, parent: Instance)
	local part = plate("Word", Vector3.new(look.across, look.deep, PLATE), center, toward, WORD_LIFT)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Word"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = WORD_CANVAS
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = 0 -- no limit
	gui.Active = false
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.RichText = false
	label.TextColor3 = look.color
	label.TextTransparency = look.clear
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	part.Parent = parent
end

-- ── the column ──────────────────────────────────────────────────────────────

--[[ The steps a column's light rises in, from its edge (1) in to its middle, a
     beam each. All of them look the same size: with this many, about 3 percent
     of the whole, too little to show as a line. That is not the same share of
     the light (EYE): the steps at the edge are far fainter than those in the
     middle. ]]
local STEPS = 32
local SHAFT_STEPS = 28
-- A shaft is this much brighter than its color: a lamp's light is that dazzling near the lamp.
local SHAFT_BRIGHTNESS = 1.6
-- The middle of a column, this much of its width, has no steps in it.
local CORE = 0.15

--[[ From about `from` studs up only every second step is drawn, then every
     fourth, each as strong as the steps it stands in for. The change is made
     over the last stretch of the way there, this much of it (OVER). From the
     ground that far up is that far away, and the steps that are left are a few
     pixels wide at the most. ]]
local COARSER = table.freeze({
	table.freeze({ from = 16, every = 2 }),
	table.freeze({ from = 40, every = 4 }),
})
local OVER = 0.25

--[[ How much of what is behind it a beam covers, for how strong its color is.
     Light that only adds is right for white, and turns red and amber white too
     against a bright sky: so a white beam covers next to nothing, an orange one
     nearly all, a red one all of it. In the dark the two look alike. ]]
local COVER = 1.25
--[[ A column is cut into pieces about this long, and every beam of it at the
     same heights: how see-through a beam is is only read there, and runs
     straight between. What one beam hands over to another adds up only if both
     are read at the same places. ]]
local PIECE = 3.5
local PIECES_MIN = 10
local PIECES_MAX = 64

--[[ How the light falls away from the foot (0) to the top (1), with no step on
     the way: a column's whole for the first tenth; a shaft's as light that
     spreads does, most of it near the lamp. ]]
type Fall = { { number } }
local COLUMN_FALL: Fall = table.freeze({
	table.freeze({ 0, 1 }),
	table.freeze({ 0.1, 1 }),
	table.freeze({ 0.35, 0.8 }),
	table.freeze({ 0.6, 0.45 }),
	table.freeze({ 0.8, 0.18 }),
	table.freeze({ 1, 0 }),
})
local SHAFT_FALL: Fall = table.freeze({
	table.freeze({ 0, 1 }),
	table.freeze({ 0.12, 0.85 }),
	table.freeze({ 0.35, 0.55 }),
	table.freeze({ 0.55, 0.32 }),
	table.freeze({ 0.72, 0.14 }),
	table.freeze({ 0.86, 0.045 }),
	table.freeze({ 0.95, 0.01 }),
	table.freeze({ 1, 0 }),
})

--[[ A column in the world, for the setters below: each beam, how wide it is
     beside the column, and how far up the column it goes (1: all the way). ]]
export type Column = {
	beams: { { beam: Beam, across: number, reach: number } },
}

local function fallAt(fall: Fall, up: number): number
	local before = fall[1]
	for _, point in fall do
		if point[1] >= up then
			local span = point[1] - before[1]
			return if span > 0 then before[2] + (point[2] - before[2]) * (up - before[1]) / span else point[2]
		end
		before = point
	end
	return before[2]
end

-- How strong the light is from the edge in to a step of so many, out of 1 in the middle.
local function upTo(step: number, steps: number): number
	return (step / steps) ^ EYE
end

--[[ One way of drawing the steps: every so many of them, as far as `stop`. It
     begins to take over at `start` pieces up and is all there is from `from`. ]]
type Way = { every: number, start: number, from: number, stop: Attachment }

--[[ How strong one step's beam is so many pieces up, before the light falls
     away: what each way of drawing gives it, by how much of the column is drawn
     that way there. ]]
local function shareAt(ways: { Way }, step: number, steps: number, up: number): number
	local share = 0
	for index, way in ways do
		if step % way.every == 0 then
			local after = ways[index + 1]
			local come = if index > 1 then math.clamp((up - way.start) / (way.from - way.start), 0, 1) else 1
			local gone = if after
				then math.clamp((up - after.start) / (after.from - after.start), 0, 1)
				else 0
			share += (come - gone) * (upTo(step, steps) - upTo(step - way.every, steps))
		end
	end
	return share
end

--[[ A column's beams between `low` and `high`, in `low`'s parent, coming in from
     nothing over the first piece unless it starts `whole`. Neither colored nor
     given a width yet. ]]
local function build(low: Attachment, high: Attachment, steps: number, whole: boolean, fall: Fall): Column
	local span = high.WorldPosition - low.WorldPosition
	local length = span.Magnitude
	local pieces = math.clamp(math.round(length / PIECE), PIECES_MIN, PIECES_MAX)

	-- The heights every beam's strength is read at, in pieces: wherever anything about it turns.
	local turns: { [number]: boolean } = { [0] = true, [1] = true }
	for _, point in fall do
		turns[math.round(point[1] * pieces)] = true
	end

	local ways: { Way } = { { every = 1, start = 0, from = 0, stop = high } }
	for _, coarser in COARSER do
		-- A short column is drawn one way all through.
		if coarser.from < length * 0.8 then
			local from = math.max(math.round(coarser.from * pieces / length), 1)
			local start = from - math.max(math.round(from * OVER), 1)
			turns[start], turns[from] = true, true
			local stop = Instance.new("Attachment")
			stop.Name = "Every " .. coarser.every
			-- Parented first: without a parent a world position is taken as a local one.
			stop.Parent = low.Parent
			stop.WorldPosition = low.WorldPosition + span * (from / pieces)
			ways[#ways].stop = stop
			table.insert(ways, { every = coarser.every, start = start, from = from, stop = high })
		end
	end

	local beams = {}
	for step = 1, steps do
		-- As far up as the last way of drawing that has this step in it.
		local stop, reach = high, pieces
		for index, way in ways do
			if step % way.every ~= 0 then
				stop, reach = ways[index - 1].stop, way.from
				break
			end
		end
		local clear = {}
		for up = 0, reach do
			if turns[up] then
				local strength = shareAt(ways, step, steps, up) * fallAt(fall, up / pieces)
				if up == 0 and not whole then
					strength = 0
				end
				table.insert(clear, NumberSequenceKeypoint.new(up / reach, 1 - strength))
			end
		end

		local beam = Instance.new("Beam")
		beam.Name = "Step " .. step
		beam.Attachment0 = low
		beam.Attachment1 = stop
		beam.FaceCamera = true
		beam.Segments = reach
		beam.LightInfluence = 0
		beam.Transparency = NumberSequence.new(clear)
		beam.Parent = low.Parent
		-- Rounded off from the core to the edge, as a tube of light is seen from outside.
		local edge = math.acos(math.sqrt((step - 0.5) / steps)) * 2 / math.pi
		table.insert(beams, { beam = beam, across = CORE + (1 - CORE) * edge, reach = reach / pieces })
	end
	return { beams = beams }
end

--[[
	A column of light from `low` to `high`, in `low`'s parent, shown: `foot` studs
	wide at `low` and `top` at `high`, its light gone at those edges. Both
	attachments are already where they will stand: how far apart is read here.

	`steps` is for a thin one that nobody stands beside, which needs fewer.
]]
function LightMarks.column(
	low: Attachment,
	high: Attachment,
	color: Color3,
	foot: number,
	top: number,
	steps: number?
): Column
	local column = build(low, high, steps or STEPS, false, COLUMN_FALL)
	LightMarks.setColumn(column, color, foot, top)
	return column
end

--[[
	A shaft of light out of a lamp at `lamp`, `lens` studs wide there, to `far`,
	where it is `spread` wide and gone.
]]
function LightMarks.shaft(
	lamp: Attachment,
	far: Attachment,
	color: Color3,
	lens: number,
	spread: number
): Column
	local shaft = build(lamp, far, SHAFT_STEPS, true, SHAFT_FALL)
	LightMarks.setColumn(shaft, color, lens, spread)
	for _, layer in shaft.beams do
		layer.beam.Brightness = SHAFT_BRIGHTNESS
	end
	return shaft
end

function LightMarks.setColumn(column: Column, color: Color3, foot: number, top: number)
	local _, saturation = color:ToHSV()
	for _, layer in column.beams do
		layer.beam.Color = ColorSequence.new(color)
		layer.beam.LightEmission = 1 - math.min(COVER * saturation, 1)
		layer.beam.Width0 = foot * layer.across
		layer.beam.Width1 = (foot + (top - foot) * layer.reach) * layer.across
	end
end

function LightMarks.showColumn(column: Column, shown: boolean)
	for _, layer in column.beams do
		layer.beam.Enabled = shown
	end
end

return LightMarks
