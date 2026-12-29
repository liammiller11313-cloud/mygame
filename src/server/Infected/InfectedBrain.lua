--!nonstrict
--[[
	InfectedBrain — the Common's head.

	The design target is a very specific feeling: a Common should be RELENTLESS
	and slightly stupid. It picks the survivor it wants, commits, and closes. It
	does not flank, it does not retreat, it does not out-think you. Everything
	clever in here exists to stop the AI from LOOKING broken — flip-flopping
	between two targets, freezing in a doorway, swinging with no telegraph — and
	nothing in here exists to make it play well.

	Two rules drive most of the code below:

	  1. A Common that stops moving is far worse than one that walks into a wall.
	     Every failure path — no path, path pending, path exhausted, stuck —
	     falls back to walking straight at the target. The one that may stand is the
	     one that has arrived: at arm's length, or behind somebody who is (Room).

	  2. Nothing here may cost a frame. 46 of these run at once, so the brain does
	     no per-frame allocation, never owns a RunService connection (InfectedService
	     ticks it), never calls ComputeAsync inline, and re-issues Humanoid:MoveTo
	     only when the destination has actually moved.

	── PUBLIC SURFACE FOR SPECIAL INFECTED MODULES ─────────────────────────────
	Six Infected/Specials/*.lua modules drive their own behaviour on top of this
	brain and are written against exactly this surface. Treat it as frozen:

	    brain.state          : string, one of InfectedBrain.State.* (read-only)
	    brain.model          : Model
	    brain.definition     : InfectedDefinition
	    brain.humanoid       : Humanoid
	    brain.root           : BasePart
	    brain.data           : {[string]: any} — scratch table owned by the special
	                           module. The brain never reads or writes it.

	    brain:getTarget()          -> Model?   current victim's character
	    brain:setTarget(model?)              force a victim (or clear it)
	    brain:pause()                        STOP the common AI. No pathing, no
	                                         attacking, no wandering. update() does
	                                         nothing until resume(). This is how a
	                                         Hunter pounce or a Charger charge takes
	                                         over movement.
	    brain:resume()                       hand control back
	    brain:isPaused()           -> boolean
	    brain:setClawsSurvivors(on)          false = this body's special owns its
	                                         survivor attack; the brain still
	                                         smashes barricades. See the method.
	    brain:moveTo(position)               direct Humanoid:MoveTo, throttled, and
	                                         it clears any cached path. Safe to call
	                                         every frame while paused.
	    brain:stop()                         drop the move order and the path
	    brain:faceTowards(position, dt)      yaw toward a point, honouring the
	                                         definition's turnSpeed (this is what
	                                         makes a Charger clumsy). Disables
	                                         Humanoid.AutoRotate; resume() and the
	                                         end of an attack restore it.
	    brain:stagger(duration)              interrupt everything for `duration`
	    brain:flinch(keep, seconds)          a bullet: slower for a moment, and nothing else
	    brain:isStaggered()        -> boolean
	    brain:stumble(duration)              a boss's own stagger; brain:isFree() says when
	    brain:lureTo(position, duration)     go stand at a point (pipe bomb, bile
	                                         splash on geometry) and ignore survivors
	    brain:telegraph(seconds)             arms up for that long: an attack is
	                                         coming. Call it after pause(); 0 puts
	                                         them down. See the method.
	    brain:act(name, arg)                 what the body is doing from now on: it is
	                                         posed from that (Config/InfectedPoses). nil
	                                         when it is over. Say it at every change of
	                                         phase and at every beat of one that repeats.
	    brain:also(name, arg)                something short on top of that
	    brain:ride()                         something else carries the body: its legs
	                                         hang. Call it every frame of a ride.
	    brain:distanceTo(model)    -> number  planar-ish distance, vertical penalised

	`onUpdate(model, brain, dt)` is called by InfectedService immediately after
	brain:update(). IMPORTANT: it does NOT run every frame for a Common — the
	service staggers common updates by distance. Specials and bosses ARE ticked
	every frame, so a special module may rely on frame-rate updates; `dt` is the
	real elapsed time since that entity's previous tick either way.
]]

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityConfig = require(Shared.Config.AbilityConfig)
local Attributes = require(Shared.Net.Attributes)
local BarricadeConfig = require(Shared.Config.BarricadeConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local WallyConfig = require(Shared.Config.WallyConfig)
local Enums = require(Shared.Enums)
local HitFeelConfig = require(Shared.Config.HitFeelConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local ModifierConfig = require(Shared.Config.ModifierConfig)
local Registry = require(Shared.Util.Registry)
local InfectedAnimator = require(script.Parent.InfectedAnimator)
local InfectedPose = require(Shared.Util.InfectedPose)
local RigUtil = require(Shared.Util.RigUtil)
local SpawnVolume = require(script.Parent.Parent.Director.SpawnVolume)
local Tearing = require(script.Parent.Tearing)
local Trove = require(Shared.Util.Trove)
local Types = require(Shared.Types)

local InfectedBrain = {}
InfectedBrain.__index = InfectedBrain

--[[ The states a special module may see in `brain.state`. Controlled means a
     special has taken over and the common AI is standing down. ]]
InfectedBrain.State = table.freeze({
	Idle = "Idle", -- standing around, no target
	Wander = "Wander", -- shambling to a nearby point, no target
	Chase = "Chase", -- committed to a target and closing
	Attack = "Attack", -- inside the windup of a swing
	Stagger = "Stagger", -- shoved or knocked; nothing else happens
	Controlled = "Controlled", -- paused; a special module owns the body
})

local State = InfectedBrain.State

-- ── Awareness ───────────────────────────────────────────────────────────────
-- 160 degrees, not a human 100: a Common that ignores a survivor standing at
-- its shoulder reads as broken, and "slightly stupid" is meant to describe its
-- decisions, not its senses.
local SIGHT_COS = math.cos(math.rad(160 * 0.5))
-- Inside this, facing stops mattering entirely — you are close enough to smell.
local CONTACT_RADIUS = 14
-- How long a gunshot keeps pulling after it was fired.
local NOISE_MEMORY = 2.5

-- ── Target scoring ──────────────────────────────────────────────────────────
-- Everything is expressed as a multiplier on an "effective distance", so the
-- lowest number wins and every weight reads as "this looks N times closer".
--
-- Height is penalised because a survivor on a catwalk four studs overhead is a
-- long walk away, and a horde that picks them reads as a horde milling about
-- under a ledge instead of chasing the reachable player next to it.
local VERTICAL_PENALTY = 2.2
-- A downed survivor is what a horde converges on. That is the whole reason
-- being incapacitated alone is frightening.
local INCAP_ATTRACTION = 0.5
-- Hysteresis. A new candidate must look 28% closer than the current target to
-- steal it; without this, two survivors standing together make the whole horde
-- oscillate, and flip-flopping AI reads as broken faster than bad AI does.
local TARGET_STICKINESS = 0.72
local RETARGET_MIN, RETARGET_MAX = 0.45, 0.85

--[[
	How far away a turret can pull a body off the survivors, and how often this
	body bothers to look.

	Read once from the ability's own tuning rather than duplicated here, so
	changing what a turret is worth attacking is one number in AbilityConfig and
	not two files that quietly disagree. Defaulted, because an install with the
	Turret ability removed from the config must still boot.

	The interval is what keeps this cheap: a look costs a walk of the turret list
	— at most one per player — and it happens four times a second per body rather
	than sixty. A turret does not appear fast enough for that to matter.
]]
local TURRET_TUNING = (AbilityConfig.get(Enums.Ability.Turret) or {}).tuning or {}
local TURRET_AGGRO = TURRET_TUNING.AggroRadius or 22
local TURRET_LOOK_INTERVAL = 0.25
local TURRET_DAMAGE_SCALE = TURRET_TUNING.AttackDamageScale or 2.5

--[[ Wally the Night-Light on the floor is the other emplacement, for Commons
     only. A body chasing somebody turns to him inside WALLY_AGGRO and only if
     he is nearer than its survivor; a body with nobody to chase hears his
     music from WALLY_HEAR_RADIUS. See WallyConfig and WallyService. ]]
local WALLY_AGGRO = WallyConfig.AggroRadius
local WALLY_HEAR_RADIUS = WallyConfig.HearRadius
local WALLY_DAMAGE_SCALE = WallyConfig.DamageScale
--[[ On top of a truck or a shed he is nearer than the survivor and out of every
     claw's reach, and the bodies under him stood there for good with somebody a
     few steps away. So one that has come no nearer to him for WALLY_PATIENCE
     goes back to people for WALLY_SULK. ]]
local WALLY_PATIENCE = 3
local WALLY_SULK = 10

-- ── Pathing budget ──────────────────────────────────────────────────────────
-- Re-path between 0.6s and 1.2s, jittered per entity at construction so 46
-- zombies never spend ComputeAsync on the same frame.
local REPATH_MIN, REPATH_MAX = 0.6, 1.2
-- With line of sight, at a sane height difference, inside this range, we skip
-- pathfinding entirely and walk straight at the target. Most of a firefight
-- happens here, so this is the single biggest saving in the whole system — and
-- it also looks better, because a path smooths a charge into a curve.
local DIRECT_CHASE_RANGE = 130
local MAX_DIRECT_HEIGHT_DELTA = 16
local WAYPOINT_RADIUS = 3.5
-- A Humanoid has arrived this far before the point, and then stands until it is told
-- where to go next. So one that would be there before its next tick is sent on now, if
-- the path goes on straight; at a corner that would take it into the wall.
local ARRIVES_EARLY = 1.2
local STRAIGHT_ON_COS = math.cos(math.rad(30))
-- After this many consecutive failures the target is somewhere the navmesh
-- cannot reach; stop paying for ComputeAsync and just walk at them.
local PATH_FAILURE_LIMIT = 3
local PATH_BACKOFF_TIME = 4

-- ── Movement ────────────────────────────────────────────────────────────────
-- Humanoid:MoveTo is not free and it replicates a state change. Re-issue only
-- when the destination genuinely moved, or often enough to defeat the engine's
-- 8-second MoveTo timeout, which otherwise stops a zombie mid-corridor.
local MOVE_REISSUE_DISTANCE = 1.5
local MOVE_REISSUE_INTERVAL = 3

-- ── Stuck detection ─────────────────────────────────────────────────────────
local STUCK_SPEED = 1.5 -- studs/second below which we are not really moving
local STUCK_TIME = 0.9
-- An idle stroll that has stood this long is over: it has arrived, or met a wall.
local STROLL_OVER = 0.3
-- After coming unstuck, insist on a real path for a while. Whatever the body
-- walked into is still there, and going straight at the target again would just
-- wedge it against the same crate.
local STUCK_PATH_WINDOW = 4

-- ── Wandering ───────────────────────────────────────────────────────────────
-- Idle Commons alternate between standing and shuffling a short distance. They
-- always shamble at walkSpeed even if this one is a sprinter: sprinting is what
-- the crowd does once it has seen you, and that contrast is the alarm.
local WANDER_RADIUS = 34
local WANDER_MIN, WANDER_MAX = 2.5, 6.0
local IDLE_MIN, IDLE_MAX = 1.5, 4.5
local IDLE_VOCAL_CHANCE = 0.35

-- ── Room ────────────────────────────────────────────────────────────────────
-- Commons pass through each other, so that a horde never wedges in a doorway, and each
-- used to walk to the very point its victim stands on: a dozen that had arrived stood
-- in one spot and looked like one. So each keeps clear of the others as it runs in,
-- stops at arm's length, and waits behind whoever got there first.

-- Nearer than this two bodies push each other away. A body is 2 studs wide and 4 with
-- its arms, so a crowd still stands elbow to elbow.
local ROOM = 2.8
local ROOM_HEIGHT = 5 -- one on the floor above is not in the way
local ROOM_INTERVAL = 0.12 -- how often a body looks round; between looks it remembers
-- Running in, a full push moves its aim this many studs aside, but never by more than
-- this share of the way to go: past 31 degrees it would run round its victim.
local ASIDE = 9
local ASIDE_SHARE = 0.6
-- It aims this far past its victim. Aimed at them, it arrives, stops dead, and starts
-- again at every step they take. Not past one on another level: that way is a drop.
local AIM_PAST = 4
local AIM_PAST_HEIGHT = 3
-- Getting nowhere for this long, it goes straight for a while, room or no room: pushed
-- aside, a crowd would press itself against the wall beside a door.
local PRESSED_TIME = 0.2
local STRAIGHT_FOR = 1.5

-- Where it stops: arm's length, well inside the claw's reach. Once there it stays until
-- its victim is further off, or one who shifts their feet would set the ring walking.
local STAND_DISTANCE = 3.2
local STAND_UNTIL = 4.4
-- One as big as a Tank has a distance of its own (InfectedConfig's standDistance), where its
-- hands come down, and comes on again when its victim is this much further off than that.
local STAND_SLACK = 1.2
-- Never under somebody on a roof, nor over somebody on a ledge: those it has to go on
-- trying to reach. A survivor who only jumps is back down within this many seconds, and
-- that is no reason to break the ring.
local STAND_HEIGHT = 4
local JUMP_OVER = 0.6
-- This near its victim a body waits behind one that has its place and stands in the way:
-- 0.3 of a push from ahead is somebody 2 studs in front.
local QUEUE_DISTANCE = 10
local QUEUE_JOIN = 0.3
local QUEUE_LEAVE = 0.15
-- Pushed harder than this it stands in somebody else's place, and steps out of it at a
-- walk, this far at a time.
local CROWDED = 0.35
local STEP_ASIDE = 2.5
-- Everybody within reach of a survivor keeps this far off their way out (InfectedService,
-- "The way out"): at arm's length that leaves 3 studs between two bodies, and a survivor
-- is 2 wide. One that stands nearer to it than the second goes round until it is clear.
local WAY_OUT_COS = math.cos(math.rad(55))
local IN_THE_WAY_COS = math.cos(math.rad(45))
-- Nor does one go where the floor drops by more than the step is long: a stair is fine,
-- the edge of a roof is not. A runner is not sent aside without a look this far ahead.
local FLOOR_AHEAD = 4
local FLOOR_FROM = Vector3.new(0, 2, 0) -- over the root
local ROOT_HEIGHT = 3 -- the root over the floor, on R6 and R15 alike at a Common's size

-- No two Commons run at quite the same pace, so a crowd strings out. As many are faster
-- than InfectedConfig says as are slower, and the slowest still outpaces a walk.
local PACE_SPREAD = 0.03

-- ── Attacking ───────────────────────────────────────────────────────────────
-- The windup is a telegraph, so the body must visibly commit to it: it slows
-- almost to a stop and throws its arms up for `definition.attack.windup`.
local ATTACK_WINDUP_SPEED = 0.25
-- A little grace on the range check when the swing lands. Zero grace means a
-- single back-step always beats a swing that had already committed; too much
-- means the telegraph is a lie. This makes dodging a timing read, not a race.
local ATTACK_WHIFF_TOLERANCE = 1.15
-- A Common still on its way in claws as it walks, at this share of its speed, instead of
-- stopping dead at every claw. It has come a stud and a half nearer by the time it lands,
-- so it gets no grace: walking on still beats it. Nearer than this it stops to claw.
local WALKING_SWING_SPEED = 0.35
local WALKING_SWING_REACH = 1
local WALKING_SWING_FROM = 3.5
-- And it rests this much longer between two claws at a survivor: one that stands in its
-- place loses none of them to a hop or a turn, and the horde is to hit no harder for it.
local CLAW_REST = 0.1

-- Off the ground, a bullet slows nobody. See flinch.
local AIRBORNE = table.freeze({
	[Enum.HumanoidStateType.Climbing] = true,
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
})
-- A Common this near to facing its victim is left as it is: every turn is a CFrame sent
-- to every client, and nobody sees 8 degrees.
local FACING_ENOUGH = math.rad(8)

-- How long one ride() lasts. A special calls it every frame, so this only has to outlive
-- the gap between two, and one that stops calling it has its legs back by itself.
local RIDE_LASTS = 0.25

--[[ Where the raised arms point, counted from hanging straight down and going up
     in front: 90 is straight ahead, and past it the hands climb to the height of
     the head, which is what a player the body is facing can see. ]]
local SWING_POSE_ANGLE = math.rad(130)
local SWING_POSE_PARTS = { "RightUpperArm", "LeftUpperArm", "Right Arm", "Left Arm" }

--[[ A sleeper's slump: head on its chest, shoulders rolled forward. Negative
     is forward, about the parent part's lateral axis (see _setSleepPose).
     R15 names first; "Head" covers R6 too, whose torso has no waist joint. ]]
local SLEEP_POSE = {
	{ part = "Head", angle = math.rad(-34) },
	{ part = "UpperTorso", angle = math.rad(-12) },
}

local EPSILON = 1e-4

--[[ What would hold a Common up: asked as its own collision group, so bodies, corpses and
     gibs are not a floor. One params for every brain; nothing yields between using it. ]]
local floorParams = RaycastParams.new()
floorParams.CollisionGroup = "Infected"
floorParams.RespectCanCollide = true
floorParams.IgnoreWater = true

-- One shared Random for every brain in the game: 46 Random objects to jitter a
-- timer is 46 objects too many, and nothing here needs an independent stream.
local random = Random.new()

-- The horde cries out at most once in CRY_APART seconds within CRY_NEAR studs. See _alert.
local CRY_APART = 4
local CRY_NEAR = 60

-- The game is holding its breath (Attributes.Game.HushUntil): the horde does too.
local function isHushed(): boolean
	return Workspace:GetServerTimeNow() < (Attributes.get(Workspace, Attributes.Game.HushUntil, 0) or 0)
end

local function horizontalDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

--[[
	Constructs a brain for an already-built, already-parented rig.

	The caller (InfectedService) owns the update tick. Nothing in here connects
	to RunService, on purpose and permanently.
]]
function InfectedBrain.new(model: Model, definition: any)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = RigUtil.getRoot(model)
	assert(humanoid, "InfectedBrain.new: model has no Humanoid")
	assert(root, "InfectedBrain.new: model has no root part")

	local trove = Trove.new()
	local now = os.clock()

	local self = setmetatable({
		model = model,
		definition = definition,
		--[[ Per BODY, not per archetype. A Common's claw is scaled by the tier of
		     the model it happens to be wearing — see InfectedConfig.CommonTiers —
		     so a riot body hits harder than the shambler beside it despite the
		     two sharing every other number. InfectedService writes it after
		     construction; this is the archetype's value until it does. ]]
		attackDamage = definition.attack.damage,
		humanoid = humanoid,
		root = root,
		trove = trove,

		state = State.Idle,
		-- Scratch space owned entirely by this kind's special module.
		data = {},

		destroyed = false,
		paused = false,

		--[[ What it is doing, as the screens are told (see act), and whether the body is
		     posed from that (InfectedPoser): then nothing raises its arms by hand. ]]
		acting = nil :: string?,
		actText = "",
		drawn = false,
		shoveWay = 0,

		target = nil :: Model?,
		targetPlayer = nil :: Player?,
		-- Last moment the target was genuinely perceived. loseInterestTime is
		-- measured from here, so a survivor who breaks line of sight is chased
		-- for a while rather than instantly forgotten.
		lastAwareAt = 0,
		-- Until when a target a special FORCED outranks the brain's own pick.
		-- See setTarget; zero means nothing is forced.
		forcedUntil = 0,
		-- Whether the common claw may swing at a SURVIVOR. See setClawsSurvivors.
		clawsSurvivors = true,

		--[[ sprintChance is rolled ONCE, here. The mix of shamblers and sprinters
		     inside one crowd is what makes a horde read as a crowd rather than a
		     formation, and a zombie that changes its mind mid-street breaks it.

		     FAST ZOMBIES replaces the odds rather than nudging them: at 1.0 there
		     is no mix left, which is the modifier saying so out loud. ]]
		sprints = random:NextNumber() < ModifierConfig.sprintChance(Workspace, definition.sprintChance or 0),

		-- Timers, all jittered so a batch of zombies spawned on one frame never
		-- does the same expensive thing on the same later frame.
		retargetAt = now + random:NextNumber(0, RETARGET_MAX),
		repathAt = now + random:NextNumber(0, REPATH_MAX),
		wanderUntil = now + random:NextNumber(IDLE_MIN, IDLE_MAX),

		--[[ Built lazily below. nil means this rig shipped no usable animation
		     ids, which is survivable — it just slides instead of walking. ]]
		animator = nil,

		path = nil,
		waypoints = nil :: { PathWaypoint }?,
		waypointIndex = 1,
		pathPending = false,
		pathFailures = 0,
		pathBlockedUntil = 0,

		moveIssued = nil :: Vector3?,
		moveIssuedAt = 0,

		interval = 0, -- seconds since the tick before, and about as many to the next
		lastPosition = root.Position,
		stuckFor = 0,
		forcePathUntil = 0,

		--[[ Its place in the crowd. `view` is the snapshot update() was handed, `push`
		     what the bodies beside it add up to and `queue` those of them it waits for.
		     See _lookRound and _takePlace. ]]
		view = nil :: any,
		push = Vector3.zero,
		queue = Vector3.zero,
		step = nil :: Vector3?,
		makesWay = false,
		lookAt = 0,
		aside = Vector3.zero,
		asideAt = 0,
		standing = false,
		levelAt = 0, -- when its victim was last on its own level
		clear = false,
		clearAt = 0,
		pressedFor = 0,
		straightUntil = 0,

		attackReadyAt = now,
		swinging = false,
		walkingSwing = false, -- this one goes on walking. See _beginSwing
		windupEnds = 0,
		-- Whether the arms are up, and how much longer they may stay there. See
		-- _poseArms.
		posed = false,
		armsUpFor = 0,
		armMotors = nil,
		claws = 0, -- thrown so far. See _poseArms
		--[[ The wood this body is currently swinging at, if the thing in its way
		     is wood rather than a person. Set for exactly the length of one
		     windup: it is what tells the landing which of the two swings this
		     was, and _cancelSwing drops it along with everything else. ]]
		barricade = nil :: BasePart?,
		--[[ And WHERE it was aiming when it committed — the survivor's position at
		     the moment the probe found the wood.

		     Kept because the landing re-probes, and a re-probe down a different
		     line than the one that chose the target is a swing that can miss what
		     it is standing against. Facing the part's own Position instead looks
		     obvious and is wrong for a big one: the centre of a thirty-stud wall
		     is off to the side, a body turning to face it aims along a diagonal,
		     and the wall's surface down that diagonal can be further away than its
		     reach. The probe then finds nothing, no damage is paid, and the next
		     tick starts the identical swing — a body beating on a wall forever
		     without ever marking it. ]]
		barricadeAim = nil :: Vector3?,
		--[[ Wood on its way, and the place it has at some (Infected/Tearing, which is the only one
		     to read these): when it looks next and whether there was any, when it asks next, until
		     when it leaves it alone, the place, and what it waits behind. ]]
		woodAt = now + random:NextNumber(0, 0.2),
		woodNear = false,
		woodProbeAt = 0,
		woodGivenUp = 0,
		tearing = nil :: any,
		waitsAt = nil :: BasePart?,
		--[[ The turret this body has broken off to attack, if any. Held ACROSS
		     ticks rather than for one windup like `barricade`, because attacking
		     an emplacement is a whole errand — walk to it, then swing at it —
		     rather than something that happens to be in the way of the errand it
		     was already on. See _stepEmplacement. ]]
		emplacement = nil :: Model?,
		emplacementRoot = nil :: BasePart?,
		-- "Turret" or "Wally": whose damage call a landed swing makes.
		emplacementOwner = nil :: string?,
		emplacementLookAt = 0,
		-- On this walk to Wally: the last look, how near it has come, when it last came
		-- nearer; and until when it has given him up. See WALLY_PATIENCE.
		wallyWalkedAt = 0,
		wallyNearest = math.huge,
		wallyNearedAt = 0,
		wallyGivenUpUntil = 0,

		staggerUntil = 0,
		speedAfter = nil :: number?, -- what it goes on at after a stumble. See stumble.
		rideUntil = 0,
		lurePosition = nil :: Vector3?,
		lureUntil = 0,

		speed = -1,
		autoRotate = true,
	}, InfectedBrain)

	--[[
		FAST ZOMBIES, applied at the ONE place every speed this brain sets passes
		through — see _setSpeed.

		InfectedService scales the Humanoid's WalkSpeed at spawn, and that write
		would be gone within a frame: the brain re-asserts a speed off the
		definition every time it changes state, so a modifier applied only at
		spawn is a modifier that lasts until the body first sees somebody. It has
		to live on the brain because the brain is what keeps writing.

		Commons only. The specials drive their own bodies through their own
		modules and a Charger at 53 studs a second is not a horde modifier.
	]]
	self.speedScale = if definition.id == Enums.Infected.Common
		then ModifierConfig.commonSpeedScale(Workspace)
		else 1

	--[[ CRYO BLAST's hold on this body: a multiplier and the clock it expires on.
	     Separate from speedScale rather than folded into it, because they are
	     different lifetimes — the modifier's scale is fixed for the whole round
	     and this one is a few seconds — and multiplying them keeps a chilled
	     Common under FAST ZOMBIES correctly both. ]]
	self.chillScale = 1
	self.chillUntil = 0

	--[[ A bullet's hold, the same way: the share of its speed this body keeps, since when and
	     until when, and until when it is left alone after it. `hitSpeed` is what was written for
	     it. See flinch. ]]
	self.hitScale = 1
	self.hitFrom = 0
	self.hitUntil = 0
	self.hitRest = 0
	self.hitSpeed = 0

	self.chaseSpeed = if self.sprints then definition.runSpeed else definition.walkSpeed
	--[[ A special has business of its own with the ground round a survivor, and there are
	     never enough of them to pile up. ]]
	self.keepsRoom = not definition.isSpecial
	if self.keepsRoom then
		self.chaseSpeed *= random:NextNumber(1 - PACE_SPREAD, 1 + PACE_SPREAD)
	end
	-- Which way this one goes when it stands in exactly the same spot as another.
	local side = random:NextNumber(0, math.pi * 2)
	self.side = Vector3.new(math.cos(side), 0, math.sin(side))

	-- One Path instance per brain, reused for every ComputeAsync. Creating one
	-- per re-path would allocate an Instance a second per zombie.
	--[[
		The agent, sized from the body that will actually stand in it.

		Both numbers used to be a constant times `definition.scale`, and that is
		wrong in two ways at once. `scale` is a multiplier on the GREY-BOX rig,
		so for a supplied Tank it described a body a stud shorter than the one
		that spawns; and for a kind sized by `targetHeight` — the Metallic —
		`scale` only ever builds the fallback, so the agent was sized from a
		body the game never uses.

		SpawnVolume answers the same question for the same body, and the two
		disagreeing is worse than either being wrong: the placer clears a gap and
		the pathfinder then refuses to route through it, so the Director puts
		bodies where they cannot walk out of. They read one measurement now.

		The RADIUS still comes from proportions rather than from the measurement,
		for the reason SpawnVolume gives at length: a T-posed rig measures arm
		span, and planning a path around a zombie's fingertips rejects most
		doorways in the game. It is half the spawn box's width, so a body is
		routed through exactly the gaps it is allowed to stand in.
	]]
	local bodySize = SpawnVolume.sizeFor(definition.id)
	local path = PathfindingService:CreatePath({
		AgentRadius = bodySize.X * 0.5,
		AgentHeight = bodySize.Y,
		AgentCanJump = true,
		-- Boards across a door are a way, and a long one: a door that is open is taken first.
		Costs = if ClassicConfig.isOn("Boards")
			then { [Attributes.BoardsTag] = ClassicConfig.Boards.Cost }
			else nil,
	})
	self.path = trove:add(path)

	humanoid.AutoRotate = true
	self:_setSpeed(definition.walkSpeed)

	--[[ Loaded once, here, rather than the first time the body moves.
	     Animator:LoadAnimation yields on an id the server has not seen before,
	     and paying that cost lazily means a frame spike per new zombie during
	     exactly the moment a horde is arriving. ]]
	self.animator = InfectedAnimator.new(model, definition.id)

	return self
end

-- ════════════════════════════════════════════════════════════════════════════
--  Public surface
-- ════════════════════════════════════════════════════════════════════════════

function InfectedBrain:getTarget(): Model?
	return self.target
end

--[[
	Hands this body's attack ON SURVIVORS to its special, and keeps the rest.

	For a special that implements its own swing. The Tank does: an arc it has to
	land inside, a cadence of its own, and an Exposed window when the swing hits
	nobody. It pauses the brain while it swings — and then resumes it, and the
	brain's own claw runs on a cooldown the Tank's swing never touches. The brain
	updates FIRST each tick, so the moment it was resumed it landed its own
	24-damage claw with no arc and no window, and the Tank hit twice per cycle:
	about double the damage it was tuned for.

	Barricades are untouched. The common claw is also how a body smashes the
	boards between it and a survivor, and a Tank that could not do that would be
	stopped by one plank.
]]
function InfectedBrain:setClawsSurvivors(enabled: boolean)
	self.clawsSurvivors = enabled ~= false
end

--[[
	Forces a victim. Passing nil clears it and drops the brain back to idle.

	A forced target survives at least `definition.loseInterestTime`, even one the
	brain cannot see or hear — after that the brain re-decides for itself. A
	special that needs a victim held indefinitely should pause() and drive.
]]
function InfectedBrain:setTarget(target: Model?)
	--[[
		The hold this docstring has always promised, and nothing implemented.

		Every special that drives a chase — Hunter, Jockey, Charger, Tank,
		Metallic, Witch, Boomer — re-forces its own pick on a 0.25-0.5 second
		scan, while _selectTarget re-decides on its own 0.45-0.85 second clock by
		score alone. Whenever the two disagreed the target flipped and flipped
		back, and every flip ran _cancelSwing: a committed claw windup thrown away
		with no damage, waypoints dropped, a forced re-path, and the replicated
		target attribute rewritten. A Witch hunting the person who woke her would
		turn to whoever was shooting her and back, cancelling her own lunges.

		So forcing is recorded, and _selectTarget leaves a forced target alone
		until the hold runs out. Re-forcing refreshes it, which is what each
		special's scan already does — the special stays the one deciding for as
		long as it keeps deciding. Clearing (nil) ends it at once, and a forced
		target that dies is still dropped by the validity check every tick runs.
	]]
	self.forcedUntil = if target then os.clock() + self.definition.loseInterestTime else 0
	self:_assignTarget(target)
end

--[[ The assignment itself, without forcing anything. What the brain's own
     target selection uses, so its picks never lock themselves in. ]]
function InfectedBrain:_assignTarget(target: Model?)
	if self.target == target then
		return
	end

	self:_cancelSwing()
	self:_leavePlace()
	self.clearAt = 0
	self.target = target
	self.targetPlayer = if target then Players:GetPlayerFromCharacter(target) else nil
	self.waypoints = nil
	self.moveIssued = nil
	-- Give the new victim a fair chance to be pathed to right away rather than
	-- waiting out a re-path window that belonged to the previous one.
	self.repathAt = 0
	self.pathFailures = 0

	if target then
		self.lastAwareAt = os.clock()
		self:_setState(State.Chase)
		self:_setSpeed(self.chaseSpeed)
	else
		self:_setState(State.Idle)
		self:_setSpeed(self.definition.walkSpeed)
	end

	-- Written on change only. This attribute replicates to every client, so
	-- writing it per frame during a horde would be a genuine bandwidth cost.
	local model = self.model
	if model.Parent then
		model:SetAttribute(
			Attributes.Infected.Target,
			if self.targetPlayer then tostring(self.targetPlayer.UserId) else ""
		)
	end
end

--[[
	Asleep where it stands: a Sleepers nest. SleeperService decides when.

	A pause, with nothing driving the body. That is safe for a Common for the
	same reason it is safe for a special mid-pounce: the brain stops deciding,
	the animator keeps ticking above the pause guard, and damage, fire and
	death all work on a paused body exactly as on a moving one. stop() halts
	whatever walk was in flight, and the slump is a C0 write, which replicates
	and composes with the client's idle Transform the way the swing pose does.

	Waking resumes the brain with no target. The caller picks one, which is
	what makes a woken nest hunt the team rather than stand up and look around.
]]
function InfectedBrain:setDormant(on: boolean)
	local wanted = on == true
	if (self.dormant == true) == wanted then
		return
	end
	self.dormant = wanted
	if wanted then
		self:pause()
		self:stop()
	else
		self:resume()
	end
	self:_setSleepPose(wanted)
end

function InfectedBrain:isDormant(): boolean
	return self.dormant == true
end

--[[ The slump, as a rotation about the PARENT part's lateral axis rather than
     C0's own X axis: some rigs (R6's neck, most of all) carry a rotation in
     C0, and the same angle about C0's X would be a twist or a sideways tilt
     on those. Expressed in C0's frame, the way InfectedPoseController derives
     its hinge axes. ]]
function InfectedBrain:_setSleepPose(on: boolean)
	local poses = self.sleepMotors
	if poses == nil then
		poses = {}
		for _, entry in SLEEP_POSE do
			local motor = RigUtil.findMotorForPart(self.model, entry.part)
			if motor then
				table.insert(poses, { motor = motor, c0 = motor.C0, angle = entry.angle })
			end
		end
		self.sleepMotors = poses
	end

	for _, pose in poses do
		local motor = pose.motor
		if motor.Parent then
			if on then
				local axis = pose.c0.Rotation:Inverse() * Vector3.xAxis
				motor.C0 = pose.c0 * CFrame.fromAxisAngle(axis, pose.angle)
			else
				motor.C0 = pose.c0
			end
		end
	end
end

--[[ Stands the common AI down so a special module can drive the body. ]]
function InfectedBrain:pause()
	if self.paused then
		return
	end
	self.paused = true
	-- Whatever drives it from here on sets its own speed.
	self:_letGo()
	self:_cancelSwing()
	self:_leavePlace()
	self.waypoints = nil
	self.moveIssued = nil
	self:_setState(State.Controlled)
end

function InfectedBrain:resume()
	if not self.paused then
		return
	end
	self.paused = false
	-- Whatever a special was threatening with, it is over. See telegraph and act. A shove that
	-- ended it is not: that is what the body is in right now.
	self:_setSwingPose(false)
	if self.acting ~= "shove" then
		self:act(nil)
	end
	self.stuckFor = 0
	self.forcePathUntil = 0
	self.repathAt = 0
	self.retargetAt = 0
	self:_setAutoRotate(true)
	self:_setState(if self.target then State.Chase else State.Idle)
end

function InfectedBrain:isPaused(): boolean
	return self.paused
end

--[[ The round stood still for so many seconds (InfectedService:setPaused): cold, thrown back or on its way to a bomb it
     is as long as it would have been, and the claws that were not ready are not all ready in one moment. ]]
function InfectedBrain:waited(seconds: number)
	self.chillUntil += seconds
	self.staggerUntil += seconds
	self.lureUntil += seconds
	self.attackReadyAt += seconds
end

--[[ Direct movement for a special module. Clears the cached path so the common
     AI does not fight it on the next tick, and is safe to call every frame. ]]
function InfectedBrain:moveTo(position: Vector3)
	self.waypoints = nil
	self:_moveTo(position, os.clock())
end

function InfectedBrain:stop()
	self.waypoints = nil
	self.moveIssued = nil
	if self.root then
		self.humanoid:MoveTo(self.root.Position)
	end
end

--[[
	Yaws toward a point at the definition's turnSpeed. This is the field that
	makes a Charger dodgeable (90 deg/s) and a Common not (540 deg/s), so it is
	applied honestly rather than snapping.
]]
function InfectedBrain:faceTowards(position: Vector3, dt: number)
	local root = self.root
	if not root or not root.Parent then
		return
	end

	local delta = position - root.Position
	local flat = Vector3.new(delta.X, 0, delta.Z)
	if flat.Magnitude < EPSILON then
		return
	end

	-- The Humanoid would fight a manual rotation, so manual facing owns it while
	-- it lasts. resume() and the end of a swing hand it back.
	self:_setAutoRotate(false)

	local current = root.CFrame
	local desired = CFrame.lookAt(current.Position, current.Position + flat.Unit)
	local maxStep = math.rad(self.definition.turnSpeed or 360) * math.max(dt, 0)
	if maxStep <= 0 then
		return
	end

	local angle = select(2, (current:ToObjectSpace(desired)):ToAxisAngle())
	if self.keepsRoom and angle < FACING_ENOUGH then
		return
	end
	if angle <= maxStep then
		root.CFrame = desired
	else
		root.CFrame = current:Lerp(desired, maxStep / angle)
	end
end

--[[
	Slows this body for a while. `scale` is a multiplier on every speed it sets,
	`duration` is how long in seconds.

	Deliberately not a stagger. A stagger interrupts what the body is DOING —
	it is the answer to a shove and it stops an attack mid-swing — and a chilled
	infected is still coming, still swinging, just slowly. That difference is the
	whole of CRYO BLAST: an enemy frozen solid stops being frightening and starts
	being scenery.

	The strongest chill wins rather than the newest, so a second blast landing on
	a body already deep in the first cannot thaw it. The clock, though, always
	extends: standing in two overlapping fields should last longer than one.
]]
function InfectedBrain:chill(scale: number, duration: number)
	if typeof(scale) ~= "number" or scale ~= scale or typeof(duration) ~= "number" then
		return
	end
	local now = os.clock()
	local clamped = math.clamp(scale, 0.05, 1)
	if now >= self.chillUntil or clamped < self.chillScale then
		self.chillScale = clamped
	end
	self.chillUntil = math.max(self.chillUntil, now + math.max(duration, 0))
	--[[ Re-asserted now rather than on the next state change. A body already
	     walking would otherwise keep its old speed until it happened to want a
	     new one, which for a Common chasing somebody can be several seconds.

	     Stated as the speed the body WANTS, not recovered from the speed it has.
	     _setSpeed takes an unscaled intent and multiplies both scales into it,
	     while self.speed is the SCALED result it last wrote — so this used to
	     divide by the scales to work backwards, and used the NEW chill in a
	     divisor for a value scaled with the OLD one. Every chill after the first
	     landed on a speed off by the ratio between them. The two other callers
	     have always passed the intent; now all three do. ]]
	self:_setSpeed(if self.target then self.chaseSpeed else self.definition.walkSpeed)
end

--[[
	A bullet has met this body: it keeps `keep` of its speed for `seconds`. Says whether it took.

	Beside the chill and not through it: a chill's clock only ever gets longer, so every bullet
	would have made CRYO BLAST last. The two are multiplied like the rest, in _setSpeed.

	── NOTHING IS PINNED ───────────────────────────────────────────────────────
	After a hold the body is left alone for as long as it was held (HitFeelConfig.Stride.Rest).
	Within one a worse hit still counts, a leg after an arm, and a lesser one does not, so a
	hold cannot be kept up by feeding it.

	── WHO IT IS NOT FOR ───────────────────────────────────────────────────────
	A paused body: a special in the middle of a leap, a charge or a ride drives itself, and so
	does a player in Versus. One that is climbing or in the air: slower on a wall is higher up
	for longer, which nobody shot it for. One that a shove already has.

	It works on the speed the body has and not on what the brain last asked for, because the
	specials set their own past the brain. Whatever is set while it lasts is left standing.
]]
function InfectedBrain:flinch(keep: number, seconds: number): boolean
	local now = os.clock()
	if self.paused or now < self.staggerUntil then
		return false
	end
	if self.hitScale < 1 then
		if keep >= self.hitScale then
			return false
		end
	elseif now < self.hitRest or AIRBORNE[self.humanoid:GetState()] then
		return false
	else
		self.hitFrom = now
	end
	self:_holdBack(keep)
	self.hitUntil = math.max(self.hitUntil, now + seconds)
	return true
end

--[[ Whether a blast may throw this body right now, and if so, that it has: from here on it is
     left alone for as long as the stagger lasts, as after any other hold. ]]
function InfectedBrain:takesBlast(seconds: number): boolean
	local now = os.clock()
	if
		self.paused
		or now < self.staggerUntil
		or (self.hitScale == 1 and now < self.hitRest)
		or AIRBORNE[self.humanoid:GetState()]
	then
		return false
	end
	-- What the first pellet already held it for is part of it.
	local from = if self.hitScale < 1 then self.hitFrom else now
	self:_letGo()
	self.hitRest = now + seconds + (now + seconds - from) * HitFeelConfig.Stride.Rest
	return true
end

--[[ Ends a bullet's hold now. ]]
function InfectedBrain:_letGo()
	if self.hitScale < 1 then
		local now = os.clock()
		self:_holdBack(1)
		self.hitUntil = 0
		self.hitRest = now + (now - self.hitFrom) * HitFeelConfig.Stride.Rest
	end
end

--[[ Puts the body at `scale` of the speed it would have unheld. A speed that is not the one
     written here was set by somebody else since, and that one stands. ]]
function InfectedBrain:_holdBack(scale: number)
	local humanoid = self.humanoid
	local speed = humanoid.WalkSpeed
	local ours = self.hitScale < 1 and math.abs(speed - self.hitSpeed) < 0.01
	if self.hitScale == 1 or ours then
		local held = speed / self.hitScale * scale
		if math.abs(self.speed - speed) < 0.01 then
			self.speed = held
		end
		self.hitSpeed = held
		humanoid.WalkSpeed = held
	end
	self.hitScale = scale
end

--[[
	Interrupts everything for `duration`. Called by InfectedService:stagger,
	which the shove path and the specials both go through; the caller has
	already scaled the duration by stumbleResistance.
]]
function InfectedBrain:stagger(duration: number, direction: Vector3?)
	if duration <= 0 then
		return
	end
	local now = os.clock()
	self:_letGo()
	self.staggerUntil = math.max(self.staggerUntil, now + duration)
	self:_cancelSwing()
	-- Which way it is thrown: degrees round from straight back, for the pose.
	local push = if direction and self.root then self.root.CFrame:VectorToObjectSpace(direction) else nil
	self.shoveWay = if push and math.abs(push.X) + math.abs(push.Z) > 0.05
		then math.round(math.deg(math.atan2(push.X, push.Z)))
		else 0
	if self.acting ~= "topple" then
		self:act("shove", string.format("%.2f,%d", duration, self.shoveWay))
	end
	self:_leavePlace()
	-- A shove invalidates the path: the body is somewhere else now.
	self.waypoints = nil
	self.moveIssued = nil
	self:_setState(State.Stagger)
	self:_setSpeed(0)
	self:_setAutoRotate(true)
	if self.root then
		self.humanoid:MoveTo(self.root.Position)
	end
	-- No free swing on the frame the stumble ends. Recovering from a shove and
	-- immediately connecting is the thing that makes shove feel like it did not
	-- work, which would break the game's only panic button.
	self.attackReadyAt = math.max(self.attackReadyAt, self.staggerUntil)
end

function InfectedBrain:isStaggered(): boolean
	return os.clock() < self.staggerUntil
end

--[[ Whether the body is doing nothing but walk or stand: no claw, no move of its own kind, on
     the ground and on its feet. ]]
function InfectedBrain:isFree(): boolean
	return not self.paused
		and not self.swinging
		and self.acting == nil
		and os.clock() >= self.staggerUntil
		and not AIRBORNE[self.humanoid:GetState()]
end

--[[ A boss staggers from what it has taken (HitFeelConfig.Stumble). A stagger, but that it goes
     on after it at the speed it had: a boss sets that itself, past the brain, by its temper.
     A speed that is the brain's own is not kept. The brain finds that again by itself, and kept
     from a boss that CRYO BLAST had at that moment it was half its speed for the rest of its life. ]]
function InfectedBrain:stumble(seconds: number, direction: Vector3?)
	local speed = self.humanoid.WalkSpeed
	local ours = math.abs(speed - self.speed) < 0.01
	self:stagger(seconds, direction)
	self.speedAfter = if speed > 0 and not ours then speed else nil
end

--[[
	Sends this one to a point and makes it ignore survivors until it arrives or
	the timer runs out. A pipe bomb and a bile splash on geometry are both this.
]]
function InfectedBrain:lureTo(position: Vector3, duration: number)
	self.lurePosition = position
	self.lureUntil = os.clock() + math.max(duration, 0)
	self:setTarget(nil)
	self.waypoints = nil
	self.repathAt = 0
	self:_setState(State.Wander)
	self:_setSpeed(self.chaseSpeed)
end

--[[
	Arms up for `seconds`: a special is winding up the attack it is feared for.

	The same sign a Common gives before it claws, so a player learns it once for
	the whole horde: arms up, something is coming. It says nothing about when or
	how hard, which stays the special's own business. Call it AFTER pause(), with
	the length of the wind-up; the arms come down by themselves when that is over,
	or at once on 0, and resume(), a claw cut short and death all lower them too.

	The held pose on every rig, including one with an attack clip. That clip is a
	claw of its own length, and a wind-up lasts up to a second: played here it
	would swipe at the air and then stand with its arms down for the half that
	matters. One still finishing its last claw is stopped, so the two never turn
	the same shoulders at once.
]]
function InfectedBrain:telegraph(seconds: number)
	if seconds > 0 and self.animator then
		self.animator:stopOnce("attack")
	end
	-- A body with poses of its own says it with those. See act.
	if seconds > 0 and self.drawn then
		return
	end
	self:_poseArms(seconds)
end

--[[
	What a special is doing from this moment on, for whoever draws it: the server's own copy
	(InfectedPoser) and every screen pose the body from this one word and its time. `name` is
	an act of Config/InfectedPoses, or nil when it does nothing in particular any more; `arg`
	what that act takes, the seconds it has for most.

	Say it at every change of phase, and again at every beat of one that repeats: a blow of the
	pummel starts the arms on their next way up. A word that no file knows changes nothing, so
	it can be said for a kind that has none. resume(), stagger() and death clear it.
]]
function InfectedBrain:act(name: string?, arg: any?)
	if not self.definition.isSpecial then
		return
	end
	if not name then
		if self.acting then
			self.acting = nil
			self.actText = ""
			self.model:SetAttribute(Attributes.Infected.Act, "")
		end
		return
	end
	self.acting = name
	self.actText = InfectedPose.write(name, self:_hordeClock(), arg)
	self.model:SetAttribute(Attributes.Infected.Act, self.actText)
end

--[[ Something short on top of what it is doing, which goes on under it: a jolt of the shoulder
     in the middle of a charge. ]]
function InfectedBrain:also(name: string, arg: any?)
	if not self.definition.isSpecial then
		return
	end
	local under = if self.acting then self.actText else "||"
	self.model:SetAttribute(
		Attributes.Infected.Act,
		under .. "|" .. InfectedPose.write(name, self:_hordeClock(), arg)
	)
end

function InfectedBrain:_hordeClock(): number
	return InfectedPose.clock(self.model.Parent, Workspace:GetServerTimeNow())
end

--[[ Something else is carrying this body: a Jockey is on somebody's back, a Hunter on
     their chest. It goes over the ground at their pace, and without this its legs would
     run in the air for it. See InfectedAnimator.update. ]]
function InfectedBrain:ride()
	self.rideUntil = os.clock() + RIDE_LASTS
end

--[[ Distance with height penalised the same way target selection penalises it,
     so a special asking "how far" gets the answer the brain is acting on. ]]
function InfectedBrain:distanceTo(model: Model): number
	local root = self.root
	local other = model and RigUtil.getRoot(model)
	if not root or not other then
		return math.huge
	end
	local delta = other.Position - root.Position
	return delta.Magnitude + math.abs(delta.Y) * (VERTICAL_PENALTY - 1)
end

--[[
	Plays the body's death clip and reports how long it runs, or 0 for none.

	Called from InfectedService:_retire BEFORE destroy(), which is the only
	window it fits in: the animator goes down with the brain, and death is the
	thing that takes the brain down. GoreService holds the ragdoll for the
	returned time so the collapse is animated rather than replaced.
]]
function InfectedBrain:playDeath(): number
	local animator = self.animator
	if not animator or typeof(animator.playDeath) ~= "function" then
		return 0
	end
	local ok, seconds = pcall(animator.playDeath, animator)
	return if ok and typeof(seconds) == "number" then seconds else 0
end

function InfectedBrain:destroy()
	if self.destroyed then
		return
	end
	self.destroyed = true

	if self.animator then
		self.animator:destroy()
		self.animator = nil
	end

	-- Put the arms back before anything else touches the rig: GoreService is
	-- about to swap every Motor6D for a constraint, and a corpse frozen in a
	-- windup pose ragdolls with its arms in the wrong place.
	self:_setSwingPose(false)
	self:act(nil)
	Tearing.drop(self)

	if self.humanoid and self.humanoid.Parent and self.root and self.root.Parent then
		self.humanoid:MoveTo(self.root.Position)
	end

	self.trove:destroy()
	self.target = nil
	self.targetPlayer = nil
	self.waypoints = nil
	self.armMotors = nil
	self.path = nil
end

-- ════════════════════════════════════════════════════════════════════════════
--  The tick
-- ════════════════════════════════════════════════════════════════════════════

--[[
	One brain step. `dt` is the real time since this brain last ran, which is NOT
	the frame time — InfectedService staggers common updates by distance, so dt
	can be anything from one frame to three quarters of a second.

	`snapshot` is InfectedService's shared survivor list. It is passed in rather
	than fetched so that 46 brains share one build of it per frame; the Registry
	fallback exists only for a brain being driven outside the service's loop.
]]
function InfectedBrain:update(dt: number, snapshot: any)
	if self.destroyed then
		return
	end

	local model = self.model
	if not model.Parent then
		return
	end

	local root = self.root
	if not root or not root.Parent then
		return
	end

	--[[ A chill wearing off. Here rather than on a timer of its own: this runs
	     every tick anyway, and a body that thaws needs its speed re-asserted at
	     the moment it thaws rather than whenever it next changes state. ]]
	if self.chillScale < 1 and os.clock() >= self.chillUntil then
		self.chillScale = 1
		--[[ The speed this body should be running at, which is what the stagger
		     recovery below asks for too. It used to read self.baseSpeed, a field
		     nothing in the repository has ever assigned — _setSpeed multiplies
		     its argument by two scales, so a thawing body did arithmetic on nil
		     and threw straight out of update(). Every chilled infected stopped
		     thinking the moment its chill expired. ]]
		self:_setSpeed(if self.target then self.chaseSpeed else self.definition.walkSpeed)
	end

	-- And a bullet's hold, the same way.
	if self.hitScale < 1 and os.clock() >= self.hitUntil then
		self:_letGo()
	end

	--[[
		THE ANIMATOR TICKS EVEN WHILE THE BRAIN IS PAUSED, and that ordering is the
		whole point of it sitting here rather than below the pause guard.

		A pause stands the AI down so something else can drive the body — a
		special's scripted phase, a Versus player, a support hook. The body is
		still moving; it is just not this brain deciding where. But the gait was
		chosen below the guard, so a paused body kept whatever it was last playing
		— or, if it was paused before its first tick, nothing at all, and stood in
		its rest pose while being flown around the map.

		Safe above the guard because InfectedAnimator.update reads the BODY and
		nothing else: its Humanoid, and how far its root has come since the last
		tick. It has no opinion about the AI state and never asks for one. All it is
		told is that a shove or a ride is carrying the body, because then the ground
		goes by and the feet are not what does it. It does need the guards above it,
		though — destroy() nils this field, and a body whose model or root has gone is
		not one to ask about its own speed.

		A few numbers per body per tick, on the loop that is already running.
	]]
	if self.animator then
		-- Scaled with the body, or a sprinting Common under FAST ZOMBIES skates.
		self.animator:update(
			self.definition.runSpeed * self.speedScale,
			dt,
			os.clock() < math.max(self.staggerUntil, self.rideUntil)
		)
	end

	--[[ Raised arms run out here, above the pause guard because a special's
	     wind-up happens on a paused body. This is also the net under every way
	     one can be cut short without anybody lowering them: a Versus player's
	     time runs out in the middle of it and the body stays paused, or a lure
	     pulls a body off the turret it had started to swing at. Counted in ticks
	     rather than off the clock, so a solo pause holds the pose with
	     everything else. ]]
	if self.posed then
		self.armsUpFor -= dt
		if self.armsUpFor <= 0 then
			self:_poseArms(0)
		end
	end

	if self.paused then
		return
	end

	local now = os.clock()

	-- Staggered bodies do nothing at all. That is the point of a stagger.
	if now < self.staggerUntil then
		return
	elseif self.state == State.Stagger then
		if self.acting == "shove" then
			self:act(nil)
		end
		self:_setState(if self.target then State.Chase else State.Idle)
		self:_setSpeed(if self.target then self.chaseSpeed else self.definition.walkSpeed)
		if self.speedAfter then
			-- And cold, if it was chilled while it staggered.
			self.humanoid.WalkSpeed = self.speedAfter * self.chillScale
			self.speedAfter = nil
		end
	end

	if not snapshot then
		local service = Registry.find("InfectedService")
		snapshot = service and service:getSurvivorSnapshot()
	end
	self.view = snapshot
	self.interval = dt

	self:_trackStuck(dt, now)

	-- A lure outranks survivors entirely: that is what makes a pipe bomb work.
	if self.lurePosition then
		if
			now >= self.lureUntil
			or horizontalDistance(root.Position, self.lurePosition) < WAYPOINT_RADIUS * 2
		then
			self.lurePosition = nil
			self.wanderUntil = 0
		else
			if not Tearing.step(self, self.lurePosition, now, dt, false) then
				self:_travelTo(self.lurePosition, now)
			end
			return
		end
	end

	if snapshot and now >= self.retargetAt then
		self.retargetAt = now + random:NextNumber(RETARGET_MIN, RETARGET_MAX)
		self:_selectTarget(snapshot, now)
	end

	local target = self.target
	if target then
		local targetRoot = RigUtil.getRoot(target)
		if not targetRoot or not target.Parent or not RigUtil.isAlive(target) then
			self:setTarget(nil)
		else
			--[[ A turret nearer than this survivor outranks them. Ahead of the
			     chase rather than inside it, so a body that has broken off never
			     also swings at the person it broke off from. ]]
			if self:_stepEmplacement(now, dt, (targetRoot.Position - root.Position).Magnitude) then
				return
			end
			self:_chase(target, targetRoot, now, dt)
			return
		end
	end

	--[[ And with nobody to chase, any turret in range will do — which is what
	     makes a turret left behind in an empty corridor still get taken apart. ]]
	if self:_stepEmplacement(now, dt, math.huge) then
		return
	end

	self:_wander(now)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Target selection
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Picks a victim from the shared snapshot.

	Scoring is an effective distance that every preference divides into, so the
	whole rule set reads as "this one LOOKS closer": a downed survivor looks half
	as far, a survivor who just fired looks closer still, a survivor overhead
	looks further, and the one we are already chasing gets a 28% discount that
	stops the horde oscillating between two players standing together.
]]
function InfectedBrain:_selectTarget(snapshot: any, now: number)
	-- A special's choice stands while its hold lasts. See setTarget.
	if self.target and now < self.forcedUntil then
		return
	end

	local root = self.root
	local origin = root.Position
	local definition = self.definition

	local best: Model? = nil
	local bestScore = math.huge

	for index = 1, snapshot.count do
		local entry = snapshot.entries[index]
		if not entry or not entry.character or not entry.character.Parent then
			continue
		end

		local delta = entry.position - origin
		local distance = delta.Magnitude
		local heard = entry.noiseAt > 0
			and now - entry.noiseAt <= NOISE_MEMORY
			and distance <= definition.hearingRange * entry.noiseReach

		if not self:_isAwareOf(entry, delta, distance, heard) then
			continue
		end

		local score = distance + math.abs(delta.Y) * (VERTICAL_PENALTY - 1)
		if entry.incapacitated then
			score *= INCAP_ATTRACTION
		end
		if heard then
			-- The weight is the noise's own: a gunshot pulls a little, a Boomer's
			-- bile pulls hard enough to override anything else in the room.
			score /= (1 + entry.noiseWeight)
		end
		if entry.character == self.target then
			score *= TARGET_STICKINESS
		end

		if score < bestScore then
			bestScore = score
			best = entry.character
		end
	end

	if best then
		self.lastAwareAt = now
		if best ~= self.target then
			self:_assignTarget(best)
			self:_alert()
		end
		return
	end

	-- Nothing perceivable. Keep chasing the last known victim until interest
	-- runs out, so breaking line of sight buys a few seconds and not safety.
	if self.target and now - self.lastAwareAt > definition.loseInterestTime then
		self:setTarget(nil)
	end
end

--[[ Sight (a cone plus a real line-of-sight ray), hearing (gunfire and bile),
     or simple contact range where facing stops mattering. ]]
function InfectedBrain:_isAwareOf(entry: any, delta: Vector3, distance: number, heard: boolean): boolean
	if heard or distance <= CONTACT_RADIUS then
		return true
	end
	if distance > self.definition.sightRange or distance < EPSILON then
		return false
	end

	-- Facing check before the raycast: a dot product costs nothing and rejects
	-- most of the population before anything touches the physics scene.
	local look = self.root.CFrame.LookVector
	if look:Dot(delta.Unit) < SIGHT_COS then
		return false
	end

	-- Both bodies are excluded so the ray is asking about the wall between them
	-- and not about the target's own chest.
	return RaycastUtil.hasLineOfSight(self.root.Position, entry.position, { self.model, entry.character })
end

-- Where the horde last cried out, and when, so that one cry is one crowd (CRY_APART, CRY_NEAR).
local cries: { { at: Vector3, when: number } } = {}

--[[ The crowd noise that tells the player they have been seen. Specials own
     their own vocalisations — those are the game's early-warning system and
     belong to the module that knows what the creature is doing.

     One for a crowd, and none in a silence (DirectorService:hush): played for every
     body that saw somebody it was twice a second all round, and told nobody anything. ]]
function InfectedBrain:_alert()
	if self.definition.isSpecial or isHushed() then
		return
	end
	local now, here = os.clock(), self.root.Position
	for index = #cries, 1, -1 do
		local cry = cries[index]
		if now - cry.when > CRY_APART then
			table.remove(cries, index)
		elseif (cry.at - here).Magnitude < CRY_NEAR then
			return
		end
	end
	table.insert(cries, { at = here, when = now })
	local audio = Registry.find("AudioService")
	if audio then
		audio:play("Infected", "CommonAlert", self.root)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Chasing and attacking
-- ════════════════════════════════════════════════════════════════════════════

function InfectedBrain:_chase(target: Model, targetRoot: BasePart, now: number, dt: number)
	local attack = self.definition.attack
	local distance = (targetRoot.Position - self.root.Position).Magnitude

	-- Mid-windup: hold position or walk on, keep facing, and land or whiff at its end.
	if self.swinging then
		--[[ A swing already committed to wood finishes against the wood. Falling
		     through to the survivor here would land a claw on somebody standing
		     safely behind a door this body has not got through yet. ]]
		local wood = self.barricade
		if wood then
			--[[ Along the line the probe used, not at the part's centre. See
			     barricadeAim. It is also the better-looking of the two: a body
			     swinging at what is between it and you, rather than turning to
			     address the middle of a wall. ]]
			self:faceTowards(self.barricadeAim or wood.Position, dt)
			if now >= self.windupEnds then
				self:_landBarricadeSwing(wood, now)
			end
			return
		end
		if self.walkingSwing then
			self:_travelTo(targetRoot.Position, now, true)
		else
			self:faceTowards(targetRoot.Position, dt)
		end
		if now >= self.windupEnds then
			self:_landSwing(target, targetRoot, now, distance)
		end
		return
	end

	--[[
		Wood in the way outranks the survivor behind it, and it is tested BEFORE
		the range check rather than after.

		After would mean a survivor standing on the far side of a door, within
		claw range through it, being hit through the door — which is both the
		obvious exploit and the obvious bug report. Ahead of it, the only thing
		this body can reach is the thing actually between them.

		Tearing looks along its path and not only at the survivor, and sees to a
		Common from there on: it has a place at the wood and tears at it.
	]]
	if Tearing.step(self, targetRoot.Position, now, dt, distance <= attack.range) then
		return
	end

	if
		self.clawsSurvivors
		and distance <= attack.range
		and now >= self.attackReadyAt
		and self:_canReach(targetRoot)
	then
		self:_beginSwing(targetRoot, now, dt)
		return
	end

	if self.state ~= State.Chase then
		self:_setState(State.Chase)
	end
	if self.keepsRoom and self:_takePlace(targetRoot, now, dt) then
		return
	end
	if self.definition.standDistance and self:_keepOff(targetRoot, now, dt) then
		return
	end
	self:_setSpeed(self.chaseSpeed)
	self:_travelTo(targetRoot.Position, now, true)
end

function InfectedBrain:_beginSwing(targetRoot: BasePart, now: number, dt: number)
	self.swinging = true
	self.windupEnds = now + math.max(self.definition.attack.windup, 0)
	self:_setState(State.Attack)
	--[[ At a survivor, and still on its way to them: it strides on through the claw.
	     Wood and turrets do not walk away, so those are clawed standing. ]]
	local atSurvivor = self.barricade == nil and self.emplacement == nil
	local walks = self.keepsRoom
		and atSurvivor
		and not self.standing
		and (targetRoot.Position - self.root.Position).Magnitude > WALKING_SWING_FROM
	self.walkingSwing = walks
	-- Nearly stopped, arms up. The telegraph has to be legible from across a
	-- room or the windup is just latency. One that stands in its place already has.
	if walks then
		self:_setSpeed(self.chaseSpeed * WALKING_SWING_SPEED)
	elseif not self.standing then
		self:_setSpeed(self.chaseSpeed * ATTACK_WINDUP_SPEED)
	end
	self:_setSwingPose(true)
	-- If the rig shipped an attack animation, play it over the windup so the
	-- telegraph InfectedConfig asks for is something the player can actually see
	-- rather than a body standing still for a fifth of a second.
	if self.animator then
		self.animator:playOnce("attack")
	end
	if not walks then
		self:faceTowards(targetRoot.Position, dt)
		if not self.standing or self.moveIssued then
			self:stop()
		end
	end

	if not self.definition.isSpecial then
		local audio = Registry.find("AudioService")
		if audio then
			audio:play("Infected", "CommonAttack", self.root)
		end
	end
end

function InfectedBrain:_landSwing(target: Model, targetRoot: BasePart, now: number, distance: number)
	self.swinging = false
	self.barricade = nil
	self.barricadeAim = nil
	self.emplacement = nil
	self.emplacementRoot = nil
	self.emplacementOwner = nil
	self:_setSwingPose(false)
	-- One that stands goes on facing its victim by hand. See _takePlace.
	self:_setAutoRotate(not self.standing)
	self.attackReadyAt = now + self.definition.attack.cooldown + (if self.keepsRoom then CLAW_REST else 0)
	self:_setState(State.Chase)
	self:_setSpeed(self.chaseSpeed)

	-- Re-checked at the moment of impact, not at the moment of commitment. This
	-- is what makes the windup a real telegraph: back out of the arc in time and
	-- the swing genuinely misses.
	local reach = if self.walkingSwing then WALKING_SWING_REACH else ATTACK_WHIFF_TOLERANCE
	self.walkingSwing = false
	if distance > self.definition.attack.range * reach then
		return
	end
	if not target.Parent or not RigUtil.isAlive(target) then
		return
	end

	local origin = self.root.Position
	local delta = targetRoot.Position - origin
	local direction = if delta.Magnitude > EPSILON then delta.Unit else self.root.CFrame.LookVector

	-- All damage in the game goes through the funnel, including claws. The
	-- server owns the number; nothing here pre-multiplies anything.
	Registry.get("DamageService"):applyDamage(
		target,
		self.attackDamage,
		Types.newDamageContext({
			attackerModel = self.model,
			damageType = Enums.DamageType.Special,
			region = Enums.HitRegion.Torso,
			hitPosition = targetRoot.Position,
			hitNormal = -direction,
			direction = direction,
			distance = distance,
		})
	)
end

--[[
	Breaking off to attack a turret, and everything that has to be true first.

	── WHY IT IS A DIVERSION AND NOT A TARGET ──────────────────────────────────
	A turret is not a victim. _selectTarget scores survivors, everything
	downstream of a target calls RigUtil.getRoot and RigUtil.isAlive on it, and
	the kill feed, the gore and the Director all assume the thing being chased is
	a person. Making a Model with no Humanoid into a `target` would have meant a
	guard in every one of those places.

	So it sits beside target selection instead, in exactly the seat the pipe bomb
	lure already occupies: something more interesting than the survivor, for as
	long as it is there. The lure outranks it, because a pipe bomb has to work.

	── THE THREE THINGS THAT BOUND IT ──────────────────────────────────────────
	1. RANGE. A turret has to be inside AggroRadius. Nothing walks across the map
	   for one.
	2. CLOSER THAN THE PERSON. `bar` is how far away the survivor this body is
	   already chasing is; a turret further than that is ignored. Without this a
	   body with a survivor in claw range would turn round and walk to a turret
	   twenty studs behind it, which is not a horde defending itself — it is a
	   horde that has stopped working.
	3. THE CAP. Turret.nearest refuses a turret that already has MaxAttackers
	   bodies on it — enforced there rather than here on purpose, because the cap
	   is a fact about the turret and every body would otherwise have to count its
	   neighbours for itself. See its header for why the test is proximity rather
	   than a registry of claims.

	Returns true when it has taken the frame, exactly like the lure branch: the
	caller must not then also chase.
]]
function InfectedBrain:_stepEmplacement(now: number, dt: number, bar: number): boolean
	--[[ A swing already committed to a turret finishes against the turret, for
	     the same reason one committed to a barricade does — falling through would
	     land a claw on whoever is standing behind it. ]]
	if self.swinging then
		--[[ A swing already committed to a PERSON finishes against the person.
		     Without this the look below could start a turret swing on top of one
		     already in its windup — a body that raised its arms at a survivor and then
		     turned and hit a box instead, sparing the hit the telegraph promised.
		     The whole reason the telegraph is worth having is that it is kept. ]]
		local model = self.emplacement
		if self.barricade then
			return Tearing.step(self, self.barricade.Position, now, dt, false)
		elseif not model then
			return false
		end
		local part = self.emplacementRoot
		if not part or not model.Parent then
			self:_cancelSwing()
			return false
		end
		self:faceTowards(part.Position, dt)
		if now >= self.windupEnds then
			self:_landEmplacementSwing(model, part, now)
		end
		return true
	end

	if now >= self.emplacementLookAt then
		self.emplacementLookAt = now + TURRET_LOOK_INTERVAL
		self.emplacement = nil
		self.emplacementRoot = nil
		self.emplacementOwner = nil

		--[[ Wally first, PEEKED (the cap is checked but no slot is booked), so a
		     body that then settles on a nearer turret holds none of his
		     attacker slots, and a full Wally does not shrink the turret search
		     for a body he would refuse. Asked before the turret so a body that
		     settles on Wally holds none of the turret's slots either. Commons
		     only: a special or a boss has better things to do than smash a toy. ]]
		local wally = if self.definition.isSpecial or now < self.wallyGivenUpUntil
			then nil
			else Registry.find("WallyService")
		local wallyModel: Model? = nil
		local wallyDistance = math.huge
		if wally and typeof(wally.nearest) == "function" then
			local range = if bar == math.huge then WALLY_HEAR_RADIUS else math.min(WALLY_AGGRO, bar)
			local ok, model, part, distance =
				pcall(wally.nearest, wally, self.root.Position, range, self.model, false)
			if ok and model and part and typeof(distance) == "number" and distance < bar then
				wallyModel = model
				wallyDistance = distance
			end
		end

		local service = Registry.find("AbilityService")
		if service and typeof(service.nearestTurret) == "function" then
			local ok, model, part, distance = --[[ Searched only as far as the survivor being chased. Every
				     body that LOOKED used to take one of the turret's attacker
				     slots, including the ones that then stayed on their
				     survivor, and five of those filled the cap for good. ]]
				pcall(
					service.nearestTurret,
					service,
					self.root.Position,
					math.min(TURRET_AGGRO, bar, wallyDistance),
					self.model
				)
			--[[ The compare against `bar` happens HERE rather than every frame,
			     so a body that committed on this look keeps walking for a quarter
			     of a second instead of flickering between the two the moment the
			     survivor it was chasing steps a stud closer. ]]
			if ok and model and part and distance < bar and distance < wallyDistance then
				self.emplacement = model
				self.emplacementRoot = part
				self.emplacementOwner = "Turret"
			end
		end

		-- Wally won: booked now, so his attacker cap counts this body.
		if not self.emplacement and wallyModel and wally then
			local ok, model, part =
				pcall(wally.nearest, wally, self.root.Position, wallyDistance + 0.5, self.model)
			if ok and model == wallyModel and part then
				self.emplacement = model
				self.emplacementRoot = part
				self.emplacementOwner = "Wally"
			end
		end
	end

	local model = self.emplacement
	local part = self.emplacementRoot
	if not model or not part or not model.Parent then
		self.emplacement = nil
		self.emplacementRoot = nil
		self.emplacementOwner = nil
		return false
	end

	--[[ The same reach the barricade path uses. A turret is a waist-high box and
	     claw range alone leaves a body standing just outside it, shuffling. ]]
	local reach =
		math.min(self.definition.attack.range + BarricadeConfig.ReachBonus, BarricadeConfig.ProbeRange)
	local away = (part.Position - self.root.Position).Magnitude
	if away <= reach and now >= self.attackReadyAt then
		self:_beginSwing(part, now, dt)
		return true
	end
	if self.emplacementOwner == "Wally" then
		if now - self.wallyWalkedAt > 1 then
			self.wallyNearest = math.huge
		end
		self.wallyWalkedAt = now
		if away <= reach or away < self.wallyNearest - 1 then
			self.wallyNearest = math.min(self.wallyNearest, away)
			self.wallyNearedAt = now
		elseif now - self.wallyNearedAt > WALLY_PATIENCE then
			self.wallyGivenUpUntil = now + WALLY_SULK
			self.emplacement = nil
			self.emplacementRoot = nil
			self.emplacementOwner = nil
			return false
		end
	end

	--[[ At a run, not at a stroll. _travelTo sets neither state nor speed — the
	     chase path had already set both before it got there — so a body that broke
	     off while WANDERING would amble to the turret at wander speed. A horde
	     turning on a turret has to read as a horde turning on it. ]]
	if self.state ~= State.Chase then
		self:_setState(State.Chase)
		self:_setSpeed(self.chaseSpeed)
	end
	if Tearing.step(self, part.Position, now, dt, false) then
		return true
	end
	self:_leavePlace()
	self:_travelTo(part.Position, now)
	return true
end

--[[
	A landed swing against a turret.

	Re-checked at impact rather than trusted from the windup, for the reason every
	other landing here is: the windup is a real telegraph and the world may change
	during it. Somebody else's swing can finish the turret, and paying damage into
	one that is already gone would let a crowd keep hitting a hole in the air.

	AbilityService answers rather than the ability module, so the AI never depends
	on whether Abilities/Turret.lua is installed — a build with the ability removed
	simply never finds a turret to swing at in the first place.
]]
--[[ What the direct-walk sight test looks through: this body, whoever it is
     chasing, and the emplacement it is walking to. Wally's parts are queryable
     (his pickup prompt needs that), so without him on the list a body heading
     for him saw its own destination as a wall and pathfound every repath. ]]
function InfectedBrain:_sightIgnore(): { Instance }
	local ignore: { Instance } = { self.model }
	if self.target then
		table.insert(ignore, self.target)
	end
	if self.emplacement then
		table.insert(ignore, self.emplacement)
	end
	return ignore
end

function InfectedBrain:_landEmplacementSwing(model: Model, part: BasePart, now: number)
	local owner = self.emplacementOwner
	self.swinging = false
	self.emplacement = nil
	self.emplacementRoot = nil
	self.emplacementOwner = nil
	self:_setSwingPose(false)
	self:_setAutoRotate(true)
	self.attackReadyAt = now + self.definition.attack.cooldown
	self:_setState(State.Chase)
	self:_setSpeed(self.chaseSpeed)

	if not model.Parent then
		return
	end
	local reach =
		math.min(self.definition.attack.range + BarricadeConfig.ReachBonus, BarricadeConfig.ProbeRange)
	--[[ Shoved, staggered or charged away during the windup. Barricades re-probe
	     down the committed line for this; a turret is a compact object rather than
	     a wall, so its distance is the honest test and there is no diagonal to get
	     wrong. ]]
	if (part.Position - self.root.Position).Magnitude > reach then
		return
	end

	if owner == "Wally" then
		local wally = Registry.find("WallyService")
		if wally and typeof(wally.damage) == "function" then
			pcall(wally.damage, wally, model, self.attackDamage * WALLY_DAMAGE_SCALE)
		end
		return
	end

	local service = Registry.find("AbilityService")
	if not service or typeof(service.damageTurret) ~= "function" then
		return
	end
	--[[ Scaled from what this body does to a person, so the roster's hierarchy
	     carries across without a second damage table: a Tank ends a turret and a
	     Common needs help. See AbilityConfig's AttackDamageScale for the sums. ]]
	service:damageTurret(model, self.attackDamage * TURRET_DAMAGE_SCALE)
end

--[[
	A landed swing against wood.

	Re-probed at the moment of impact rather than trusting the part chosen at the
	start of the windup, for exactly the reason the swing at a survivor re-checks
	its distance: the windup is a real telegraph and the world is allowed to
	change during it. Somebody else's swing can finish the door first, and paying
	damage into a barricade that is already down would let a horde keep eating a
	hole that is no longer there.

	Along the body's own LookVector, because it spent the whole windup turning to
	face this thing.

	One that tears has its hands on a plank, and Tearing says what comes of that.
]]
function InfectedBrain:_landBarricadeSwing(part: BasePart, now: number)
	if self.tearing then
		Tearing.land(self, now)
		return
	end
	local aim = self.barricadeAim
	self.swinging = false
	self.barricade = nil
	self.barricadeAim = nil
	self:_setSwingPose(false)
	self:_setAutoRotate(true)
	self.attackReadyAt = now + self.definition.attack.cooldown
	self:_setState(State.Chase)
	self:_setSpeed(self.chaseSpeed)

	local service = Registry.find("BarricadeService")
	if not service or not part.Parent then
		return
	end

	local origin = Tearing.eyeOf(self)
	local reach =
		math.min(self.definition.attack.range + BarricadeConfig.ReachBonus, BarricadeConfig.ProbeRange)
	--[[ Down the same line the probe used when it chose this, so a swing that was
	     legitimate when it started cannot miss on geometry alone. See
	     barricadeAim; the LookVector is only the fallback for a swing that
	     somehow arrived here without one. ]]
	local towards = aim or (origin + self.root.CFrame.LookVector * reach)
	local still = service:blocking(origin, towards, reach)
	if not still or Tearing.smashes(self, service, still) then
		return
	end

	--[[ Scaled from what this body would do to a person, so the roster's own
	     hierarchy carries over without a second damage table to keep in step.
	     Where it is standing goes along so that, if this swing is the one that
	     finishes the door, the planks fall in AWAY from it — into the room. ]]
	service:damage(still, self.attackDamage * BarricadeConfig.InfectedDamageScale, origin)
end

--[[ Aborts a windup without paying its damage — used by stagger, pause and
     death, all of which must leave the arms where they started. ]]
function InfectedBrain:_cancelSwing()
	-- Whatever takes a body off its swing takes it off the wood as well.
	Tearing.drop(self)
	if not self.swinging then
		return
	end
	self.swinging = false
	self.walkingSwing = false
	self.barricade = nil
	self.barricadeAim = nil
	self.emplacement = nil
	self.emplacementRoot = nil
	self.emplacementOwner = nil
	self:_setSwingPose(false)
	if self.acting == "claw" then
		self:act(nil)
	end
	self:_setAutoRotate(true)
end

--[[
	The claw's own telegraph: arms up for the length of its windup.

	Skipped entirely when the rig has a real attack clip. Both rotate the same
	shoulders — the clip through Transform, this through C0 — and the engine
	composes them, so doing both raises the arms twice and the swing starts from
	somewhere behind the body. The clip is the better telegraph of a claw where
	one exists; this is what stands in when none does.
]]
function InfectedBrain:_setSwingPose(on: boolean)
	if on then
		-- A special with poses of its own claws with those, and has this long until the blow.
		-- What comes after it plays out by itself.
		self:act("claw", self.definition.attack.windup)
		if self.drawn then
			return
		end
		local animator = self.animator
		if animator and typeof(animator.has) == "function" and animator:has("attack") then
			return
		end
	end
	self:_poseArms(if on then self.definition.attack.windup else 0)
end

--[[
	Raises both arms up and forward for `seconds`, or lowers them on 0.

	── A COMMON'S ARE ONLY COUNTED ─────────────────────────────────────────────
	Its claw is one more in an attribute, and every screen draws the swing for itself
	(client Effects/InfectedMotion), with the hands down as the damage lands. The arms
	of THIS copy stay where they hang, because this copy is what a shot is judged by:
	held up in front of the face they took one headshot in ten on a clawing Common.

	── A SPECIAL'S REALLY GO UP ────────────────────────────────────────────────
	It holds them there for a wind-up of up to a second, and what every screen shows
	in front of its face is then truly in front of its face. Two property writes to
	raise them and two to lower them — no per-frame animation cost, and Motor6D.C0
	replicates, so every client sees the tell. update() lowers them when the time is
	up, so no arm can stay in the air because somebody forgot it.

	Turned about the PARENT part's lateral axis, expressed in C0's frame, as
	_setSleepPose does and for its reason: an R6 shoulder carries a quarter turn
	in C0, and about C0's own X the arms flew out to the sides. Positive is up in
	front, for a limb that hangs below its joint. How far it still has to go is
	measured from where this body's own joint holds the arm, because not every
	body lets its arms hang: a stand-in's are swept back behind it, and a fixed
	turn would leave those pointing at the floor.
]]
function InfectedBrain:_poseArms(seconds: number)
	local on = seconds > 0
	self.armsUpFor = seconds
	if self.posed == on then
		return
	end

	if not self.definition.isSpecial then
		self.posed = on
		if on then
			self.claws = self.claws % 1000 + 1
			self.model:SetAttribute(Attributes.Infected.Claw, self.claws)
		end
		return
	end

	local poses = self.armMotors
	if poses == nil then
		poses = {}
		for _, partName in SWING_POSE_PARTS do
			local motor = RigUtil.findMotorForPart(self.model, partName)
			if motor then
				local down = motor.C0
				-- From the middle of the arm to the shoulder: straight up on an arm
				-- that hangs, so the angle already covered is 0.
				local rise = down.Position - (down * motor.C1:Inverse()).Position
				local axis = down.Rotation:Inverse() * Vector3.xAxis
				local up = down * CFrame.fromAxisAngle(axis, SWING_POSE_ANGLE - math.atan2(rise.Z, rise.Y))
				table.insert(poses, { motor = motor, down = down, up = up })
			end
		end
		self.armMotors = poses
	end

	for _, pose in poses do
		local motor = pose.motor
		if motor.Parent then
			motor.C0 = if on then pose.up else pose.down
		end
	end
	self.posed = on
end

-- ════════════════════════════════════════════════════════════════════════════
--  Movement
-- ════════════════════════════════════════════════════════════════════════════

--[[ Whether a body at `here` is done with this point of its path: near enough, or there
     before its next tick, `stride` studs from now, with the path going straight on. ]]
local function isReached(here: Vector3, point: PathWaypoint, after: PathWaypoint?, stride: number): boolean
	local left = horizontalDistance(here, point.Position)
	if left < WAYPOINT_RADIUS then
		return true
	end
	local jump = Enum.PathWaypointAction.Jump
	if left > stride + ARRIVES_EARLY or not after or after.Action == jump or point.Action == jump then
		return false
	end
	local way, on = point.Position - here, after.Position - point.Position
	return way:Dot(on) > STRAIGHT_ON_COS * way.Magnitude * on.Magnitude
end

--[[
	Walks toward a point. Pathfinding is a BUDGET, not a per-frame service:

	  * With line of sight, a survivable height difference and a sane range, no
	    path is computed at all — we walk straight at them. This is both the
	    cheapest and the best-looking option, because a navmesh path smooths a
	    charge down a corridor into a polite curve.
	  * Otherwise a path is requested at most once per re-path window, off the
	    hot path in a task.spawn, because ComputeAsync yields and yielding inside
	    the shared update loop would stall every other zombie in the game.
	  * If there is no path yet, or the path failed, or it ran out of waypoints,
	    we walk straight at them anyway. A Common that stops moving is far worse
	    than one that walks into a wall.

	Straight, a Common keeps its room on the way (_aimIn). `chasing` says that the point
	is where its victim stands.
]]
function InfectedBrain:_travelTo(destination: Vector3, now: number, chasing: boolean?)
	local root = self.root

	if now >= self.repathAt then
		self.repathAt = now + random:NextNumber(REPATH_MIN, REPATH_MAX)

		--[[ The line is asked as this body's own collision group, because the
		     question is whether the BODY can walk it: a shot-out window that
		     still keeps bodies out (DestructionConfig.Glass) is open to a
		     Default ray, and a horde told it can walk straight through one
		     piles up against the empty frame instead of using the door. ]]
		local delta = destination - root.Position
		local canGoDirect = now >= self.forcePathUntil
			and delta.Magnitude <= DIRECT_CHASE_RANGE
			and math.abs(delta.Y) <= MAX_DIRECT_HEIGHT_DELTA
			and RaycastUtil.hasLineOfSight(root.Position, destination, self:_sightIgnore(), "Infected")
			and not Tearing.isShut(self, destination)

		if canGoDirect then
			self.waypoints = nil
			self.pathFailures = 0
		elseif now >= self.pathBlockedUntil then
			self:_requestPath(destination)
		end
	end

	local waypoints = self.waypoints
	if waypoints then
		local index = self.waypointIndex
		local waypoint = waypoints[index]
		-- Consume every waypoint already reached; a fast sprinter can clear two
		-- in one tick, and stopping to visit each one produces a stutter-walk.
		local stride = self.speed * self.interval
		while waypoint and isReached(root.Position, waypoint, waypoints[index + 1], stride) do
			index += 1
			waypoint = waypoints[index]
		end
		self.waypointIndex = index

		if waypoint then
			if waypoint.Action == Enum.PathWaypointAction.Jump then
				self.humanoid.Jump = true
			end
			self:_moveTo(waypoint.Position, now)
			return
		end
		-- Ran out: the path is stale, fall through and walk at them.
		self.waypoints = nil
	end

	self:_moveTo(if self.keepsRoom then self:_aimIn(destination, now, chasing == true) else destination, now)
end

--[[
	The point of a fresh path to go for first.

	Number 1 is where the body stood when it asked, and the answer takes a moment in
	which it has run on. Started at number 2 whatever it had done, it turned right round
	for a step. So: the nearest one, or the one after it when that is behind the body
	already. Never further along than it can have come since it asked, because a path
	round a wall passes just as close on the other side of it; and never over a jump.
]]
local function takeUp(points: { PathWaypoint }, here: Vector3, come: number): number
	local index, nearest = 2, math.huge
	local along = 0
	for at = 2, #points do
		along += (points[at].Position - points[at - 1].Position).Magnitude
		if at > 2 and along > come then
			break
		end
		local far = (points[at].Position - here).Magnitude
		if far < nearest then
			index, nearest = at, far
		end
		if points[at].Action == Enum.PathWaypointAction.Jump then
			break
		end
	end
	local point, after = points[index], points[index + 1]
	if
		after
		and point.Action ~= Enum.PathWaypointAction.Jump
		and (after.Position - point.Position):Dot(here - point.Position) > 0
	then
		index += 1
	end
	return index
end

--[[ ComputeAsync yields, so it never runs on the caller's thread. The result is
     applied only if the brain still exists and still wants that destination. ]]
function InfectedBrain:_requestPath(destination: Vector3)
	if self.pathPending or not self.path then
		return
	end
	self.pathPending = true

	local origin = self.root.Position
	local askedAt = os.clock()
	task.spawn(function()
		local path = self.path
		local ok = path ~= nil and pcall(function()
			path:ComputeAsync(origin, destination)
		end)

		self.pathPending = false
		if self.destroyed then
			return
		end

		if ok and path.Status == Enum.PathStatus.Success then
			local points = path:GetWaypoints()
			self.waypoints = points
			self.waypointIndex =
				takeUp(points, self.root.Position, (os.clock() - askedAt) * self.speed + WAYPOINT_RADIUS)
			self.pathFailures = 0
		else
			self.waypoints = nil
			self.pathFailures += 1
			if self.pathFailures >= PATH_FAILURE_LIMIT then
				-- Somewhere the navmesh cannot reach. Stop paying for it and
				-- keep walking; the fallback is the whole point of the fallback.
				self.pathFailures = 0
				self.pathBlockedUntil = os.clock() + PATH_BACKOFF_TIME
			end
		end
	end)
end

function InfectedBrain:_moveTo(position: Vector3, now: number)
	local last = self.moveIssued
	if
		last
		and (position - last).Magnitude < MOVE_REISSUE_DISTANCE
		and now - self.moveIssuedAt < MOVE_REISSUE_INTERVAL
	then
		return
	end
	self.moveIssued = position
	self.moveIssuedAt = now
	self.humanoid:MoveTo(position)
end

--[[ A zombie wedged on a crate must never just stand there. When nothing has
     moved for STUCK_TIME we jump, throw the path away and force a re-path. ]]
function InfectedBrain:_trackStuck(dt: number, now: number)
	local position = self.root.Position
	local moved = (position - self.lastPosition).Magnitude
	self.lastPosition = position
	local still = moved < STUCK_SPEED * math.max(dt, EPSILON)
	-- Sent somewhere and not getting there. See _lookAside.
	self.pressedFor = if still and self.moveIssued and not self.standing then self.pressedFor + dt else 0

	if self.state ~= State.Chase and self.state ~= State.Wander then
		self.stuckFor = 0
		return
	end

	--[[ Nor while it gets its breath between two swings. A body pressed against
	     whoever it is clawing does not move either, and that pause is as long as
	     STUCK_TIME: it hopped on the spot and threw its route away before nearly
	     every swing. One that cannot get at its victim has no swing to wait for,
	     and is still stuck. Nor one that stands because it has arrived. ]]
	if now < self.attackReadyAt or self.standing then
		self.stuckFor = 0
		return
	end

	--[[ Nor one whose own module does its attacking: the Tank's swing never touches
	     that clock, so it went on hopping beside whoever it had in a corner. As far
	     as its swing carries (Tank.lua's SWING_REACH), which is further than the
	     range it is asked from: with a car between them it stands in that gap. ]]
	if not self.clawsSurvivors and self.target then
		local victim = RigUtil.getRoot(self.target)
		local reach = self.definition.attack.range * ATTACK_WHIFF_TOLERANCE
		if victim and (victim.Position - position).Magnitude <= reach then
			self.stuckFor = 0
			return
		end
	end

	if not still then
		self.stuckFor = 0
		return
	end
	self.stuckFor += dt

	--[[ An idle stroll has nothing to get past: it ends where it was going, or at a wall.
	     Taken for stuck, every Common that had walked its few steps hopped on the spot. ]]
	if self.state == State.Wander and not self.lurePosition then
		if self.stuckFor >= STROLL_OVER then
			self.stuckFor = 0
			self.wanderUntil = 0
		end
		return
	end

	if self.stuckFor >= STUCK_TIME then
		self.stuckFor = 0
		local victim = if self.target then RigUtil.getRoot(self.target) else nil
		Tearing.stuck(self, self.lurePosition or (victim and victim.Position))
		self.humanoid.Jump = true
		self.waypoints = nil
		self.moveIssued = nil
		-- Re-path on the very next tick, and refuse to go direct for a
		-- while: whatever it walked into has not moved.
		self.repathAt = 0
		self.pathBlockedUntil = 0
		self.forcePathUntil = now + STUCK_PATH_WINDOW
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Room
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Looks at the bodies round this one, at most every ROOM_INTERVAL, and says whether it
	did. What it leaves behind:

	    push    away from every one that is too near, harder the nearer
	    queue   the part of it that comes from those who have their place round the same
	            victim. It waits behind those and no others: one that is still running
	            clears the way by itself, and one that is stuck may never.

	The list says who is worth asking (InfectedService:_refreshCrowd). Where each one
	stands is asked of it now: the list is a tenth of a second old, two studs to a runner.
]]
function InfectedBrain:_lookRound(now: number): boolean
	if now < self.lookAt then
		return false
	end
	self.lookAt = now + ROOM_INTERVAL

	local push, queue = Vector3.zero, Vector3.zero
	local crowd = self.view and self.view.crowd
	if crowd then
		local here = self.root.Position
		local reach = ROOM + 2
		for index = 1, crowd.count do
			local other = crowd.who[index]
			if
				other == self
				or math.abs(crowd.x[index] - here.X) > reach
				or math.abs(crowd.z[index] - here.Z) > reach
				or math.abs(crowd.y[index] - here.Y) > ROOM_HEIGHT
			then
				continue
			end
			local at = other.root.Position
			local away = Vector3.new(here.X - at.X, 0, here.Z - at.Z)
			local far = away.Magnitude
			if far >= ROOM then
				continue
			end
			-- In the very same spot there is no way between them, so each has a side.
			local shove = if far < 0.2 then self.side else away * ((ROOM - far) / ROOM / far)
			push += shove
			if other.standing and other.target == self.target then
				queue += shove
			end
		end
	end
	self.push = push
	self.queue = queue
	return true
end

--[[ Whether there is a floor to step on `along` studs away at `at`, no further down than
     that. ]]
function InfectedBrain:_hasFloor(at: Vector3, along: number): boolean
	local down = Vector3.new(0, -(FLOOR_FROM.Y + ROOT_HEIGHT + along), 0)
	return Workspace:Raycast(at + FLOOR_FROM, down, floorParams) ~= nil
end

--[[ Where a Common walking straight at a point really heads: past it when that is its
     victim, and aside from whoever runs beside it. ]]
function InfectedBrain:_aimIn(destination: Vector3, now: number, chasing: boolean): Vector3
	local here = self.root.Position
	local way = Vector3.new(destination.X - here.X, 0, destination.Z - here.Z)
	local far = way.Magnitude
	if far < 0.5 then
		return destination
	end
	local ahead = way / far
	if chasing and math.abs(destination.Y - here.Y) < AIM_PAST_HEIGHT then
		destination += ahead * AIM_PAST
		far += AIM_PAST
	end
	return destination + self:_lookAside(ahead, far, now)
end

--[[ The aside in that: worked out at a look round and kept until the next. ]]
function InfectedBrain:_lookAside(ahead: Vector3, far: number, now: number): Vector3
	if now < self.asideAt then
		return self.aside
	end
	self.asideAt = now + ROOM_INTERVAL
	self.aside = Vector3.zero

	if self.pressedFor > PRESSED_TIME then
		self.straightUntil = now + STRAIGHT_FOR
	end
	local crowd = self.view and self.view.crowd
	if now < self.straightUntil or not crowd or far > crowd.reach then
		return self.aside
	end

	self:_lookRound(now)
	local push = self.push
	local across = push - ahead * push:Dot(ahead)
	local size = across.Magnitude
	if size < 0.05 then
		return self.aside
	end
	local aside = across * (math.min(size * ASIDE, far * ASIDE_SHARE) / size)
	local heading = (ahead * far + aside).Unit
	if self:_hasFloor(self.root.Position + heading * FLOOR_AHEAD, FLOOR_AHEAD) then
		self.aside = aside
	end
	return self.aside
end

--[[ Whether nothing but bodies stands between this one and its victim. Three studs away
     through a wall is not arm's length: from there the way in is round by the door, and
     a body that took that for its place would stand outside for good. ]]
function InfectedBrain:_isClear(targetRoot: BasePart, now: number): boolean
	if now >= self.clearAt then
		self.clearAt = now + random:NextNumber(REPATH_MIN, REPATH_MAX)
		local ignore: { Instance } = { self.model, self.target }
		local view = self.view
		for index = 1, if view then view.count else 0 do
			table.insert(ignore, view.entries[index].character)
		end
		self.clear = RaycastUtil.hasLineOfSight(self.root.Position, targetRoot.Position, ignore, "Infected")
	end
	return self.clear
end

--[[ Whether its arms get to its victim. A special reaches up to seven studs, which is through
     the wall of a house and into the next room. Asked only as it is about to claw, and from
     over its head as well: somebody up on a car is not behind a wall. ]]
function InfectedBrain:_canReach(targetRoot: BasePart): boolean
	if not self.definition.isSpecial then
		return true
	end
	local ignore: { Instance } = { self.model, self.target }
	local view = self.view
	for index = 1, if view then view.count else 0 do
		table.insert(ignore, view.entries[index].character)
	end
	local from, to = self.root.Position, targetRoot.Position
	local over = from + Vector3.new(0, self.root.Size.Y, 0)
	return RaycastUtil.hasLineOfSight(from, to, ignore, "Infected")
		or RaycastUtil.hasLineOfSight(over, to, ignore, "Infected")
end

--[[ Which way its victim can still get out of the crowd round them. ]]
function InfectedBrain:_wayOut(): Vector3?
	local view = self.view
	for index = 1, if view then view.count else 0 do
		local entry = view.entries[index]
		if entry.character == self.target then
			return entry.wayOut
		end
	end
	return nil
end

--[[
	Stops a body that has come as far as it should: at arm's length of its victim, or
	behind somebody who is. True when it has been seen to and there is no walking in to
	do this tick.

	To stand is one MoveTo to where it is and then nothing but turning. One that stands in
	its victim's way out or in somebody else's place steps out of it first.
]]
function InfectedBrain:_takePlace(targetRoot: BasePart, now: number, dt: number): boolean
	local here, there = self.root.Position, targetRoot.Position
	local offset = Vector3.new(here.X - there.X, 0, here.Z - there.Z)
	local near = offset.Magnitude
	local standing = self.standing
	if math.abs(there.Y - here.Y) < STAND_HEIGHT then
		self.levelAt = now
	end
	if
		near > QUEUE_DISTANCE
		or now - self.levelAt > (if standing then JUMP_OVER else 0)
		or not self:_isClear(targetRoot, now)
	then
		self:_leavePlace()
		return false
	end

	local looked = self:_lookRound(now)
	local out = if near > 0.1 then offset / near else self.side
	local arrived = near < (if standing then STAND_UNTIL else STAND_DISTANCE)
	local waits = self.queue:Dot(out) > (if standing then QUEUE_LEAVE else QUEUE_JOIN)
	local wayOut = self:_wayOut()
	local inTheWay = wayOut ~= nil
		and near < self.definition.attack.range
		and out:Dot(wayOut) > (if self.makesWay then WAY_OUT_COS else IN_THE_WAY_COS)
	if not arrived and not waits and not inTheWay then
		self:_leavePlace()
		return false
	end

	self.standing = true
	self.makesWay = inTheWay
	if looked or not standing then
		self.step = if inTheWay
			then self:_stepRound(out, wayOut :: Vector3)
			elseif self.push.Magnitude > CROWDED then self:_stepOut(out, wayOut)
			else nil
	end
	if self.step then
		self.waypoints = nil
		self:_setSpeed(self.definition.walkSpeed)
		self:_moveTo(here + self.step * STEP_ASIDE, now)
	elseif not standing or self.moveIssued then
		self:stop()
	end
	self:faceTowards(there, dt)
	return true
end

--[[
	The same for one as big as a Tank, which has no place in the crowd to look for: it stops
	where its hands reach its victim, turns with them, and comes on once they are out of reach.

	They all walked on until they stood on top of whoever they had struck, and every blow
	after the first came down behind them. Its middle is over its victim's head, so what is on
	one level is asked of where the two of them stand.
]]
function InfectedBrain:_keepOff(targetRoot: BasePart, now: number, dt: number): boolean
	local here, there = self.root.Position, targetRoot.Position
	local standing = self.standing
	local feet = here.Y - self.definition.scale * ROOT_HEIGHT
	if math.abs(there.Y - ROOT_HEIGHT - feet) < STAND_HEIGHT then
		self.levelAt = now
	end
	if
		horizontalDistance(here, there)
			> self.definition.standDistance + (if standing then STAND_SLACK else 0)
		or now - self.levelAt > (if standing then JUMP_OVER else 0)
		or not self:_isClear(targetRoot, now)
	then
		self:_leavePlace()
		return false
	end
	self.standing = true
	if not standing or self.moveIssued then
		self:stop()
	end
	self:faceTowards(there, dt)
	return true
end

--[[ Off its place: which way it faces is the Humanoid's business again. ]]
function InfectedBrain:_leavePlace()
	if self.standing then
		self.standing = false
		self.makesWay = false
		self.step = nil
		self:_setAutoRotate(true)
	end
end

--[[ Round its victim, the short way out of their way out. `out` is the way from the victim
     to this body. ]]
function InfectedBrain:_stepRound(out: Vector3, wayOut: Vector3): Vector3?
	local round = Vector3.new(-out.Z, 0, out.X)
	local toward = round:Dot(wayOut)
	-- Right in the middle of it either way is as short, and two there each take their own.
	if toward > 0.05 or (toward > -0.05 and self.side.X > 0) then
		round = -round
	end
	return if self:_hasFloor(self.root.Position + round * STEP_ASIDE, STEP_ASIDE) then round else nil
end

--[[ Which way out of somebody else's place, or nil to stay in it: aside or back, never
     nearer the victim, never into their way out and never off an edge. ]]
function InfectedBrain:_stepOut(out: Vector3, wayOut: Vector3?): Vector3?
	local push = self.push
	local step = push - out * math.min(push:Dot(out), 0)
	if wayOut and out:Dot(wayOut) > WAY_OUT_COS then
		local round = step - out * step:Dot(out)
		if round:Dot(wayOut) > 0 then
			step = out
		end
	end

	if step.Magnitude < 0.05 then
		return nil
	end
	step = step.Unit
	return if self:_hasFloor(self.root.Position + step * STEP_ASIDE, STEP_ASIDE) then step else nil
end

-- ════════════════════════════════════════════════════════════════════════════
--  Idling
-- ════════════════════════════════════════════════════════════════════════════

--[[
	With nothing to chase, alternate between standing around and shuffling to a
	nearby point. Both at walkSpeed even for a sprinter: an idle crowd that
	shambles and then breaks into a run the instant it notices you is the entire
	silhouette of a Left 4 Dead horde.
]]
function InfectedBrain:_wander(now: number)
	if now < self.wanderUntil then
		return
	end

	self:_setSpeed(self.definition.walkSpeed)
	self:_setAutoRotate(true)

	if self.state == State.Wander then
		self.state = State.Idle
		self.wanderUntil = now + random:NextNumber(IDLE_MIN, IDLE_MAX)
		self.humanoid:MoveTo(self.root.Position)
		self.moveIssued = nil

		if not self.definition.isSpecial and random:NextNumber() < IDLE_VOCAL_CHANCE and not isHushed() then
			local audio = Registry.find("AudioService")
			if audio then
				audio:play("Infected", "CommonIdle", self.root)
			end
		end
		return
	end

	self.state = State.Wander
	self.wanderUntil = now + random:NextNumber(WANDER_MIN, WANDER_MAX)

	-- No pathfinding for wandering. Walking into a wall while idle costs the
	-- player nothing and costs the server a ComputeAsync it does not need.
	local angle = random:NextNumber(0, math.pi * 2)
	local radius = random:NextNumber(WANDER_RADIUS * 0.25, WANDER_RADIUS)
	self.waypoints = nil
	self:_moveTo(self.root.Position + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius), now)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Small setters that exist only to avoid redundant property writes
-- ════════════════════════════════════════════════════════════════════════════

function InfectedBrain:_setState(state: string)
	self.state = state
end

function InfectedBrain:_setSpeed(speed: number)
	local scaled = speed * self.speedScale * self.chillScale * self.hitScale
	-- Humanoid.WalkSpeed replicates on every assignment. During a horde that is
	-- 46 property replications a frame for values that did not change.
	if math.abs(self.speed - scaled) < 0.01 then
		return
	end
	self.speed = scaled
	self.hitSpeed = scaled
	self.humanoid.WalkSpeed = scaled
end

function InfectedBrain:_setAutoRotate(enabled: boolean)
	if self.autoRotate == enabled then
		return
	end
	self.autoRotate = enabled
	self.humanoid.AutoRotate = enabled
end

return InfectedBrain
