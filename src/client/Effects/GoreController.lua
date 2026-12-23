--!nonstrict
--[[
	GoreController — the client half of the payoff.

	GoreService owns everything four players have to agree on: the bodies, what comes
	off them, how they fall, how long they lie there. It owns none of the decoration,
	because decoration is an order of magnitude cheaper drawn locally and nobody has to
	agree on it. So a kill arrives here as ONE GoreEvent packet, and this file says what
	is drawn for it:

	  in the air     blood out of the far side of the body, the way the shot went, and
	                 some of it back at whoever fired (below)
	  on the world   splats, runs, drops, and a pool once the body lies still (GoreMarks)
	  on the body    bullet holes, and both ends of what came off (GoreWounds)
	  loose          meat (GoreMeat)
	  a body going   sinking and fading, or burnt black (GoreLeaving)

	── WHAT DID IT ─────────────────────────────────────────────────────────────
	The packet names its cause, and GoreConfig.Cause says what that looks like: a pistol
	leaves a small hole and a short splat, a rifle a small one in front, a big one behind
	and a long splat, a shotgun five holes and a broad one, a blade a clean cut, fire no
	blood at all. A packet without a cause is from a server that does not know them, and
	is read by its level as it always was.

	── THE SEED IS THE POINT ───────────────────────────────────────────────────
	None of this is replicated. Every client in range feeds the same seed to Random.new()
	against the same world, so four players see the same splat on the same wall for the
	price of one packet.

	── ONE PALETTE ─────────────────────────────────────────────────────────────
	Every color here comes from GoreConfig.palette(), by way of GoreShapes.Ink. Blood is
	red or green by one word in that file, and no color of its own hides in this one.

	── WHAT THIS FILE DELIBERATELY DOES NOT DO ─────────────────────────────────
	  * hit-stop — CameraController listens to GoreEvent itself and owns the
	    freeze; doing it here as well would double the effect on every kill
	  * bodies, limbs, corpse lifetimes — all server-owned
	  * screen blood, WHEN OverlayController is present. It already spawns
	    droplets from DamageTaken using the same GoreConfig.ScreenBlood numbers,
	    so this controller routes through it and only builds its own droplet
	    layer if that controller is missing. See :screenBlood below.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	A horde dying to an auto shotgun hammers this file harder than anything else
	in the project, so:
	  * rings everywhere, sized by the device (GoreConfig.Slots) and built once, a few
	    slots a frame. Nothing is made when somebody is shot.
	  * what a blast in a crowd asks for is spread over a few frames (GoreMarks.after).
	  * anything past GoreConfig.Budget.CullDistance is dropped before it costs
	    an instance, a raycast or a property write.
	  * ONE Heartbeat connection. What flies or is attached to something that moves is
	    looked at every frame; growing, drying and settling twenty times a second.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GoreConfig = require(Shared.Config.GoreConfig)
local Device = require(Shared.Util.Device)
local Registry = require(Shared.Util.Registry)

local GoreLeaving = require(script.Parent.GoreLeaving)
local GoreMarks = require(script.Parent.GoreMarks)
local GoreMeat = require(script.Parent.GoreMeat)
local GoreShapes = require(script.Parent.GoreShapes)
local GoreWounds = require(script.Parent.GoreWounds)

--[[ For the screen-blood droplets: they lay out in offsets, so they have to be
     sized in the same reference pixels the rest of the interface uses. ]]
local ScaleLayer = require(script.Parent.Parent.UI.ScaleLayer)
local SafeArea = require(script.Parent.Parent.UI.SafeArea)
local UiMotion = require(script.Parent.Parent.UI.UiMotion)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BLOOD = GoreConfig.Blood
local BUDGET = GoreConfig.Budget
local CAUSES = GoreConfig.Cause
local FIRE = GoreConfig.Fire
local SCREEN = GoreConfig.ScreenBlood
local INK = GoreShapes.Ink
local LEVEL = Enums.GoreLevel

--[[ What this machine can draw. Read again in init, and whenever Device changes its mind:
     at module scope the camera may not exist yet, and Device answers with the phone's
     share rather than guessing upward. ]]
local budget = GoreConfig.budgetFor(Device.get())

--[[ The two inputs to particleScale, kept separately because either can move
     on its own: the player changes the quality setting, or Device revises its
     answer once the camera exists. Multiplying them at the point of change and
     keeping only the product meant whichever moved second silently discarded
     the other. ]]
local qualityScale = 1
local particleScale = budget.particles

local SWEEP_HZ = 20
local SWEEP_INTERVAL = 1 / SWEEP_HZ

--[[ How far off each thing stops being worth drawing, in studs as the eye measures them: a
     body through a scope counts as near as it looks. The spray and one splat go all the
     way to BUDGET.CullDistance. ]]
local CUTS_WITHIN = 170
local MEAT_WITHIN = 120
local FINE_WITHIN = 90

--[[ How thick a body is along a shot when its own part cannot say, and never more than
     this: the spray leaves the far side of it, not the far side of a Tank's reach. ]]
local BODY_DEPTH = 1.1
local BODY_DEPTH_MOST = 3.2

--[[ How long the client waits for a dead body to lie still before it gives up on its pool.
     The server stops one that is still rocking after six seconds. ]]
local FALLING_MOST = 30

-- Two explosions this close together are one, and leave one black mark.
local SCORCH_GAP = 0.6
local SCORCH_NEAR = 14

--[[ How far under the middle of a body that lies still its floor may be, over half of what
     the body itself measures: it may lie on another one, and a Tank's back is high. ]]
local FLOOR_NEAR = 4.4
local FLOOR_UNDER = 2.8
-- A trunk that burst is hidden where it stood, and that is chest high on somebody big.
local FLOOR_BURST = 10

-- How wide a pool is that an older server asks for by its own scale.
local OLD_POOL = 3.6

-- The two colors of something that burns. Not blood, so not the palette's.
local EMBER_COLOR = Color3.fromRGB(255, 148, 52)
local SMOKE_COLOR = Color3.fromRGB(46, 42, 40)

--[[ Engine textures, not marketplace assets: they ship with the client. The soft one for
     everything wet: the sparkle has four points, and blood thrown with it was stars. ]]
local SOFT_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

--[[ The ScreenEffect verb OverlayController answers to for lens blood. The
     effect vocabulary lives in that controller rather than in Enums, so this is
     a string by necessity; if it is ever renamed, this is the other end. ]]
local OVERLAY_BLOOD_EFFECT = "Blood"

local random = Random.new()

-- ── particle styles ─────────────────────────────────────────────────────────

--[[ How far each layer is stretched along its own velocity. The spray is thin
     and fast, so it stretches hard; a gout is a heavy blob that deforms rather
     than becoming a line, so it stretches about half as much. Both relax back
     to round as they slow. ]]
local SPRAY_STREAK = 2.2
local GOUT_STREAK = 0.9

local function shrink(start: number, peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, start),
		NumberSequenceKeypoint.new(0.3, peak),
		NumberSequenceKeypoint.new(1, 0),
	})
end

--[[ Opens out and thins away, which is what a mist does. The one before shrank and held
     its color to the end, and eight of them in one spot were a ball. ]]
local function spreadOut(start: number, finish: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, start),
		NumberSequenceKeypoint.new(0.4, start + (finish - start) * 0.7),
		NumberSequenceKeypoint.new(1, finish),
	})
end

local function thinOut(start: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, start),
		NumberSequenceKeypoint.new(0.35, start + (1 - start) * 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
end

--[[ Two looks, built once. Blood darkens as it travels, and char is the same shape of
     burst with the color of a body that stopped being one. ]]
local STYLES = {
	Blood = {
		sprayColor = ColorSequence.new(INK.Fresh, INK.Blood),
		spraySize = shrink(0.3, 0.24),
		spraySpeed = NumberRange.new(BLOOD.SpraySpeed * 0.35, BLOOD.SpraySpeed),
		sprayLifetime = NumberRange.new(BLOOD.SprayLifetime * 0.6, BLOOD.SprayLifetime),
		sprayLight = 0,
		sprayAcceleration = Vector3.new(0, -96, 0),

		mistColor = ColorSequence.new(INK.Mist),
		mistSize = spreadOut(BLOOD.MistSize * 0.25, BLOOD.MistSize),
		mistSpeed = NumberRange.new(1, BLOOD.MistSpeed),
		mistLifetime = NumberRange.new(BLOOD.MistLifetime * 0.5, BLOOD.MistLifetime),
		mistTransparency = thinOut(BLOOD.MistClear),
		mistSpread = 24,

		--[[ Gouts keep the fresh colour the whole way. Spray darkens because it
		     is a fine mist oxidising in flight; a heavy droplet has not been in
		     the air long enough for that to be true, and darkening it just makes
		     it read as dirt. ]]
		goutColor = ColorSequence.new(INK.Fresh),
		goutSize = NumberSequence.new({
			NumberSequenceKeypoint.new(0, BLOOD.GoutSize),
			NumberSequenceKeypoint.new(0.8, BLOOD.GoutSize * 0.85),
			NumberSequenceKeypoint.new(1, 0),
		}),
		goutSpeed = NumberRange.new(BLOOD.GoutSpeed * 0.35, BLOOD.GoutSpeed),
		goutLifetime = NumberRange.new(BLOOD.GoutLifetime * 0.6, BLOOD.GoutLifetime),
		-- Full gravity. This is the layer that is supposed to fall.
		goutAcceleration = Vector3.new(0, -110, 0),

		popColor = ColorSequence.new(INK.Pop),
	},

	Char = {
		sprayColor = ColorSequence.new(EMBER_COLOR, SMOKE_COLOR),
		spraySize = shrink(0.26, 0.14),
		spraySpeed = NumberRange.new(BLOOD.SpraySpeed * 0.3, BLOOD.SpraySpeed * 0.7),
		sprayLifetime = NumberRange.new(BLOOD.SprayLifetime, BLOOD.SprayLifetime * 1.6),
		sprayLight = 1,
		sprayAcceleration = Vector3.new(0, -18, 0),

		mistColor = ColorSequence.new(SMOKE_COLOR),
		mistSize = spreadOut(0.9, 2.9),
		mistSpeed = NumberRange.new(1, 4),
		mistLifetime = NumberRange.new(0.9, 1.6),
		mistTransparency = thinOut(0.55),
		mistSpread = 70,

		--[[ A burned body throws embers rather than gouts: same heavy arc, but
		     they glow and they cool on the way down, which is the whole reason
		     the gout layer is styled rather than shared. ]]
		goutColor = ColorSequence.new(EMBER_COLOR, SMOKE_COLOR),
		goutSize = NumberSequence.new(0.26, 0),
		goutSpeed = NumberRange.new(BLOOD.GoutSpeed * 0.25, BLOOD.GoutSpeed * 0.7),
		goutLifetime = NumberRange.new(BLOOD.GoutLifetime, BLOOD.GoutLifetime * 1.7),
		goutAcceleration = Vector3.new(0, -42, 0),

		popColor = ColorSequence.new(EMBER_COLOR),
	},
}

-- ── state ───────────────────────────────────────────────────────────────────

local GoreController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local folder: Folder

-- What the GORE setting asks for, under what this place allows (GoreConfig.Ceiling).
local enabled = GoreConfig.Enabled and GoreConfig.allowed("FULL") ~= "OFF"
local full = GoreConfig.allowed("FULL") == "FULL"
local filling = false

type SprayNode = {
	part: BasePart,
	pop: ParticleEmitter,
	spray: ParticleEmitter,
	gout: ParticleEmitter,
	mist: ParticleEmitter,
	style: string?,
}

local sprays: { SprayNode } = {}
local sprayCursor = 0

-- Bodies on their way to the floor, each waiting to bleed on it once it lies still.
type Fallen = {
	model: Model,
	trunk: BasePart,
	limbs: { BasePart },
	size: number,
	bulk: number,
	seed: number,
	until_: number,
	pooled: boolean,
}
local fallen: { Fallen } = {}

-- Burnt ones, still smoking.
local smoking: { { trunk: BasePart, until_: number, nextAt: number } } = {}

local lastScorchAt = -math.huge
local lastScorch = Vector3.zero

local sweepAccumulator = 0

-- Screen blood. Owned by OverlayController when it exists; this is the fallback.
local overlayOwnsScreenBlood = false
local screenGui: ScreenGui? = nil
local droplets: { { frame: Frame, age: number, peak: number } } = {}
local dropletCursor = 0

-- ── helpers ─────────────────────────────────────────────────────────────────

local function unitOr(vector: any, fallback: Vector3): Vector3
	if typeof(vector) == "Vector3" and vector.Magnitude > 1e-4 and vector == vector then
		return vector.Unit
	end
	return fallback
end

--[[ A CFrame whose LookVector is `direction`, safe when the direction is
     straight up or down — CFrame.lookAt is degenerate there and produces NaN,
     which silently poisons every position derived from it. ]]
local function faceAlong(position: Vector3, direction: Vector3): CFrame
	local up = if math.abs(direction.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAt(position, position + direction, up)
end

--[[ How far off a place is, and how far off it LOOKS: through a scope a body at a hundred
     and fifty studs fills the glass, and drawing it as a far one would show. Nil when it is
     too far to draw at all, or there is no camera to draw it for. ]]
local function seenFrom(position: Vector3): number?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local far = (position - camera.CFrame.Position).Magnitude
	if not (far <= BUDGET.CullDistance) then
		return nil
	end
	-- 0.7 is the half height of the usual 70 degrees, at one stud.
	return far * math.min(math.tan(math.rad(camera.FieldOfView) * 0.5) / 0.7, 1)
end

local function number(value: any, fallback: number): number
	return if typeof(value) == "number" and value == value then value else fallback
end

-- ── in the air ──────────────────────────────────────────────────────────────

--[[
	`streak` turns a particle from a facing-camera dot into something aligned with
	its own velocity and stretched along it.

	That single property is most of the difference between blood that looks like
	red confetti and blood that looks like liquid. A droplet moving at thirty
	studs a second IS a streak — it covers most of a frame's distance while the
	shutter is open — and drawing it as a circle is drawing it at rest. Rotation
	is dropped for those, because a particle already oriented by its velocity has
	nothing left to spin about that would not look like a wobble.
]]
local function newEmitter(host: Instance, name: string, texture: string, streak: number?): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	-- Emit along the part's front face, which faceAlong aims down the normal.
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Enabled = false
	emitter.Rate = 0

	if streak then
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		-- Relaxes back toward round as it slows, so a droplet that has spent its speed
		-- stops pretending it is still travelling.
		emitter.Squash = NumberSequence.new(streak, 0)
	else
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-90, 90)
	end

	emitter.Parent = host
	return emitter
end

local function newSpray(): SprayNode
	local part = Instance.new("Part")
	part.Name = "FL_Spray"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Transparency = 1
	--[[ Blood leaves from all through the body and not from one point of it, and a mist
	     that starts in one point is a ball. The pop is the hit itself, so that one does. ]]
	part.Size = Vector3.new(0.7, 0.7, 0.5)
	local point = Instance.new("Attachment")
	point.Parent = part
	local node = {
		part = part,
		--[[ Four layers, front to back in the order the eye reads them: the
		     squib pops, the spray streaks out, the gouts arc and fall, the
		     mist hangs where it happened. Each one alone reads as an effect;
		     together they read as an event. ]]
		pop = newEmitter(point, "Pop", SPARK_TEXTURE),
		spray = newEmitter(part, "Spray", SOFT_TEXTURE, SPRAY_STREAK),
		gout = newEmitter(part, "Gout", SOFT_TEXTURE, GOUT_STREAK),
		mist = newEmitter(part, "Mist", SOFT_TEXTURE),
		style = nil,
	}
	part.Parent = folder
	return node
end

local function sprayNode(): SprayNode
	sprayCursor = (sprayCursor % math.max(budget.slots.Sprays, 1)) + 1
	local node = sprays[sprayCursor]
	if not node then
		node = newSpray()
		sprays[sprayCursor] = node
	end
	return node
end

--[[ Applied only when a pooled node changes style, which during a horde it
     essentially never does. ]]
local function applyStyle(node: SprayNode, styleName: string)
	if node.style == styleName then
		return
	end
	node.style = styleName
	local style = STYLES[styleName]

	local spray = node.spray
	spray.Color = style.sprayColor
	spray.Size = style.spraySize
	spray.Speed = style.spraySpeed
	spray.Lifetime = style.sprayLifetime
	spray.LightEmission = style.sprayLight
	spray.SpreadAngle = Vector2.new(BLOOD.SpraySpread, BLOOD.SpraySpread)
	spray.Drag = 1.5
	spray.Acceleration = style.sprayAcceleration
	spray.Transparency = NumberSequence.new(0)

	local gout = node.gout
	gout.Color = style.goutColor
	gout.Size = style.goutSize
	gout.Speed = style.goutSpeed
	gout.Lifetime = style.goutLifetime
	gout.LightEmission = style.sprayLight
	gout.SpreadAngle = Vector2.new(BLOOD.GoutSpread, BLOOD.GoutSpread)
	--[[ Almost no drag, unlike the spray. A heavy droplet keeps its speed and
	     lets gravity do the work; dragging it would make it hang, and a gout that
	     hangs is just a slow mist. ]]
	gout.Drag = 0.3
	gout.Acceleration = style.goutAcceleration
	gout.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.85, 0),
		NumberSequenceKeypoint.new(1, 1),
	})

	--[[ The squib does not travel. It is a flash at the wound, so it barely
	     moves, barely lives, and is bright enough to find at any distance. ]]
	local pop = node.pop
	pop.Color = style.popColor
	pop.LightEmission = 1
	pop.LightInfluence = 0
	pop.Size = NumberSequence.new(BLOOD.SquibSize, 0)
	pop.Speed = NumberRange.new(0.5, 3)
	pop.Lifetime = NumberRange.new(BLOOD.SquibLifetime * 0.6, BLOOD.SquibLifetime)
	pop.SpreadAngle = Vector2.new(60, 60)
	pop.Drag = 8

	local mist = node.mist
	mist.Color = style.mistColor
	mist.Size = style.mistSize
	mist.Speed = style.mistSpeed
	mist.Lifetime = style.mistLifetime
	mist.Transparency = style.mistTransparency
	mist.SpreadAngle = Vector2.new(style.mistSpread, style.mistSpread)
	-- It leaves with the spray and is stopped by the air almost at once.
	mist.Drag = 5
	--[[ A little of its own color in the dark: a mist lit by nothing is a black cloud where
	     the hit was. ]]
	mist.LightInfluence = 0.75
end

--[[ What is left of this second's particles (GoreConfig.Slots' Air). A burst gets what it
     asks for, or a part of it when a crowd has just died: nobody looks at the tenth body
     of one blast, and a phone that drew it whole would stop drawing for a moment. ]]
local air = budget.slots.Air
local airAt = os.clock()

local function afford(wanted: number): number
	local now = os.clock()
	local most = budget.slots.Air
	air = math.min(air + (now - airAt) * most, most)
	airAt = now
	local share = math.clamp(air / math.max(wanted, 1), 0.2, 1)
	air = math.max(air - wanted * share, 0)
	return share
end

--[[
	One burst, `share` of a whole one. Every count is scaled by the device as well as by
	the hit. A phone gets the same four layers — dropping one would change what the effect
	READS as, not just what it costs — at a fraction of the particles.

	`pop` is the flash of the hit, and only where the hit was: the side the blood leaves by
	has none.
]]
local function burst(position: Vector3, way: Vector3, share: number, styleName: string, pop: boolean)
	local node = sprayNode()
	applyStyle(node, styleName)
	node.part.CFrame = faceAlong(position, way)

	local count = share * particleScale
	count *= afford((BLOOD.SprayParticles + BLOOD.GoutParticles + BLOOD.MistParticles) * count)
	if pop then
		node.pop:Emit(math.max(1, math.floor(BLOOD.SquibParticles * particleScale + 0.5)))
	end
	node.spray:Emit(math.max(1, math.floor(BLOOD.SprayParticles * count + 0.5)))
	node.gout:Emit(math.max(1, math.floor(BLOOD.GoutParticles * count + 0.5)))
	node.mist:Emit(math.max(1, math.floor(BLOOD.MistParticles * math.min(count, 1.6) + 0.5)))
end

local function puff(position: Vector3)
	local node = sprayNode()
	applyStyle(node, "Char")
	node.part.CFrame = faceAlong(position, Vector3.yAxis)
	node.mist:Emit(1)
end

-- ── on the lens ─────────────────────────────────────────────────────────────

--[[ Built ONLY when OverlayController is absent. It already owns lens blood,
     reading the same GoreConfig.ScreenBlood numbers off DamageTaken, and two
     droplet layers on one screen is twice the blood the config asked for. ]]
local function buildScreenLayer()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_ScreenBlood"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Vignette
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- Blood lands on the whole lens, past a phone's notch too, as the overlay's does.
	SafeArea.bleed(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	screenGui = gui

	for index = 1, SCREEN.MaxDroplets do
		local frame = Instance.new("Frame")
		frame.Name = "Droplet" .. index
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.Parent = gui

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame

		droplets[index] = { frame = frame, age = SCREEN.FadeTime, peak = 0 }
	end
end

-- `color` is whose blood it is: a survivor's own is the interface's red, always.
local function spawnDroplets(count: number, color: Color3?)
	if not SCREEN.Enabled or #droplets == 0 then
		return
	end
	for _ = 1, count do
		dropletCursor = (dropletCursor % #droplets) + 1
		local entry = droplets[dropletCursor]
		--[[ Sized in REFERENCE pixels, like everything else that lays out in
		     offsets. Raw pixels made a droplet cover three times as much of a
		     phone as of a desktop — 14% of a handset's height at the top of the
		     range against 5% at 1080p — so being hit on mobile blacked out the
		     screen in a way it never did anywhere else. ]]
		local scale = ScaleLayer.getFactor()
		local size = random:NextNumber(18, 56) * scale
		entry.frame.BackgroundColor3 = color or UITheme.Color.Blood
		entry.frame.Size = UDim2.fromOffset(size, size * random:NextNumber(0.5, 1.15))
		entry.frame.Position = UDim2.fromScale(random:NextNumber(0.04, 0.96), random:NextNumber(0.04, 0.96))
		entry.frame.Rotation = random:NextNumber(0, 180)
		entry.peak = random:NextNumber(0.25, 0.55)
		entry.age = 0
		entry.frame.BackgroundTransparency = entry.peak
		entry.frame.Visible = true
	end
end

local function updateDroplets(deltaTime: number)
	for _, entry in droplets do
		if entry.age < SCREEN.FadeTime then
			entry.age += deltaTime
			local alpha = math.clamp(entry.age / SCREEN.FadeTime, 0, 1)
			entry.frame.BackgroundTransparency = entry.peak + (1 - entry.peak) * alpha
			if alpha >= 1 then
				entry.frame.Visible = false
			end
		end
	end
end

--[[
	Blood on the lens from a kill YOU made.

	This layer only ever fired when the player was hit, which left the most
	violent thing in the game — a shotgun through a Common's chest at contact
	range — entirely off the camera. Standing inside the spray and catching none
	of it was the one moment the gore system was not selling.

	Only a body coming APART, and only close. Every hit would be a permanently
	red screen, and a kill across the room is not something you would wear.

	── THE COOLDOWN IS NOT POLISH ──────────────────────────────────────────────
	A horde dies in clumps. Three bodies gibbed inside the same tenth of a second
	are ONE event to the eye and should be one splash; ungated they are three,
	and three lands as a wash that hides the next Common walking through it. The
	gate is what keeps this a punctuation mark rather than a screen effect.
]]
local lastSplashAt = 0

local function splashLens(position: Vector3)
	if not SCREEN.SplashOnKill then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera or (position - camera.CFrame.Position).Magnitude > SCREEN.SplashDistance then
		return
	end
	local now = os.clock()
	if now - lastSplashAt < SCREEN.SplashCooldown then
		return
	end
	lastSplashAt = now

	--[[ Through the public method rather than straight to spawnDroplets, because
	     that is where the gore-off check and the OverlayController hand-off live,
	     and a player who turned gore off did not ask for a red screen. ]]
	GoreController:screenBlood(SCREEN.SplashDroplets, INK.Blood)
end

-- ── a kill ──────────────────────────────────────────────────────────────────

--[[ The way each splat of a kill leaves the body, off the line of the shot: degrees up and
     to the side. With something behind the body the first goes on into it, and the second
     comes down on the floor in front of that. With nothing there they all come down a few
     steps behind the body: thrown flat, they landed so far off that they were nobody's. ]]
local AT_WALL = {
	{ 9, 3 },
	{ -20, 9 },
	{ 25, 17 },
	{ -11, 24 },
	{ 15, 26 },
	{ -32, 28 },
}
local IN_OPEN = {
	{ -16, 3 },
	{ -27, 12 },
	{ -10, 16 },
	{ -21, 28 },
	{ -36, 18 },
	{ -7, 9 },
}
local BEHIND = 11

local function turned(way: Vector3, up: number, side: number): Vector3
	local frame = faceAlong(Vector3.zero, way) * CFrame.Angles(math.rad(up), math.rad(side), 0)
	return frame.LookVector
end

-- How thick the struck body is along the shot, so that blood comes out behind it.
local function depthOf(model: Model?, direction: Vector3): number
	local trunk = if model then GoreWounds.partOf(model, nil, nil) else nil
	if not trunk then
		return BODY_DEPTH
	end
	local way = trunk.CFrame:VectorToObjectSpace(direction)
	local size = trunk.Size
	return math.clamp(
		math.abs(way.X) * size.X + math.abs(way.Y) * size.Y * 0.5 + math.abs(way.Z) * size.Z,
		0.6,
		BODY_DEPTH_MOST
	)
end

-- How much bigger than a Common a body is, by its trunk.
local function bulkOf(model: Model?): number
	local trunk = if model then GoreWounds.partOf(model, nil, nil) else nil
	return if trunk then math.clamp(trunk.Size.X / 2, 0.7, 2.4) else 1
end

--[[ What a packet from a server without causes comes to. Its levels say what became of the
     body, and those are the looks they always had. ]]
local LEVEL_CAUSE = {
	[LEVEL.Gib] = "Shotgun",
	[LEVEL.Dismember] = "Rifle",
	[LEVEL.Incinerate] = "Fire",
}

local function causeOf(payload: any): (string, any)
	local name = payload.cause
	if typeof(name) ~= "string" or not CAUSES[name] then
		name = LEVEL_CAUSE[payload.level] or "Small"
	end
	return name, CAUSES[name]
end

--[[ Blood out of an open cut: at once, twice more and weaker from wherever the body has got
     to by then, and then it drips for a few seconds. ]]
local function pump(opening: any, share: number, near: boolean, seed: number)
	local mouth = opening.host.CFrame * opening.at
	burst(mouth.Position + mouth.UpVector * 0.2, mouth.UpVector, share, "Blood", false)
	for beat, delay in BLOOD.SpurtDelays do
		GoreMarks.after(delay, function()
			-- Gone, or the trunk of something that burst, which is only hidden.
			if opening.host.Parent == nil or opening.host.Transparency >= 0.95 then
				return
			end
			local at = opening.host.CFrame * opening.at
			local weaker = BLOOD.SpurtFalloff ^ beat
			burst(at.Position + at.UpVector * 0.2, at.UpVector, share * weaker, "Blood", false)
			if near then
				local rng = Random.new(seed + beat)
				GoreMarks.drop(
					at.Position + at.UpVector * 0.25,
					at.UpVector * 16 * weaker
						+ Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(2, 7), rng:NextNumber(-5, 5)),
					rng:NextNumber(0.12, 0.2)
				)
			end
		end)
	end
	if near then
		GoreWounds.drip(opening)
	end
end

--[[ Both ends of everything that came off, and the blood out of the trunk's. Where a cut
     is, the server has marked on the body itself, and that can arrive a moment after the
     packet that names it: it is waited for, and not for long. ]]
local MARK_WAIT = 0.03
local MARK_TRIES = 3

local function openCuts(
	model: Model,
	cuts: { any },
	cause: any,
	scale: number,
	seed: number,
	seen: number,
	tries: number
)
	local joints = GoreWounds.jointsOf(model)
	if tries < MARK_TRIES and next(joints) == nil then
		GoreMarks.after(MARK_WAIT, function()
			openCuts(model, cuts, cause, scale, seed, seen, tries + 1)
		end)
		return
	end
	for index, limb in cuts do
		if typeof(limb) == "string" then
			GoreMarks.soon(function()
				local opening = GoreWounds.cut(model, limb, joints, cause.Torn, seed + index * 13, seen)
				if opening then
					pump(opening, scale * 0.36, seen < FINE_WITHIN, seed + index * 29)
				end
			end)
		end
	end
end

local function scorch(position: Vector3, direction: Vector3, seed: number)
	local now = os.clock()
	-- The blast was on the near side of the body, a few steps back the way it was thrown.
	local at = position - direction * Vector3.new(1, 0, 1) * 3
	if now - lastScorchAt < SCORCH_GAP and (at - lastScorch).Magnitude < SCORCH_NEAR then
		return
	end
	lastScorchAt, lastScorch = now, at
	GoreMarks.after(0, function()
		GoreMarks.pool(at + Vector3.yAxis, GoreConfig.Scorch.Size, seed, FLOOR_NEAR, nil, true)
	end)
end

--[[ A body that burned: embers, black skin and smoke. No blood anywhere, which is what says
     it was fire. ]]
local function burnt(model: Model?, position: Vector3, normal: Vector3, scale: number)
	burst(position, normal, scale * CAUSES.Fire.Spray, "Char", true)
	if not model then
		return
	end
	GoreLeaving.burn(model)
	local trunk = GoreWounds.partOf(model, nil, nil)
	if trunk then
		local now = os.clock()
		table.insert(
			smoking,
			{ trunk = trunk, until_ = now + FIRE.SmokeSeconds + FIRE.Seconds, nextAt = now }
		)
	end
end

-- Blood thrown out of a body onto the world: the kill's splats, and its single drops.
local function throwBlood(
	from: Vector3,
	direction: Vector3,
	cause: any,
	bulk: number,
	fan: { { number } },
	decal: boolean,
	seed: number,
	seen: number
)
	local fineness = if seen > FINE_WITHIN then 1 else budget.slots.Detail
	local rng = Random.new(seed)
	local fast = BLOOD.ThrowMin + (BLOOD.ThrowMax - BLOOD.ThrowMin) * cause.Power
	local size = cause.Size * math.sqrt(bulk)
	for index = 1, #fan do
		-- Drawn for all of them, so that every device throws its first few the same way.
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local up, wide = fan[index][1] + rng:NextNumber(-4, 4), fan[index][2] * rng:NextNumber(0.6, 1.3)
		local speed = fast * (if index == 1 then 1 else rng:NextNumber(0.5, 0.9))
		local small = if index == 1 then 1 else rng:NextNumber(0.4, 0.68)
		if decal and index <= cause.Splats[fineness] then
			GoreMarks.splat(
				from,
				turned(direction, up, wide * side) * speed,
				size * small,
				cause.Power,
				seed + index * 7,
				seen
			)
		end
	end

	if seen > FINE_WITHIN or cause.Size <= 0 then
		return
	end
	for _ = 1, math.ceil(budget.slots.PerKill * qualityScale) do
		-- A few come back at whoever fired.
		local way = if rng:NextNumber() < BLOOD.FarShare then direction else -direction
		GoreMarks.drop(
			from,
			turned(way, rng:NextNumber(-20, 30), rng:NextNumber(-32, 32))
				* rng:NextNumber(0.3, 0.8)
				* math.max(fast, 30),
			rng:NextNumber(0.08, 0.19)
		)
	end
end

--[[ Waits for a body to lie still, which the server says by anchoring it, and then lets it
     bleed on the floor: a pool under the trunk, and less under what came off. ]]
local function fall(model: Model, cause: any, cuts: { any }, bulk: number, seed: number)
	if cause.Pool <= 0 then
		return
	end
	local trunk = GoreWounds.partOf(model, nil, nil)
		or model:FindFirstChild("Torso", true)
		or model:FindFirstChild("UpperTorso", true)
		or model.PrimaryPart
	if not trunk or not trunk:IsA("BasePart") then
		return
	end
	local limbs = {}
	for _, name in cuts do
		local limb = if typeof(name) == "string" then model:FindFirstChild(name, true) else nil
		if limb and limb:IsA("BasePart") then
			table.insert(limbs, limb)
		end
	end
	table.insert(fallen, {
		model = model,
		trunk = trunk,
		limbs = limbs,
		size = math.min(cause.Pool + #cuts * BLOOD.PoolPerCut, BLOOD.PoolMost) * bulk,
		bulk = bulk,
		seed = seed,
		until_ = os.clock() + FALLING_MOST,
		pooled = false,
	})
end

local function killed(payload: any, position: Vector3, normal: Vector3, direction: Vector3, seen: number)
	local name, cause = causeOf(payload)
	local model = if typeof(payload.model) == "Instance" and payload.model:IsA("Model")
		then payload.model
		else nil
	local scale = math.max(number(payload.scale, 1), 0)
	local seed = number(payload.seed, 0)
	local level = payload.level
	-- Named by a server that says what came off. An older one has drawn its own stumps.
	local cuts = if typeof(payload.cuts) == "table" then payload.cuts else {}
	local apart = #cuts > 0 or level == LEVEL.Gib or level == LEVEL.Dismember

	if name == "Fire" then
		burnt(model, position, normal, scale)
		return
	end

	--[[ Everything starts on the shooter's side of the body, where there is certainly air: the
	     far side may be inside a wall. The spray comes out behind the body, or this side of
	     whatever is right behind it. ]]
	local bulk = bulkOf(model)
	local near = position - direction * 0.4
	local depth = depthOf(model, direction)
	local room = GoreMarks.open(near, direction, BEHIND)
	local out = near + direction * math.max(math.min(depth + 0.3, room - 0.35), 0)
	local share = scale * cause.Spray * (if seen > MEAT_WITHIN then 0.5 else 1)
	burst(out, turned(direction, 7, 0), share * BLOOD.FarShare, "Blood", false)
	burst(position, normal, share * (1 - BLOOD.FarShare), "Blood", true)

	local fan = if room < BEHIND then AT_WALL else IN_OPEN
	GoreMarks.soon(function()
		throwBlood(near, direction, cause, bulk, fan, payload.decal ~= false, seed, seen)
	end)
	if name == "Explosion" then
		scorch(position, direction, seed)
	end

	--[[ A server without `cuts` hides a burst body and counts on this to stand in for it, so
	     it gets everything it asked for, on any device and with GORE on LOW. ]]
	local standsIn = level == LEVEL.Gib and payload.cuts == nil
	if apart and (full or standsIn) and seen < MEAT_WITHIN then
		local most = cause.Meat[budget.slots.Detail]
		local count = if standsIn
			then number(payload.count, 6)
			elseif level == LEVEL.Gib then math.min(number(payload.count, most), most)
			else math.ceil(most * 0.6)
		GoreMeat.throw(near + direction * depth * 0.5, direction, count, math.sqrt(bulk), seed + 101)
	end

	if model then
		if seen < CUTS_WITHIN and #cuts > 0 then
			openCuts(model, cuts, cause, scale, seed, seen, 0)
		end
		if full and seen < FINE_WITHIN then
			local struck = if typeof(payload.part) == "string" then payload.part else nil
			local offset = if typeof(payload.offset) == "Vector3" then payload.offset else nil
			-- A bomb has no one place it went in: that is the trunk, on the side it was on.
			if name == "Explosion" then
				struck, offset = nil, nil
			end
			GoreMarks.soon(function()
				GoreWounds.hit(
					model,
					struck,
					offset,
					direction,
					cause.Wound,
					cause.WoundSize,
					cause.Wounds,
					cause.Exit,
					seed + 211
				)
			end)
		end
		if payload.cause ~= nil then
			fall(model, cause, cuts, bulk, seed + 307)
		end
	end

	if apart then
		splashLens(position)
	end
end

--[[ A hit that did not kill: a little out of both sides, a hole that stays in whoever was
     hit, and at most a drop or two on the floor. The splats are for kills: a rifle on a Tank
     is ten hits a second, and would have every mark in the room for itself. ]]
local function struck(payload: any, position: Vector3, normal: Vector3, direction: Vector3, seen: number)
	local name, cause = causeOf(payload)
	local model = if typeof(payload.model) == "Instance" and payload.model:IsA("Model")
		then payload.model
		else nil
	local scale = math.max(number(payload.scale, 1), 0)
	local seed = number(payload.seed, 0)
	if name == "Fire" then
		return
	end
	-- An older server's second and third beat of a cut.
	if payload.cause == nil and payload.level == LEVEL.Dismember then
		burst(position, normal, scale * 0.6, "Blood", false)
		return
	end
	burst(position, normal, scale * 0.55, "Blood", true)
	if seen > FINE_WITHIN then
		return
	end
	local near = position - direction * 0.4
	if model and cause.Power > 0.5 then
		local depth = depthOf(model, direction)
		local room = GoreMarks.open(near, direction, depth + 1)
		burst(
			near + direction * math.max(math.min(depth + 0.3, room - 0.35), 0),
			direction,
			scale * 0.4,
			"Blood",
			false
		)
	end
	if payload.decal == true then
		local rng = Random.new(seed)
		GoreMarks.drop(
			near,
			turned(direction, rng:NextNumber(-20, 25), rng:NextNumber(-25, 25)) * rng:NextNumber(18, 40),
			rng:NextNumber(0.12, 0.24)
		)
	end
	if model and full and typeof(payload.part) == "string" and typeof(payload.offset) == "Vector3" then
		-- One pellet of a blast is one hole; the five of them are for the blast that killed.
		GoreWounds.hit(
			model,
			payload.part,
			payload.offset,
			direction,
			cause.Wound,
			if cause.Wound == "Slash" then cause.WoundSize * 0.7 else cause.WoundSize,
			1,
			0,
			seed + 211
		)
	end
end

local function onGoreEvent(payload: any)
	if not enabled or typeof(payload) ~= "table" then
		return
	end
	local position = payload.position
	if typeof(position) ~= "Vector3" then
		return
	end
	local seen = seenFrom(position)
	if not seen then
		return
	end

	local normal = unitOr(payload.normal, Vector3.yAxis)
	local direction = unitOr(payload.direction, -normal)

	--[[ A settled body, from a server that says so itself. `scale` carries how much it bled,
	     and `poolLifetime` how long the stain should last. ]]
	if payload.pool == true then
		GoreMarks.pool(
			position,
			math.clamp(OLD_POOL * number(payload.scale, 1), 1.1, BLOOD.PoolMost),
			number(payload.seed, 0),
			FLOOR_NEAR,
			if typeof(payload.poolLifetime) == "number" then payload.poolLifetime else nil
		)
		return
	end

	if payload.kill == true then
		killed(payload, position, normal, direction, seen)
	else
		struck(payload, position, normal, direction, seen)
	end
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[
	Blood on the lens: the player's own when they are hit, or a zombie's from a kill made
	right in front of them, in which case `color` is its blood.

	Routed to OverlayController when it exists — it owns the vignette and the
	bile wash, and lens blood belongs on the same layer as those or it composites
	wrong. The local droplet pool below exists only so that a client running
	without that controller still gets the feedback.
]]
function GoreController:screenBlood(count: number?, color: Color3?)
	--[[ `enabled` as well as the config flag: a player who turned gore off did
	     not ask for a clean kill and a red screen. The damage vignette is
	     OverlayController's and is untouched by the setting — that one is a
	     health readout, not gore. ]]
	if not SCREEN.Enabled or not enabled then
		return
	end
	local overlay = Registry.find("OverlayController")
	if overlay and typeof(overlay.screenEffect) == "function" then
		local ok = pcall(overlay.screenEffect, overlay, OVERLAY_BLOOD_EFFECT, nil, 1, color, count)
		if ok then
			return
		end
	end
	if not screenGui then
		buildScreenLayer()
	end
	spawnDroplets(count or SCREEN.DropletsPerHit, color)
end

--[[ Blood at a world position, for anything that wants some and has no gore
     event to ride on — a melee finisher, a scripted set piece. `scale`
     multiplies GoreConfig.Blood's particle counts. ]]
function GoreController:spawnBlood(position: Vector3, normal: Vector3?, scale: number?)
	if not enabled or typeof(position) ~= "Vector3" or not seenFrom(position) then
		return
	end
	burst(position, unitOr(normal, Vector3.yAxis), math.max(scale or 1, 0), "Blood", true)
end

--[[
	Takes the blood off a part that has just broken, and lets go of the meat
	lying on it. DebrisController calls this for every part DestructionService
	breaks, with the part's box.

	A window shot out behind a zombie used to leave that zombie's blood hanging in the
	empty frame for the better part of a minute, and the meat on a crate's lid
	stayed in the air where the lid used to be. A box rather than the part, because the
	part is already hidden and its box is all that is left of it.
]]
function GoreController:clearMarks(cframe: CFrame, size: Vector3)
	if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return
	end
	GoreMarks.clear(cframe, size)
	GoreMeat.release(cframe, size)
end

--[[ All of it, now: the map it lay on is going, or the player asked for none. Bodies are the
     server's and stay as they are. ]]
function GoreController:clearAll()
	GoreMarks.empty()
	GoreWounds.empty()
	GoreMeat.empty()
	table.clear(fallen)
	table.clear(smoking)
end

--[[ How much of each ring is used and how finely it is drawn, from the two settings that
     feed it. EFFECT QUALITY scales the rings and takes a step of detail on LOW; GORE on LOW
     halves the splats and leaves out meat, wounds and bone. ]]
local function applySettings()
	local share = if qualityScale >= 0.9 then 1 elseif qualityScale >= 0.45 then 0.75 else 0.5
	local detail = budget.slots.Detail
	if qualityScale < 0.45 then
		detail = math.max(detail - 1, 1)
	end
	particleScale = budget.particles * qualityScale
	GoreMarks.setShare(share, if full then 1 else 0.5, detail)
	GoreWounds.setShare(share, full, detail)
	GoreMeat.setShare(share, full, particleScale)
end

local function fillRings()
	if filling then
		return
	end
	filling = true
	task.spawn(function()
		-- A slot or two of each kind a frame, so that no frame builds a whole ring.
		while enabled and folder and folder.Parent do
			local done = GoreMarks.fill()
			done = GoreWounds.fill() and done
			done = GoreMeat.fill() and done
			if #sprays < budget.slots.Sprays then
				table.insert(sprays, newSpray())
				done = false
			end
			if done then
				break
			end
			task.wait()
		end
		filling = false
	end)
end

--[[ OFF draws no blood, wounds, cut ends or meat, and takes away what is on the screen now.
     The zombie still falls, and still comes apart: its pieces are the server's and the same
     for everybody. ]]
function GoreController:setEnabled(value: boolean)
	local was = enabled
	enabled = value == true and GoreConfig.Enabled and GoreConfig.allowed("FULL") ~= "OFF"
	if was and not enabled then
		self:clearAll()
	elseif enabled and not was then
		fillRings()
	end
end

--[[ GORE on FULL, or on LOW: bodies come apart, less blood, and no meat, wounds or bone. ]]
function GoreController:setGibs(value: boolean)
	full = value == true and GoreConfig.allowed("FULL") == "FULL"
	applySettings()
end

--[[
	Scales this client's blood by the player's quality setting.

	`scale` is 0-1 from SettingsConfig.Quality. It never RAISES the budget: the
	device ceiling is a hardware fact and the setting can only ask for less than
	it, so the two are multiplied rather than the setting replacing the ceiling.
]]
function GoreController:setQuality(scale: number)
	qualityScale = math.clamp(number(scale, 1), 0, 1)
	applySettings()
end

function GoreController:getQuality(): number
	return particleScale
end

function GoreController:isEnabled(): boolean
	return enabled
end

--[[ What is on screen right now, for a debug overlay. The mirror of
     GoreService:getActiveCounts, for the half of the gore this client owns. ]]
function GoreController:getActiveCounts(): { [string]: number }
	local marks, worn = GoreMarks.counts(), GoreWounds.counts()
	return {
		gibs = GoreMeat.count(),
		decals = marks.splats + marks.runs + marks.pools + marks.drops,
		splats = marks.splats,
		runs = marks.runs,
		pools = marks.pools,
		drops = marks.drops,
		wounds = worn.wounds,
		cuts = worn.cuts,
	}
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function floorUnder(part: BasePart): number
	return if part.Transparency >= 0.95 then FLOOR_BURST else part.Size.Magnitude * 0.5 + FLOOR_UNDER
end

--[[ Bodies that have come to rest bleed where they lie. The trunk once, and each piece that
     came off once: the first two a small pool of their own, the rest a drop. ]]
local function updateFallen(now: number)
	for index = #fallen, 1, -1 do
		local entry = fallen[index]
		if entry.model.Parent == nil or now > entry.until_ then
			table.remove(fallen, index)
			continue
		end
		if not entry.pooled and entry.trunk.Anchored then
			entry.pooled = true
			GoreMarks.soon(function()
				GoreMarks.pool(entry.trunk.Position, entry.size, entry.seed, floorUnder(entry.trunk))
			end)
		end
		for which = #entry.limbs, 1, -1 do
			local limb = entry.limbs[which]
			if limb.Parent == nil then
				table.remove(entry.limbs, which)
			elseif limb.Anchored then
				table.remove(entry.limbs, which)
				GoreMarks.soon(function()
					if which <= 2 and budget.slots.Detail > 1 then
						GoreMarks.pool(
							limb.Position,
							BLOOD.PoolPiece * entry.bulk,
							entry.seed + which,
							floorUnder(limb)
						)
					else
						GoreMarks.drop(limb.Position, Vector3.new(1, -6, 1), 0.7 * entry.bulk)
					end
				end)
			end
		end
		if entry.pooled and #entry.limbs == 0 then
			table.remove(fallen, index)
		end
	end
end

local function updateSmoking(now: number)
	for index = #smoking, 1, -1 do
		local entry = smoking[index]
		if entry.trunk.Parent == nil or now > entry.until_ then
			table.remove(smoking, index)
		elseif now >= entry.nextAt then
			entry.nextAt = now + 0.34
			puff(entry.trunk.Position)
		end
	end
end

-- Where a piece of meat came to rest: a smear under it.
local function meatLanded(position: Vector3)
	GoreMarks.drop(position, Vector3.new(0.6, -8, 0.4), random:NextNumber(0.24, 0.42))
end

local function update(deltaTime: number)
	-- Only ever non-empty when this controller owns the lens, but keyed off the
	-- pool rather than off the flag so a droplet can never be left frozen on
	-- screen by a late fallback.
	if #droplets > 0 then
		updateDroplets(deltaTime)
	end

	local now = os.clock()
	GoreMarks.step(now)
	GoreWounds.step(now)
	GoreLeaving.step(now)

	sweepAccumulator += deltaTime
	if sweepAccumulator < SWEEP_INTERVAL then
		return
	end
	sweepAccumulator = 0

	--[[ REDUCE MOTION: drops appear where they land, pools and runs at their full size, meat
	     does not spin and a leaving body fades where it lies. Nothing is taken away. ]]
	local still = UiMotion.isReduced()
	GoreMarks.setStill(still)
	GoreMeat.setStill(still)
	GoreLeaving.setStill(still)

	GoreMarks.sweep(now)
	GoreWounds.sweep(now)
	GoreMeat.sweep(now, meatLanded)
	updateFallen(now)
	updateSmoking(now)
end

--[[
	Makes the rings this device can carry, empty. Called from init, and again if Device
	changes its answer, which a mouse plugged into a tablet does: a slot has as many pieces
	as its device draws, so another device's are no use to it and go.
]]
local function buildRings()
	budget = GoreConfig.budgetFor(Device.get())
	folder:ClearAllChildren()
	table.clear(sprays)
	sprayCursor = 0
	table.clear(fallen)
	table.clear(smoking)
	GoreMarks.build(folder, budget.slots)
	GoreWounds.build(folder, budget.slots)
	GoreMeat.build(folder, budget.slots)
	applySettings()
	fillRings()
end

function GoreController:init()
	folder = Instance.new("Folder")
	folder.Name = "FL_Gore"
	folder.Parent = Workspace
	trove:add(folder)

	--[[ The camera exists by now, so this is the first answer worth trusting. ]]
	buildRings()
	trove:add(Device.changed:connect(function()
		if GoreConfig.budgetFor(Device.get()).slots ~= budget.slots then
			buildRings()
		end
	end))
end

function GoreController:start()
	--[[ Decided once, here, rather than per hit: every controller has been
	     required by now, so a missing OverlayController is missing for good and
	     this client owns its own lens blood for the session. ]]
	local overlay = Registry.find("OverlayController")
	overlayOwnsScreenBlood = overlay ~= nil and typeof(overlay.screenEffect) == "function"
	if not overlayOwnsScreenBlood then
		buildScreenLayer()
		--[[ Only connected in the fallback case. OverlayController listens to
		     this same remote and spawns DropletsPerHit off it, so connecting
		     here as well would double the blood on every hit taken. ]]
		trove:connect(Remotes.Event.DamageTaken.OnClientEvent, function(payload: any)
			if typeof(payload) == "table" then
				spawnDroplets(SCREEN.DropletsPerHit)
			end
		end)
	end

	trove:connect(Remotes.Event.GoreEvent.OnClientEvent, onGoreEvent)
	trove:connect(RunService.Heartbeat, update)
	--[[ The map takes its floors along when it goes, and the blood on Terrain would be left
	     lying in the next one. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.MapPhase), function()
		if Workspace:GetAttribute(Attributes.Game.MapPhase) == "Unload" then
			self:clearAll()
		end
	end)
	GoreLeaving.start()
end

function GoreController:destroy()
	trove:destroy()
	GoreLeaving.stop()
	table.clear(sprays)
	table.clear(droplets)
	screenGui = nil
end

Registry.register("GoreController", GoreController)

return GoreController
