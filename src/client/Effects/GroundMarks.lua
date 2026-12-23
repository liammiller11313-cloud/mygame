--!strict
--[[
	GroundMarks — the three circles of floor an ability can draw: a frozen one, a
	marked one and a healing one. AbilityEffects says when, and moves them.

	── THE OUTER EDGE IS THE RADIUS ────────────────────────────────────────────
	Every ring here is measured to its OUTER edge, and that edge is the radius
	the server sent. A team stands behind a frost field and outside an airstrike
	on the strength of these lines, so nothing flat reaches past it and nothing
	that matters is inside a wider, softer shape. What stands up (shards, pegs,
	signs) stands just inside the line.

	── A SHEET, NOT A PILE OF PARTS ────────────────────────────────────────────
	The lines are Frames on one invisible part lying on the floor. A ring of
	parts is thirty of them for a circle with corners; a ring here is one Frame,
	round at any size, and it glows in the dark because the sheet takes no light.
	What a flat line cannot do is be seen from the side, by somebody forty studs
	off with their eyes four studs up, and that is what the upright pieces are
	for.

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	Frost is twenty-one parts and one thin emitter for seven seconds, a strike
	ten parts for three, a heal thirteen and one emitter for half a second; and
	an ability is used once in minutes. All of it is on this screen only,
	collides with nothing and answers no ray.
]]

local GroundMarks = {}

-- Engine textures: they ship with every client and cannot fail to load.
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

--[[ The sheet's own pixels, across the whole circle. Enough for a line a hand
     wide to have a clean edge from where a survivor's eyes are. ]]
local CANVAS = 640

--[[ How far over the floor each sheet lies. Clear of the floor's own bumps, and
     never two at one height: a heal cast on ice would flicker through it. ]]
local FROST_UP = Vector3.new(0, 0.2, 0)
local STRIKE_UP = Vector3.new(0, 0.24, 0)
local PULSE_UP = Vector3.new(0, 0.28, 0)

local ICE = Color3.fromRGB(122, 196, 226)
local ICE_PALE = Color3.fromRGB(214, 238, 248)
--[[ The frozen floor itself. Deeper than the ice that stands on it, because two
     thirds of what is seen there is the street: in the sun a pale blue as thin
     as this is no color at all. ]]
local ICE_DEEP = Color3.fromRGB(58, 158, 212)

--[[ Cracks in the ice, as { around, out, around, out, wide }: from one point to
     another, each so many degrees round the circle and so much of the radius
     out, `wide` in studs. In from the rim, where the cold stopped, and thinner
     as they go. ]]
local CRACKS: { { number } } = {
	{ 359, 0.96, 0, 0.75, 0.42 },
	{ 0, 0.75, 0, 0.57, 0.32 },
	{ 0, 0.57, 2, 0.42, 0.22 },
	{ 0, 0.75, 15, 0.65, 0.24 },
	{ 33, 0.96, 28, 0.82, 0.42 },
	{ 28, 0.82, 35, 0.63, 0.32 },
	{ 35, 0.63, 25, 0.41, 0.22 },
	{ 88, 0.96, 92, 0.77, 0.42 },
	{ 92, 0.77, 84, 0.64, 0.32 },
	{ 84, 0.64, 85, 0.51, 0.22 },
	{ 92, 0.77, 75, 0.69, 0.24 },
	{ 125, 0.96, 121, 0.78, 0.42 },
	{ 121, 0.78, 114, 0.63, 0.32 },
	{ 114, 0.63, 110, 0.50, 0.22 },
	{ 153, 0.96, 156, 0.79, 0.42 },
	{ 156, 0.79, 157, 0.58, 0.32 },
	{ 157, 0.58, 148, 0.43, 0.22 },
	{ 156, 0.79, 142, 0.77, 0.24 },
	{ 201, 0.96, 193, 0.82, 0.42 },
	{ 193, 0.82, 188, 0.68, 0.32 },
	{ 188, 0.68, 177, 0.49, 0.22 },
	{ 235, 0.96, 244, 0.83, 0.42 },
	{ 244, 0.83, 241, 0.63, 0.32 },
	{ 241, 0.63, 240, 0.45, 0.22 },
	{ 244, 0.83, 229, 0.78, 0.24 },
	{ 273, 0.96, 269, 0.74, 0.42 },
	{ 269, 0.74, 275, 0.60, 0.32 },
	{ 275, 0.60, 269, 0.46, 0.22 },
	{ 312, 0.96, 319, 0.81, 0.42 },
	{ 319, 0.81, 320, 0.64, 0.32 },
	{ 320, 0.64, 313, 0.45, 0.22 },
	{ 319, 0.81, 305, 0.76, 0.24 },
}

--[[ The shards, as { around, in, tall, wide, lean, turn }: degrees round the
     circle, studs inside the rim, studs tall and wide, degrees leaning out, and
     degrees turned about itself. In pairs, a tall one and a small one beside it. ]]
local SHARDS: { { number } } = {
	{ 358, 1.7, 5, 1.8, 20, 303 },
	{ 3, 1.1, 2, 1.3, 33, 328 },
	{ 38, 1.4, 3.4, 1.9, 8, 312 },
	{ 42, 1.8, 1.2, 1.4, 20, 298 },
	{ 75, 1.5, 3.2, 2.2, 10, 300 },
	{ 79, 1.3, 1.4, 1.7, 34, 78 },
	{ 104, 1.6, 3.6, 2.4, 10, 322 },
	{ 100, 1.8, 1.6, 1.8, 16, 215 },
	{ 135, 1.2, 3.4, 2.4, 19, 200 },
	{ 139, 2.6, 1.5, 1.7, 30, 89 },
	{ 189, 1.4, 5, 1.9, 18, 315 },
	{ 185, 2.7, 2, 1.4, 14, 35 },
	{ 211, 1.1, 4.1, 1.8, 13, 271 },
	{ 208, 1.3, 1.8, 1.3, 24, 336 },
	{ 257, 1.5, 4.2, 2.8, 22, 9 },
	{ 261, 2.3, 2.2, 2, 14, 306 },
	{ 291, 1.3, 4.1, 2.5, 9, 38 },
	{ 295, 2.4, 2.1, 1.8, 18, 174 },
	{ 321, 1.7, 4.5, 2.8, 14, 15 },
	{ 325, 2.2, 1.9, 2, 32, 6 },
}

-- How see-through the frozen floor is. The dead still have to be shot on it.
local FROST_CLEAR = 0.62

--[[ And the marked one, at the bright end of its beat. The lines say how far it
     reaches; only the red under somebody's own boots says they are in it. ]]
local STRIKE_CLEAR = 0.5

-- The strike's ticks round its ring, and the pegs that stand between them.
local TICKS = 24
local PEGS = 8

-- The plus signs that run out with the heal.
local SIGNS = 6

export type Sheet = { part: BasePart, gui: SurfaceGui, radius: number }

local function decorate(part: BasePart, parent: Instance)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
end

-- ── drawing on a sheet ──────────────────────────────────────────────────────

function GroundMarks.sheet(parent: Instance, center: Vector3, radius: number): Sheet
	local part = Instance.new("Part")
	part.Name = "FL_GroundMark"
	part.Size = Vector3.new(radius * 2, 0.05, radius * 2)
	part.CFrame = CFrame.new(center)
	part.Transparency = 1

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	-- A fixed canvas, so the drawing grows with the part when the part is tweened.
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(CANVAS, CANVAS)
	gui.LightInfluence = 0
	-- It takes no click and no tap from whoever is shooting across it.
	gui.Active = false
	gui.Parent = part
	decorate(part, parent)
	return { part = part, gui = gui, radius = radius }
end

--[[ A ring whose outer edge is `share` of the radius and whose line is `wide`
     studs. The stroke lies outside its Frame, so the Frame is that much smaller. ]]
function GroundMarks.ring(
	sheet: Sheet,
	share: number,
	wide: number,
	color: Color3,
	clear: number
): (Frame, UIStroke)
	local line = math.max(wide * CANVAS / (sheet.radius * 2), 1)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(share, -2 * line, share, -2 * line)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = line
	stroke.Transparency = clear
	stroke.Parent = frame
	frame.Parent = sheet.gui
	return frame, stroke
end

-- The whole circle, edge to edge, in one see-through color.
function GroundMarks.fill(sheet: Sheet, color: Color3, clear: number): Frame
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = clear
	frame.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = frame
	frame.Parent = sheet.gui
	return frame
end

--[[ A straight line between two points of the circle, each `around` degrees and
     `out` as a share of the radius. ]]
function GroundMarks.line(
	sheet: Sheet,
	around0: number,
	out0: number,
	around1: number,
	out1: number,
	wide: number,
	color: Color3,
	clear: number
): Frame
	local a0, a1 = math.rad(around0), math.rad(around1)
	local from = Vector2.new(math.cos(a0), math.sin(a0)) * out0 * 0.5
	local to = Vector2.new(math.cos(a1), math.sin(a1)) * out1 * 0.5
	local along = to - from
	local middle = (from + to) * 0.5
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5 + middle.X, 0.5 + middle.Y)
	frame.Size = UDim2.fromOffset(along.Magnitude * CANVAS, math.max(wide * CANVAS / (sheet.radius * 2), 1))
	frame.Rotation = math.deg(math.atan2(along.Y, along.X))
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = clear
	frame.BorderSizePixel = 0
	frame.Parent = sheet.gui
	return frame
end

-- ── the three marks ─────────────────────────────────────────────────────────

export type Shard = { part: BasePart, up: CFrame, down: CFrame }

export type Frost = {
	-- The cold itself, edge to edge, and what else is drawn on it.
	floor: Frame,
	lines: { Instance },
	shards: { Shard },
	breath: ParticleEmitter,
}

--[[ The frost: the cold floor, a paler rim with cracks running in from it, and
     shards standing round the edge. Each shard comes with where it stands and
     where it is when the floor has swallowed it. ]]
function GroundMarks.frost(parent: Instance, center: Vector3, radius: number): Frost
	local sheet = GroundMarks.sheet(parent, center + FROST_UP, radius)
	local floor = GroundMarks.fill(sheet, ICE_DEEP, FROST_CLEAR)
	local lines: { Instance } = {}
	local _, rim = GroundMarks.ring(sheet, 1, 0.8, ICE_PALE, 0.1)
	local _, second = GroundMarks.ring(sheet, 0.94, 0.25, ICE_PALE, 0.5)
	table.insert(lines, rim)
	table.insert(lines, second)
	for _, row in CRACKS do
		table.insert(lines, GroundMarks.line(sheet, row[1], row[2], row[3], row[4], row[5], ICE_PALE, 0.25))
	end

	local shards: { Shard } = {}
	for index, row in SHARDS do
		local tall, wide = row[3], row[4]
		local part = Instance.new("CornerWedgePart")
		part.Name = "Shard"
		part.Size = Vector3.new(wide, tall, wide)
		-- The tall one of a pair is ice and takes the light; the small one is lit.
		part.Material = if index % 2 == 1 then Enum.Material.Ice else Enum.Material.Neon
		part.Color = if index % 2 == 1 then ICE:Lerp(ICE_PALE, 0.35) else ICE:Lerp(ICE_PALE, 0.5)
		part.Transparency = if index % 2 == 1 then 0.08 else 0.25
		local foot = CFrame.new(center)
			* CFrame.Angles(0, math.rad(row[1]), 0)
			* CFrame.new(0, 0, -(radius - row[2]))
			* CFrame.Angles(math.rad(-row[5]), math.rad(row[6]), 0)
		local up = foot * CFrame.new(0, tall * 0.42, 0)
		part.CFrame = up
		decorate(part, parent)
		table.insert(shards, { part = part, up = up, down = foot * CFrame.new(0, -tall * 0.6, 0) })
	end

	-- Cold air lying on it. Low, slow, and thinner than anything behind it.
	local breath = Instance.new("ParticleEmitter")
	breath.Name = "Breath"
	breath.Texture = SMOKE_TEXTURE
	breath.Color = ColorSequence.new(ICE_PALE)
	breath.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2),
		NumberSequenceKeypoint.new(1, 6),
	})
	breath.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
	breath.Lifetime = NumberRange.new(1.5, 2.5)
	breath.Rate = 9
	breath.Speed = NumberRange.new(0.4, 1.4)
	breath.SpreadAngle = Vector2.new(70, 70)
	breath.LightInfluence = 0.5
	-- Out of the sheet's own top.
	breath.Parent = sheet.part
	return { floor = floor, lines = lines, shards = shards, breath = breath }
end

export type Strike = {
	-- The red floor and its rim that beat, the ring that closes in, and the light over it.
	floor: Frame,
	beat: UIStroke,
	clock: Frame,
	column: BasePart,
}

--[[ The strike: a red floor, edge to edge, in a ring with ticks and cross hairs,
     pegs that carry the ring up to where somebody can see it from the side, a
     column of light for whoever cannot see the floor at all, and a second ring
     for the caller to close. ]]
function GroundMarks.strike(parent: Instance, center: Vector3, radius: number, color: Color3): Strike
	local sheet = GroundMarks.sheet(parent, center + STRIKE_UP, radius)
	local floor = GroundMarks.fill(sheet, color, STRIKE_CLEAR)
	local _, beat = GroundMarks.ring(sheet, 1, 0.7, color, 0.05)
	GroundMarks.ring(sheet, 0.5, 0.22, color, 0.35)
	for quarter = 0, 3 do
		GroundMarks.line(sheet, quarter * 90, 0.12, quarter * 90, 0.82, 0.3, color, 0.15)
	end
	for tick = 0, TICKS - 1 do
		local around = tick * 360 / TICKS
		local deep = if tick % (TICKS / 4) == 0 then 0.8 else 0.89
		GroundMarks.line(sheet, around, deep, around, 0.96, 0.3, color, 0.15)
	end
	local clock = GroundMarks.ring(sheet, 1, 0.4, color:Lerp(Color3.new(1, 1, 1), 0.45), 0.1)

	for peg = 0, PEGS - 1 do
		local part = Instance.new("Part")
		part.Name = "Peg"
		part.Size = Vector3.new(0.35, 1.5, 0.35)
		part.Color = color
		part.Material = Enum.Material.Neon
		part.CFrame = CFrame.new(center)
			* CFrame.Angles(0, math.rad((peg + 0.5) * 360 / PEGS), 0)
			* CFrame.new(0, 0.75, -(radius - 0.35))
		decorate(part, parent)
	end

	local column = Instance.new("Part")
	column.Name = "FL_StrikeColumn"
	column.Shape = Enum.PartType.Cylinder
	column.Size = Vector3.new(90, radius * 0.5, radius * 0.5)
	column.CFrame = CFrame.new(center + Vector3.new(0, 45, 0)) * CFrame.Angles(0, 0, math.rad(90))
	column.Color = color
	column.Material = Enum.Material.Neon
	column.Transparency = 0.93
	decorate(column, parent)
	return { floor = floor, beat = beat, clock = clock, column = column }
end

export type Pulse = {
	sheet: BasePart,
	-- What has to fade, and the upright signs with where each one ends up.
	fades: { Instance },
	signs: { { part: BasePart, ends: CFrame } },
	motes: ParticleEmitter,
}

--[[ The heal: a ring, a fainter one inside it, and plus signs standing up in
     front of it, because a ring on the floor is a hairline to somebody it is
     running towards. Drawn for the full radius with the signs at `share` of it;
     the caller lays the sheet as small and lets both grow. ]]
function GroundMarks.pulse(
	parent: Instance,
	center: Vector3,
	radius: number,
	share: number,
	color: Color3
): Pulse
	local sheet = GroundMarks.sheet(parent, center + PULSE_UP, radius)
	local fades: { Instance } = {}
	local _, outer = GroundMarks.ring(sheet, 1, 1.1, color, 0.1)
	local _, inner = GroundMarks.ring(sheet, 0.86, 0.45, color, 0.45)
	table.insert(fades, outer)
	table.insert(fades, inner)

	local signs = {}
	for sign = 0, SIGNS - 1 do
		local spoke = CFrame.new(center) * CFrame.Angles(0, math.rad((sign + 0.5) * 360 / SIGNS), 0)
		local starts = spoke * CFrame.new(0, 1, -radius * share * 0.9)
		local ends = spoke * CFrame.new(0, 1.7, -radius * 0.93)
		-- One bar a little deeper than the other, so no two faces share a plane.
		for _, size in { Vector3.new(0.36, 1.4, 0.16), Vector3.new(1.4, 0.36, 0.22) } do
			local bar = Instance.new("Part")
			bar.Name = "Sign"
			bar.Size = size
			bar.Color = color
			bar.Material = Enum.Material.Neon
			bar.Transparency = 0.1
			bar.CFrame = starts
			decorate(bar, parent)
			table.insert(fades, bar)
			table.insert(signs, { part = bar, ends = ends })
		end
	end

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Texture = SPARK_TEXTURE
	motes.Color = ColorSequence.new(color)
	motes.Size = NumberSequence.new(0.45, 0.1)
	motes.Transparency = NumberSequence.new(0.1, 1)
	motes.Lifetime = NumberRange.new(0.5, 0.9)
	motes.Speed = NumberRange.new(3, 6)
	motes.SpreadAngle = Vector2.new(15, 15)
	motes.LightEmission = 0.6
	motes.LightInfluence = 0
	motes.Rate = 60
	motes.Parent = sheet.part
	return { sheet = sheet.part, fades = fades, signs = signs, motes = motes }
end

return GroundMarks
