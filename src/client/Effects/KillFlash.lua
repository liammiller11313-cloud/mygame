--!strict
--[[
	KillFlash — the light of a killing blow, where bodies stay whole.

	With GoreConfig.Ceiling at "Teen" nothing comes off a body, so a kill has to be felt
	some other way: in how the body is thrown, which is the server's (GoreConfig.Throw),
	and in one bright thing at the place it was hit, which is this file's:

	  a slash   a blade's, along the swing: white in the middle, orange at the rim, thin
	            toward both ends. A finisher's is bigger and crossed by a second one
	  a ring    a blunt weapon's, flying open across the blow, with dust
	  a pop     a headshot's, white and then orange, with a few sparks
	  dust      what a body raises that is thrown by a shotgun up close, or lands hard

	GoreController says which and where. How big, how long and in what colors is
	GoreConfig.Blow's.

	── A FIXED NUMBER ──────────────────────────────────────────────────────────
	Everything is made once, a few of each for the device, and the oldest is used again:
	nothing is built in a fight, and a crowd that dies at once gets a handful of these and
	not one each. With nothing on the screen there is nothing to step.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	A slash and a ring stand there whole and only fade, and a pop does not light the room.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GoreConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.GoreConfig)

local BLOW = GoreConfig.Blow

local SOFT_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

-- What a curve needs for a half circle: four thirds of its radius, at both ends.
local HALF_CIRCLE = 4 / 3

-- The rim of a slash and of a ring, and the white inside it, as shares of their width.
local WHITE = 0.36

--[[ How see-through the light is on its way out, made once: a NumberSequence for each step
     and none in a frame. ]]
local FADE_STEPS = 6
local EDGE_FADE: { NumberSequence } = {}
local CORE_FADE: { NumberSequence } = {}
for step = 0, FADE_STEPS do
	local gone = step / FADE_STEPS
	EDGE_FADE[step] = NumberSequence.new(0.2 + 0.8 * gone)
	CORE_FADE[step] = NumberSequence.new(gone * gone)
end

-- Two slashes of one finisher do not strike at once, and a pop never follows a pop closer.
local CROSS_AFTER = 0.045
local POP_GAP = 0.07

type Flash = {
	part: Part,
	beams: { Beam }, -- the rim's two and the white's two
	ends: { Attachment }, -- a slash's three, or the two of a ring
	live: boolean,
	from: number, -- when it starts, which may be a moment from now
	wide: number,
	size: number,
	shown: number, -- the fade step it is drawn at
}

type Burst = {
	part: Part,
	glow: ParticleEmitter,
	star: ParticleEmitter,
	sparks: ParticleEmitter,
	dust: ParticleEmitter,
	lamp: PointLight?,
	litUntil: number,
}

local KillFlash = {}

local slashes: { Flash } = {}
local rings: { Flash } = {}
local bursts: { Burst } = {}
local slashCursor, ringCursor, burstCursor = 0, 0, 0
local running = 0 -- slashes, rings and lamps still on
local still = false
local share = 1 -- of the particles
local lastPop = -math.huge

-- ── made once ───────────────────────────────────────────────────────────────

local function newPart(parent: Instance, name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Transparency = 1
	part.Size = Vector3.new(0.4, 0.4, 0.4)
	part.Parent = parent
	return part
end

local function newBeam(part: Part, from: Attachment, to: Attachment, core: boolean): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(if core then BLOW.Core else BLOW.Edge)
	beam.Transparency = if core then CORE_FADE[0] else EDGE_FADE[0]
	beam.LightEmission = if core then 1 else 0.8
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 10
	-- In front of the body it is on, and the white in front of the rim.
	beam.ZOffset = if core then 1.3 else 1.1
	beam.Enabled = false
	beam.Parent = part
	return beam
end

local function newEnd(part: Part): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Parent = part
	return attachment
end

local function newFlash(parent: Instance, name: string, count: number): Flash
	local part = newPart(parent, name)
	local ends: { Attachment } = {}
	for index = 1, count do
		ends[index] = newEnd(part)
	end
	local last = ends[count]
	-- A slash goes over its middle, and a ring is two halves between the same two ends.
	local middle = if count > 2 then ends[2] else last
	local second = if count > 2 then ends[2] else ends[1] -- where the other two beams start
	return {
		part = part,
		beams = {
			newBeam(part, ends[1], middle, false),
			newBeam(part, second, last, false),
			newBeam(part, ends[1], middle, true),
			newBeam(part, second, last, true),
		},
		ends = ends,
		live = false,
		from = 0,
		wide = 0,
		size = 0,
		shown = -1,
	}
end

local function newEmitter(part: Part, name: string, texture: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Parent = part
	return emitter
end

local function newBurst(parent: Instance, lit: boolean): Burst
	local part = newPart(parent, "FL_KillPop")

	-- One soft spot of orange light, and in the middle of it a white star.
	local glow = newEmitter(part, "Glow", SOFT_TEXTURE)
	glow.Color = ColorSequence.new(BLOW.Edge:Lerp(BLOW.Core, 0.35), BLOW.Edge)
	glow.LightEmission = 1
	glow.LightInfluence = 0
	glow.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, BLOW.PopSize * 0.55),
		NumberSequenceKeypoint.new(0.35, BLOW.PopSize),
		NumberSequenceKeypoint.new(1, BLOW.PopSize * 0.6),
	})
	glow.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	glow.Lifetime = NumberRange.new(BLOW.PopTime * 0.9, BLOW.PopTime)
	glow.Speed = NumberRange.new(0)
	glow.Rotation = NumberRange.new(0, 360)
	glow.ZOffset = 1.2

	local star = newEmitter(part, "Star", SPARK_TEXTURE)
	star.Color = ColorSequence.new(BLOW.Core)
	star.LightEmission = 1
	star.LightInfluence = 0
	star.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, BLOW.PopSize * 0.9),
		NumberSequenceKeypoint.new(0.4, BLOW.PopSize * 1.15),
		NumberSequenceKeypoint.new(1, 0),
	})
	star.Lifetime = NumberRange.new(BLOW.PopTime * 0.75, BLOW.PopTime * 0.85)
	star.Speed = NumberRange.new(0)
	star.Rotation = NumberRange.new(-20, 20)
	star.ZOffset = 1.4

	local sparks = newEmitter(part, "Sparks", SPARK_TEXTURE)
	sparks.Color = ColorSequence.new(BLOW.Core, BLOW.Edge)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	-- Pulled out along their flight, which is where this orientation lays the picture's WIDTH.
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Squash = NumberSequence.new(-1.6, 0)
	sparks.Size = NumberSequence.new(0.34, 0)
	sparks.Lifetime = NumberRange.new(0.14, 0.3)
	sparks.Speed = NumberRange.new(14, 34)
	sparks.SpreadAngle = Vector2.new(48, 48)
	sparks.Drag = 4
	sparks.Acceleration = Vector3.new(0, -50, 0)
	sparks.ZOffset = 1

	local dust = newEmitter(part, "Dust", SOFT_TEXTURE)
	dust.Color = ColorSequence.new(BLOW.Dust)
	dust.LightInfluence = 0.9
	dust.Size = NumberSequence.new(0.7, 2.3)
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(0.3, 0.55)
	dust.Speed = NumberRange.new(5, 13)
	dust.SpreadAngle = Vector2.new(75, 75)
	dust.Drag = 6
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-60, 60)

	local lamp: PointLight? = nil
	if lit then
		local light = Instance.new("PointLight")
		light.Color = BLOW.Edge:Lerp(BLOW.Core, 0.4)
		light.Range = BLOW.LampRange
		light.Brightness = 2.4
		light.Shadows = false
		light.Enabled = false
		light.Parent = part
		lamp = light
	end
	return { part = part, glow = glow, star = star, sparks = sparks, dust = dust, lamp = lamp, litUntil = 0 }
end

function KillFlash.build(parent: Instance, device: string)
	local count = BLOW.Pool[device] or BLOW.Pool.Mobile
	local lamps = BLOW.Lamps[device] or 0
	table.clear(slashes)
	table.clear(rings)
	table.clear(bursts)
	for index = 1, count do
		slashes[index] = newFlash(parent, "FL_Slash", 3)
		rings[index] = newFlash(parent, "FL_Ring", 2)
		bursts[index] = newBurst(parent, index <= lamps)
	end
	slashCursor, ringCursor, burstCursor = 0, 0, 0
	running = 0
end

-- `value` is EFFECT QUALITY's and the device's, as for the blood.
function KillFlash.setShare(value: number)
	share = value
end

function KillFlash.setStill(value: boolean)
	still = value
end

-- ── one of each ─────────────────────────────────────────────────────────────

local function begin(flash: Flash, at: CFrame, size: number, wide: number, wait: number)
	if not flash.live then
		flash.live = true
		running += 1
	end
	flash.part.CFrame = at
	flash.size = size
	flash.wide = wide
	flash.from = os.clock() + wait
	flash.shown = -1
	for _, beam in flash.beams do
		beam.Enabled = false
	end
end

local function slashAt(at: CFrame, long: number, wait: number)
	slashCursor = slashCursor % #slashes + 1
	local flash = slashes[slashCursor]
	begin(flash, at, long, BLOW.SlashWide * long / BLOW.SlashLong, wait)
	local half = long / 2
	local bow = BLOW.SlashBow * long / BLOW.SlashLong
	-- An arc over its middle: how steep it starts, and as long a pull at every end.
	local lean = math.atan2(bow * 2, half)
	flash.ends[1].CFrame = CFrame.new(-half, 0, 0) * CFrame.Angles(0, 0, lean)
	flash.ends[2].CFrame = CFrame.new(0, bow, 0)
	flash.ends[3].CFrame = CFrame.new(half, 0, 0) * CFrame.Angles(0, 0, -lean)
	for _, beam in flash.beams do
		beam.CurveSize0, beam.CurveSize1 = half / 3, half / 3
	end
end

local function nextBurst(at: CFrame): Burst
	burstCursor = burstCursor % #bursts + 1
	local node = bursts[burstCursor]
	node.part.CFrame = at
	return node
end

local function some(count: number): number
	return math.max(math.floor(count * share + 0.5), 1)
end

-- A place that looks along `way`, whichever way that is.
local function facing(at: Vector3, way: Vector3): CFrame
	return CFrame.lookAt(at, at + way, if math.abs(way.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis)
end

--[[ A blade went through here along `across`. `way` is the blow's, and `short` a knife's,
     which is half as long and steeper. ]]
function KillFlash.slash(at: Vector3, across: Vector3, way: Vector3, big: boolean, short: boolean)
	if #slashes == 0 then
		return
	end
	local long = BLOW.SlashLong * (if big then BLOW.Finisher else 1) * (if short then 0.6 else 1)
	local rise = BLOW.SlashRise * (if short then 2 else 1)
	local along = (across + Vector3.yAxis * rise).Unit
	local up = way:Cross(along)
	if up.Magnitude < 0.1 then
		up = Vector3.yAxis
	end
	up = if up.Y < 0 then -up.Unit else up.Unit
	slashAt(CFrame.fromMatrix(at, along, (up - along * up:Dot(along)).Unit), long, 0)
	if big then
		local down = (across - Vector3.yAxis * rise * 1.5).Unit
		slashAt(
			CFrame.fromMatrix(at, down, (up - down * up:Dot(down)).Unit),
			long * 0.8,
			if still then 0 else CROSS_AFTER
		)
	end
	local node = nextBurst(facing(at, along))
	node.sparks:Emit(some(if big then 12 else 7))
end

-- Something heavy hit here, going `way`.
function KillFlash.ring(at: Vector3, way: Vector3, big: boolean)
	if #rings == 0 then
		return
	end
	ringCursor = ringCursor % #rings + 1
	begin(
		rings[ringCursor],
		facing(at, way),
		BLOW.RingWide / 2 * (if big then BLOW.Finisher else 1),
		BLOW.RingThick,
		0
	)
	local node = nextBurst(facing(at, way))
	node.dust:Emit(some(if big then 9 else 6))
	node.sparks:Emit(some(if big then 8 else 4))
end

-- A headshot. `back` is the way the light flies off, which is toward whoever fired.
function KillFlash.pop(at: Vector3, back: Vector3)
	local now = os.clock()
	if #bursts == 0 or now - lastPop < POP_GAP then
		return
	end
	lastPop = now
	local node = nextBurst(facing(at, back))
	node.glow:Emit(1)
	node.star:Emit(1)
	node.sparks:Emit(some(9))
	local lamp = node.lamp
	if lamp and not still then
		if node.litUntil <= 0 then
			running += 1
		end
		node.litUntil = now + BLOW.PopTime
		lamp.Enabled = true
	end
end

function KillFlash.dust(at: Vector3, way: Vector3, count: number)
	if #bursts > 0 then
		nextBurst(facing(at, way)).dust:Emit(some(count))
	end
end

-- ── every frame ─────────────────────────────────────────────────────────────

local function finish(flash: Flash)
	flash.live = false
	running -= 1
	for _, beam in flash.beams do
		beam.Enabled = false
	end
end

local function fade(flash: Flash, gone: number)
	local step = math.clamp(math.floor(gone * FADE_STEPS + 0.5), 0, FADE_STEPS)
	if step ~= flash.shown then
		flash.shown = step
		for index, beam in flash.beams do
			beam.Transparency = if index > 2 then CORE_FADE[step] else EDGE_FADE[step]
			beam.Enabled = true
		end
	end
end

local function stepSlash(flash: Flash, now: number)
	local t = (now - flash.from) / BLOW.SlashTime
	if t < 0 then
		return
	elseif t >= 1 then
		finish(flash)
		return
	end
	-- It is drawn from the end the blade came from, and gets thin as it goes.
	local first, second = 1, 1
	if not still then
		local left = 1 - math.clamp((t - 0.35) / 0.65, 0, 1) ^ 2
		first = math.clamp(0.4 + t / 0.12, 0, 1) * left
		second = math.clamp((t - 0.06) / 0.14, 0, 1) * left
	end
	for index, beam in flash.beams do
		local wide = flash.wide * (if index > 2 then WHITE else 1)
		if index % 2 == 1 then
			beam.Width0, beam.Width1 = 0, wide * first
		else
			beam.Width0, beam.Width1 = wide * second, 0
		end
	end
	fade(flash, math.clamp((t - 0.45) / 0.55, 0, 1))
end

local function stepRing(flash: Flash, now: number)
	local t = (now - flash.from) / BLOW.RingTime
	if t < 0 then
		return
	elseif t >= 1 then
		finish(flash)
		return
	end
	local grown = if still then 1 else 1 - (1 - t) ^ 3
	local radius = flash.size * (0.25 + 0.75 * grown)
	flash.ends[1].CFrame = CFrame.new(-radius, 0, 0) * CFrame.Angles(0, 0, math.pi / 2)
	flash.ends[2].CFrame = CFrame.new(radius, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2)
	for index, beam in flash.beams do
		local wide = flash.wide * (if index > 2 then WHITE else 1) * (if still then 1 else 1 - 0.75 * t)
		beam.Width0, beam.Width1 = wide, wide
		-- One half goes over the top and the other, pulled the other way, under it.
		local pull = radius * HALF_CIRCLE * (if index % 2 == 1 then 1 else -1)
		beam.CurveSize0, beam.CurveSize1 = pull, pull
	end
	fade(flash, math.clamp((t - 0.3) / 0.7, 0, 1))
end

function KillFlash.step(now: number)
	if running <= 0 then
		return
	end
	for _, flash in slashes do
		if flash.live then
			stepSlash(flash, now)
		end
	end
	for _, flash in rings do
		if flash.live then
			stepRing(flash, now)
		end
	end
	for _, node in bursts do
		if node.litUntil > 0 and now >= node.litUntil then
			node.litUntil = 0
			running -= 1
			if node.lamp then
				node.lamp.Enabled = false
			end
		end
	end
end

-- How many are on the screen, and how many there will ever be, for a test.
function KillFlash.counts(): { live: number, made: number }
	return { live = running, made = #slashes + #rings + #bursts }
end

return KillFlash
