--!nonstrict
--[[
	InfectedPoseController — the horde's walk cycle, generated rather than played.

	PlaceholderFactory strips every script out of a Toolbox rig before it enters
	the world, because a free model with `require(<id>)` in it runs with full
	server permissions. That takes the `Animate` script with it, and with it the
	walk cycle — so a body that has no harvested animation ids slides around the
	map in a T-pose. InfectedAnimator plays ids when a rig ships them. Most do
	not, which is what this is for.

	Nothing here is an uploaded asset. Every pose is arithmetic on the rig's own
	Motor6D joints, which means it works on any rig, R6 or R15, supplied or
	procedural, with no dependency on anyone's animation library.

	── WHY THIS IS BETTER THAN A CLIP, FOR ZOMBIES SPECIFICALLY ─────────────────
	A single uploaded walk cycle played on forty-six bodies is forty-six copies of
	the same silhouette moving in lockstep, and the eye picks that out instantly —
	it reads as one animation, not as a crowd. Every body here gets its own seed,
	and the seed moves the phase, the limb amplitudes, the head tilt, the lean and
	which leg drags. Two Commons walking side by side never match, which is most
	of what makes a horde read as a horde.

	── WHY THE CLIENT ──────────────────────────────────────────────────────────
	Motor6D.C0 replicates, which is why InfectedBrain can pose a special's windup
	from the server for the cost of two property writes. A CONTINUOUS gait is a
	different proposition: forty-six bodies times eight joints times sixty frames
	is a quarter of a million replicated property writes a second, which is not a
	budget, it is a denial of service.

	So the gait runs on each client, over its own joints, and costs no bandwidth
	at all. It also means a client only has to animate what it can see, which is
	where the distance cull below comes from.

	── HOW IT LAYERS ───────────────────────────────────────────────────────────
	This writes Motor6D.Transform; the server writes Motor6D.C0. The engine
	resolves a joint as `C0 * Transform * C1:Inverse()`, so the two compose: the
	brain's attack windup and this walk cycle are both visible at once, and
	neither has to know about the other.

	And when a rig DOES ship animation ids, InfectedAnimator's tracks own
	Transform — the Animator rewrites it every frame and would fight us. So a rig
	with anything playing is skipped entirely. This is the fallback, and it gets
	out of the way of the real thing.

	── WHAT GOES ON TOP OF A CLIP ──────────────────────────────────────────────
	The claw, a shove, the weight of the chest behind the feet, and the flinch of a
	body that is hurt. Those have to show on a body whose clips are playing, which
	is nearly all of them, and anything put in Transform there is gone by the next
	frame. So they go into C0, on this client's own copy, and the clip plays on top.
	Effects/InfectedMotion is the only thing here that writes one. This file decides
	which bodies are near enough for it, works out the flinch, and tells it when the
	server has counted a claw or a shove. See stepMotion.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GameConfig = require(Shared.Config.GameConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Device = require(Shared.Util.Device)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
--[[ For the rig lookups ONLY. The server and this file were resolving the same
     rig in different ways and getting different answers — see resolveJoints. ]]
local RigUtil = require(Shared.Util.RigUtil)
--[[ To fetch the infected clips on THIS machine at boot. See start(): the
     server preloads them and the client never did. ]]
local AnimationCache = require(Shared.Util.AnimationCache)
local BoneSkin = require(Shared.Util.BoneSkin)
local AnimationConfig = require(Shared.Config.AnimationConfig)
local Trove = require(Shared.Util.Trove)

local HitFeel = require(script.Parent.HitFeel)
local InfectedMotion = require(script.Parent.InfectedMotion)
-- For REDUCE MOTION, which leaves only the arms of an attack.
local UiMotion = require(script.Parent.Parent.UI.UiMotion)

local IA = Attributes.Infected
-- Enums.SurvivorState values for a player whose camera is not on their body.
local WATCHING = table.freeze({ Dead = true, Spectating = true })

local InfectedPoseController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

-- ── tuning ──────────────────────────────────────────────────────────────────

--[[
	── THESE THREE ARE THE WHOLE COST CONTROL, AND THEY WERE DEVICE-BLIND ───────
	This loop poses every live body every frame and the map allows sixty Commons
	at once, which makes it the largest single per-frame cost the client has. A
	phone was animating exactly the same 220-stud horde a desktop was.

	Scaled rather than capped. A cap — "pose the nearest N" — sounds equivalent
	and is worse: it needs a per-frame sort, it desynchronises stride from
	distance, and on a bad frame it can freeze the body that is currently chewing
	on you, which is the one body that must never stop moving. Shrinking the
	bands keeps the rule "closer bodies get more" intact and simply draws the
	circle tighter.

	At 130 studs a Common on a phone screen is a couple of pixels tall. At 50 the
	stride drop is invisible. Neither number changes what a player can SEE well
	enough to act on; they change how much is spent on what they cannot.
]]
local CULL_DISTANCE = 220
local CULL_DISTANCE_SQUARED = CULL_DISTANCE * CULL_DISTANCE
local NEAR_DISTANCE = 90
local NEAR_DISTANCE_SQUARED = NEAR_DISTANCE * NEAR_DISTANCE
local FAR_STRIDE = 3

--[[ How near a body has to be for its claws and shoves to be drawn (InfectedMotion), and
     for the weight of its chest, which is the only part that is always at work. Past the
     first a Common's claw is not shown at all, so that has to stay well outside any claw
     a player could step away from. A flinch shows as far as bodies are posed.

     Specials have a distance of their own, the same on every device: there are never many,
     and past it the arms of one jump up and down with the server. ]]
local MOTION_DISTANCE_SQUARED = 90 * 90
local SPECIAL_DISTANCE_SQUARED = 90 * 90
local SWAY_DISTANCE_SQUARED = 60 * 60
--[[ Tearing at wood goes on for a while in one place, and is the thing to see from across a
     street: it says where they will come through. It is drawn from further off than a claw. ]]
local TEAR_DISTANCE_SQUARED = 120 * 120
local TEAR_LASTS = 1.6 -- seconds after a haul in which there may be another
-- A body that is only swaying is worked out every so many frames.
local SWAY_STRIDE = 1

--[[ How often a walking body's legs are held against the ground on this screen, how much
     of their speed they may be off, and how long a new gait is left alone: the server starts
     the legs with the order, a moment before the body is up to speed. See matchLegs. ]]
local LEGS_INTERVAL = 0.1
local LEGS_OFF = 0.15
local LEGS_NEW = 0.3

--[[ Whether to take the dynamic shadow casters off each rig as it appears. See
     stripShadows. Declared HERE, above the function that assigns it: below it,
     `dropRigShadows = ...` is not in scope and silently writes a global instead
     — audit.py check 11 catches that, and caught this. ]]
local dropRigShadows = false

--[[ Handhelds only: how many dead bodies stay drawn. The server keeps up to 48 on the
     floor for everybody, and late in a round that is more bodies than are alive. Past
     this many, one that nobody on this screen is looking at is hidden. See thinTheDead. ]]
local DEAD_DRAWN = math.huge
-- Seconds a fresh body is safe from it (its wounds are still dripping), and how far off
-- one has to be to be hidden while it is on the screen.
local DEAD_FRESH = 10
local DEAD_NEAR = 80

--[[ Re-read at start and whenever Device revises its answer. Not resolved at
     module scope: Device deliberately answers Mobile before the camera exists,
     and a desktop that asked too early would spend the round posing a 130-stud
     horde. The values above are the desktop defaults and the floor. ]]
local function adoptDeviceBands()
	CULL_DISTANCE = Device.pick({ Mobile = 130, Tablet = 170 }, 220)
	CULL_DISTANCE_SQUARED = CULL_DISTANCE * CULL_DISTANCE
	NEAR_DISTANCE = Device.pick({ Mobile = 50, Tablet = 70 }, 90)
	NEAR_DISTANCE_SQUARED = NEAR_DISTANCE * NEAR_DISTANCE
	--[[ Every fourth frame past the near band rather than every third. A walk
	     cycle at 15Hz reads fine at fifty studs on a five-inch screen, and this
	     is the term that scales with the number of bodies rather than with
	     distance. ]]
	FAR_STRIDE = Device.pick({ Mobile = 4, Tablet = 4 }, 3)
	MOTION_DISTANCE_SQUARED = Device.pick({ Mobile = 30, Tablet = 40 }, 90) ^ 2
	SWAY_DISTANCE_SQUARED = Device.pick({ Mobile = 18, Tablet = 24 }, 60) ^ 2
	TEAR_DISTANCE_SQUARED = Device.pick({ Mobile = 75, Tablet = 90 }, 120) ^ 2
	SWAY_STRIDE = if Device.isHandheld() then 2 else 1
	LEGS_INTERVAL = if Device.isHandheld() then 0.2 else 0.1
	dropRigShadows = Device.isHandheld()
	DEAD_DRAWN = Device.pick({ Mobile = 14, Tablet = 20 }, math.huge)
end

--[[ Below this a body is standing. Deliberately generous: a zombie being shoved
     around by its own pathfinding drifts at one or two studs a second, and a
     walk cycle that flickers on and off at every nudge is worse than one that
     waits. ]]
local MOVING_EPSILON = 1.5

--[[ Strides per stud travelled. A gait tied to distance rather than to time is
     what stops the feet skating: walk slower, the legs swing slower, and the
     contact point stays under the body. ]]
local STRIDE_PER_STUD = 0.42

--[[ Radians. The shamble, at walking pace.

	The asymmetry is the whole character of it. A zombie does not walk, it falls
	forward and catches itself, so the legs swing unevenly, the arms hang rather
	than counter-swing properly, and the torso is already past where the feet
	are. Everything below is small — the difference between "shambling" and
	"doing callisthenics" is about fifteen degrees.
]]
local WALK = table.freeze({
	LegSwing = 0.62,
	ArmSwing = 0.30,
	ArmHang = 0.34, -- constant forward droop; zombies do not swing their arms back
	ElbowBend = 0.55, -- R15 only
	KneeBend = 0.42, -- R15 only
	TorsoLean = 0.14,
	TorsoRoll = 0.07, -- side-to-side lurch, once per full stride
	HeadLoll = 0.22,
	HeadBob = 0.06,
})

--[[ The run. Not "the walk, faster" — a sprinting infected is falling forward
     with its arms up, which is a different shape, and the Hunter and the Charger
     both cross into it at speed. ]]
local RUN = table.freeze({
	LegSwing = 0.95,
	ArmSwing = 0.52,
	ArmHang = 0.85, -- arms come up and forward, reaching
	ElbowBend = 1.05,
	KneeBend = 0.80,
	TorsoLean = 0.34,
	TorsoRoll = 0.10,
	HeadLoll = 0.16,
	HeadBob = 0.10,
})

--[[ Standing still. Almost nothing, on purpose: a body that sways obviously
     reads as idling, and an idle zombie should read as WAITING. The only real
     motion is the breath, and it is slow enough to be felt rather than seen. ]]
local IDLE = table.freeze({
	BreathRate = 1.15,
	BreathAmount = 0.045,
	SwaySpeed = 0.55,
	SwayAmount = 0.05,
	HeadLoll = 0.26,
})

--[[
	The flinch. A body that takes a bullet and walks on as though nothing happened
	reads as a miss, so chest and head jolt away from the player looking and are
	still again a third of a second later. And it says where: a leg gives way and the
	body drops to that side, an arm goes back with its shoulder, a head snaps round. What
	a limb does is InfectedMotion's (BUCKLE and FLING); how hard and how long is here.

	── WHOSE HIT ───────────────────────────────────────────────────────────────
	Your own starts on the frame you fire (`struck`, from Effects/HitFeel), and the drop
	in health that comes back for it starts nothing. Anybody else's starts with what the
	server says about it, in a GoreEvent that names the part, and a hit nobody names (fire,
	a blade, a crowd's worth of events in one second) with the drop in health alone.

	It is a look and nothing more. It slows nobody down, and it never moves the
	root, which is what the shooting code compares between the server and each
	screen. It is small because the server judges a headshot on its own copy of
	the body, which does not flinch; and it tips along the line of sight of
	whoever is looking, each on their own screen, so the head they are shooting at
	hardly moves across it.

	FLINCH_ENABLED switches all of it off.
]]
local FLINCH_ENABLED = true
local FLINCH = table.freeze({
	--[[ How hard, as a share of the full pose: Min for a scratch, more by the
	     share of its health the hit took, and never above 1. A boss shows about a
	     third of that, but for one that is all wire: there it is the head that moves,
	     and by a third nobody saw it. ]]
	Min = 0.35,
	PerHealth = 1.5,
	Boss = 0.35,
	Wire = 0.8,
	--[[ A boss answers a big one: from this much health in one hit it shows at least the
	     first of these, and one more point of it for every so much on top, up to Most. A close
	     blast of any shotgun is 55 to 100, which rocks a Tank by about 5 degrees. ]]
	Heavy = 50,
	HeavyShows = 0.5,
	HeavyMore = 0.002,
	HeavyMost = 0.8,
	-- And takes longer to come back from it: that much of a body does not twitch, it rocks.
	HeavyFade = 0.17,
	-- Seconds. It starts at its hardest, dies away as exp(-age / Fade), and is
	-- over at four times that, when there is a fiftieth of it left.
	Fade = 0.09,
	Over = 4,
	-- The full pose, in radians: how far each tips away, the chest's twist, and
	-- how far the head rolls over to one side.
	ChestTip = math.rad(8),
	ChestTwist = math.rad(6),
	HeadTip = math.rad(16),
	HeadRoll = math.rad(8),
	--[[ Fire hurts a body four times a second, and twitching for each of those
	     would look like a fault. While one burns, a loss smaller than this many
	     seconds of burning is taken for the fire. ]]
	BurnSeconds = 0.4,

	--[[ The chest's and the head's share of all that, by where it was hit. A leg or an arm
	     says it with itself. The head may go no further than it does for the trunk, because
	     the server judges a headshot by a body that does none of this, so a head that is hit
	     turns more and tips no more: a turn takes it nowhere. ]]
	Chest = table.freeze({ Torso = 1, Head = 0.4, Arm = 0.4, Leg = 0.15 }),
	Head = table.freeze({ Torso = 1, Head = 1.1, Arm = 0.5, Leg = 0.35 }),
	HeadTurn = math.rad(26),
	-- A leg takes a little longer to come back up, about as long as the server has it limp.
	LegFade = 0.15,
	LegTime = 0.5,
	ArmFade = 0.11,
	ArmTime = 0.4,
	--[[ A special's leg or arm shows at least this much: by the share of its health that a
	     rifle round takes off a Charger, nobody would see which it was. ]]
	Limb = 0.65,

	-- Of the same hit, the word about it and the drop in health come this close together.
	Together = 0.15,
	--[[ A drop in the health of a body that was hit from here is taken for that hit from this
	     share of a round trip on, and until this long after a whole one. ]]
	EchoFrom = 0.6,
	EchoFor = 0.35,
})

-- How fast a body eases between standing, walking and running.
local BLEND_SPEED = 6.0

--[[ The blend from walk to run across the band between the two configured
     speeds. Below the walk speed it is all walk, above the run speed all run. ]]
local RUN_BLEND_FLOOR = 0.55

-- ── joints ──────────────────────────────────────────────────────────────────

--[[
	Both rig conventions, by Motor6D name.

	`sign` flips the swing for the limb on the other side, so one phase drives
	both. `lead` marks the joints that swing WITH the stride (legs, and the
	opposite arm) versus against it.
]]
--[[
	Keyed on the CHILD PART each joint drives, not on the joint's own name.

	These used to hold joint names — "Left Shoulder", "RightElbow" — and were
	looked up against Motor6D.Name. That is not how Roblox resolves an animation
	and never was: the engine takes each Motor6D's Part1 to be the bone and
	matches the pose named after that PART. A joint's own name is decoration.

	The consequence was silent and one-sided. A rig wired perfectly but with its
	joints called "LeftShoulder" instead of "Left Shoulder" — which is what you
	get by building an R6 rig from an R15 donor, and is invisible in the Explorer
	unless you look — animated correctly from its clips and could not be posed at
	all by this fallback. So it looked fine right up until the clips failed for
	some other reason, and then it had no safety net.

	Part names are also the thing every other check in the project keys on, so
	this is now one vocabulary across the server, the client and the tools.
]]
local R6_JOINTS = {
	{ part = "Right Arm", role = "arm", sign = 1 },
	{ part = "Left Arm", role = "arm", sign = -1 },
	{ part = "Right Leg", role = "leg", sign = -1 },
	{ part = "Left Leg", role = "leg", sign = 1 },
	{ part = "Head", role = "head", sign = 1 },
}

local R15_JOINTS = {
	{ part = "RightUpperArm", role = "arm", sign = 1 },
	{ part = "LeftUpperArm", role = "arm", sign = -1 },
	{ part = "RightLowerArm", role = "elbow", sign = 1 },
	{ part = "LeftLowerArm", role = "elbow", sign = -1 },
	{ part = "RightUpperLeg", role = "leg", sign = -1 },
	{ part = "LeftUpperLeg", role = "leg", sign = 1 },
	{ part = "RightLowerLeg", role = "knee", sign = -1 },
	{ part = "LeftLowerLeg", role = "knee", sign = 1 },
	{ part = "UpperTorso", role = "waist", sign = 1 },
	{ part = "Head", role = "head", sign = 1 },
}

-- ── state ───────────────────────────────────────────────────────────────────

type Joint = {
	motor: Motor6D,
	role: string,
	sign: number,
}

type Body = {
	model: Model,
	--[[ Which of a kind's models this body is, for the fallback report. Read once
	     at track time rather than per frame: it is written by PlaceholderFactory
	     at boot and cannot change. ]]
	variant: string,
	root: BasePart?,
	humanoid: Humanoid?,
	animator: Animator?,
	joints: { Joint },
	resolved: boolean,
	-- Per-body character, rolled once and never changed.
	phase: number,
	dragLeft: number, -- 0-1 scale on the left leg's swing
	dragRight: number,
	tilt: number, -- constant head loll, signed
	lean: number, -- extra forward lean multiplier
	rate: number, -- gait speed multiplier
	-- Live.
	stride: number,
	moveBlend: number, -- 0 standing, 1 moving
	runBlend: number, -- 0 walk, 1 run
	frame: number,
	posed: boolean, -- has this controller written a Transform since it last cleared
	trackOwned: boolean, -- cached answer from hasPlayingTracks
	trackCheckedAt: number,
	--[[ When this client first saw the body, and when it last STARTED using the
	     fallback for it. Both exist to tell a body that is still loading from one
	     that is genuinely broken. ]]
	seenAt: number,
	fallbackSince: number,
	-- When this body may next be re-resolved, while it is still incomplete.
	resolveAt: number,
	-- Playing tracks this client last counted, or -1 if the call itself failed.
	trackCount: number,
	--[[ The clip THIS client is playing on the body, and which gait it is for,
	     when the server's own track never became visible here. See driveLocally. ]]
	localTrack: AnimationTrack?,
	localGait: string,
	--[[ One loaded track per clip id, reused. Loading a fresh track on every
	     gait change and only stopping the old one piled them up on the
	     Animator past its limit on any long-lived body. ]]
	localTracks: { [string]: AnimationTrack },
	-- The flinch. See stepFlinch.
	health: number, -- as of last frame, so a drop is a hit
	flinch: number, -- how hard the one playing began, 0 while there is none
	flinchAt: number, -- and when
	flinchFade: number, -- and how fast it dies away
	flinchSide: number, -- 1 or -1, which way it twists; every hit swaps it
	--[[ Its turn of the chest and of the head at full strength, as an axis times an
	     angle, in the parent part's own axes. Not the joint's: see "Never assume a
	     joint's hinge axis" in ARCHITECTURE.md. ]]
	flinchChest: Vector3,
	flinchHead: Vector3,
	-- A leg's and an arm's, below 0 for the left one, and when each began.
	buckle: number,
	buckleAt: number,
	fling: number,
	flingAt: number,
	flingWay: number, -- 1 when the shot throws it back, -1 from behind
	named: number, -- when the last hit began that said where it was
	ownFrom: number, -- from when until when a drop in health is a hit that began here
	ownUntil: number,
	-- What goes on top of its clips. See stepMotion.
	motion: InfectedMotion.Motion?,
	isNear: boolean, -- near enough for all of it, as of last frame
	claws: any, -- the server's count of its claws and its last shove, as last seen
	shoved: any,
	tears: any, -- and of its hauls at a piece of wood, and until when it is drawn from further off
	tearsSeen: boolean,
	tearsUntil: number,
	skipped: number, -- frames without a step, and the seconds in them
	skippedFor: number,
	-- Its legs. See matchLegs.
	legsAt: number,
	legsGait: string,
	legsFrom: Vector3?, -- where it stood at the last look, and when that was
	legsFromAt: number,
	legTracks: { AnimationTrack },
	legTracksUntil: number,
}

local bodies: { [Model]: Body } = {}
local poser: any = nil -- SpecialPoseController; see isPosed
local infectedFolder: Instance? = nil
local clock = 0
local eye = Vector3.zero -- where the player looking is, as of the last frame

-- ── helpers ─────────────────────────────────────────────────────────────────

--[[
	The axis, in a joint's own frame, that swings its limb forward and back.

	Derived rather than assumed. Transform is applied inside C0's frame, and C0's
	rotation differs between R6 and R15 and again between rigs somebody built by
	hand — so `CFrame.Angles(theta, 0, 0)` swings an arm forward on one rig and
	out sideways on the next. Taking the parent's RIGHT axis and expressing it in
	the joint's frame gives the correct hinge every time, whatever the rig's
	convention, for the price of one inverse-rotate.

	Read live rather than cached because the server rotates C0 itself for the
	attack windup, and a cached axis would quietly drift wrong for the duration
	of every telegraph.
]]
local function hingeAxis(motor: Motor6D): Vector3
	return motor.C0.Rotation:Inverse() * Vector3.xAxis
end

--[[ The parent's UP axis in the joint's frame — the hinge for a head turn or a
     torso twist, as opposed to a nod. ]]
local function twistAxis(motor: Motor6D): Vector3
	return motor.C0.Rotation:Inverse() * Vector3.yAxis
end

--[[ The parent's FORWARD axis in the joint's frame — the hinge for a head loll
     or a side-to-side lurch. ]]
local function rollAxis(motor: Motor6D): Vector3
	return motor.C0.Rotation:Inverse() * Vector3.zAxis
end

--[[
	A stable per-body roll.

	Read from the attribute InfectedService stamps at spawn, so every client
	animates the same zombie the same way and a body keeps its gait for its whole
	life rather than being re-rolled by whoever happens to look at it.

	This was originally derived on the client from the model's own identity via
	GetDebugId, which is a plugin-only call: in a game script it throws, once per
	body per spawn, and the horde filled the output with it.

	The name hash is the fallback for a body that somehow has no attribute — same
	gait for every zombie sharing a variant name, which is worse variety but
	still a walk cycle.
]]
local function seedFor(model: Model): number
	local stamped = model:GetAttribute(IA.Seed)
	if typeof(stamped) == "number" then
		return stamped
	end

	local text = model.Name
	local hash = 2166136261
	for index = 1, #text do
		hash = bit32.bxor(hash, string.byte(text, index))
		hash = (hash * 16777619) % 4294967296
	end
	return hash
end

--[[
	Works out what this client can drive on a body, and says whether it managed.

	── IT USED TO BE A ONE-SHOT, AND THAT IS THE BUG ───────────────────────────
	`body.resolved = true` was the FIRST line, so this ran exactly once: the first
	frame this controller ever stepped that body. A Roblox model replicates
	PROGRESSIVELY — the Model instance arrives, ChildAdded fires, and its
	Humanoid, its Animator and its Motor6Ds land afterwards. The server also
	repairs joints AFTER parenting the model into Workspace, so even a fully
	replicated body can be mid-repair at that moment.

	Resolve one frame too early and the body was written off for its whole life:
	body.animator nil, body.joints empty. What that costs is total, and silent in
	all four directions at once.

	  * hasPlayingTracks returns false on a nil animator, so the clip never wins
	  * driveLocally returns false on a nil animator, so this client cannot start
	    one either
	  * poseBody has no joints to write, so the procedural gait cannot run
	  * and the fallback report is gated on body.animator, so it never says a word

	A body in that state is driven by nothing, by anything, and is invisible to
	the one diagnostic built to find it. It is per-body and it is a race, which is
	why it is always SOME of them, why it survives every fix made on the server,
	and why it outlived the client preload and the local-clip playback — both of
	which need the animator this had already given up on.

	So it retries. Complete means a Humanoid, an Animator, a root and at least one
	joint; anything less is worth asking again about in a moment.
]]
local function resolveJoints(body: Body): boolean
	local model = body.model
	--[[ Cleared first: this can now run more than once, and appending to a list
	     that already has entries would give a joint two drivers. ]]
	table.clear(body.joints)

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	body.humanoid = humanoid
	body.animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	--[[
		── THREE LOOKUPS, ALL OF WHICH USED TO BE WRONG IN A DIFFERENT WAY ─────
		This is the safety net: it drives any body whose clips are not driving it.
		So a hole here does not degrade a body, it strands one — and every hole it
		had was in exactly the models most likely to need it.

		ROOT was `model:FindFirstChild("HumanoidRootPart")`, with no recursive
		flag. Group a rig's parts into a Folder in Studio and that is nil, poseBody
		bails, and the body is animated by nothing at all. That is the same shallow
		lookup that was just fixed in RigUtil.getRoot, and having it in both places
		meant a nested rig lost the clips AND the fallback.

		LAYOUT was `model:FindFirstChild("UpperTorso")`, shallow again, and it only
		tested one of the two R15 torso names. A nested R15 rig was posed with the
		R6 joint list, which matches nothing on it. RigUtil.rigTypeOf is the one
		answer the server already uses; there is no reason for a second opinion.

		JOINTS were keyed on Motor6D.Name. That is not how Roblox resolves a pose —
		the engine takes each Motor6D's Part1 to be the bone and matches the pose
		named after that PART. This file's own header says so. A rig wired
		perfectly but with joints named "LeftShoulder" instead of "Left Shoulder"
		therefore animated correctly from its clips and could not be posed at all
		by the fallback. Keying on the child part's name makes both systems agree
		about what a joint is called, which is the only way they can agree about
		whether one is missing.
	]]
	body.root = RigUtil.getRoot(model)

	local layout = if RigUtil.rigTypeOf(model) == "R15" then R15_JOINTS else R6_JOINTS

	--[[ One pass over the rig, not one per joint. A ten-joint R15 body against
	     forty descendants is four hundred comparisons done the other way, per
	     body, and a wave-seven horde resolves forty-six of them inside a few
	     frames of each other. ]]
	local motors: { [string]: Motor6D } = {}
	for motor, child in RigUtil.mapMotorChildren(model) do
		motors[child.Name] = motor
	end

	for _, entry in layout do
		local motor = motors[entry.part]
		if motor then
			table.insert(body.joints, { motor = motor, role = entry.role, sign = entry.sign })
		end
	end

	--[[ Made again with the list, and safely: nothing is ever drawn on a body before it
	     is resolved, so there is never a turn left on a joint that this would forget. ]]
	local definition = InfectedConfig.get(model:GetAttribute(IA.Kind))
	body.motion = InfectedMotion.attach(
		motors,
		seedFor(model),
		if definition then definition.scale else 1,
		definition ~= nil and definition.isSpecial
	)

	return body.humanoid ~= nil and body.animator ~= nil and body.root ~= nil and #body.joints > 0
end

-- ── the flinch ──────────────────────────────────────────────────────────────

-- How hard the flinch playing right now is, 0 to 1.
local function flinchNow(body: Body): number
	return body.flinch * math.exp(-(clock - body.flinchAt) / body.flinchFade)
end

--[[ How hard a body flinches for `drop` health, 0 to 1. `region` is where it was hit, nil when
     nobody has said. ]]
local function strengthOf(body: Body, humanoid: Humanoid, drop: number, region: string?): number
	local model = body.model
	local strength =
		math.clamp(FLINCH.Min + FLINCH.PerHealth * drop / math.max(humanoid.MaxHealth, 1), FLINCH.Min, 1)
	if Attributes.get(model, IA.IsBoss, false) == true then
		strength *= if BoneSkin.isWhole(model) then FLINCH.Wire else FLINCH.Boss
		if drop >= FLINCH.Heavy then
			local shows = FLINCH.HeavyShows + (drop - FLINCH.Heavy) * FLINCH.HeavyMore
			strength = math.max(strength, math.min(shows, FLINCH.HeavyMost))
		end
	elseif region == "Leg" or region == "Arm" then
		strength = math.max(strength, FLINCH.Limb)
	end
	return strength
end

-- What is left of something that began at `at` this strong.
local function left(strength: number, at: number, fade: number): number
	return math.abs(strength) * math.exp(-(clock - at) / fade)
end

-- Whether that is a boss answering a big hit. See FLINCH.Heavy.
local function isHeavy(body: Body, strength: number): boolean
	return strength >= FLINCH.HeavyShows and Attributes.get(body.model, IA.IsBoss, false) == true
end

--[[ `body` has been hit this hard. `region` is an Enums.HitRegion, `side` 1 for a right limb and
     -1 for a left one, and `way` the line of the shot, or nil for the player's own line of sight. ]]
local function startFlinch(body: Body, strength: number, region: string, side: number, way: Vector3?)
	local root = body.root
	if not body.resolved or not root or not root.Parent then
		return
	end

	-- Where the player looking is, from the body's own point of view.
	local viewer = root.CFrame:PointToObjectSpace(eye)
	if viewer:Dot(viewer) > CULL_DISTANCE_SQUARED then
		return
	end

	-- The harder of this hit and what is left of the last one: automatic fire is
	-- a shudder, and it does not add up.
	body.flinch = math.max(strength, flinchNow(body))
	body.flinchAt = clock
	local rocks = isHeavy(body, body.flinch)
	body.flinchFade = if rocks then FLINCH.HeavyFade else FLINCH.Fade
	body.flinchSide = -body.flinchSide

	-- Straight above or below there is no away, and it rocks backward.
	local away = Vector3.new(-viewer.X, 0, -viewer.Z)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	-- Turning about this carries the top of the body toward `away`.
	local tip = Vector3.yAxis:Cross(away)
	local chest, head = FLINCH.Chest[region] or 1, FLINCH.Head[region] or 1
	if rocks then
		-- A whole blast rocks a boss, whatever its first pellet met: a Tank has its fists in front of it.
		chest, head = 1, math.max(head, 1)
	end
	local turn = if region == "Head" then FLINCH.HeadTurn else 0
	body.flinchChest = (tip * FLINCH.ChestTip + Vector3.yAxis * (FLINCH.ChestTwist * body.flinchSide)) * chest
	body.flinchHead = (tip * FLINCH.HeadTip + away * (FLINCH.HeadRoll * body.flinchSide)) * head
		+ Vector3.yAxis * (turn * body.flinchSide)

	if region ~= "Leg" and region ~= "Arm" then
		return
	end
	-- From the front unless the shot clearly came from behind.
	local thrown = if way then root.CFrame:VectorToObjectSpace(way) else away
	body.flingWay = if thrown.Z < -0.15 then -1 else 1
	if region == "Leg" then
		body.buckle = side * math.max(strength, left(body.buckle, body.buckleAt, FLINCH.LegFade))
		body.buckleAt = clock
	else
		body.fling = side * math.max(strength, left(body.fling, body.flingAt, FLINCH.ArmFade))
		body.flingAt = clock
	end
end

-- Which side of a body a part of it is on, by its name: 1 right, -1 left.
local function sideOf(name: string): number
	return if string.sub(name, 1, 4) == "Left" then -1 else 1
end

--[[ Whether `drop` is no more than the fire on this body takes. A boss is given health to match
     the size of the team, and burns that much faster for it. Everything takes more while it is
     open to it. ]]
local function isTheFire(model: Model, humanoid: Humanoid, drop: number): boolean
	if Attributes.get(model, IA.Burning, false) ~= true then
		return false
	end
	local definition = InfectedConfig.get(model:GetAttribute(IA.Kind))
	if not definition then
		return false
	end
	local isBoss = Attributes.get(model, IA.IsBoss, false) == true
	local scale = if isBoss then math.max(humanoid.MaxHealth, 1) / definition.health else 1
	scale *= math.max(Attributes.get(model, IA.Vulnerable, 1), 1)
	return drop < definition.burnDamagePerSecond * scale * FLINCH.BurnSeconds
end

-- The body just lost `drop` health.
local function onDrop(body: Body, humanoid: Humanoid, drop: number)
	if isTheFire(body.model, humanoid, drop) then
		return
	elseif clock >= body.ownFrom and clock <= body.ownUntil then
		return -- a hit that began here, when it was fired
	elseif clock - body.named < FLINCH.Together then
		-- Begun a frame or two ago by the word about it. Only how hard is news.
		local strength = strengthOf(body, humanoid, drop)
		if isHeavy(body, strength) then
			-- The word was of one pellet, and this is the blast.
			body.flinchSide = -body.flinchSide
			startFlinch(body, strength, "Torso", 1)
		else
			body.flinch = math.max(body.flinch, strength)
		end
		return
	end
	startFlinch(body, strengthOf(body, humanoid, drop), "Torso", 1)
end

--[[
	One frame of the flinch.

	A hit is a drop in the Humanoid's health since the last frame, unless it has been
	drawn already. Every client has that number, so this needs no message from the server;
	a shotgun blast is one flinch rather than eight, every way of hurting a body counts,
	and both players see it.

	A player who asked for less motion and the switch above both end it on the spot.
]]
local function stepFlinch(body: Body, humanoid: Humanoid?)
	local health = if humanoid then humanoid.Health else 0
	local drop = body.health - health
	body.health = health

	if not FLINCH_ENABLED or UiMotion.isReduced() then
		body.flinch, body.buckle, body.fling = 0, 0, 0
		return
	end
	if drop > 0 and humanoid then
		onDrop(body, humanoid, drop)
	end
	if clock - body.flinchAt >= body.flinchFade * FLINCH.Over then
		body.flinch = 0
	end
	if clock - body.buckleAt >= FLINCH.LegTime then
		body.buckle = 0
	end
	if clock - body.flingAt >= FLINCH.ArmTime then
		body.fling = 0
	end
end

--[[ A GoreEvent about somebody else's hit on a living body: it says which part it was. Your own
     are not for here, unless this screen saw no hit where the server did. ]]
local function onHitNamed(payload: any)
	if typeof(payload) ~= "table" or payload.kill == true or typeof(payload.part) ~= "string" then
		return
	end
	local body = bodies[payload.model]
	local humanoid = body and body.humanoid
	if
		not body
		or not humanoid
		or not FLINCH_ENABLED
		or UiMotion.isReduced()
		or HitFeel.drewBody(payload.shooter, payload.shot, payload.model)
	then
		return
	end
	-- The next pellet of the same blast.
	local again = clock - body.named < FLINCH.Together
	-- The drop in health was here first, and has only shown that it was hit.
	local begun = clock - body.flinchAt < FLINCH.Together
	local region = GameConfig.PartRegions[payload.part] or "Torso"
	if again or (begun and region == "Torso") then
		return
	end
	local share = if typeof(payload.scale) == "number" then payload.scale else 0
	local strength = strengthOf(body, humanoid, share * humanoid.MaxHealth, region)
	body.named = clock
	if begun then
		-- Still the one jolt: on the side it has already gone to.
		body.flinchSide = -body.flinchSide
	end
	startFlinch(body, strength, region, sideOf(payload.part), payload.direction)
end

-- ── on top of the clip ──────────────────────────────────────────────────────

--[[ Whether this body is posed from what it is doing (SpecialPoseController), and not by its
     clips. Only the flinch is still this file's then. ]]
local function isPosed(model: Model): boolean
	poser = poser or Registry.find("SpecialPoseController")
	return poser ~= nil and poser:owns(model)
end

--[[
	One frame of everything that goes on top of this body's clip: the flinch from above,
	and near enough the claws and shoves the server has counted and the weight of its
	chest. See InfectedMotion, which does the work.
]]
local function stepMotion(body: Body, dt: number, origin: Vector3)
	local motion, root = body.motion, body.root
	if not motion or not body.resolved or not root or not root.Parent then
		return
	end

	local chest, head = Vector3.zero, Vector3.zero
	if body.flinch > 0 then
		local strength = flinchNow(body)
		chest, head = body.flinchChest * strength, body.flinchHead * strength
	end
	motion.buckle = if body.buckle == 0
		then 0
		else math.sign(body.buckle) * left(body.buckle, body.buckleAt, FLINCH.LegFade)
	motion.fling = if body.fling == 0
		then 0
		else math.sign(body.fling) * left(body.fling, body.flingAt, FLINCH.ArmFade)
	motion.flingWay = body.flingWay

	-- One with poses of its own has its arms, its chest and its shoves in those.
	if isPosed(body.model) then
		body.isNear = false
		InfectedMotion.stepFar(motion, chest, head)
		return
	end

	local frame = root.CFrame
	local offset = frame.Position - origin
	local distanceSquared = offset:Dot(offset)
	local tears = body.tears
	if motion.raises or distanceSquared > TEAR_DISTANCE_SQUARED then
		body.tearsSeen = false
	else
		tears = body.model:GetAttribute(IA.Tear)
		if not body.tearsSeen then
			-- What it tore at out there is over.
			body.tearsSeen = true
			body.tears = tears
		elseif tears ~= body.tears then
			body.tearsUntil = clock + TEAR_LASTS
		end
	end
	if
		clock >= body.tearsUntil
		and distanceSquared
			> (if motion.raises then SPECIAL_DISTANCE_SQUARED else MOTION_DISTANCE_SQUARED)
	then
		body.isNear = false
		InfectedMotion.stepFar(motion, chest, head)
		return
	end

	local claws, shoved = body.model:GetAttribute(IA.Claw), body.model:GetAttribute(IA.Shoved)
	local calm = UiMotion.isReduced()
	if not body.isNear then
		-- What happened to it out there is over.
		body.isNear = true
		body.claws, body.shoved = claws, shoved
		body.skipped, body.skippedFor = 0, 0
		InfectedMotion.enter(motion)
	end
	if shoved ~= body.shoved then
		body.shoved = shoved
		if typeof(shoved) == "Vector3" then
			InfectedMotion.shove(motion, frame:VectorToObjectSpace(shoved), shoved.Magnitude, calm)
		end
	end
	if claws ~= body.claws then
		body.claws = claws
		if typeof(claws) == "number" then
			InfectedMotion.claw(motion, claws)
		end
	end
	if tears ~= body.tears then
		body.tears = tears
		if typeof(tears) == "number" then
			InfectedMotion.tear(motion, tears)
		end
	end

	--[[ A body that only sways can miss a frame. One whose arms the server raises cannot:
	     the frame it does that in would show them up there already. ]]
	body.skipped += 1
	body.skippedFor += dt
	if
		body.skipped < SWAY_STRIDE
		and body.flinch == 0
		and body.buckle == 0
		and body.fling == 0
		and not motion.raises
		and not InfectedMotion.isBusy(motion)
	then
		return
	end
	local passed = body.skippedFor
	body.skipped, body.skippedFor = 0, 0
	InfectedMotion.step(motion, passed, frame, chest, head, distanceSquared < SWAY_DISTANCE_SQUARED, calm)
end

--[[
	Takes the dynamic shadows off a rig, on a handheld only.

	PlaceholderFactory gives every built rig two shadow casters and every adopted
	one a single chosen part. That is right on a desktop — a horde with no
	shadows floats — but a dynamic caster is re-rendered into the shadow map
	every frame it moves, and sixty of them walking is the most expensive thing
	on screen that nobody is looking directly at.

	Done on the CLIENT, per rig, which is what makes it free of cost to everyone
	else: CastShadow is written once at build time on the server, so a later
	client write sticks, and it changes only this client's copy. A desktop player
	in the same round keeps every shadow.

	Deliberately NOT Lighting.GlobalShadows. Turning that off is a bigger win and
	a bigger change: it also drives Roblox's indoor/outdoor determination, so
	every interior would take OutdoorAmbient instead of Ambient and the warehouse
	and safe rooms would come up roughly twice as bright as they are authored.
	That is an art decision about how the game looks, not a performance fix, and
	it is not one to make silently.
]]
local function stripShadows(model: Instance)
	if not dropRigShadows then
		return
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.CastShadow then
			descendant.CastShadow = false
		end
	end
end

--[[
	Hides a dead body, on a handheld and on this screen only. Called once per death.

	Never one that has just fallen, and never one that is on the screen unless it is a
	long way off, so nothing vanishes while it is being looked at. The farthest goes
	first. The server's body is untouched, and so is everybody else's picture.
]]
local fallen: { { model: Model, at: number } } = {}

local function thinTheDead(model: Model)
	if DEAD_DRAWN == math.huge then
		return
	end
	for index = #fallen, 1, -1 do
		if not fallen[index].model.Parent then
			table.remove(fallen, index)
		end
	end
	table.insert(fallen, { model = model, at = clock })

	local camera = Workspace.CurrentCamera
	-- Two at the most for each death, so the work never lands in one frame.
	for _ = 1, 2 do
		if #fallen <= DEAD_DRAWN or not camera then
			return
		end
		local eye = camera.CFrame
		local far, which = 14, 0
		for index, entry in fallen do
			local offset = entry.model:GetPivot().Position - eye.Position
			local distance = offset.Magnitude
			-- 0.4 is 66 degrees off the middle of the screen: past the corner of any view we use.
			local seen = distance < DEAD_NEAR and offset:Dot(eye.LookVector) > distance * 0.4
			if distance > far and not seen and clock - entry.at > DEAD_FRESH then
				far, which = distance, index
			end
		end
		if which == 0 then
			return
		end
		local hidden = table.remove(fallen, which) :: any
		for _, piece in hidden.model:GetDescendants() do
			if piece:IsA("BasePart") or piece:IsA("Decal") then
				piece.LocalTransparencyModifier = 1
			end
		end
	end
end

local function track(model: Instance)
	if not model:IsA("Model") or bodies[model] then
		return
	end
	if model:GetAttribute(IA.Kind) == nil then
		return
	end

	--[[
		Here AND again when the rig resolves, and the second one is the one that
		does the work.

		This is reached from the folder's ChildAdded, which fires the instant the
		MODEL arrives — and a Roblox model replicates progressively, so at this
		moment it is very nearly empty. That is the same fact resolveJoints exists
		to cope with, and it retries for ten seconds because of it. Walking
		GetDescendants here therefore found almost nothing to strip, and every part
		that arrived afterwards — which is the entire rig — kept its shadow.

		So the one thing on a handset that took the horde's dynamic shadow casters
		away was, in practice, taking none of them away. A phone was drawing a
		shadow for every limb of every zombie on screen.

		Kept here as well because it costs one walk of an almost-empty model and it
		is correct for a body that HAS fully arrived by now — a Common recycled out
		of a pool, or a rig the client already had.
	]]
	stripShadows(model)

	local seed = seedFor(model)
	local random = Random.new(seed)

	bodies[model] = {
		model = model,
		variant = tostring(model:GetAttribute("FL_Variant") or model.Name),
		root = nil,
		humanoid = nil,
		animator = nil,
		joints = {},
		resolved = false,
		phase = random:NextNumber(0, math.pi * 2),
		--[[ One leg drags. Which one, and how much, is the single strongest cue
		     that these are not four dozen copies of one animation. ]]
		dragLeft = random:NextNumber(0.55, 1.0),
		dragRight = random:NextNumber(0.55, 1.0),
		tilt = random:NextNumber(-1, 1),
		lean = random:NextNumber(0.75, 1.35),
		rate = random:NextNumber(0.85, 1.18),
		stride = random:NextNumber(0, math.pi * 2),
		moveBlend = 0,
		runBlend = 0,
		frame = random:NextInteger(0, FAR_STRIDE - 1),
		posed = false,
		trackOwned = false,
		trackCheckedAt = -math.huge,
		seenAt = clock,
		fallbackSince = 0,
		resolveAt = 0,
		trackCount = 0,
		localTrack = nil,
		localGait = "",
		localTracks = {},
		health = 0,
		flinch = 0,
		flinchAt = 0,
		flinchFade = FLINCH.Fade,
		flinchSide = if random:NextInteger(0, 1) == 0 then 1 else -1,
		flinchChest = Vector3.zero,
		flinchHead = Vector3.zero,
		buckle = 0,
		buckleAt = 0,
		fling = 0,
		flingAt = 0,
		flingWay = 1,
		named = -math.huge,
		ownFrom = 0,
		ownUntil = 0,
		motion = nil,
		isNear = false,
		claws = nil,
		tears = nil,
		tearsSeen = false,
		tearsUntil = 0,
		shoved = nil,
		skipped = 0,
		skippedFor = 0,
		legsAt = 0,
		legsGait = "",
		legsFrom = nil,
		legsFromAt = 0,
		legTracks = {},
		legTracksUntil = 0,
	}
end

--[[ Variants already named as falling back, so the message is one line per
     model rather than one per body. ]]
local reportedFallback: { [string]: boolean } = {}

local function untrack(model: Instance)
	--[[ A clip this client started belongs to this client, and nothing else will
	     ever stop it. The Animator goes with the corpse, so a track left running
	     holds a dead body in a walk cycle. ]]
	local body = bodies[model :: Model]
	if body then
		if body.motion then
			InfectedMotion.release(body.motion)
		end
		for _, loaded in body.localTracks do
			loaded:Stop(0)
			loaded:Destroy()
		end
		table.clear(body.localTracks)
	end
	if body and body.localTrack then
		body.localTrack:Stop(0)
		body.localTrack:Destroy()
		body.localTrack = nil
	end
	bodies[model :: Model] = nil
	-- A corpse that has been cleared away is not kept waiting for the next death.
	for index = #fallen, 1, -1 do
		if fallen[index].model == model then
			table.remove(fallen, index)
		end
	end
end

-- ── the pose ────────────────────────────────────────────────────────────────

--[[
	True while something else owns this rig's Transform.

	A rig that shipped animation ids has InfectedAnimator playing real clips on
	it, and the Animator rewrites Transform every frame — two writers means a
	visible fight, so the procedural gait stands down and lets the clips win.

	Sampled twice a second rather than every frame. GetPlayingAnimationTracks
	allocates a fresh array on every call, and asking fifteen nearby bodies sixty
	times a second is nine hundred throwaway tables a second of pure GC pressure
	for an answer that changes when a zombie starts swinging.
]]
local TRACK_CHECK_INTERVAL = 0.5

--[[ How long a body may go without the server saying whether it is animated
     before this controller stops waiting and decides for itself. Comfortably
     longer than a cold LoadAnimation, short enough that a body the server never
     answers for is not stranded in a rest pose for the round. ]]
local ANIMATED_GRACE = 5

--[[ How long a body must be CONTINUOUSLY on the fallback before it is worth
     reporting. Without this the report fires on the spawn window above and names
     bodies that are about to start animating perfectly — which is exactly what it
     did the first time it ran. ]]
local FALLBACK_REPORT_DELAY = 4

--[[ How often an incomplete body is re-examined, and how long that is worth
     doing. A model streams in over a few frames and the server finishes
     repairing its joints shortly after parenting it, so a quarter of a second is
     unhurried; ten seconds is far past either. ]]
local RESOLVE_RETRY = 0.25
local RESOLVE_GIVE_UP = 10

local function hasPlayingTracks(body: Body): boolean
	--[[
		THE SERVER'S VERDICT FIRST, because this controller cannot reach it.

		Asking whether a track is PLAYING is not the same as asking whether
		anything is MOVING, and every way a rig can be broken produces the first
		without the second: an R6 clip on an R15 skeleton, a joint wired
		backwards, a duplicate Motor6D pinning the pair, a weld beside a joint, a
		disabled Motor6D, an empty upload, an asset that never fetched. In all of
		them the track loads, reports IsPlaying, and the body stands still — so
		this test handed the joints back and stood down for exactly the bodies
		that needed it. Not animated by the clip, not animated by the fallback,
		sliding around in its rest pose. That is "some of them just drag around".

		Measuring movement from here does not work either: while this controller
		is posing, the joints change every frame BECAUSE it is changing them, so a
		movement test reads "animated", stands down, then reads "not animated" and
		takes the rig back — a 2Hz oscillation, which is worse than the bug. That
		was simulated before it was written, and it is why this is an attribute
		instead.

		The server has the answer for free: it loaded the tracks and it is what
		throws the dead ones away. Absent means no opinion yet, which is treated
		as animated — seizing a rig on no evidence would fight a clip that is
		perfectly fine.
	]]
	--[[
		THREE ANSWERS, NOT TWO, and the third is the one that was being read wrong.

		false  the server loaded this body's tracks and none of them are usable.
		true   it loaded them and they are.
		ABSENT it has not finished yet.

		The third is not a rare startup case, it is EVERY body. InfectedService
		parents the model into Workspace and only then builds the brain, and
		LoadAnimation yields on the first use of an id — so every zombie is visible
		to this client, carrying an Animator replicated with its template and
		playing nothing at all, for a real window before its clips begin.

		This read the absent case as "no tracks playing" and seized the rig, so
		every single zombie shambled procedurally for the first moments of its
		life and then snapped into its walk cycle. Whichever ones you happened to
		be looking at during that window were the ones "not using my animation" —
		which is why the models it named looked random, and why they were.

		So an undecided body is left alone. The grace is bounded: if the server
		somehow never answers, this falls through to counting tracks rather than
		abandoning a body forever on the strength of a missing attribute.
	]]
	local verdict = Attributes.get(body.model, IA.Animated, nil :: boolean?)
	if verdict == false then
		body.trackOwned = false
		return false
	end
	--[[ Undecided, OR decided-yes but nothing visible here yet. Both mean the
	     same thing from this machine: the clip is coming and seizing the rig now
	     would fight it. The assets are preloaded at boot (see start), so this is
	     the tail of a cold fetch rather than the common case it used to be. ]]
	if verdict ~= false and clock - body.seenAt < ANIMATED_GRACE then
		body.trackOwned = true
		return true
	end

	local animator = body.animator
	if not animator then
		return false
	end
	if clock < body.trackCheckedAt + TRACK_CHECK_INTERVAL then
		return body.trackOwned
	end
	body.trackCheckedAt = clock

	local ok, tracks = pcall(animator.GetPlayingAnimationTracks, animator)
	--[[ Kept so the fallback report can quote it. A count of zero beside a server
	     that says it is playing a walk is the whole diagnosis. ]]
	body.trackCount = if ok and typeof(tracks) == "table" then #tracks else -1
	body.trackOwned = body.trackCount > 0
	return body.trackOwned
end

--[[
	Plays the body's clip ON THIS CLIENT when the server's copy is not visible
	here.

	── WHY THIS EXISTS RATHER THAN ANOTHER GUESS AT REPLICATION ────────────────
	AnimationTrack:Play() replicates as an EVENT. A client that begins observing a
	body after its last Play never receives one, and there is no way to ask for it
	retroactively. That is survivable for a body whose gait keeps changing — every
	change re-announces — and permanent for a body standing still, which announces
	once and then never again. Three builds of reports agreed: every body the
	fallback took over was in the idle state, and never one in walk or run.

	Two fixes were tried at the far end of that: preloading the assets on this
	client, and having the server re-announce a stale gait. Neither can be
	verified from here, and neither addresses the case where the event is simply
	gone.

	This does, and it needs no theory about replication at all. The server already
	publishes what it believes is playing — FL_Animated and FL_Gait are attributes,
	which replicate as STATE and are therefore always correct for a client however
	late it arrives. So when the server says a clip should be running and this
	machine cannot see one, this machine loads it and plays it itself, from the
	same AnimationConfig the server used.

	The result is self-correcting: the moment a local track is playing,
	hasPlayingTracks counts it, the procedural gait stands down, and the body is
	driven by the clip it was always supposed to have. If the server's own track
	is ALSO visible, both play the same keyframes at the same priority and blend
	to the same pose, so the duplicate costs a track and changes nothing.
]]
--[[ Stops this client's own clip on a body and frees every track it loaded.
     For a body that has died, or whose clips the server has given up on. ]]
local function releaseLocal(body: Body)
	for _, loaded in body.localTracks do
		loaded:Stop(0)
		loaded:Destroy()
	end
	table.clear(body.localTracks)
	body.localTrack = nil
	body.localGait = ""
end

local function driveLocally(body: Body): boolean
	local animator = body.animator
	if not animator then
		return false
	end
	--[[ Not where the server found no usable clip (Animated false): replaying
	     the refused clip here reports IsPlaying and moves nothing, and marking
	     the body clipped switched off the procedural walk that DOES move it. ]]
	if Attributes.get(body.model, IA.Animated, nil :: boolean?) == false then
		if next(body.localTracks) ~= nil then
			releaseLocal(body)
		end
		return false
	end
	local gait = Attributes.get(body.model, IA.Gait, "")
	if gait == "" then
		return false
	end

	--[[ Already driving the right thing. Checked before any lookup: this runs for
	     every un-clipped body every frame, and the steady state is that nothing
	     needs to change. ]]
	local current = body.localTrack
	if body.localGait == gait and current and current.IsPlaying then
		return true
	end

	local set =
		AnimationConfig.forInfected(Attributes.get(body.model, IA.Kind, ""), RigUtil.rigTypeOf(body.model))
	local ids = if set then (set :: any)[gait] else nil
	local id = if typeof(ids) == "table" then ids[1] else nil
	if not id then
		return false
	end

	local key = tostring(id)
	local track = body.localTracks[key]
	if not track then
		track = AnimationCache.load(animator, id)
		if not track then
			return false
		end
		--[[ The same priority and looping the server uses, so a server track
		     that IS visible and this one cannot fight: same clip, same priority,
		     same pose. ]]
		track.Priority = Enum.AnimationPriority.Movement
		track.Looped = true
		body.localTracks[key] = track
	end
	if current and current ~= track then
		current:Stop(0.1)
	end
	if not track.IsPlaying then
		track:Play(0.15)
	end
	body.localTrack = track
	body.localGait = gait
	return true
end

--[[
	Holds a walking body's legs to the ground on this screen.

	The server plays a walk at the speed the body goes and corrects it as that changes.
	The first comes with the clip. Whether the corrections reach a client is written down
	nowhere, and people report both. A body that breaks from a walk into a run does it on
	one and the same track, so without them it would run with a walker's legs. Each screen
	looks for itself, then, and where the server's word has come through there is nothing
	left to do.

	By how far the root has come since the last look, not by its velocity: a Versus
	player's body is anchored and has none.
]]
local function matchLegs(body: Body)
	if clock < body.legsAt then
		return
	end
	body.legsAt = clock + LEGS_INTERVAL

	local gait = Attributes.get(body.model, IA.Gait, "")
	local animator, root = body.animator, body.root
	if (gait ~= "walk" and gait ~= "run") or not body.isNear or not animator or not root then
		body.legsGait = ""
		return
	end
	local at, from, since = root.Position, body.legsFrom, clock - body.legsFromAt
	body.legsFrom, body.legsFromAt = at, clock
	if gait ~= body.legsGait then
		body.legsGait = gait
		body.legsAt = clock + LEGS_NEW
		body.legTracksUntil = 0
		body.legsFrom = nil
		return
	end
	if not from then
		return
	end

	if clock >= body.legTracksUntil then
		body.legTracksUntil = clock + TRACK_CHECK_INTERVAL
		local ok, tracks = pcall(animator.GetPlayingAnimationTracks, animator)
		body.legTracks = if ok and typeof(tracks) == "table" then tracks else {}
	end
	local definition = InfectedConfig.get(body.model:GetAttribute(IA.Kind))
	local speed = Vector3.new(at.X - from.X, 0, at.Z - from.Z).Magnitude / since
	local rate = AnimationConfig.gaitRate(speed, if definition then definition.scale else 1)
	for _, playing in body.legTracks do
		-- The gait is the one clip here that goes round. A claw is played once.
		if playing.Looped and playing.IsPlaying and math.abs(playing.Speed - rate) > rate * LEGS_OFF then
			playing:AdjustSpeed(rate)
		end
	end
end

--[[ Hands the joints back, once. Called every frame while a rig's own clips are
     playing, so the flag matters: eight property writes a frame for a body this
     controller is deliberately not driving is eight writes a frame of nothing. ]]
local function clearPose(body: Body)
	if not body.posed then
		return
	end
	body.posed = false
	for _, joint in body.joints do
		if joint.motor.Parent then
			joint.motor.Transform = CFrame.identity
		end
	end
end

--[[ Blends one WALK/RUN tuning value for a body's current gait.

     At module scope rather than as a closure inside poseBody, which is where it
     used to live: this loop runs over every live body every frame, and a closure
     declared inside it is one table allocation per body per frame — several
     thousand a second at the roster's ceiling, in the hottest loop the client
     owns, for a function that captures nothing it could not be handed. ]]
local function mixed(field: string, run: number, move: number): number
	return (WALK[field] + (RUN[field] - WALK[field]) * run) * move
end

local function poseBody(body: Body, dt: number)
	local root = body.root
	local humanoid = body.humanoid
	if not root or not root.Parent or not humanoid then
		return
	end

	--[[ A dead body belongs to GoreService, which is replacing its Motor6Ds with
	     constraints to ragdoll it. Writing a Transform into that is at best
	     ignored and at worst a corpse twitching its way across the floor. ]]
	if humanoid.Health <= 0 or body.model:GetAttribute(IA.IsDead) == true then
		return
	end

	local velocity = root.AssemblyLinearVelocity
	local planar = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = planar.Magnitude

	-- Blend, rather than switch. A body that snaps between standing and walking
	-- pops one frame of a completely different silhouette.
	local movingTarget = if speed > MOVING_EPSILON then 1 else 0
	body.moveBlend += (movingTarget - body.moveBlend) * math.min(dt * BLEND_SPEED, 1)

	local definition = InfectedConfig.get(body.model:GetAttribute(IA.Kind))
	local walkSpeed = if definition then definition.walkSpeed else 9
	local runSpeed = if definition then definition.runSpeed else 21
	local band = math.max(runSpeed - walkSpeed, 1)
	local runTarget = math.clamp((speed - walkSpeed * RUN_BLEND_FLOOR) / band, 0, 1)
	body.runBlend += (runTarget - body.runBlend) * math.min(dt * BLEND_SPEED, 1)

	--[[ Advanced by DISTANCE, not by time. This is what stops the feet skating:
	     a body pushed slowly by pathfinding takes slow steps, and one sprinting
	     takes fast ones, without either needing to know its own speed. ]]
	body.stride += speed * dt * STRIDE_PER_STUD * body.rate

	local move = body.moveBlend
	local run = body.runBlend

	local swing = math.sin(body.stride + body.phase)
	local counter = math.sin(body.stride + body.phase + math.pi)
	-- Twice the stride rate: the body rolls once per STEP, not once per cycle.
	local lurch = math.sin((body.stride + body.phase) * 2)

	local legSwing = mixed("LegSwing", run, move)
	local armSwing = mixed("ArmSwing", run, move)
	local armHang = mixed("ArmHang", run, move)
	local elbow = mixed("ElbowBend", run, move)
	local knee = mixed("KneeBend", run, move)
	local lean = mixed("TorsoLean", run, move) * body.lean
	local roll = mixed("TorsoRoll", run, move)

	-- Idle motion, faded in as the movement fades out.
	local still = 1 - move
	local breath = math.sin(clock * IDLE.BreathRate + body.phase) * IDLE.BreathAmount * still
	local sway = math.sin(clock * IDLE.SwaySpeed + body.phase) * IDLE.SwayAmount * still
	local headLoll = body.tilt * (IDLE.HeadLoll * still + mixed("HeadLoll", run, move))
	local headBob = math.sin((body.stride + body.phase) * 2) * mixed("HeadBob", run, move)

	for _, joint in body.joints do
		local motor = joint.motor
		if not motor.Parent then
			continue
		end

		local sign = joint.sign
		local phase = if sign > 0 then swing else counter
		local drag = if sign > 0 then body.dragRight else body.dragLeft
		local transform: CFrame

		if joint.role == "leg" then
			transform = CFrame.fromAxisAngle(hingeAxis(motor), phase * legSwing * drag)
		elseif joint.role == "knee" then
			--[[ Knees only ever bend one way. Taking the negative half of the
			     sine and folding it gives a bend that deepens as the leg comes
			     through and straightens as it plants, which is the shape of a
			     step. ]]
			local bend = math.max(-phase, 0) * knee * drag
			transform = CFrame.fromAxisAngle(hingeAxis(motor), -bend)
		elseif joint.role == "arm" then
			--[[ Hang plus swing, never a symmetric swing. Arms that swing evenly
			     read as a person walking; a zombie's hang forward and are dragged
			     along by the shoulder. ]]
			transform = CFrame.fromAxisAngle(hingeAxis(motor), -(armHang + counter * armSwing * sign))
				* CFrame.fromAxisAngle(rollAxis(motor), sway * sign)
		elseif joint.role == "elbow" then
			transform = CFrame.fromAxisAngle(hingeAxis(motor), -(elbow + math.max(phase, 0) * elbow * 0.35))
		elseif joint.role == "waist" then
			transform = CFrame.fromAxisAngle(hingeAxis(motor), lean + breath)
				* CFrame.fromAxisAngle(rollAxis(motor), lurch * roll)
		else -- head
			transform = CFrame.fromAxisAngle(rollAxis(motor), headLoll)
				* CFrame.fromAxisAngle(hingeAxis(motor), headBob - lean * 0.45 + breath)
				* CFrame.fromAxisAngle(twistAxis(motor), sway * 1.6)
		end

		motor.Transform = transform
	end
	body.posed = true

	--[[ R6 has no waist, so the forward lean has to come from the root joint or
	     it has nowhere to live — and a shambling zombie that stands bolt upright
	     is just a person walking badly. ]]
	if lean ~= 0 then
		local rootJoint = root:FindFirstChild("RootJoint")
		if rootJoint and rootJoint:IsA("Motor6D") then
			rootJoint.Transform = CFrame.fromAxisAngle(hingeAxis(rootJoint), lean * 0.6 + breath)
				* CFrame.fromAxisAngle(rollAxis(rootJoint), lurch * roll * 0.5)
		end
	end
end

-- ── the loop ────────────────────────────────────────────────────────────────

local function step(dt: number)
	clock += dt

	--[[ Measured from the player's own body, except while they are watching
	     somebody else from the dead: their body lies where it fell, and zombies
	     round the teammate on their screen stood stiff once that was too far
	     from it. ]]
	local character = player.Character
	local viewer = if WATCHING[Attributes.get(player, Attributes.Player.State, "")]
		then nil
		else character and character:FindFirstChild("HumanoidRootPart")
	local origin = if viewer
		then (viewer :: BasePart).Position
		else Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position
	if not origin then
		return
	end
	eye = origin

	for model, body in bodies do
		if not model.Parent then
			if body.motion then
				InfectedMotion.release(body.motion)
			end
			bodies[model] = nil
			continue
		end

		if not body.resolved and clock >= body.resolveAt then
			--[[ Throttled rather than per-frame: each attempt walks the rig's
			     descendants, and a body still streaming in is not going to finish
			     between two frames. ]]
			body.resolveAt = clock + RESOLVE_RETRY
			if resolveJoints(body) then
				body.resolved = true
				stripShadows(model)
			elseif clock - body.seenAt > RESOLVE_GIVE_UP then
				--[[ Bounded, so a rig that genuinely has no joints or no Animator is
				     not re-walked for the rest of the round. Whatever was found is
				     what it gets, and the report below says so. ]]
				body.resolved = true
				stripShadows(model)
			end
		end

		--[[
			── THE CLIP COMES FIRST, FOR EVERY BODY ────────────────────────────
			Ahead of the joint, root and distance guards below, and that ordering
			is load-bearing rather than tidy.

			Those three guards are about what THIS CONTROLLER can do with a body:
			it needs a joint list to write, a root to measure from, and the body
			to be close enough to be worth posing. None of that has anything to do
			with whether the body's own ANIMATION should be running — a clip drives
			the rig's real Motor6Ds at any distance, with or without a joint list
			this controller understands.

			Sitting after them, the clip logic never ran for a body whose joints
			had not resolved, or which had drifted past the cull radius. So the one
			population most likely to need a clip started for it was the one
			population guaranteed not to get one.
		]]
		--[[ The dead are not walked. The server stops a corpse's tracks so it
		     does not keep running, and this client then saw "no clip playing"
		     and looped the last gait on the ragdoll for its whole lifetime. ]]
		local humanoid = body.model:FindFirstChildOfClass("Humanoid")
		local dead = body.model:GetAttribute(IA.IsDead) == true or (humanoid ~= nil and humanoid.Health <= 0)
		if dead then
			if next(body.localTracks) ~= nil then
				releaseLocal(body)
			end
			-- What this screen added to it goes out over a few frames, not in one.
			if body.motion and body.resolved then
				if InfectedMotion.stepDead(body.motion, dt) then
					continue
				end
				body.motion = nil
			end
			--[[ And let go of. Nothing below is for a corpse, and asking about 48 of them
			     every frame cost more than asking about the living, and had each kind
			     reported as a clip that never arrived. Kept until its parts are all here. ]]
			if body.resolved and body.model:GetAttribute(IA.IsDead) == true then
				bodies[model] = nil
				thinTheDead(model)
			end
			continue
		end
		-- Before the clips are asked about: a body with one playing claws and flinches
		-- too, and the code below is done with it.
		stepFlinch(body, humanoid)
		stepMotion(body, dt, origin)
		-- A dead body starts nothing here; the pose code below handles death.
		local clipped = not dead and hasPlayingTracks(body)
		if dead then
			clipped = false
		elseif clipped and body.localTrack then
			--[[ A clip THIS client started is what is playing, and it has to keep
			     following the server's gait. Nothing else will do it: the branch
			     below only runs while nothing is playing, and by now something is.
			     Without this a body that started walking would go on playing the
			     idle this client began for it. ]]
			driveLocally(body)
		elseif not clipped and clock - body.seenAt >= ANIMATED_GRACE then
			--[[ The server says a clip should be running and none is visible here,
			     and the grace has passed so it is not simply still arriving. Play
			     it on this machine — see driveLocally. ]]
			clipped = driveLocally(body)
		end

		if isPosed(model) then
			-- Whatever this has written in its legs is written over before it is seen.
			body.posed = false
			body.fallbackSince = 0
			continue
		end

		if clipped then
			clearPose(body)
			matchLegs(body)
			--[[ Cleared, so a body that flickers to the fallback for a frame and
			     recovers never accumulates toward the report. Only an unbroken run
			     counts. ]]
			body.fallbackSince = 0
			continue
		end

		--[[
			SAY WHICH BODIES ARE ON THE FALLBACK, once per variant, after it has
			LASTED.

			The decision is made HERE, on the client, and every diagnostic written
			for this problem ran on the server — so this was the one fact nobody
			could see. It reports both ends of it, because "this client sees no
			tracks" is half a fact and the half that decides what to fix is what
			the server thought it was doing at the same moment.

			NOT gated on body.animator any more. It was, and that hid the worst
			case there is: a body whose Animator never resolved on this client is
			driven by nothing, animated by nothing, and was silently exempt from
			the one report built to find it.
		]]
		if body.fallbackSince == 0 then
			body.fallbackSince = clock
		end
		if not reportedFallback[body.variant] and clock - body.fallbackSince > FALLBACK_REPORT_DELAY then
			reportedFallback[body.variant] = true
			warn(
				string.format(
					"[InfectedPoseController] %q is on the procedural fallback. This client: "
						.. "animator=%s, joints=%d, playing tracks=%d. The server: animated=%s "
						.. "gait=%q. An animator of nil means this client never resolved one for the "
						.. "body; a real gait with 0 tracks means the server's clip is not reaching "
						.. "here and could not be started locally either.",
					body.variant,
					tostring(body.animator ~= nil),
					#body.joints,
					body.trackCount,
					tostring(Attributes.get(body.model, IA.Animated, nil :: boolean?)),
					tostring(Attributes.get(body.model, IA.Gait, ""))
				)
			)
		end

		--[[ Everything past here is the procedural gait, which is the only part
		     that needs a joint list, a root, and the body to be near enough to
		     bother posing. ]]
		if #body.joints == 0 then
			continue
		end

		local root = body.root
		if not root or not root.Parent then
			continue
		end

		local offset = root.Position - origin
		local distanceSquared = offset:Dot(offset)
		if distanceSquared > CULL_DISTANCE_SQUARED then
			continue
		end

		--[[ Far bodies are stepped every third frame with three frames' worth of
		     dt, so the gait advances at the same rate — it is sampled coarsely,
		     not slowed down. ]]
		if distanceSquared > NEAR_DISTANCE_SQUARED then
			body.frame = (body.frame + 1) % FAR_STRIDE
			if body.frame ~= 0 then
				continue
			end
			poseBody(body, dt * FAR_STRIDE)
		else
			poseBody(body, dt)
		end
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function watchFolder(folder: Instance)
	infectedFolder = folder
	for _, child in folder:GetChildren() do
		track(child)
	end
	trove:connect(folder.ChildAdded, track)
	trove:connect(folder.ChildRemoved, untrack)
end

function InfectedPoseController:init()
	--[[ In init rather than at module scope, because the camera exists by now and
	     Device's answer is a measurement rather than its safe floor. ]]
	adoptDeviceBands()
	--[[
		Re-strip on a revision, not only re-band.

		Device deliberately answers before the camera exists and corrects itself
		once it does, which is the whole reason the bands are re-read here rather
		than resolved at module scope. The distances self-correct for free — the
		loop reads them every frame — but shadows do not: stripping is a one-off
		per body, so every zombie tracked before the answer moved would keep its
		casters for the rest of the round.

		That is the same hole the strip already had at track time, one level up,
		and it lands on the same player: the handset that was called a desktop for
		its first second.
	]]
	trove:add(Device.changed:connect(function()
		local was = dropRigShadows
		adoptDeviceBands()
		if dropRigShadows and not was then
			for model in bodies do
				stripShadows(model)
			end
		end
	end))
end

function InfectedPoseController:start()
	--[[
		FETCH THE ANIMATION ASSETS ON THIS MACHINE. Nothing did, and that is why
		this controller kept taking bodies over.

		Roblox fetches an animation asset PER PEER. InfectedService preloads every
		id at boot — on the SERVER — so the server's tracks have real lengths and
		play immediately. The client was never told to fetch anything. So a
		replicated track arrived for a body whose keyframes this machine did not
		have yet, the client's Animator reported nothing playing, and this
		controller concluded the clip had failed and seized the rig.

		It explains every part of the shape that made it so hard to pin down: it
		hits SOME bodies, because it is a race between the asset arriving and this
		client first stepping that body; it hits Commons and the Spitter alike,
		because it has nothing to do with rigs or clip sets; the set of models
		looks random because it is; and none of it appears in the server's log,
		because the server has the assets and is perfectly happy.

		One call, at boot, before any body exists. AnimationCache deduplicates and
		spawns the fetch, so this costs the client nothing it was not going to pay
		anyway — it just pays it once, up front, instead of mid-horde and one
		zombie at a time.
	]]
	AnimationCache.preload(AnimationConfig.allIds())

	local existing = Workspace:FindFirstChild("Infected")
	if existing then
		watchFolder(existing)
	else
		--[[ The folder is created by InfectedService the first time something
		     spawns, which on a fresh server is after the client has booted. One
		     connection, dropped the moment it fires. ]]
		local connection: RBXScriptConnection
		connection = Workspace.ChildAdded:Connect(function(child)
			if child.Name == "Infected" and not infectedFolder then
				connection:Disconnect()
				watchFolder(child)
			end
		end)
		trove:add(connection)
	end

	trove:connect(RunService.RenderStepped, step)
	trove:connect(Remotes.Event.GoreEvent.OnClientEvent, onHitNamed)
end

--[[
	The player here has just fired and this screen has the shot meeting `model` in `part`, for
	about `drop` health: it flinches now, on the frame of the shot (Effects/HitFeel). A round
	trip from now the drop itself comes back, and starts nothing.
]]
function InfectedPoseController:struck(model: Model, part: BasePart, way: Vector3, drop: number)
	local body = bodies[model]
	local humanoid = body and body.humanoid
	if not body or not humanoid or not FLINCH_ENABLED or UiMotion.isReduced() then
		return
	end
	local region = RigUtil.getHitRegion(part)
	startFlinch(body, strengthOf(body, humanoid, drop, region), region, sideOf(part.Name), way)

	local ok, ping = pcall((player :: any).GetNetworkPing, player)
	local trip = if ok and typeof(ping) == "number" then math.clamp(ping, 0, 1) else 0
	if clock > body.ownUntil then
		body.ownFrom = clock + trip * FLINCH.EchoFrom
	end
	body.ownUntil = clock + trip + FLINCH.EchoFor
end

--[[ True while this screen has a turn of its own in the joints of a body: what they hold is
     then not how the rig was built. ]]
function InfectedPoseController:isTurned(model: Model): boolean
	local body = bodies[model]
	local motion = body and body.motion
	return motion ~= nil and InfectedMotion.isTurned(motion)
end

function InfectedPoseController:settle(model: Model)
	local body = bodies[model]
	if body and body.motion then
		InfectedMotion.release(body.motion)
	end
end

function InfectedPoseController:destroy()
	trove:destroy()
	for _, body in bodies do
		if body.motion then
			InfectedMotion.release(body.motion)
		end
	end
	table.clear(bodies)
end

Registry.register("InfectedPoseController", InfectedPoseController)

return InfectedPoseController
