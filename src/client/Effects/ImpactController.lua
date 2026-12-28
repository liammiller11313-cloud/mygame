--!nonstrict
--[[
	ImpactController — the quarter of a second between the trigger and the wall.

	Three jobs, all of them pure decoration and all of them the difference
	between a hitscan weapon that feels like a laser pointer and one that feels
	like a gun:

	  TRACERS       a streak of light that leaves the muzzle and flies to where the
	                round stopped
	  SURFACE HITS  sparks, dust, debris and a hole, chosen by what was struck
	  REMOTE FIRE   a teammate's muzzle flash, so you can see who is engaging

	── WHY MATERIALS MATTER MORE THAN THEY LOOK LIKE THEY SHOULD ───────────────
	A firefight only feels like it is happening in a PLACE if the place answers
	back differently. Concrete coughs dust, metal throws sparks that bounce and
	die, wood spits splinters, glass shatters bright and leaves almost nothing,
	water jumps straight up the normal and leaves no mark at all. The MATERIALS
	table below is the whole of that idea, and it is the single highest-value
	thing in this file. The Roblox material -> class mapping mirrors
	BallisticsService's MATERIAL_SOUND exactly so that what you see and what you
	hear never disagree about what you just shot.

	── AUDIO IS NOT MINE, BUT FOR YOUR OWN ROUNDS ──────────────────────────────
	BallisticsService plays AudioConfig.Impact[class] at the hit position for
	everybody but the shooter, and MeleeService does the same for a swing that
	lands on geometry, for everybody. Playing the same definition again here would
	double those, so for them this controller is silent.

	── YOUR OWN ROUNDS COME FIRST ──────────────────────────────────────────────
	The sparks, the hole and the sound of a round the player here has fired are on
	the frame of the press: Effects/HitFeel calls `land`. The server's ImpactEffect
	for the same round comes a round trip later, names the shot, and is left out. One
	for a round of ours that this screen had going elsewhere is drawn, and heard, then.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	An SMG at 900rpm is fifteen tracers a second PER SHOOTER, and a shotgun is
	several impacts from one trigger pull. Nothing here allocates per shot that
	it can avoid:
	  * every visual comes out of a fixed-size ring buffer, so "cap concurrent
	    effects and drop the oldest" is not a check, it is the data structure
	  * ParticleEmitters are created once, per pooled node, and re-aimed rather
	    than rebuilt; the ColorSequences and NumberSequences they need are built
	    once at module load and assigned by reference
	  * an impact node whose material class has not changed skips its property
	    writes entirely, which is the common case when a firefight settles into
	    one room
	  * ONE render step drives every flight and every fade in the file, after the
	    camera and the gun have been placed, so a shot starts at the barrel you see

	Every pooled part is CanQuery = false. A spent tracer or a bullet hole that
	answered a raycast would eat the next round fired through the same space,
	and the player would never find out why their shot missed.

	── WHEN THE WALL IS NOT THERE ANY MORE ─────────────────────────────────────
	DestructionService breaks windows and props, and DebrisController throws the
	pieces. Three things here answer to it. A hole is a disc pressed against a
	surface, so `clearHoles` takes every one off a part that has just broken and
	refuses new ones inside it for a moment afterwards: ImpactEffect is
	unreliable and unordered, and a shot that landed a frame before the break
	can arrive a frame after it. `spawnImpact` takes `noHole`, which is how the
	break's own burst of glitter avoids drawing the very hole the break just
	took away. And a round into a hard wall knocks a chip off it — that is
	DebrisController's to throw; this file only says where.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HitFeel = require(script.Parent.HitFeel)
local MuzzleFlash = require(script.Parent.MuzzleFlash)
local TeamLasers = require(script.Parent.TeamLasers)
local WorkedGuns = require(script.Parent.WorkedGuns)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BenchRoom = require(Shared.Util.BenchRoom)
local DestructionConfig = require(Shared.Config.DestructionConfig)
local Device = require(Shared.Util.Device)
local Enums = require(Shared.Enums)
local GoreConfig = require(Shared.Config.GoreConfig)
local GunBuild = require(Shared.Util.GunBuild)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

--[[ One each, re-read in init and on Device.changed. Multiplied at emit time
     rather than baked into the MATERIALS table so a class change takes effect on
     the next shot instead of needing the table rebuilt. ]]
local sparkScale = 1
local dustScale = 1

local DAMAGE = Enums.DamageType

-- After the camera (+1) and the gun in your hands (+3) have been placed.
local RENDER_NAME = "FL_ImpactController"
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 4

--[[ Effects past here are never drawn. The same distance the server uses to
     decide whether to send them at all (GoreConfig.Budget.CullDistance), so a
     client that receives an event from just inside the radius and then turns
     around does not keep paying for it. ]]
local CULL_DISTANCE = GoreConfig.Budget.CullDistance
local CULL_DISTANCE_SQUARED = CULL_DISTANCE * CULL_DISTANCE

--[[
	A tracer is a suggestion of a round in flight, not a projectile: the hit has
	been decided by the time it is drawn. It was one straight stick of light from
	end to end for a twentieth of a second, and stood still while the gun moved on.

	Now it is a point with a tail. The point crosses the room in LEAST seconds at
	the least, which is three frames, and MOST at the most; the tail stays in the
	barrel for TAIL seconds and then follows it in. LEAD is how far along it is on
	the first frame, so that a shot is there the moment the trigger is pulled. All
	of it is over in a tenth of a second: long enough to register in peripheral
	vision, short enough that eight of them never turn the screen into a light show.
	No config owns this: WeaponConfig carries the width and the color.
]]
local TRACER_SPEED = 1500 -- studs a second
local TRACER_LEAST = 0.045
local TRACER_MOST = 0.14
local TRACER_TAIL = 0.035
local TRACER_LEAD = 1 / 60
local TRACER_POOL = 32

--[[ How wide it is at the point, against WeaponConfig's tracerWidth, and at the end
     that is still in the barrel. The light round it is this much wider again. And
     never thinner than about a pixel, this share of how far off it is, or a round
     down a street breaks into dots. ]]
local TRACER_POINT = 1.5
local TRACER_ROOT = 0.35
local TRACER_GLOW = 4.5
local TRACER_THIN = 0.0014

--[[ Solid at the point. The near end is there while it is in the barrel and gone
     as soon as it has left. ]]
local TRACER_IN_BARREL = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.25),
	NumberSequenceKeypoint.new(1, 0),
})
local TRACER_IN_FLIGHT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0.45),
	NumberSequenceKeypoint.new(1, 0),
})
local TRACER_GLOW_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.6, 0.86),
	NumberSequenceKeypoint.new(1, 0.72),
})
local TRACER_HOT = Color3.fromRGB(255, 252, 244)

-- The light round a round is one more Beam on each, and a phone does without it.
local tracerGlow = true

-- Below this a tracer is a dot on the muzzle, and CFrame.lookAt has nothing to
-- aim at. Point-blank shots get the muzzle flash and the impact instead.
local MIN_TRACER_LENGTH = 1.5

-- Impact nodes hold their particles for the longest lifetime in MATERIALS plus
-- slack. Twenty-four is comfortably more than a four-player firefight produces
-- inside that window, so a node is never re-aimed while its last burst is
-- still bright.
local IMPACT_POOL = 24

--[[ Bullet holes. GoreConfig owns blood decal lifetimes; nothing owns these,
     because a hole in a wall is not gore. They outlive the fight that made
     them by design — a room you have already fought through should look like
     it. ]]
--[[ A hole is four small solid parts (spawnHole), resident for the better part of
     half a minute. Desktop and console keep the full set, 224 parts — see the note
     above on a fought-through room looking like it. A tablet keeps the look and
     pays for 128. On a phone a hole is a few pixels across: there it is the pit and
     one piece of its rim, 36 parts in all.

     Set in init, not here: Device answers its safe floor before the camera
     exists, and a desktop that asked too early would spend the round with a
     phone's pool. `holeSlot` creates its slots lazily, so raising this later
     simply lets the ring buffer grow into it. ]]
local HOLE_POOL = 56
local HOLE_PARTS = 4
local HOLE_LIFETIME = 26
local HOLE_FADE = 5
local HOLE_THICKNESS = 0.06

--[[ Measured in init, and again on Device.changed.

     Defined HERE rather than beside sparkScale/dustScale at the top of the file,
     which is where it was first written: above the `local HOLE_POOL`, the name
     is not in scope yet, so `HOLE_POOL = ...` silently declared a GLOBAL and the
     real pool stayed at 56 on every device. selene caught it as an unused
     definition, which is what that mistake looks like from the outside. ]]
local function adoptDeviceScale()
	sparkScale = Device.pick({ Mobile = 0.5, Tablet = 0.7 }, 1)
	dustScale = Device.pick({ Mobile = 0.35, Tablet = 0.6 }, 1)
	HOLE_POOL = Device.pick({ Mobile = 18, Tablet = 32 }, 56)
	HOLE_PARTS = Device.pick({ Mobile = 2, Tablet = 4 }, 4)
	tracerGlow = Device.pick({ Mobile = false, Tablet = true }, true)
end

--[[ How far the face of each layer stands off the surface: near enough to lie flat on
     it, and far enough apart that nothing flickers against the wall or the layer under
     it. Paint goes over a hole's rim and under the rest, so a round into wet paint
     still shows.

     Holes overlap, so each one also stands LIFT further out than the last, eight deep,
     and the second piece of a rim half of that over the first. From across a street
     so thin a step is nothing, and it does not matter there: a layer is one flat
     color on any one wall, so whichever is drawn is the same. Give every
     hole a shade of its own and a burst into one spot starts to shimmer. ]]
local FACE_RIM = 0.02
local FACE_PAINT = 0.035
local FACE_SLOPE = 0.05
local FACE_PIT = 0.065
local LIFT = 0.0007
local LIFTS = 8

--[[ The boxes of parts that have just broken, kept for BROKEN_MEMORY seconds
     so a late ImpactEffect cannot hang a hole in the gap they left. See
     clearHoles. Long enough to outlast any jitter an unreliable packet can
     carry and still arrive at all; short enough that a hole in the wall
     behind the window, shot through the gap a moment later, is drawn.

     BROKEN_MARGIN pads the box. A hole sits a few hundredths off the surface,
     and a margin a little wider than that catches it without reaching the next
     wall over.

     BROKEN_POOL is where the list starts, not a ceiling: see clearHoles. ]]
local BROKEN_POOL = 32
local BROKEN_MEMORY = 2
local BROKEN_MARGIN = 0.15

--[[ The surfaces a round chips, by DestructionConfig.kindFor. Glass shatters
     and has no chip to give, and Soft is everything unlisted — plastic,
     fabric, grass, mud — where a flake of the surface flying off would be a
     lie about what it is made of. ]]
local CHIP_KINDS: { [string]: boolean } = { Stone = true, Wood = true, Metal = true }

-- A remote muzzle flash is one frame of light in somebody else's hands. Longer
-- than this and a teammate firing an SMG looks like they are holding a torch.
local FLASH_TIME = 0.05
local FLASH_POOL = 10
local FLASH_LIGHT_RANGE = 14
local FLASH_LIGHT_BRIGHTNESS = 3.2

--[[ How much of an effect a given kind of damage earns. A shotgun lands up to
     four impact events from one trigger pull and they must add up to one blast
     rather than four rifle hits; an explosion is allowed to be enormous. ]]
local DAMAGE_SCALE: { [string]: number } = {
	[DAMAGE.Bullet] = 1.0,
	[DAMAGE.Pellet] = 0.55,
	[DAMAGE.Melee] = 0.7,
	[DAMAGE.Explosive] = 1.7,
}
local DEFAULT_DAMAGE_SCALE = 1.0

-- Engine textures, not marketplace assets: these ship with the client and are
-- always available, unlike everything in AudioConfig.
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local DUST_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local random = Random.new()

-- ── material classes ────────────────────────────────────────────────────────

local function solid(color: Color3): ColorSequence
	return ColorSequence.new(color)
end

local function twoTone(from: Color3, to: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, from),
		ColorSequenceKeypoint.new(1, to),
	})
end

--[[ Particles start at their size and shrink to nothing rather than popping
     out of existence, which is most of what separates a puff of dust from a
     handful of confetti. ]]
local function shrink(start: number, peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, start),
		NumberSequenceKeypoint.new(0.35, peak),
		NumberSequenceKeypoint.new(1, 0),
	})
end

local function fadeOut(start: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, start),
		NumberSequenceKeypoint.new(0.7, start),
		NumberSequenceKeypoint.new(1, 1),
	})
end

--[[
	One entry per surface class. `spark` is the fast, bright, gravity-bound
	layer that reads at the instant of the hit; `dust` is the slow cloud that
	tells you what the wall is made of half a second later.

	The colours here are the only invented numbers in this file. No config
	describes what concrete dust looks like, because no gameplay decision
	depends on it — if one ever does, this table is the place it moves from.

	`holeSize` is the whole mark, `holeColor` the pit in the middle of it, and `rim`
	what the round broke off round that: its color, the color of the slope down to
	the pit, and the two flat ovals it is made of, laid across each other. `long`
	and `wide` are an oval's size as a share of the mark's, `turn` is how many
	degrees lie between the two, and with `grain` both run along the board (grainOf)
	instead of any way round. With `dust` they are what the round has left ON the
	wall, and not something broken out of it: the wall shows through (dustOn). A class
	with no holeColor keeps no mark. See spawnHole.
]]
local GRAVITY_PULL = Vector3.new(0, -84, 0)
local NO_PULL = Vector3.zero

local MATERIALS = {
	Concrete = {
		sparkCount = 4,
		sparkColor = twoTone(Color3.fromRGB(255, 236, 196), Color3.fromRGB(150, 142, 128)),
		sparkSize = shrink(0.09, 0.06),
		sparkSquash = 0,
		sparkSpeed = NumberRange.new(9, 20),
		sparkLifetime = NumberRange.new(0.14, 0.3),
		sparkLight = 0.6,
		sparkSpread = 42,
		sparkDrag = 3,
		sparkAcceleration = GRAVITY_PULL,

		dustCount = 11,
		dustColor = twoTone(Color3.fromRGB(184, 178, 166), Color3.fromRGB(122, 117, 108)),
		dustSize = shrink(0.5, 1.5),
		dustSpeed = NumberRange.new(2.5, 7),
		dustLifetime = NumberRange.new(0.35, 0.75),
		dustSpread = 62,
		dustTransparency = fadeOut(0.35),

		holeColor = Color3.fromRGB(30, 28, 26),
		holeSize = 0.5,
		rim = {
			dust = true,
			color = Color3.fromRGB(182, 176, 164),
			slope = Color3.fromRGB(110, 104, 95),
			long = NumberRange.new(0.78, 1.05),
			wide = NumberRange.new(0.6, 0.85),
			turn = NumberRange.new(38, 75),
		},
	},

	Metal = {
		sparkCount = 16,
		sparkColor = twoTone(Color3.fromRGB(255, 246, 214), Color3.fromRGB(226, 108, 24)),
		sparkSize = shrink(0.1, 0.05),
		sparkSquash = 0,
		sparkSpeed = NumberRange.new(20, 46),
		sparkLifetime = NumberRange.new(0.16, 0.42),
		sparkLight = 1,
		sparkSpread = 54,
		sparkDrag = 1.5,
		sparkAcceleration = GRAVITY_PULL,

		dustCount = 3,
		dustColor = solid(Color3.fromRGB(96, 92, 88)),
		dustSize = shrink(0.35, 0.9),
		dustSpeed = NumberRange.new(2, 5),
		dustLifetime = NumberRange.new(0.25, 0.5),
		dustSpread = 50,
		dustTransparency = fadeOut(0.55),

		holeColor = Color3.fromRGB(18, 17, 17),
		holeSize = 0.34,
		-- Bare metal where the paint has gone, and hardly any of it.
		rim = {
			dust = true,
			color = Color3.fromRGB(176, 174, 168),
			slope = Color3.fromRGB(86, 84, 82),
			long = NumberRange.new(0.72, 0.88),
			wide = NumberRange.new(0.68, 0.8),
			turn = NumberRange.new(40, 50),
		},
	},

	Wood = {
		-- Splinters, not sparks: slower, no light, and they tumble out flat.
		sparkCount = 9,
		sparkColor = twoTone(Color3.fromRGB(176, 132, 78), Color3.fromRGB(96, 66, 36)),
		sparkSize = shrink(0.26, 0.16),
		sparkSquash = 1.5,
		sparkSpeed = NumberRange.new(7, 17),
		sparkLifetime = NumberRange.new(0.3, 0.65),
		sparkLight = 0,
		sparkSpread = 46,
		sparkDrag = 2,
		sparkAcceleration = GRAVITY_PULL,

		dustCount = 6,
		dustColor = twoTone(Color3.fromRGB(168, 136, 94), Color3.fromRGB(108, 86, 58)),
		dustSize = shrink(0.4, 1.1),
		dustSpeed = NumberRange.new(2, 6),
		dustLifetime = NumberRange.new(0.3, 0.6),
		dustSpread = 58,
		dustTransparency = fadeOut(0.4),

		holeColor = Color3.fromRGB(28, 19, 12),
		holeSize = 0.44,
		-- Torn along the grain, down to wood that has never seen daylight.
		rim = {
			color = Color3.fromRGB(186, 149, 102),
			slope = Color3.fromRGB(108, 76, 46),
			long = NumberRange.new(1.05, 1.5),
			wide = NumberRange.new(0.42, 0.62),
			turn = NumberRange.new(10, 26),
			grain = true,
		},
	},

	Glass = {
		-- Glass is all shard and no cloud, and it barely marks.
		sparkCount = 18,
		sparkColor = twoTone(Color3.fromRGB(236, 250, 255), Color3.fromRGB(158, 198, 214)),
		sparkSize = shrink(0.13, 0.07),
		sparkSquash = 0,
		sparkSpeed = NumberRange.new(14, 34),
		sparkLifetime = NumberRange.new(0.3, 0.7),
		sparkLight = 0.75,
		sparkSpread = 70,
		sparkDrag = 1,
		sparkAcceleration = GRAVITY_PULL,

		dustCount = 2,
		dustColor = solid(Color3.fromRGB(214, 230, 236)),
		dustSize = shrink(0.25, 0.6),
		dustSpeed = NumberRange.new(1.5, 4),
		dustLifetime = NumberRange.new(0.2, 0.4),
		dustSpread = 40,
		dustTransparency = fadeOut(0.7),

		holeColor = Color3.fromRGB(70, 84, 92),
		holeSize = 0.42,
		-- Cracks, and a ring of crushed glass.
		rim = {
			color = Color3.fromRGB(212, 228, 236),
			slope = Color3.fromRGB(226, 238, 243),
			long = NumberRange.new(1.4, 2.6),
			wide = NumberRange.new(0.08, 0.11),
			turn = NumberRange.new(50, 90),
		},
	},

	Water = {
		-- Straight up the normal, and it leaves nothing behind.
		sparkCount = 13,
		sparkColor = twoTone(Color3.fromRGB(226, 244, 250), Color3.fromRGB(140, 176, 194)),
		sparkSize = shrink(0.14, 0.09),
		sparkSquash = 0,
		sparkSpeed = NumberRange.new(10, 24),
		sparkLifetime = NumberRange.new(0.25, 0.55),
		sparkLight = 0.35,
		sparkSpread = 26,
		sparkDrag = 2.5,
		sparkAcceleration = GRAVITY_PULL,

		dustCount = 6,
		dustColor = solid(Color3.fromRGB(206, 226, 234)),
		dustSize = shrink(0.45, 1.2),
		dustSpeed = NumberRange.new(2, 6),
		dustLifetime = NumberRange.new(0.3, 0.6),
		dustSpread = 44,
		dustTransparency = fadeOut(0.5),

		holeColor = nil,
		holeSize = 0,
		rim = nil,
	},

	Dirt = {
		sparkCount = 6,
		sparkColor = twoTone(Color3.fromRGB(122, 96, 64), Color3.fromRGB(72, 56, 38)),
		sparkSize = shrink(0.2, 0.12),
		sparkSquash = 0,
		sparkSpeed = NumberRange.new(6, 15),
		sparkLifetime = NumberRange.new(0.3, 0.6),
		sparkLight = 0,
		sparkSpread = 40,
		sparkDrag = 3,
		sparkAcceleration = GRAVITY_PULL,

		dustCount = 13,
		dustColor = twoTone(Color3.fromRGB(140, 116, 84), Color3.fromRGB(84, 68, 48)),
		dustSize = shrink(0.55, 1.7),
		dustSpeed = NumberRange.new(2, 6),
		dustLifetime = NumberRange.new(0.4, 0.85),
		dustSpread = 66,
		dustTransparency = fadeOut(0.3),

		holeColor = Color3.fromRGB(28, 22, 16),
		holeSize = 0.7,
		rim = {
			dust = true,
			color = Color3.fromRGB(128, 104, 75),
			slope = Color3.fromRGB(74, 58, 42),
			long = NumberRange.new(0.8, 1.1),
			wide = NumberRange.new(0.65, 0.9),
			turn = NumberRange.new(38, 75),
		},
	},
}

--[[ Roblox material -> class. Mirrors BallisticsService's MATERIAL_SOUND so the
     sparks and the sound always agree on what was hit. If a material is added
     there, add it here; the two tables are one idea in two places because
     Shared owns no material taxonomy to put it in. ]]
local MATERIAL_CLASS: { [Enum.Material]: string } = {
	[Enum.Material.Concrete] = "Concrete",
	[Enum.Material.Brick] = "Concrete",
	[Enum.Material.Cobblestone] = "Concrete",
	[Enum.Material.Rock] = "Concrete",
	[Enum.Material.Slate] = "Concrete",
	[Enum.Material.Pavement] = "Concrete",
	[Enum.Material.Limestone] = "Concrete",
	[Enum.Material.Metal] = "Metal",
	[Enum.Material.DiamondPlate] = "Metal",
	[Enum.Material.CorrodedMetal] = "Metal",
	[Enum.Material.Foil] = "Metal",
	[Enum.Material.Wood] = "Wood",
	[Enum.Material.WoodPlanks] = "Wood",
	[Enum.Material.Glass] = "Glass",
	[Enum.Material.Ice] = "Glass",
	[Enum.Material.Water] = "Water",
	[Enum.Material.Grass] = "Dirt",
	[Enum.Material.LeafyGrass] = "Dirt",
	[Enum.Material.Ground] = "Dirt",
	[Enum.Material.Mud] = "Dirt",
	[Enum.Material.Sand] = "Dirt",
	[Enum.Material.Snow] = "Dirt",
}
local DEFAULT_CLASS = "Concrete"

-- ── state ───────────────────────────────────────────────────────────────────

local ImpactController = {}

local trove = Trove.new()

local folder: Folder
local enabled = true

--[[ `source` is the end of the barrel it came out of, for as long as the tail is in
     it; `from` is where that was last. `bornAt` is nil until its first frame. ]]
type TracerSlot = {
	tail: Attachment,
	head: Attachment,
	core: Beam,
	glow: Beam?,
	weaponId: string?,
	source: Attachment?,
	from: Vector3,
	to: Vector3,
	width: number,
	flight: number,
	bornAt: number?,
	live: boolean,
	leaving: boolean,
}
type ImpactSlot = { part: BasePart, spark: ParticleEmitter, dust: ParticleEmitter, class: string? }
--[[ `parts` are in HOLE_SHAPES' order and made as they are first needed; `used` is how
     many of them this mark has, because a splat takes a slot over from a hole. ]]
type HoleSlot = {
	parts: { BasePart },
	used: number,
	bornAt: number,
	transparency: number,
	clear: number, -- how much of the wall shows through its rim
}
type FlashSlot = { flash: any, light: PointLight, until_: number }
type BrokenBox = { cframe: CFrame, half: Vector3, until_: number }

local tracers: { TracerSlot } = table.create(TRACER_POOL)
local impacts: { ImpactSlot } = table.create(IMPACT_POOL)
local holes: { HoleSlot } = table.create(HOLE_POOL)
local flashes: { FlashSlot } = table.create(FLASH_POOL)
local brokenBoxes: { BrokenBox } = table.create(BROKEN_POOL)

local tracerCursor = 0
local impactCursor = 0
local holeCursor = 0
local flashCursor = 0

--[[ The latest moment any entry in brokenBoxes is still live. Nearly every
     hole in a round is drawn with nothing broken nearby in the last two
     seconds, and this turns the check for that into one comparison. ]]
local brokenUntil = 0

-- Cached lookups, resolved lazily because controllers register in any order.
local weapons: any = nil
local debris: any = nil

--[[ Muzzle sources for other players' guns, keyed by player. Rebuilt when
     their character changes and re-probed at most once a second, because at
     900rpm a remote SMG would otherwise search a rig fifteen times a second. ]]
local muzzles: { [Player]: { character: Model?, attachment: Attachment?, nextProbe: number } } = {}

-- ── helpers ─────────────────────────────────────────────────────────────────

--[[ A CFrame whose LookVector is `direction`, safe when the direction is
     straight up or down (CFrame.lookAt with the default up vector is degenerate
     there and produces NaN, which propagates into a part position and kills the
     whole effect silently). ]]
local function faceAlong(position: Vector3, direction: Vector3): CFrame
	local up = if math.abs(direction.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAt(position, position + direction, up)
end

local function cameraPosition(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function tooFar(position: Vector3): boolean
	local eye = cameraPosition()
	if not eye then
		return true
	end
	local delta = position - eye
	return delta:Dot(delta) > CULL_DISTANCE_SQUARED
end

local function weaponController(): any
	if weapons == nil then
		weapons = Registry.find("WeaponController") or false
	end
	return weapons or nil
end

local function debrisController(): any
	if debris == nil then
		debris = Registry.find("DebrisController") or false
	end
	return debris or nil
end

local function newEffectPart(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = folder
	return part
end

-- ── tracers ─────────────────────────────────────────────────────────────────

--[[ Every tracer hangs on this one part, which stands at the middle of the world and
     is never seen, so an attachment's own position is its place in the world. ]]
local tracerHost: BasePart? = nil

local function newStreak(name: string, tail: Attachment, head: Attachment, brightness: number): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0 = tail
	beam.Attachment1 = head
	beam.FaceCamera = true
	beam.Segments = 4
	-- Light of its own, laid over what is behind it.
	beam.LightInfluence = 0
	beam.LightEmission = 1
	beam.Brightness = brightness
	beam.Enabled = false
	return beam
end

local function tracerSlot(): TracerSlot
	local host = tracerHost
	if not host then
		host = newEffectPart("FL_Tracers")
		host.CFrame = CFrame.identity
		tracerHost = host
	end
	tracerCursor = (tracerCursor % TRACER_POOL) + 1
	local slot = tracers[tracerCursor]
	if not slot then
		local tail, head = Instance.new("Attachment"), Instance.new("Attachment")
		tail.Name, head.Name = "Tail", "Head"
		tail.Parent, head.Parent = host, host
		local core = newStreak("Round", tail, head, 3)
		core.Parent = host
		slot = {
			tail = tail,
			head = head,
			core = core,
			glow = nil,
			weaponId = nil,
			source = nil,
			from = Vector3.zero,
			to = Vector3.zero,
			width = 0,
			flight = TRACER_LEAST,
			bornAt = nil,
			live = false,
			leaving = false,
		}
		tracers[tracerCursor] = slot
	end
	if tracerGlow and not slot.glow then
		local glow = newStreak("Light", slot.tail, slot.head, 1)
		glow.Transparency = TRACER_GLOW_FADE
		glow.Parent = host
		slot.glow = glow
		slot.weaponId = nil -- so that the next shot colors this one too
	end
	return slot
end

local function endTracer(slot: TracerSlot)
	slot.live = false
	slot.source = nil
	slot.core.Enabled = false
	if slot.glow then
		slot.glow.Enabled = false
	end
end

--[[ One tracer, one frame on. The first one it is seen on is its start, whatever
     part of the frame the shot fell in. ]]
local function stepTracer(slot: TracerSlot, now: number, eye: Vector3)
	local bornAt = slot.bornAt or now
	slot.bornAt = bornAt
	local age = now - bornAt + TRACER_LEAD
	if age >= slot.flight + TRACER_TAIL then
		endTracer(slot)
		return
	end

	local inBarrel = age <= TRACER_TAIL
	local source = slot.source
	if source and inBarrel and source:IsDescendantOf(Workspace) then
		slot.from = source.WorldPosition
	end
	if slot.leaving == inBarrel then
		slot.leaving = not inBarrel
		slot.core.Transparency = if inBarrel then TRACER_IN_BARREL else TRACER_IN_FLIGHT
	end

	local from, way = slot.from, slot.to - slot.from
	local head = from + way * math.min(age / slot.flight, 1)
	slot.head.Position = head
	slot.tail.Position = from + way * math.max((age - TRACER_TAIL) / slot.flight, 0)

	local point = math.max(slot.width * TRACER_POINT, (head - eye).Magnitude * TRACER_THIN)
	slot.core.Width1 = point
	slot.core.Width0 = if inBarrel then slot.width * TRACER_ROOT else 0
	slot.core.Enabled = true
	local glow = slot.glow
	if glow then
		glow.Width1 = point * TRACER_GLOW
		glow.Width0 = 0
		glow.Enabled = tracerGlow
	end
end

--[[
	The round on its way. Beams and not a stretched Neon box, because a Beam comes to
	a point, fades along its length and always shows its width to whoever is looking.
	Every one of them is made once and used again: a shot makes nothing.

	`source` is the Muzzle the shot leaves by, when there is one: the start of the
	streak stays on it until the round has left the barrel. A gun that is carried
	forward at a run is a third of a stud further on every frame, and a line that
	began where the muzzle WAS came out of the middle of the gun.
]]
--[[ `tint` overrides the weapon's own tracerColor for this shot, and exists for
     exactly one gun: a paintball gun whose pellets are all the same green is a
     paintball gun that lies about what it is about to do to the wall. The
     colour comes off the shot seed, so the streak the shooter draws locally and
     the splat the server puts down are the same colour without either of them
     asking the other. See WeaponConfig.paintColor. ]]
function ImpactController:drawTracer(
	origin: Vector3,
	endPosition: Vector3,
	weaponId: string,
	tint: Color3?,
	source: Attachment?
)
	if not enabled or typeof(origin) ~= "Vector3" or typeof(endPosition) ~= "Vector3" then
		return
	end
	local definition = WeaponConfig.get(weaponId)
	if not definition or definition.tracerWidth <= 0 then
		return
	end

	local delta = endPosition - origin
	local length = delta.Magnitude
	if length < MIN_TRACER_LENGTH then
		return
	end
	--[[ Culled by the point of the line NEAREST the eye, not by its far end.
	     A miss into the sky ends at the gun's full range, past the cull
	     distance, so the shooter's own tracers vanished for every shot into the
	     open and every shot at something far away. ]]
	local eye = cameraPosition()
	if not eye then
		return
	end
	local along = math.clamp((eye - origin):Dot(delta) / (length * length), 0, 1)
	local nearest = origin + delta * along
	if (nearest - eye):Dot(nearest - eye) > CULL_DISTANCE_SQUARED then
		return
	end

	local slot = tracerSlot()
	local tinted = typeof(tint) == "Color3"
	if tinted or slot.weaponId ~= weaponId then
		-- White-hot at the point, the gun's own color behind it. Paint is paint all the way.
		local color: Color3 = if tinted then tint :: Color3 else definition.tracerColor
		slot.core.Color = if tinted then ColorSequence.new(color) else ColorSequence.new(color, TRACER_HOT)
		if slot.glow then
			slot.glow.Color = ColorSequence.new(color)
		end
		slot.weaponId = if tinted then nil else weaponId
	end
	slot.source = source
	slot.from, slot.to = origin, endPosition
	slot.width = definition.tracerWidth
	slot.flight = math.clamp(length / TRACER_SPEED, TRACER_LEAST, TRACER_MOST)
	slot.bornAt = nil
	slot.live = true
	-- The next frame draws it, and writes the near end's look because it cannot match this.
	slot.leaving = true
end

local function updateTracers(now: number)
	local eye = cameraPosition()
	for _, slot in tracers do
		if slot.live then
			if eye then
				stepTracer(slot, now, eye)
			else
				endTracer(slot)
			end
		end
	end
end

-- ── surface impacts ─────────────────────────────────────────────────────────

local function newEmitter(host: BasePart, name: string, texture: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	-- Emit along the part's front face, which faceAlong points down the normal.
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-180, 180)
	emitter.Parent = host
	return emitter
end

local function impactSlot(): ImpactSlot
	impactCursor = (impactCursor % IMPACT_POOL) + 1
	local slot = impacts[impactCursor]
	if not slot then
		local part = newEffectPart("FL_Impact")
		part.Size = Vector3.new(0.1, 0.1, 0.1)
		slot = {
			part = part,
			spark = newEmitter(part, "Spark", SPARK_TEXTURE),
			dust = newEmitter(part, "Dust", DUST_TEXTURE),
			class = nil,
		}
		impacts[impactCursor] = slot
	end
	return slot
end

--[[ Every property that describes the surface, applied only when the pooled
     node is being reused for a DIFFERENT material. A firefight in one room hits
     the same class over and over, so this skips almost every write. ]]
local function applyClass(slot: ImpactSlot, className: string, class: any)
	if slot.class == className then
		return
	end
	slot.class = className

	local spark = slot.spark
	spark.Color = class.sparkColor
	spark.Size = class.sparkSize
	-- Pulled out long and thin for wood, whose sparks are splinters.
	spark.Squash = NumberSequence.new(class.sparkSquash)
	spark.Speed = class.sparkSpeed
	spark.Lifetime = class.sparkLifetime
	spark.LightEmission = class.sparkLight
	spark.SpreadAngle = Vector2.new(class.sparkSpread, class.sparkSpread)
	spark.Drag = class.sparkDrag
	spark.Acceleration = class.sparkAcceleration

	local dust = slot.dust
	dust.Color = class.dustColor
	dust.Size = class.dustSize
	dust.Speed = class.dustSpeed
	dust.Lifetime = class.dustLifetime
	dust.Transparency = class.dustTransparency
	dust.SpreadAngle = Vector2.new(class.dustSpread, class.dustSpread)
	dust.Drag = 4
	dust.Acceleration = NO_PULL
end

--[[ The pit (or a splat), the two pieces of the rim, the slope between them. A piece of a rim
     is a flat oval that runs out into the wall. They were blocks, and close up a hole in a
     painted wall lay on two gray squares. (A cylinder cannot be longer than it is wide, a ball
     under a mesh can.) ]]
local HOLE_SHAPES = {
	{ name = "FL_BulletHole", shape = Enum.PartType.Cylinder },
	{ name = "FL_BulletRim", oval = true },
	{ name = "FL_BulletRim", oval = true },
	{ name = "FL_BulletSlope", shape = Enum.PartType.Cylinder },
}

-- The next slot in the ring, with `used` parts in it and the rest put away.
local function holeSlot(used: number): HoleSlot
	holeCursor = (holeCursor % HOLE_POOL) + 1
	local slot = holes[holeCursor]
	if not slot then
		slot = { parts = {}, used = 0, bornAt = 0, transparency = 0, clear = 0 }
		holes[holeCursor] = slot
	end
	for index = #slot.parts + 1, used do
		local part = newEffectPart(HOLE_SHAPES[index].name)
		if HOLE_SHAPES[index].oval then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		else
			part.Shape = HOLE_SHAPES[index].shape
		end
		part.Material = Enum.Material.SmoothPlastic
		slot.parts[index] = part
	end
	for index = used + 1, #slot.parts do
		slot.parts[index].Transparency = 1
	end
	slot.used = used
	return slot
end

local function fadeHole(slot: HoleSlot, transparency: number)
	for index = 1, slot.used do
		local own = if HOLE_SHAPES[index].oval then slot.clear else 0
		slot.parts[index].Transparency = 1 - (1 - own) * (1 - transparency)
	end
end

--[[ A flat disc pressed against the surface, `face` off it. A Decal would be the
     obvious tool and it is the wrong one: a Decal needs a Texture asset id, and this
     project deliberately ships with no asset ids at all. A thin cylinder needs
     nothing, reads correctly at every distance a player will see it from, and can be
     recycled like everything else here. ]]
local function layDisc(part: BasePart, flat: CFrame, face: number, across: number, color: Color3)
	part.Size = Vector3.new(HOLE_THICKNESS, across, across)
	-- A cylinder's flat ends are its local X; `flat` has the surface normal down -Z.
	part.CFrame = flat * CFrame.new(0, 0, HOLE_THICKNESS * 0.5 - face) * CFrame.Angles(0, math.pi * 0.5, 0)
	part.Color = color
end

--[[
	How wide a paint splat is, and why it is a constant rather than a multiple of
	the material's own holeSize.

	holeSize runs from 0.34 to 0.7 across the classes and is ZERO on the ones
	that do not mark at all. A paintball gun has to leave something on glass, so
	scaling off a number that is sometimes nothing would give a gun that silently
	stops working on certain surfaces — which is the exact failure the whole
	mark-without-recolouring path in PaintService exists to avoid. Twice the
	widest bullet hole and more, which reads as a splat rather than as a big hole.
]]
local SPLAT_SIZE = 1.5

local function inBox(cframe: CFrame, half: Vector3, position: Vector3): boolean
	local offset = cframe:PointToObjectSpace(position)
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

--[[ Whether a point is inside something that broke in the last BROKEN_MEMORY
     seconds. One comparison when nothing has, which is almost every hole. ]]
local function insideBroken(position: Vector3): boolean
	local now = os.clock()
	if now >= brokenUntil then
		return false
	end
	for _, box in brokenBoxes do
		if box.until_ > now and inBox(box.cframe, box.half, position) then
			return true
		end
	end
	return false
end

-- What a mark is on.
local function wallUnder(flat: CFrame): BasePart?
	local out = flat.LookVector
	local hit = Workspace:Raycast(flat.Position + out * 0.2, out * -0.6)
	return if hit then hit.Instance else nil
end

--[[
	The dust round a hole: its color, and how much of the wall shows through it.

	One dust for every wall was as light as chalk on a dark one and gray on a red one, with an
	edge as sharp as a card's. So it is mostly the wall's own color, and thin, and there are
	two of it one on the other: the first step from the wall into it is a small one everywhere.
	A wall with a picture on it has a color nobody can ask for: there the dust is its own and
	thinner still.

	The slope down to the pit is the same wall in its own shadow, or it stood round the hole in
	a dark wall as a gray ring.
]]
local DUST_OWN, DUST_CLEAR, DUST_CLEAR_PICTURE = 0.3, 0.55, 0.85

local function dustOn(wall: BasePart?, class: any): (Color3, number, Color3)
	local dust = class.rim.color
	if
		not wall
		or wall:IsA("Terrain")
		or (wall:IsA("MeshPart") and wall.TextureID ~= "")
		or wall:FindFirstChildWhichIsA("Decal")
		or wall:FindFirstChildWhichIsA("SurfaceAppearance")
		or wall:FindFirstChildWhichIsA("SpecialMesh")
	then
		return dust, DUST_CLEAR_PICTURE, class.rim.slope
	end
	return wall.Color:Lerp(dust, DUST_OWN), DUST_CLEAR, wall.Color:Lerp(class.holeColor, 0.55)
end

--[[ How far from upright the grain of the wood under a mark runs, in degrees about
     its face: along a board, however it has been nailed up, and up anything too wide
     to be one. ]]
local BOARD_WIDTH = 2.5

local function grainOf(flat: CFrame, board: BasePart?): number
	if not board then
		return 0
	end
	local at, size = flat:ToObjectSpace(board.CFrame), board.Size
	-- Its three sides as they lie in the face, longest first.
	local sides = { at.XVector * size.X, at.YVector * size.Y, at.ZVector * size.Z }
	table.sort(sides, function(a, b)
		return a.X * a.X + a.Y * a.Y > b.X * b.X + b.Y * b.Y
	end)
	local long, short = sides[1], sides[2]
	if Vector2.new(short.X, short.Y).Magnitude > BOARD_WIDTH then
		return 0
	end
	return math.deg(math.atan2(-long.X, long.Y))
end

local function spawnHole(position: Vector3, normal: Vector3, class: any, scale: number, paint: Color3?)
	--[[ A round that hit a pane or a crate a moment before it broke, whose
	     ImpactEffect lost the race with the break's WorldBroken: the remotes
	     are on different channels and only one of them is ordered. Drawing it
	     would hang a hole in the empty frame — the exact thing clearHoles has
	     just finished taking down. The sparks have already been drawn, and
	     they were right: the round did hit something. ]]
	if insideBroken(position) then
		return
	end
	--[[ Nor on the workbench of a round. What the round met is the unseen box round it (Round/GunBench), so
	     between its legs a hole would hang in the air, and be left there when the bench goes. ]]
	if BenchRoom.gap(position) < 0.1 then
		return
	end
	--[[ Paint overrides both the colour and the size, and it overrides the
	     REFUSAL too: a class with no hole of its own still takes a splat. ]]
	local color = paint or class.holeColor
	local size = if paint then SPLAT_SIZE else class.holeSize * scale
	if not color or size <= 0 then
		return
	end
	local slot = holeSlot(if paint then 1 else HOLE_PARTS)
	local parts = slot.parts
	local diameter = size * random:NextNumber(0.8, 1.25)
	-- The surface itself: X and Y along it, -Z straight out.
	local flat = faceAlong(position + normal * (LIFT * (holeCursor % LIFTS)), normal)

	if paint then
		layDisc(parts[1], flat, FACE_PAINT, diameter, color)
		--[[ Wet paint is opaque, or very nearly: over a part the server has just
		     recoloured, a splat to see through would be invisible against its own
		     colour. ]]
		slot.transparency = random:NextNumber(0, 0.06)
	else
		--[[ No two alike: each piece has its own length and width, lies a little off
		     the middle, and the pair is turned any way round. ]]
		local rim = class.rim
		local wall = if rim.grain or rim.dust then wallUnder(flat) else nil
		local dust, clear, slope = rim.color, 0, rim.slope
		if rim.dust then
			dust, clear, slope = dustOn(wall, class)
		end
		slot.clear = clear
		local turn = if rim.grain
			then grainOf(flat, wall) + random:NextNumber(-10, 10)
			else random:NextNumber(0, 180)
		local between = random:NextNumber(rim.turn.Min, rim.turn.Max)
		for index = 1, math.min(2, slot.used - 1) do
			local piece = parts[index + 1]
			piece.Size = Vector3.new(
				diameter * random:NextNumber(rim.wide.Min, rim.wide.Max),
				diameter * random:NextNumber(rim.long.Min, rim.long.Max),
				HOLE_THICKNESS
			)
			piece.CFrame = flat
				* CFrame.new(
					diameter * random:NextNumber(-0.06, 0.06),
					diameter * random:NextNumber(-0.06, 0.06),
					HOLE_THICKNESS * 0.5 - FACE_RIM - LIFT * 0.5 * (index - 1)
				)
				* CFrame.Angles(0, 0, math.rad(turn + between * (index - 1.5)))
			piece.Color = dust
		end
		if slot.used >= 4 then
			layDisc(parts[4], flat, FACE_SLOPE, diameter * 0.66, slope)
		end
		layDisc(parts[1], flat, FACE_PIT, diameter * 0.4, color)
		slot.transparency = 0
	end
	fadeHole(slot, slot.transparency)
	slot.bornAt = os.clock()
end

local function updateHoles(now: number)
	for _, slot in holes do
		if slot.bornAt > 0 then
			local age = now - slot.bornAt
			if age >= HOLE_LIFETIME then
				slot.bornAt = 0
				fadeHole(slot, 1)
			elseif age > HOLE_LIFETIME - HOLE_FADE then
				local alpha = (age - (HOLE_LIFETIME - HOLE_FADE)) / HOLE_FADE
				fadeHole(slot, slot.transparency + (1 - slot.transparency) * alpha)
			end
		end
	end
end

--[[
	One round landing on the world. Public so that any future system with its
	own idea of an impact — a thrown pipe bomb, a Charger hitting a wall — can
	spend the same pool instead of inventing a second one.
]]
function ImpactController:spawnImpact(
	position: Vector3,
	normal: Vector3,
	material: Enum.Material?,
	damageType: string?,
	--[[ The colour the server actually put down, for the one gun that puts any.
	     Nil on every other shot in the game, and nil for a paintball round that
	     landed on something PaintService refuses to mark — so a splat appears
	     only where the server agreed there should be one. ]]
	paint: Color3?,
	--[[ The sparks and dust without the hole, for a surface that is not there
	     any more. DebrisController's burst for a broken window passes it: the
	     burst is drawn where the pane WAS, and a hole there would float in the
	     gap. Nil on every ordinary impact, which is every other caller. ]]
	noHole: boolean?
)
	if not enabled or typeof(position) ~= "Vector3" then
		return
	end
	if tooFar(position) then
		return
	end

	local surface = if typeof(normal) == "Vector3" and normal.Magnitude > 0
		then normal.Unit
		else Vector3.yAxis
	local className = DEFAULT_CLASS
	if typeof(material) == "EnumItem" then
		className = MATERIAL_CLASS[material] or DEFAULT_CLASS
	end
	local class = MATERIALS[className]
	local scale = DAMAGE_SCALE[damageType or ""] or DEFAULT_DAMAGE_SCALE

	local slot = impactSlot()
	applyClass(slot, className, class)
	slot.part.CFrame = faceAlong(position, surface)

	--[[ Counts scale with the damage; a shotgun's four impact events must add up
	     to one blast rather than four separate rifle hits. And with the DEVICE:
	     dust is the fill-rate term — a dozen large soft particles overlapping at
	     the point the player is aiming at — so it takes the deeper cut, while
	     sparks are small, bright and are what actually says "you hit that".
	     Both keep a floor of 1, so a hit is never silent. ]]
	local sparks = math.max(1, math.floor(class.sparkCount * scale * sparkScale + 0.5))
	local dust = math.max(1, math.floor(class.dustCount * scale * dustScale + 0.5))
	slot.spark:Emit(sparks)
	slot.dust:Emit(dust)

	if not noHole then
		spawnHole(position, surface, class, scale, paint)
	end
end

--[[
	Takes every hole and splat off a box — a part that has just broken — and
	refuses new ones inside it for BROKEN_MEMORY seconds. DebrisController calls
	this for every part in every WorldBroken it hears about.

	A hole is a disc pressed against the surface it was shot into, and it does
	not know what it is pressed against: when a window breaks, its holes stay
	exactly where they were, in the air, for the rest of their twenty-six
	seconds. A box rather than the part, because the part is already hidden and
	its box is all that is left of it.

	The memory is for the race spawnHole describes. It is short because it only
	has to outlast a packet in flight: a broken pane is out of every raycast the
	server makes, so once those have landed nothing new can hit it.
]]
function ImpactController:clearHoles(cframe: CFrame, size: Vector3)
	if typeof(cframe) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return
	end
	local half = size * 0.5 + Vector3.one * BROKEN_MARGIN
	for _, slot in holes do
		if slot.bornAt > 0 and inBox(cframe, half, slot.parts[1].Position) then
			slot.bornAt = 0
			fadeHole(slot, 1)
		end
	end

	--[[ Into a slot whose two seconds are up, and only into one of those. Not
	     a ring like every other pool in this file: a ring overwrites the
	     oldest memory whether or not it has run out, and one packet can bring
	     more boxes than any fixed size — a crate of forty slats is forty, and
	     its first are its biggest parts, the ones most likely to have been
	     shot. When every slot is still live the list grows, and slots are
	     reused once they lapse, so it is never longer than the most boxes
	     that were ever live at once. ]]
	local now = os.clock()
	local until_ = now + BROKEN_MEMORY
	local box: BrokenBox? = nil
	for _, candidate in brokenBoxes do
		if candidate.until_ <= now then
			box = candidate
			break
		end
	end
	if box then
		box.cframe = cframe
		box.half = half
		box.until_ = until_
	else
		table.insert(brokenBoxes, { cframe = cframe, half = half, until_ = until_ })
	end
	brokenUntil = math.max(brokenUntil, until_)
end

-- ── remote muzzle flashes ───────────────────────────────────────────────────

local function flashSlot(): FlashSlot
	flashCursor = (flashCursor % FLASH_POOL) + 1
	local slot = flashes[flashCursor]
	if not slot then
		local flash = MuzzleFlash.new(folder, "FL_RemoteFlash", MuzzleFlash.Friend)
		local light = Instance.new("PointLight")
		light.Shadows = false
		light.Enabled = false
		light.Parent = flash.part
		slot = { flash = flash, light = light, until_ = 0 }
		flashes[flashCursor] = slot
	end
	return slot
end

--[[
	Where the end of another player's barrel is.

	CarryVisualService puts the gun they hold on their character, and every gun
	PlaceholderFactory prepares has a Muzzle attachment at its front, so that is the
	answer. With none (empty hands, a gun this client has not been sent yet) it is
	a guess: in front of their hands, along the shot. Kept until that gun is put
	away: a remote SMG would otherwise search a rig fifteen times a second.

	The attachment, by its class as well as its name. Plenty of gun models have a
	PART called Muzzle, and found first it left that gun's flash and tracers in
	front of the shooter's face for as long as they held it.
]]
local MUZZLE_FORWARD = 2.2
local MUZZLE_DROP = 0.4

local MUZZLE_PROBE_INTERVAL = 1

--[[ The Muzzle of the gun a player has in their hands, or nil when there is none or it
     has not been found yet. ]]
local function muzzleOf(shooter: Player): Attachment?
	local character = shooter.Character
	local record = muzzles[shooter]
	if not record or record.character ~= character then
		record = { character = character, attachment = nil, nextProbe = 0 }
		muzzles[shooter] = record
	end

	--[[ Asked of the whole way up to the character, not of its own Parent: a gun the
	     server has put away can leave the world with its parts still in it, and the
	     shots after a swap would all start where the old gun last was. ]]
	local attachment = record.attachment
	if attachment and character and attachment:IsDescendantOf(character) then
		return attachment
	end

	-- A gun can be equipped long after the character spawned, so keep looking —
	-- slowly. Once found, the search does not run again until they swap.
	local now = os.clock()
	if character and now >= record.nextProbe then
		record.nextProbe = now + MUZZLE_PROBE_INTERVAL
		for _, found in character:GetDescendants() do
			if found.Name == "Muzzle" and found:IsA("Attachment") then
				record.attachment = found
				return found
			end
		end
	end
	return nil
end

function ImpactController:muzzleOf(shooter: Player): Attachment?
	return muzzleOf(shooter)
end

local function muzzleCFrame(shooter: Player, origin: Vector3, direction: Vector3): CFrame
	local attachment = muzzleOf(shooter)
	if attachment then
		return attachment.WorldCFrame
	end
	-- Down the barrel from the shooter's eye, dropped to roughly hand height so
	-- the flash reads as coming from a gun rather than from their forehead.
	return faceAlong(origin + direction * MUZZLE_FORWARD - Vector3.new(0, MUZZLE_DROP, 0), direction)
end

--[[ Somebody else pulled a trigger. Visual only — AudioService already plays
     the shot at the same origin for everyone in range. `text` is the build of that
     gun: what is on its muzzle makes the flash larger, smaller or none at all. ]]
function ImpactController:muzzleFlash(
	position: CFrame | Vector3,
	direction: Vector3,
	weaponId: string,
	text: string?
)
	if not enabled then
		return
	end
	local definition = GunBuild.definition(weaponId, text)
	if not definition or definition.muzzleFlashSize <= 0 then
		return
	end

	local frame = if typeof(position) == "CFrame" then position else faceAlong(position, direction)
	if tooFar(frame.Position) then
		return
	end

	local slot = flashSlot()
	local size = definition.muzzleFlashSize
	local camera = Workspace.CurrentCamera
	slot.flash:show(frame, definition, if camera then camera.CFrame else nil)
	slot.light.Color = definition.tracerColor
	slot.light.Range = FLASH_LIGHT_RANGE * size
	slot.light.Brightness = FLASH_LIGHT_BRIGHTNESS
	slot.light.Enabled = true
	slot.until_ = os.clock() + FLASH_TIME
end

local function updateFlashes(now: number)
	for _, slot in flashes do
		if slot.until_ > 0 and now >= slot.until_ then
			slot.until_ = 0
			slot.flash:hide()
			slot.light.Enabled = false
		end
	end
end

-- ── remote handlers ─────────────────────────────────────────────────────────

local function onTracerEffect(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	--[[ BallisticsService range-culls tracers rather than excluding the shooter,
	     so our own shots come back to us a round trip after we drew them. Drawing
	     both makes a shotgun look like it fired twice, the second time late. ]]
	--[[ By the shooter's id when the server says who it was. Matching on the
	     origin alone also hid the tracers of any teammate standing within four
	     studs of you while you fired. The origin match stays as the fallback. ]]
	local localPlayer = Players.LocalPlayer
	if typeof(payload.shooter) == "number" then
		if localPlayer and payload.shooter == localPlayer.UserId then
			return
		end
	else
		local controller = weaponController()
		if controller and typeof(controller.isPredictedTracer) == "function" then
			local ok, predicted = pcall(controller.isPredictedTracer, controller, payload.origin)
			if ok and predicted then
				return
			end
		end
	end
	local tint = if typeof(payload.tint) == "Color3" then payload.tint else nil

	--[[ From the front of their gun, where their muzzle flash already is. `origin`
	     is the shooter's EYE, because that is where a shot is aimed from, and
	     drawn from there a friend's tracers left their face and not their barrel.
	     Only the start moves: the round still stops where the server says it did.
	     Not past that point, though: a long gun against a wall can have its muzzle
	     further on than the hit. ]]
	local from, hit = payload.origin, payload.endPosition
	local shooter = if typeof(payload.shooter) == "number"
		then Players:GetPlayerByUserId(payload.shooter)
		else nil
	local source: Attachment? = nil
	if shooter and typeof(from) == "Vector3" and typeof(hit) == "Vector3" and (hit - from).Magnitude > 0 then
		local direction = (hit - from).Unit
		local muzzle = muzzleCFrame(shooter, from, direction).Position
		if (hit - muzzle):Dot(direction) > 0 then
			from = muzzle
			source = muzzleOf(shooter)
		end
	end
	ImpactController:drawTracer(from, hit, payload.weaponId, tint, source)
end

--[[ One round into the world, whoever fired it: the sparks, the hole and a chip. ]]
local function land(position: any, normal: any, material: any, damageType: string?, paint: Color3?)
	ImpactController:spawnImpact(position, normal, material, damageType, paint)

	--[[ A chip off the wall, for the surfaces that have one to give. Not for
	     paint, which is a splat on the surface rather than a round into it, and
	     not while impacts are switched off: a chip is part of the impact. The
	     rate limit, the phone switch and the distance are DebrisController's. ]]
	if
		enabled
		and not paint
		and typeof(material) == "EnumItem"
		and CHIP_KINDS[DestructionConfig.kindFor(material)]
	then
		local controller = debrisController()
		if controller and typeof(controller.chip) == "function" then
			pcall(controller.chip, controller, position, normal, material)
		end
	end
end

--[[ A round the player here has just fired, on the frame of it. The name of what it hit comes
     back, which is the name of its sound in AudioConfig.Impact. ]]
function ImpactController:land(
	position: Vector3,
	normal: Vector3,
	material: Enum.Material,
	damageType: string
): string
	land(position, normal, material, damageType, nil)
	return MATERIAL_CLASS[material] or DEFAULT_CLASS
end

local function onImpactEffect(payload: any)
	if typeof(payload) ~= "table" or HitFeel.drewWall(payload.shooter, payload.shot, payload.position) then
		return
	end
	land(
		payload.position,
		payload.normal,
		payload.material,
		payload.damageType,
		if typeof(payload.paint) == "Color3" then payload.paint else nil
	)
	if HitFeel.isMine(payload.shooter) and typeof(payload.position) == "Vector3" then
		HitFeel.play(MATERIAL_CLASS[payload.material] or DEFAULT_CLASS, payload.position)
	end
end

local function onWeaponFired(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local shooter = payload.shooter
	local origin = payload.origin
	local direction = payload.direction
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" or direction.Magnitude <= 0 then
		return
	end

	local isPlayer = typeof(shooter) == "Instance" and shooter:IsA("Player")
	local frame = if isPlayer
		then muzzleCFrame(shooter, origin, direction.Unit)
		else faceAlong(origin, direction.Unit)
	local text = if isPlayer and typeof(payload.weaponId) == "string"
		then GunBuild.of(shooter, payload.weaponId)
		else nil
	WorkedGuns.fired(shooter, payload.weaponId)
	ImpactController:muzzleFlash(frame, direction.Unit, payload.weaponId, text)
end

-- ── public API ──────────────────────────────────────────────────────────────

function ImpactController:setEnabled(value: boolean)
	enabled = value == true
	if not enabled then
		for _, slot in tracers do
			endTracer(slot)
		end
		updateFlashes(os.clock() + FLASH_TIME)
	end
end

function ImpactController:isEnabled(): boolean
	return enabled
end

--[[ Live pool occupancy, for a debug overlay. Counts what is currently drawn,
     not what has been drawn. ]]
function ImpactController:getCounts(): { tracers: number, holes: number, flashes: number }
	local liveTracers, liveHoles, liveFlashes = 0, 0, 0
	for _, slot in tracers do
		if slot.live then
			liveTracers += 1
		end
	end
	for _, slot in holes do
		if slot.bornAt > 0 then
			liveHoles += 1
		end
	end
	for _, slot in flashes do
		if slot.until_ > 0 then
			liveFlashes += 1
		end
	end
	return { tracers = liveTracers, holes = liveHoles, flashes = liveFlashes }
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function update(_deltaTime: number)
	local now = os.clock()
	updateTracers(now)
	updateFlashes(now)
	updateHoles(now)
	TeamLasers.step(folder, now, enabled)
	WorkedGuns.step(now)
end

function ImpactController:init()
	folder = Instance.new("Folder")
	folder.Name = "FL_Impacts"
	folder.Parent = Workspace
	trove:add(folder)

	trove:connect(Players.PlayerRemoving, function(leaving: Player)
		muzzles[leaving] = nil
		TeamLasers.leave(leaving)
		WorkedGuns.leave(leaving)
	end)

	adoptDeviceScale()
	trove:add(Device.changed:connect(adoptDeviceScale))
end

function ImpactController:start()
	trove:connect(Remotes.Event.TracerEffect.OnClientEvent, onTracerEffect)
	trove:connect(Remotes.Event.ImpactEffect.OnClientEvent, onImpactEffect)
	trove:connect(Remotes.Event.WeaponFired.OnClientEvent, onWeaponFired)
	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, update)
	trove:add(function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
end

function ImpactController:destroy()
	TeamLasers.clear()
	WorkedGuns.clear()
	trove:destroy()
	table.clear(tracers)
	tracerHost = nil
	table.clear(impacts)
	table.clear(holes)
	table.clear(flashes)
	table.clear(muzzles)
	table.clear(brokenBoxes)
	brokenUntil = 0
end

Registry.register("ImpactController", ImpactController)

return ImpactController
