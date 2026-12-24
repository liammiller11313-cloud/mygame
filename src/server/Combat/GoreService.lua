--!nonstrict
--[[
	GoreService — the quarter-second the rest of the combat loop exists to reach.

	Three outcomes, chosen by GoreConfig.Scoring and nothing else: the body falls
	whole, it loses the limb that was struck, or it bursts into its own head, arms,
	legs and trunk. Two kills never burst one, whatever the score says: a gun's
	headshot, which takes the head, and a shotgun kill from past ShotgunGibRange (see
	`evaluate`). That is with GoreConfig.Ceiling at "Full". The published game has it at
	"Teen", and there the first is the only one: see NOTHING COMES APART, below. Nothing in this file invents a balance number; every threshold, count,
	lifetime and ceiling is read from GoreConfig, InfectedConfig or WeaponConfig.

	── NOBODY VANISHES ─────────────────────────────────────────────────────────
	A burst used to hide the body and have lumps drawn in its place, and a limb that
	came off went by itself after fourteen seconds. What people saw was zombies that
	disappear. So nothing is taken away any more. What comes off is the body's own: it
	stays in the body's model with its sleeve on, lies where it fell for as long as the
	rest does, and all of it goes together, when nobody is looking (`_makeRoom`).

	── NOTHING COMES APART WHERE BODIES STAY WHOLE ─────────────────────────────
	GoreConfig.staysWhole. It is decided at the root and not by the roll: every death goes
	through `processKill`, which overrules whoever asked for more (DamageService does, for
	an explosion and for SAVAGE), and the only two places that let a limb go or hide a
	part, `ragdoll` and `gib`, will not. What hit the body is told by how it is thrown
	(`_flingFor`), and the light of the blow is each screen's.

	── WHO OWNS WHAT ───────────────────────────────────────────────────────────
	The server/client split here is deliberate, and it is the reason forty-six
	bodies can come apart in the same second without the frame budget dying.

	The SERVER owns everything four players must AGREE on:
	  * where a body fell. Two players looking at a different pile is a bug
	  * which of its limbs is off, and where that lies
	  * how long it stays and when it goes, every budget, and the event throttle

	The CLIENT owns what only has to look right, which is an order of magnitude
	cheaper rendered locally and which nobody has to agree on: spray, splats, pools,
	holes, the raw end of a cut and the meat between the pieces. All of that comes out
	of ONE event with a seed in it, and out of what the body itself shows, so every
	screen draws the same mess without a single replicated part.

	── THE GoreEvent PAYLOAD ───────────────────────────────────────────────────
	One for each kill and none after it, and one for a hit that did not kill.

	Remotes.fireInRange("GoreEvent", position, GoreConfig.Budget.CullDistance, {
	    model     Model?    the body
	    level     string    Enums.GoreLevel — None / Dismember / Gib / Incinerate
	    cause     string    what did it: Small, Rifle, Shotgun, Blade, Blunt,
	                        Explosion, Fire or Other
	    cuts      {string}  the limbs that came off, by the names of their parts
	    part      string?   the struck part's name
	    offset    Vector3?  where on that part, in its own space, so that a hole stays
	                        on a body that has moved since
	    position  Vector3   where it happened; also the cull origin
	    normal    Vector3   surface normal at the impact, for spray direction
	    direction Vector3   unit direction of travel, for what flies out behind
	    force     number    how fast the body was thrown, studs/sec
	    scale     number    blood volume multiplier on GoreConfig.Blood counts
	    seed      number    deterministic seed for whatever is drawn
	    count     number?   pieces of meat, for a body that burst
	    decal     boolean   the server already rolled DecalChance; just draw it
	    kill      boolean   false for an incidental hit
	    hitStop   number    seconds of freeze, 0 for none
	    timeScale number    how far the world slows during that freeze
	    head      boolean?  a headshot
	    heavy     boolean?  where bodies stay whole: the kind that takes them off their feet
	    melee     table?    a melee weapon's kill (MeleeKills): kind, across, finisher, and
	                        gone, the parts of a head that burst: each screen hides those itself
	    attacker  Player?   ONLY this player freezes — see below
	    shooter   number?   on a hit by a gun that did not kill: whose it was, by UserId,
	    shot      number?   and which of their shots. That one screen has drawn it already
	                        (Effects/HitFeel)
	})

	The rest the body says for itself. Both faces of a cut carry an Attachment named
	BodyPieces.CutName and the limb's name, its Y axis out of the cut. The trunk's
	Anchored turns true when the body has come to rest, which is when it starts to lie
	in a pool. Attributes.Infected.Going turns true when it is about to leave while
	somebody looks.

	Hit-stop is the cheapest trick in the satisfaction toolbox and the reason a
	kill lands physically instead of just resolving. But it belongs to the player
	who earned it: freezing all four survivors every time one of them kills a
	Common would be unreadable during a horde. The event is fired in range to
	everyone because everyone needs the blood; `attacker` tells one client that
	the freeze is theirs.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	One Heartbeat connection for the whole subsystem, sweeping at SWEEP_INTERVAL. No
	per-corpse connection, no per-frame allocation. A body that has come to rest is
	anchored and costs draw calls and nothing else, so what is budgeted is the ones
	still falling (MaxMovingPieces) and how many lie there (MaxActiveRagdolls), and the
	OLDEST makes room rather than the newest being refused — a shot that produces no
	gore feels broken, and feeling broken is worse than costing a frame.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BodyPieces = require(script.Parent.BodyPieces)
local MeleeKills = require(script.Parent.MeleeKills)

local Shared = ReplicatedStorage:WaitForChild("Shared")

local AudioConfig = require(Shared.Config.AudioConfig)
local Attributes = require(Shared.Net.Attributes)
local BoneSkin = require(Shared.Util.BoneSkin)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GoreConfig = require(Shared.Config.GoreConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local Types = require(Shared.Types)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local SCORING = GoreConfig.Scoring
local LIMBS = GoreConfig.Dismemberment
local FALL = GoreConfig.Fall
local TEAR = GoreConfig.Tear
local GIBS = GoreConfig.Gibs
local BLOOD = GoreConfig.Blood
local HITSTOP = GoreConfig.HitStop
local BUDGET = GoreConfig.Budget
local CORPSE = GoreConfig.Corpse
local LEAVING = GoreConfig.Leaving
local DEATH_ANIM = GoreConfig.DeathAnimation
local MELEE = GoreConfig.Melee
local THROW = GoreConfig.Throw
local REGION = Enums.HitRegion
local LEVEL = Enums.GoreLevel
local DAMAGE = Enums.DamageType

-- GameConfig.Corpses restates this ceiling of GoreConfig.Budget's, currently
-- with the same value. Rather than pick a winner and let the other drift into
-- a lie, take the tighter of the two: whichever file is edited, the number
-- that protects the frame is the one that wins.
local MAX_RAGDOLLS = math.min(BUDGET.MaxActiveRagdolls, GameConfig.Corpses.MaxRagdolls)

local random = Random.new()

-- ── constants that are physics or plumbing, not balance ─────────────────────
-- Anything a designer would want to tune lives in GoreConfig. These are the
-- numbers that exist only because Roblox physics needs them.

local GORE_FOLDER = "FL_Gore"

--[[
	dismemberPower's weight in the dismember gate.

	GoreConfig.Scoring weights gibPower and nothing else, so every weapon's
	dismemberPower — graded individually across all sixteen, and the machete's
	whole stated identity — was dead data and the machete gibbed every swing.
	GoreConfig has no field to hang a weight on and this file does not own it, so
	the weight is derived here.

	Deliberately under WeaponGibWeight (0.75): severing is the common outcome and
	should not become automatic on every limb kill, but it is large enough that
	the weapons WeaponConfig describes as cutting clear DismemberScore (0.45) on
	their own — the machete at 1.0 scores 0.50, the .357 at 0.85 scores 0.43 and
	needs only the limb's own region bonus, an MP7 at 0.16 scores 0.08 and still
	has to earn it with overkill.
]]
local DISMEMBER_WEIGHT = 0.5

--[[
	Above this, a weapon cuts rather than bursts and its dismemberment is tested
	BEFORE the gib gates instead of after them.

	The measure is dismemberPower MINUS gibPower, because that difference is the
	part of a weapon's identity gibPower cannot already express:

	    machete    1.00 - 0.20 = 0.80   cuts
	    M1A EBR    0.95 - 0.45 = 0.50   cuts
	    .357       0.85 - 0.40 = 0.45
	    AKM        0.60 - 0.22 = 0.38
	    PPSh-41    0.18 - 0.04 = 0.14
	    shotgun    1.00 - 1.00 = 0.00   bursts

	It has to be precedence and not more arithmetic — and the reason WHY is worth
	keeping, because this comment saw the real bug and walked past it.

	It argued: the machete deals 300 to a 50-health Common, so overkillRatio
	alone is 5.0 on a chest hit and 23.0 through the 4x head multiplier, and no
	weighting added to or multiplied into a score survives numbers that size. All
	of that was true, and the conclusion drawn from it was that the CUT had to
	jump the queue. The conclusion that was not drawn is that a term reaching 23
	in a formula gated at 1.15 is a broken term, and it was breaking far more
	than the machete: it burst every Common shot in the head by anything, which
	is most of the kills in this game. See GoreConfig.Scoring.OverkillRatioCap,
	which caps it at 0.5 and is a year of "why do bodies vanish" in one number.

	Precedence is still right, and now for its own reason rather than as a way
	around the arithmetic: a machete should take the limb it struck whatever the
	score would have said, because "the machete takes heads off cleanly" is a
	statement about the weapon and not about how hard it happened to hit.

	0.5 claims FIVE weapons, not the three an earlier draft of this counted: the
	machete (0.80), the knife (0.75), the M1A EBR, the M24 and the scoped Mk18
	(0.50 each). The knife is the second-hardest cutter in the game and belongs
	on any list of what this number governs. Every automatic (0.38 and below) and
	the shotgun (0.00) score exactly as they did.

	── AND IT IS COMPARED WITH A TOLERANCE ─────────────────────────────────────
	Because cutPreference is the DIFFERENCE of two decimal config values, and
	decimals are not exact in binary. The M1A EBR is dismemberPower 0.95 against
	gibPower 0.45, which every reader will call 0.5 and which IEEE 754 calls
	0.49999999999999994 — so the highest dismemberPower in the entire roster
	failed a `>= 0.5` test by six parts in a hundred quadrillion, silently, while
	the M24 at 0.85 - 0.35 passed it exactly. One weapon fell out of a
	hand-authored set of five for a reason no amount of reading WeaponConfig
	could reveal.

	The tolerance is the fix rather than nudging a weapon's numbers, because the
	weapon numbers are design and this is arithmetic. It is far smaller than any
	gap between real values here — the next weapon down is 0.45 — so it can only
	ever rescue a value that was meant to be on the line.
]]
local CUT_PRECEDENCE = 0.5

-- See CUT_PRECEDENCE. Big enough to absorb decimal subtraction, orders of
-- magnitude smaller than any distance between two real cutPreference values.
local CUT_EPSILON = 1e-9

-- Corpses expire on human timescales, so sweeping at 5Hz instead of 60 is the
-- same behaviour for a twelfth of the cost.
local SWEEP_INTERVAL = 0.2

-- Roughly the mass of a default humanoid rig. WeaponConfig.knockback is
-- expressed in studs/sec against a body this heavy; a Charger, several times
-- heavier, moves proportionally less from the same round. This is the one
-- number that converts "knockback" into a velocity, and it is here rather than
-- in GoreConfig because it describes Roblox's mass units, not the game.
local REFERENCE_BODY_MASS = 14

--[[ What a dead body is made of, whatever its author built it from: as heavy as
     plastic, with a grip on the floor (Roblox takes the middle of the two that touch)
     and no bounce. ]]
local FLESH = PhysicalProperties.new(0.7, FALL.Friction, 0, 1, 100)

-- From corner to corner of a Common's arm, in studs.
local COMMON_LIMB = 2.5

-- A piece this near to the middle of the body, in studs, was on neither side of it.
local IN_THE_MIDDLE = 0.25

-- How fast a hit may turn a body over, in radians a second. A round through the
-- ankle would otherwise spin a small one like a coin.
local TURN_MAX = 7

--[[ How fast a body that hardly moves is tipped over, for one of a Common's size, and
     how fast is fast enough to go over by itself. On a rigid-body model one that nothing
     pushed stood on its dead legs for a second or two, and a Tank now and then for good. ]]
local TIP = 2.5
local TIP_BELOW = 8
-- How high the middle of a body that size stands over its feet.
local HIPS = 3

--[[ And one that is not going limp (see `gib`), which has no knees to give way. Any
     slower and one in ten comes to rest on its feet. ]]
local TOPPLE = 6

-- Blood volume multipliers handed to the client as `scale`. They multiply
-- GoreConfig.Blood's particle counts and decal size; the counts themselves stay
-- in the config where they belong.
local BLOOD_SCALE_HIT = 1.0
local BLOOD_SCALE = table.freeze({
	[LEVEL.None] = 1.35,
	[LEVEL.Incinerate] = 1.35,
	[LEVEL.Dismember] = 1.8,
	[LEVEL.Gib] = 2.6,
})

--[[ Which side of the line a gun is on, for GoreConfig.Cause: a pistol's or an SMG's
     round leaves a small hole, and what it hardly ever takes off is how the roster
     already says so. From here up it goes through and out at the back. ]]
local RIFLE_CUTS = 0.4
-- And which melee weapon has an edge: a pipe breaks things, a sword opens them.
local BLADE_CUTS = 0.5

-- A body is "settled" once none of its pieces has moved for this long.
local SETTLE_SPEED = 2.0
local SETTLE_TIME = 0.6

-- Past FALL.MaxSettle, anything slower than this is only rocking and is stopped.
-- A body still falling down a shaft is not.
local ROCKING_SPEED = 8

--[[
	The floor on how long a corpse gets to be a corpse before it becomes scenery.

	Freezing is measured from motion, and motion is not reliable at the instant
	of death. A Humanoid handing over to PlatformStand + Physics takes a frame or
	two to actually let go, and an assembly Roblox has put to sleep reports a
	velocity of exactly zero — so a body can read "still" while it is still
	standing up. Against a 5Hz sweep and a 0.6s window, three of those samples in
	a row is all it takes, and the body locks upright in its death pose.

	That is the whole of "they don't ragdoll on the ground". No amount of tuning
	SETTLE_SPEED fixes it, because the reading is not noisy — it is zero.
]]
local RAGDOLL_MIN_FALL = 1.2

-- When the chest reaches the floor, and when a limb that came off does.
local BODY_LANDS = 0.3
local LIMB_LANDS = 0.45

-- Bodies nobody can see are taken this many at a time, so that a floor that was
-- filled by one bomb is not emptied in one step on every client.
local GONE_A_SWEEP = 6

-- Slack past a managed lifetime before Debris takes over. The sweep normally
-- gets there first; this only matters if this service is ever torn down or
-- throws mid-round, and a severed arm that outlives the server is a haunting.
local DEBRIS_GRACE = 14

-- How long an answer about everybody's GORE setting holds, in seconds.
local ASK_EVERY = 2

-- Kill-grade events may overdraw the throttle; incidental spray may not.
local PRIORITY_BLOOD = 1
local PRIORITY_KILL = 2

-- No infected kind attribute means no per-kind lifetime, so a stray body falls
-- back to the Common's rather than to a number invented here.
local FALLBACK_CORPSE_LIFETIME = InfectedConfig.Definitions[Enums.Infected.Common].corpseLifetime

--[[
	Ragdoll joint limits, keyed by Motor6D name so R6 and R15 both resolve.

	The point of the asymmetry is that a body should bend like a body. A uniform
	ball socket everywhere gives you the classic dropped-marionette corpse, with
	elbows folding the wrong way and a neck that rotates like an owl's — which
	reads as comedy at exactly the moment the game wants weight. Elbows and knees
	therefore get a narrow cone and a one-way twist range; shoulders and hips get
	room; the neck gets very little.

	Twist sign depends on the rig's C0 orientation. If a rig's knees hinge the
	wrong way, flip that row rather than widening it — a symmetric range hides
	the bug and brings the marionette back.
]]
local JOINT_LIMITS = table.freeze({
	Neck = { upper = 40, twistLow = -45, twistHigh = 45 },
	Waist = { upper = 26, twistLow = -30, twistHigh = 30 },

	LeftShoulder = { upper = 85, twistLow = -60, twistHigh = 60 },
	RightShoulder = { upper = 85, twistLow = -60, twistHigh = 60 },
	["Left Shoulder"] = { upper = 85, twistLow = -60, twistHigh = 60 },
	["Right Shoulder"] = { upper = 85, twistLow = -60, twistHigh = 60 },

	LeftElbow = { upper = 12, twistLow = -4, twistHigh = 95 },
	RightElbow = { upper = 12, twistLow = -4, twistHigh = 95 },
	LeftWrist = { upper = 28, twistLow = -25, twistHigh = 25 },
	RightWrist = { upper = 28, twistLow = -25, twistHigh = 25 },

	LeftHip = { upper = 62, twistLow = -35, twistHigh = 35 },
	RightHip = { upper = 62, twistLow = -35, twistHigh = 35 },
	["Left Hip"] = { upper = 62, twistLow = -35, twistHigh = 35 },
	["Right Hip"] = { upper = 62, twistLow = -35, twistHigh = 35 },

	LeftKnee = { upper = 10, twistLow = -100, twistHigh = 2 },
	RightKnee = { upper = 10, twistLow = -100, twistHigh = 2 },
	LeftAnkle = { upper = 24, twistLow = -20, twistHigh = 20 },
	RightAnkle = { upper = 24, twistLow = -20, twistHigh = 20 },
})

local DEFAULT_JOINT_LIMIT = table.freeze({ upper = 45, twistLow = -35, twistHigh = 35 })

--[[ And by the part a joint moves, which is asked first. Half the zombies were put
     together by hand, and their joints are called whatever their author called them:
     a knee named "Motor6D" bent both ways. ]]
local JOINT_OF = table.freeze({
	Head = "Neck",
	UpperTorso = "Waist",
	["Left Arm"] = "Left Shoulder",
	["Right Arm"] = "Right Shoulder",
	["Left Leg"] = "Left Hip",
	["Right Leg"] = "Right Hip",
	LeftUpperArm = "LeftShoulder",
	RightUpperArm = "RightShoulder",
	LeftLowerArm = "LeftElbow",
	RightLowerArm = "RightElbow",
	LeftHand = "LeftWrist",
	RightHand = "RightWrist",
	LeftUpperLeg = "LeftHip",
	RightUpperLeg = "RightHip",
	LeftLowerLeg = "LeftKnee",
	RightLowerLeg = "RightKnee",
	LeftFoot = "LeftAnkle",
	RightFoot = "RightAnkle",
})

-- The root joint is left alone: HumanoidRootPart is a collision box, not a body
-- part, and freeing it just adds a floating brick to every corpse.
local ROOT_JOINTS = table.freeze({ Root = true, RootJoint = true })

local SEVERABLE: { [string]: boolean } = {}
for _, name in LIMBS.Severable do
	SEVERABLE[name] = true
end
table.freeze(SEVERABLE)

-- Where a burst body comes apart: the neck, the shoulders and the hips.
local TEAR_AT = table.freeze({
	"Head",
	"Left Arm",
	"Right Arm",
	"Left Leg",
	"Right Leg",
	"LeftUpperArm",
	"RightUpperArm",
	"LeftUpperLeg",
	"RightUpperLeg",
})

--[[
	Which parts a region may cost you, best first. Uppers come first on purpose:
	taking the whole arm off is what a player expects from a hit anywhere on it,
	and it is what looks right.
]]
local REGION_PARTS = table.freeze({
	[REGION.Head] = table.freeze({ "Head" }),
	[REGION.Arm] = table.freeze({
		"RightUpperArm",
		"LeftUpperArm",
		"Right Arm",
		"Left Arm",
		"RightLowerArm",
		"LeftLowerArm",
	}),
	[REGION.Leg] = table.freeze({
		"RightUpperLeg",
		"LeftUpperLeg",
		"Right Leg",
		"Left Leg",
		"RightLowerLeg",
		"LeftLowerLeg",
	}),
})

local EMPTY_LIST = table.freeze({})

-- What a dead body is to this service, from the kill until it is gone.
type Body = {
	model: Model,
	pieces: BodyPieces.Pieces?, -- while it falls
	trunk: BasePart?,
	loose: { BasePart }, -- the first part of every piece that moves on its own
	-- What came off: the names, and each one's bones.
	cuts: { string },
	limbs: { [string]: { [BasePart]: boolean } },
	sockets: { BallSocketConstraint },
	carried: Vector3, -- what it still had of its own speed when it was thrown
	fell: boolean,
	popped: boolean, -- it burst like a balloon, and has no trunk to lie there
	settled: boolean,
	protected: boolean,
	fellAt: number,
	slackAt: number,
	slack: number,
	stillFor: number,
	expiresAt: number,
}

-- How a body that stays whole goes (see `_flingFor`): studs and radians a second.
type Fling = {
	way: Vector3, -- level
	out: number,
	up: number,
	over: number,
	round: number, -- and which way: counter-clockwise from above is more than 0
	head: boolean, -- the head snaps back, and the joints hold nothing up
}

-- Somebody who may be looking. No `look` is somebody who may be looking anywhere.
type Eye = { at: Vector3, look: Vector3? }

local function unitOr(vector: Vector3, fallback: Vector3): Vector3
	if vector.Magnitude < 1e-4 then
		return fallback
	end
	return vector.Unit
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function between(range: { number }): number
	return random:NextNumber(range[1], range[2])
end

local function randomSpin(magnitude: number): Vector3
	local raw = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
	return unitOr(raw, Vector3.yAxis) * magnitude
end

--[[ One line per problem per kind, not one per corpse. A rig that cannot ragdoll
     produces a body every few seconds for the whole round, and a warning that
     repeats that often is a warning nobody reads. ]]
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[GoreService] " .. message)
end

--[[ Walks a rig ONCE and returns its parts and its motors keyed by the part they
     hold on. Every path in this file that needs both would otherwise pay for two
     or three separate GetDescendants passes on every single death. ]]
local function collectRig(model: Model): ({ BasePart }, { [string]: Motor6D }, { [Motor6D]: BasePart })
	local parts: { BasePart } = {}
	local motors: { [string]: Motor6D } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and not descendant:FindFirstAncestorWhichIsA("Accoutrement") then
			table.insert(parts, descendant)
		end
	end

	--[[ Which end of each joint is the limb, resolved by walking the rig outward
	     from the root rather than by trusting Part1 — see RigUtil.mapMotorChildren
	     for the three wirings that appear in real models and disagree. Reading
	     Part1 filed both shoulders of a backwards rig under "Torso" and dropped
	     one of them outright: arms that never ragdolled and never came off. ]]
	local children = RigUtil.mapMotorChildren(model)
	for motor, child in children do
		motors[child.Name] = motor
	end

	return parts, motors, children
end

local GoreService = {}

GoreService._trove = Trove.new()
--[[ Whatever else belongs to the gore and to no body. Nothing does today: other
     services ask for it by this name to leave it out of their raycasts. ]]
GoreService._folder = nil :: Folder?

--[[ Every dead body there is, by its model. A strong table, emptied by hand in the
     sweep: a weak one whose value holds its own key never lets go of either, and the
     server's memory doubled over a long round. ]]
GoreService._bodies = {} :: { [Model]: Body }

-- The ones that have fallen, oldest first: "the oldest makes room" is index 1 of an
-- array and not a question for a set.
GoreService._ragdolls = {} :: { Body }

-- And the ones on their way out: still drawn, no longer counted.
GoreService._leaving = {} :: { { body: Body, at: number } }

-- Survivor bodies are ragdolled but never recycled and never destroyed: they
-- are defibrillator targets, and deleting one deletes a teammate's only way
-- back into the round. Held as a list purely so the sweep can drop the ones
-- SurvivorService replaced on a respawn and keep the counts honest.
GoreService._survivorBodies = {} :: { Model }

GoreService._tokens = BUDGET.MaxGoreEventsPerSecond
GoreService._tokensAt = os.clock()
GoreService._suppressed = 0
GoreService._sweepAccumulator = 0

GoreService._whole = false
GoreService._askedAt = -math.huge

-- ── lifecycle ───────────────────────────────────────────────────────────────

function GoreService:init()
	local folder = Workspace:FindFirstChild(GORE_FOLDER)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = GORE_FOLDER
		folder.Parent = Workspace
	end
	self._folder = folder :: Folder
	self._trove:add(folder)
end

function GoreService:start()
	-- ONE connection for every corpse, limb and pool in the game. Per-body
	-- connections are how a horde turns into a slideshow.
	self._trove:add(RunService.Heartbeat:Connect(function(deltaTime: number)
		self._sweepAccumulator += deltaTime
		if self._sweepAccumulator >= SWEEP_INTERVAL then
			local elapsed = self._sweepAccumulator
			self._sweepAccumulator = 0
			self:_sweep(elapsed)
		end
	end))

	--[[ Nearly every kill comes here through DamageService. A turret's rounds go to
	     InfectedService directly and the Brickbattle tools to the Humanoid itself, and
	     what those killed stood there, stiff, until its time was up. So every death is
	     looked at again once the shot that made it is over: a shotgun's bodies are
	     handed over when its last pellet has landed, later than this fires. ]]
	local infected = Registry.find("InfectedService")
	if infected and infected.died then
		self._trove:add(infected.died:connect(function(model: Model, _: string, ctx: any)
			task.delay(0, function()
				self:_takeStray(model, ctx)
			end)
		end))
	end

	--[[ And of a player who has fallen in EVERY MAN FOR THEMSELVES, to the dark or to a drop,
	     which DamageService never hears of either. Everywhere else a survivor's body is
	     SurvivorService's. ]]
	local survivors = Registry.find("SurvivorService")
	if survivors and survivors.died then
		self._trove:add(survivors.died:connect(function(player: Player, ctx: any)
			local model = player.Character
			if model and Rivals.isOn() then
				task.delay(0, function()
					self:_takeStray(model, Types.newDamageContext(ctx))
				end)
			end
		end))
	end

	--[[ Roblox's own Explosion, which a Classic rocket is, breaks the joints of the living and
	     the dead alike. It does that on the step after it is put there, so they are looked at
	     once that has been, and once more for whoever was thrown through it. Only a body that
	     stays whole has been written down (`remember`), and no other is mended. ]]
	self._trove:add(Workspace.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Explosion") then
			local at, reach = child.Position, child.BlastRadius * 1.5 + 8
			for _, after in { 0, 0.1 } do
				task.delay(after, function()
					self:_mendRound(at, reach)
				end)
			end
		end
	end))

	-- The floor they lie on goes with the map, and they would hang where it was.
	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		self._trove:add(maps.mapChanged:connect(function()
			self:clear()
		end))
	end
end

--[[ Which way it was hit. Some of what kills does not say (a Brickbattle tool, a fall),
     and then it is away from whoever did it, or out of its own back. ]]
local function wayOf(ctx, root: BasePart?): Vector3
	local way = unitOr(ctx.direction, Vector3.zero)
	if way ~= Vector3.zero then
		return way
	end
	local by = ctx.attackerModel or (ctx.attacker and ctx.attacker.Character)
	local from = if typeof(by) == "Instance" and by:IsA("Model") then RigUtil.getRoot(by) else nil
	if root and from then
		way = unitOr(flat(root.Position - from.Position), Vector3.zero)
	end
	if way == Vector3.zero and root then
		way = -root.CFrame.LookVector
	end
	return unitOr(way, Vector3.new(0, 0, -1))
end

-- ── the roll ────────────────────────────────────────────────────────────────

--[[
	Whether this kill has to leave a whole body on the floor: no gib gate is asked,
	neither the score nor the kind's gibThreshold, and the kill takes the limb
	it struck or drops the body whole. evaluate asks it only of a body that can
	lose a limb, so the Boomer and the Bacteria Monster, which can only burst,
	go on popping by the two gates exactly as they did.

	── A BULLET THROUGH THE HEAD TAKES THE HEAD ────────────────────────────────
	At any range and however far past zero it went. A headshot multiplies a
	round by four, so on a 50-health Common it fills the overkill term by itself,
	and with the head's bonus and the contact bonus on top an AKM at eight studs
	scored 1.19 against the 1.15 a gib needs. In a playtest seven AKM headshots
	in nine burst the whole body and two took the head off, which made the kill
	this game is built around look like the one that is not aimed, and threw
	away the corpse it is meant to earn (GoreConfig.Corpse).

	Bullets only. A shotgun held to a face is the one gun that may still take
	everything, and a melee blow to the head keeps the rules it had.

	── A SHOTGUN BURSTS BODIES UP CLOSE AND NOWHERE ELSE ───────────────────────
	The same playtest: past 22 studs the pump still burst six kills in six, the
	overkill of a whole blast on top of its gibPower of 1.0 being enough without
	the contact bonus, where the Tactical and the M1014 burst none in seven. The
	line is a distance instead (ShotgunGibRange), near enough to see it happen.
	What a player learns is one line, "close enough and it comes apart", and it
	is true of every shotgun.
]]
local function leavesBody(ctx): boolean
	if ctx.damageType == DAMAGE.Bullet then
		return SCORING.BulletHeadshotsNeverGib and ctx.region == REGION.Head
	end
	return ctx.damageType == DAMAGE.Pellet
		and SCORING.ShotgunGibsOnlyUpClose
		and ctx.distance >= SCORING.ShotgunGibRange
end

--[[ A round that goes off is the explosion, its direct hit included. The RPG-7's hits
     as a bullet and kills a Common outright, and the blast that follows it skips the
     dead, so the one body a rocket struck in the chest was the one body it left whole,
     with everything around it in pieces. ]]
local function isExplosion(ctx, weapon): boolean
	return ctx.damageType == DAMAGE.Explosive
		or (weapon ~= nil and weapon.blastRadius ~= nil and weapon.blastDamage ~= nil)
end

--[[ And one that sets things alight is fire, whatever it is fired from: the
     Flamethrower's comes as pellets and the Flare Gun's as a bullet. ]]
local function isFire(ctx, weapon): boolean
	return ctx.damageType == DAMAGE.Fire or (weapon ~= nil and weapon.ignites == true)
end

--[[
	GoreConfig.Scoring's formula, verbatim:

	    score = overkillRatio * OverkillWeight        (ratio capped at
	          + weapon.gibPower * WeaponGibWeight      OverkillRatioCap)
	          + RegionBonus[region]
	          + ContactBonus            (when distance < ContactRange)

	`overkill` arrives from DamageService, and for a shotgun it is the whole
	blast's: every pellet of the trigger pull that went into this body, less the
	health it had when the blast began. It used to be the killing pellet's alone,
	1 to 19 on a Common, which is why close shotgun kills so seldom came apart.

	Everything after the arithmetic is a gate, in strict precedence order. The
	gates matter as much as the score: they are what keeps a Tank falling in one
	piece and a Boomer never doing so.

	AND ONE OF THE GATES IS NOT A GATE ON THE SCORE AT ALL. A kind's own
	gibThreshold bursts it on raw overkill whatever the formula said, which is
	how "this one always comes apart" gets written for a single archetype — and
	how a threshold set carelessly low overrules every term above it in silence.
	Read a gibThreshold against its kind's HEALTH and against the 4x head
	multiplier before believing it says what it means to.

	AND TWO KILLS NEVER REACH EITHER GIB GATE. A bullet through the head, and a
	shotgun blast from past ShotgunGibRange, have to leave a body behind when the
	body is one that can lose a limb: `leavesBody`, above, says why.

	The dismember gate additionally weights the weapon's `dismemberPower`, which
	GoreConfig's formula has no term for and which nothing was reading — see
	DISMEMBER_WEIGHT and CUT_PRECEDENCE above. A weapon that cuts far harder than
	it bursts is checked for a sever BEFORE the gib gates; everything else keeps
	GoreConfig's order exactly.
]]
function GoreService:evaluate(model: Model, ctx, overkill: number, maxHealth: number): (string, string?)
	if not GoreConfig.Enabled or not model then
		return LEVEL.None, nil
	end

	-- A survivor's corpse is a defibrillator target and a place their team
	-- remembers. It ragdolls and it bleeds, but it never comes apart, because a
	-- gibbed body is a teammate who cannot be brought back.
	local survivor = RigUtil.isSurvivor(model)
	local definition = InfectedConfig.get(model:GetAttribute(Attributes.Infected.Kind) or "")
	local weapon = if ctx.weaponId then WeaponConfig.get(ctx.weaponId) else nil

	--[[ Where bodies stay whole there is no roll at all. A melee weapon still has kills of its
	     own, a player's included; a boss is only pushed, as it always was. ]]
	if GoreConfig.staysWhole() then
		if isFire(ctx, weapon) then
			return (if survivor then LEVEL.None else LEVEL.Incinerate), nil
		end
		if weapon and weapon.class == "Melee" and not (definition and definition.isBoss) then
			ctx.melee = MeleeKills.whole(model, ctx, weapon, wayOf(ctx, RigUtil.getRoot(model)))
		end
		return LEVEL.None, nil
	end

	if survivor then
		return LEVEL.None, nil
	end

	--[[ Capped, and the cap is load-bearing rather than defensive. An uncapped
	     ratio on a 50-health Common is 0.9 to 6.6 for any headshot at all, which
	     swamps the weapon, the region and the range put together. See
	     GoreConfig.Scoring.OverkillRatioCap. ]]
	local overkillRatio = math.min(math.max(overkill, 0) / math.max(maxHealth, 1), SCORING.OverkillRatioCap)
	local score = overkillRatio * SCORING.OverkillWeight
	if weapon then
		score += weapon.gibPower * SCORING.WeaponGibWeight
	end
	score += SCORING.RegionBonus[ctx.region] or 0
	if ctx.distance < SCORING.ContactRange then
		score += SCORING.ContactBonus
	end

	-- The same score, plus what the weapon brings to a clean cut specifically.
	-- Only the dismember gate reads this; the gib gate keeps GoreConfig's formula
	-- untouched, so nothing here can make a body burst that would not have.
	local cutPreference = 0
	local dismemberScore = score
	if weapon then
		cutPreference = math.clamp(weapon.dismemberPower - weapon.gibPower, 0, 1)
		dismemberScore += weapon.dismemberPower * DISMEMBER_WEIGHT
	end

	-- Fire never gibs and never severs: a burned body has to stay recognisably
	-- a body, which is the whole reason Incinerate is its own gore level. This
	-- gate runs first so that even a body which cannot come apart still reads as
	-- having burned rather than as having simply fallen over.
	if isFire(ctx, weapon) then
		return (if SCORING.FireNeverGibs then LEVEL.Incinerate else LEVEL.Gib), nil
	end

	if self:_staysWhole(model) then
		return LEVEL.None, nil
	end

	--[[
		TWO QUESTIONS, AND THEY ARE NOT THE SAME QUESTION.

		May this body lose a limb, and may it burst? A Tank answers no to both —
		"a Tank falls in one piece; it earned that" — and for a long time one
		flag carried both answers, because the Tank was the case it was written
		against and the Tank does not care that they were conflated.

		The Boomer does. It answers NO to the first and emphatically YES to the
		second: taking an arm off a balloon is the wrong read every time, and
		popping it is the entire creature. Under the single flag the early return
		fired first, so the one infected whose identity is bursting was the only
		special in the game that could not, whatever its gibThreshold said, and
		three comments across two files described behaviour nothing produced.

		Both refusals still beat every other rule, ExplosiveAlwaysGibs included:
		a grenade under a Tank is a statement about the grenade, and the Tank is
		not listening.
	]]
	local mayCut = definition == nil or definition.dismemberable == true
	local mayBurst = definition == nil or definition.gibbable ~= false
	if not mayCut and not mayBurst then
		return LEVEL.None, nil
	end

	if isExplosion(ctx, weapon) and SCORING.ExplosiveAlwaysGibs and mayBurst then
		return LEVEL.Gib, nil
	end

	--[[ A melee weapon has kills of its own, and no roll. Not for a boss, which falls whole,
	     and not for a skin full of something, which bursts whatever it was hit with. ]]
	if mayCut and weapon and weapon.class == "Melee" then
		if definition and definition.isBoss then
			return LEVEL.None, nil
		end
		local _, motors = collectRig(model)
		local plan = MeleeKills.plan(model, ctx, weapon, wayOf(ctx, RigUtil.getRoot(model)), motors)
		ctx.melee = plan
		return (if #plan.cuts > 0 then LEVEL.Dismember else LEVEL.None), plan.cuts[1]
	end

	-- A cutting weapon takes the limb it struck instead of bursting the body,
	-- however far past zero the hit went — that is what "the machete takes heads
	-- off cleanly" has to mean, and it is why this sits ahead of both gib gates
	-- rather than after them. It can only ever fire on a region that has
	-- something to sever, so a chest hit still bursts, and the shotgun never
	-- reaches it at all.
	if
		mayCut
		and cutPreference >= CUT_PRECEDENCE - CUT_EPSILON
		and dismemberScore >= SCORING.DismemberScore
	then
		local part = self:_pickSeverablePart(model, ctx)
		if part then
			return LEVEL.Dismember, part
		end
	end

	-- gibThreshold is a SUFFICIENT condition, not an extra gate on the score:
	-- "overkill damage past which the body comes apart". Reading it as an extra
	-- AND would make the Boomer's threshold of 0 mean nothing, and the Boomer
	-- always coming apart is the joke that field was written for.
	--
	-- `leavesBody` stands in front of BOTH, because either one alone was enough
	-- to lose the corpse. A kill it holds back still has the dismember test
	-- below, so a headshot takes the head and a blast at range the arm it hit.
	local holdsTogether = mayCut and leavesBody(ctx)
	if
		mayBurst
		and not holdsTogether
		and (score >= SCORING.GibScore or (definition and overkill >= definition.gibThreshold))
	then
		return LEVEL.Gib, nil
	end

	if mayCut and dismemberScore >= SCORING.DismemberScore then
		local part = self:_pickSeverablePart(model, ctx)
		if part then
			return LEVEL.Dismember, part
		end
	end

	--[[ A blast in the chest from close by has nothing under it to take off, and a
	     body that only falls over says nothing about what hit it. An arm goes, the
	     one nearer to where it landed. ]]
	if holdsTogether and ctx.damageType == DAMAGE.Pellet and ctx.distance < SCORING.ContactRange then
		local part = self:_pickSeverablePart(model, { region = REGION.Arm, hitPosition = ctx.hitPosition })
		if part then
			return LEVEL.Dismember, part
		end
	end

	return LEVEL.None, nil
end

--[[ Which part actually comes off. The struck part is always the best answer —
     a player who shot a forearm expects to see that forearm leave. ]]
function GoreService:_pickSeverablePart(model: Model, ctx): string?
	local candidates = REGION_PARTS[ctx.region]
	if not candidates then
		return nil -- torso hits do not sever anything; they gib or they do not
	end

	local _, motors, children = collectRig(model)

	local hitPart = ctx.hitPart
	if hitPart and SEVERABLE[hitPart.Name] and motors[hitPart.Name] then
		return hitPart.Name
	end

	--[[ Otherwise the limb of the right region that is nearest to the hit: a round
	     through a sleeve that is a part of its own took the arm off the other side.
	     Half an arm only when it was clearly that half. ]]
	local at = ctx.hitPosition
	if at and at ~= Vector3.zero then
		local nearest: string? = nil
		local best = math.huge
		for _, name in candidates do
			local motor = motors[name]
			local limb = motor and children[motor]
			if limb then
				local far = (limb.Position - at).Magnitude
					+ (if string.find(name, "Lower", 1, true) then 0.5 else 0)
				if far < best then
					nearest, best = name, far
				end
			end
		end
		return nearest
	end

	-- And with no hit to go by, one this rig actually has, starting at a random
	-- index so that a horde does not always lose the same arm.
	local count = #candidates
	local start = random:NextInteger(1, count)
	for offset = 0, count - 1 do
		local name = candidates[(start + offset - 1) % count + 1]
		if motors[name] then
			return name
		end
	end
	return nil
end

--[[
	Whether nothing comes apart on this server: GoreConfig.Ceiling says so (Teen, Clean), or
	everybody here has GORE at OFF.

	Everybody, because it is one body and they all look at it. Somebody with GORE at
	OFF among people who want it still sees pieces, clean ones; that setting takes
	their own screen's blood away and not other people's.

	And whether `model` does, whatever anybody wants: one that is a single mesh round its
	bones (Shared/Util/BoneSkin) has nothing that could come off.
]]
function GoreService:_staysWhole(model: Model): boolean
	if GoreConfig.staysWhole() or BoneSkin.isWhole(model) then
		return true
	end
	local now = os.clock()
	if now >= self._askedAt + ASK_EVERY then
		self._askedAt = now
		local settings = Registry.find("SettingsStore")
		local players = Players:GetPlayers()
		local whole = #players > 0 and settings ~= nil
		if whole then
			for _, player in players do
				if settings:choiceOf(player, "gore") ~= "OFF" then
					whole = false
					break
				end
			end
		end
		self._whole = whole
	end
	return self._whole
end

-- ── what did it, and where ──────────────────────────────────────────────────

--[[ What killed it, in one word. How a burst flies starts from this here
     (GoreConfig.Tear), and what the blood looks like on every screen. ]]
local function causeOf(ctx, weapon): string
	if isFire(ctx, weapon) then
		return "Fire"
	elseif isExplosion(ctx, weapon) then
		return "Explosion"
	elseif ctx.damageType == DAMAGE.Melee or (weapon ~= nil and weapon.class == "Melee") then
		return if weapon and weapon.dismemberPower >= BLADE_CUTS then "Blade" else "Blunt"
	elseif ctx.damageType == DAMAGE.Pellet then
		return "Shotgun"
	elseif ctx.damageType == DAMAGE.Bullet then
		if weapon and weapon.gibPower <= 0 and weapon.dismemberPower <= 0 then
			return "Other" -- the Tesla Rifle's bolt makes no hole
		end
		-- No weapon is a turret, which is a machine gun on legs.
		return if weapon and weapon.dismemberPower < RIFLE_CUTS then "Small" else "Rifle"
	end
	return "Other"
end

local function torsoOf(model: Model): BasePart?
	for _, name in { "Torso", "UpperTorso", "LowerTorso" } do
		local part = model:FindFirstChild(name, true)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

--[[ The struck part's name, and where on it. Every screen finds the part by its name, so
     where that would lead to another one, to the root nobody sees or to a hat, it is said
     as a place on the head or the torso instead. ]]
local function struckAt(model: Model, ctx): (string?, Vector3?)
	local part = ctx.hitPart
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not part:IsDescendantOf(model) then
		return nil, nil
	end
	local at = if ctx.hitPosition ~= Vector3.zero then ctx.hitPosition else part.Position
	if
		part.Name == "HumanoidRootPart"
		or model:FindFirstChild(part.Name, true) ~= part
		or part:FindFirstAncestorWhichIsA("Accoutrement")
	then
		local head = if ctx.region == REGION.Head then model:FindFirstChild("Head", true) else nil
		part = if head and head:IsA("BasePart") then head else torsoOf(model)
		if not part then
			return nil, nil
		end
	end
	return part.Name, part.CFrame:PointToObjectSpace(at)
end

-- ── the kill ────────────────────────────────────────────────────────────────

local function newBody(model: Model): Body
	return {
		model = model,
		pieces = nil,
		trunk = nil,
		loose = {},
		cuts = {},
		limbs = {},
		sockets = {},
		carried = Vector3.zero,
		fell = false,
		popped = false,
		settled = false,
		protected = false,
		fellAt = 0,
		slackAt = math.huge,
		slack = 0,
		stillFor = 0,
		expiresAt = math.huge,
	}
end

--[[ Read once, when the first joint is about to go, and not a moment sooner: what is
     loose on the head is fastened to it by the reading, which would hold up a death
     clip that is still playing. ]]
local function piecesOf(body: Body): BodyPieces.Pieces
	local pieces = body.pieces
	if not pieces then
		pieces = BodyPieces.read(body.model)
		body.pieces = pieces
	end
	return pieces :: BodyPieces.Pieces
end

-- Whether this body is in GoreService's hands already.
function GoreService:has(model: Model): boolean
	return self._bodies[model] ~= nil
end

--[[
	Everything that happens to a body at the moment it stops working. Called by
	DamageService once per death, with the level already decided by evaluate. A `stray`
	is a death nobody aimed (see `start`), and nobody's screen freezes for it: a
	turret's owner is somewhere else, shooting at something else.
]]
function GoreService:processKill(model: Model, ctx, result, stray: boolean?)
	if not GoreConfig.Enabled or not model or not model.Parent then
		return
	end
	-- A corpse must never be worth gore twice. Two pellets from the same blast
	-- land on the same frame, and both of them resolve as kills.
	if self._bodies[model] then
		return
	end
	local body = newBody(model)
	self._bodies[model] = body

	ctx = ctx or Types.newDamageContext({ damageType = DAMAGE.Environment })
	local level = (result and result.goreLevel) or LEVEL.None
	local severed = result and result.severedPart

	-- The level normally arrives already decided by evaluate, but DamageService
	-- independently force-sets Gib for every explosive kill as a backstop. That
	-- would beat InfectedConfig.dismemberable, so the rule is re-checked on the
	-- way in: whoever names the level, a body that cannot come apart does not.
	--[[ Each level against its OWN flag, the way evaluate reads them. One test
	     on `dismemberable` used to cover both, so the Boomer and the Bacteria
	     Monster (dismemberable false, gibbable true) had every burst turned
	     back into a plain fall here, after evaluate had decided they popped. ]]
	local kind = model:GetAttribute(Attributes.Infected.Kind)
	local archetype = InfectedConfig.get(kind or "")
	-- Asked to burst, and staying whole: it is thrown as hard as one that would have.
	local heavy = GoreConfig.staysWhole() and level == LEVEL.Gib
	if level == LEVEL.Gib or level == LEVEL.Dismember then
		-- A player's never does, whatever the ceiling: it is their own avatar.
		local may = archetype == nil and not RigUtil.isSurvivor(model)
			or archetype ~= nil
				and (if level == LEVEL.Gib
					then archetype.gibbable ~= false
					else archetype.dismemberable == true)
		if not may or self:_staysWhole(model) then
			level = LEVEL.None
			severed = nil
		end
	end

	-- RigUtil.isAlive gates on this attribute, so a body that reaches here
	-- without it would keep absorbing bullets and producing more gore. The
	-- owning service normally sets it first; this is the belt to that braces.
	if
		kind ~= nil
		and model:GetAttribute(Attributes.Infected.IsDead) ~= true
		and RigUtil.isInfected(model)
	then
		model:SetAttribute(Attributes.Infected.IsDead, true)
	end

	local root = RigUtil.getRoot(model)
	local position = if ctx.hitPosition ~= Vector3.zero
		then ctx.hitPosition
		else (root and root.Position or Vector3.zero)
	local weapon = if ctx.weaponId then WeaponConfig.get(ctx.weaponId) else nil
	local cause = causeOf(ctx, weapon)
	local direction = wayOf(ctx, root)
	local normal = unitOr(ctx.hitNormal, -direction)
	-- Before anything moves: the struck part is about to be somewhere else.
	local part, offset = struckAt(model, ctx)

	-- With no weapon it is a turret, a blast, fire, a fall or a special's claws. The
	-- last three crumple where they stand, which is correct: nothing pushed them.
	local push = if weapon then weapon.knockback else FALL.Unarmed[ctx.damageType] or 0
	if cause == "Fire" then
		push = 0
	end

	--[[
		The death clip gets the body first, and the ragdoll waits for it. Off unless
		GoreConfig.DeathAnimation says otherwise.

		InfectedService starts the clip in _retire, which runs off Humanoid.Died
		and therefore BEFORE this — and writes how long it runs. Ragdolling now
		would disable every Motor6D the clip is driving and the animation would
		be replaced by a sack falling over on the frame it started.

		Only for a tidy death. A body coming apart at the shoulder, bursting, or
		burning does not first perform a clean collapse, so those ragdoll on the
		same frame they always did.

		Capped, and the cap is the point: a clip that is long, mis-authored, or
		reporting a nonsense length must never leave a body standing there. Past
		the cap the ragdoll happens whatever the animation thinks.
	]]
	local hold = 0
	if level == LEVEL.None and DEATH_ANIM.Enabled then
		hold = math.clamp(
			tonumber(model:GetAttribute(Attributes.Infected.DeathHold)) or 0,
			0,
			DEATH_ANIM.MaxHold
		)
	end

	--[[ What a melee weapon does to it (MeleeKills), unless something above it has said
	     otherwise since: SAVAGE bursts a body whatever it was hit with. ]]
	local plan: MeleeKills.Plan? = if level ~= LEVEL.Gib then ctx.melee else nil
	if plan == nil then
		ctx.melee = nil
	end
	local gone: { BasePart }? = nil

	local fling: Fling? = nil
	if GoreConfig.staysWhole() then
		fling, heavy = self:_flingFor(model, ctx, cause, plan, direction, push, position, heavy)
	end

	local applied = 0
	if GoreConfig.staysWhole() and hold <= 0 then
		applied = self:_topple(model, direction * push, ctx.region, position, fling)
	elseif hold > 0 then
		--[[ No impulse on a held ragdoll. The knockback is the body's REACTION to
		     being shot, and the clip is already performing one — applying it a
		     second later would jerk a corpse that had finished falling. ]]
		task.delay(hold, function()
			if model.Parent then
				self:ragdoll(model, nil, ctx.region, { lies = true })
			end
		end)
	elseif level == LEVEL.Gib then
		applied = self:gib(model, direction, cause, ctx)
	elseif plan then
		applied, gone = self:_melee(body, plan, if level == LEVEL.Dismember then plan.cuts else EMPTY_LIST, {
			at = position,
			way = direction,
			push = push,
			region = ctx.region,
		})
		if #body.cuts == 0 then
			level = LEVEL.None
		end
	else
		if level == LEVEL.Dismember then
			severed = severed or self:_pickSeverablePart(model, ctx)
		end
		applied = self:ragdoll(model, direction * push, ctx.region, {
			at = position,
			cuts = if severed then { severed } else nil,
		})
		if severed and body.limbs[severed] then
			self:_throwLimb(body, severed, direction, push)
		elseif level == LEVEL.Dismember then
			level = LEVEL.None
		end
	end

	-- What became of it, for whoever asked for something else.
	if result then
		result.goreLevel = level
		result.severedPart = if level == LEVEL.Dismember then body.cuts[1] else nil
	end

	self:_sound(body, level, position, hold, plan)

	-- The one event this death gets.
	self:_emit({
		model = model,
		level = level,
		cause = cause,
		cuts = body.cuts,
		part = part,
		offset = offset,
		position = position,
		normal = normal,
		direction = direction,
		force = applied,
		scale = BLOOD_SCALE[level] or 1,
		seed = random:NextInteger(1, 2 ^ 31 - 1),
		count = if level == LEVEL.Gib then random:NextInteger(GIBS.CountMin, GIBS.CountMax) else nil,
		decal = self:_rollDecal(BLOOD.DecalChanceOnKill),
		kill = true,
		hitStop = if stray then 0 else self:_hitStopFor(level, ctx, heavy),
		head = if ctx.region == REGION.Head then true else nil,
		heavy = if heavy then true else nil,
		melee = if plan
			then { kind = plan.kind, across = plan.across, finisher = plan.finisher, gone = gone }
			else nil,
		timeScale = HITSTOP.TimeScale,
		attacker = ctx.attacker,
	}, PRIORITY_KILL)
end

--[[ A death DamageService never heard of (see `start`). Rolled like any other, with
     nothing to spare past zero, because nobody said how hard it was. ]]
function GoreService:_takeStray(model: Model, ctx: any)
	if self._bodies[model] or not GoreConfig.Enabled or not model.Parent then
		return
	end
	local context = if typeof(ctx) == "table"
		then ctx
		else Types.newDamageContext({ damageType = DAMAGE.Environment })
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local level, severed = self:evaluate(model, context, 0, if humanoid then humanoid.MaxHealth else 1)
	self:processKill(model, context, { goreLevel = level, severedPart = severed }, true)
end

--[[ Which freeze this kill earns. Gib beats headshot beats plain kill; the
     numbers themselves are GoreConfig.HitStop's and are not negotiable here. ]]
function GoreService:_hitStopFor(level: string, ctx, heavy: boolean): number
	if not HITSTOP.Enabled then
		return 0
	end
	if level == LEVEL.Gib or heavy or (ctx.melee and ctx.melee.finisher) then
		return HITSTOP.GibSeconds
	end
	if ctx.melee and (level == LEVEL.Dismember or GoreConfig.staysWhole()) then
		return HITSTOP.HeadshotKillSeconds
	end
	if ctx.region == REGION.Head then
		return HITSTOP.HeadshotKillSeconds
	end
	return HITSTOP.KillSeconds
end

--[[ What it sounds like: the cut or the burst at once where it happens, and the body
     when it reaches the floor, which is a moment later and somewhere else. ]]
function GoreService:_sound(
	body: Body,
	level: string,
	position: Vector3,
	hold: number,
	plan: MeleeKills.Plan?
)
	local audio = Registry.find("AudioService")
	if not audio then
		return
	end
	if GoreConfig.staysWhole() then
		-- Nothing is cut and nothing bursts: the blow has been heard, and what is left is the fall.
	elseif level == LEVEL.Gib then
		audio:playAt(AudioConfig.Gore.Gib, position)
	elseif plan and plan.kind ~= "Cut" then
		if plan.kind == "Snap" or plan.kind == "Burst" or plan.kind == "Fold" then
			audio:playAt(AudioConfig.Gore.Crush, position)
		else
			audio:playAt(AudioConfig.Gore.Slice, position)
		end
	elseif plan and level == LEVEL.Dismember and body.cuts[1] ~= "Head" then
		audio:playAt(AudioConfig.Gore.Slice, position)
	elseif level == LEVEL.Dismember then
		audio:playAt(
			if body.cuts[1] == "Head" then AudioConfig.Gore.Decapitate else AudioConfig.Gore.Dismember,
			position
		)
	end
	local function lands(after: number, sound: any, part: BasePart?)
		if part then
			task.delay(after, function()
				if part.Parent then
					audio:playAt(sound, part.Position)
				end
			end)
		end
	end
	if not body.popped then
		lands(hold + BODY_LANDS, AudioConfig.Gore.BodyFall, body.trunk or RigUtil.getRoot(body.model))
	end
	local limb = if body.cuts[1] then body.model:FindFirstChild(body.cuts[1], true) else nil
	if limb and limb:IsA("BasePart") then
		lands(LIMB_LANDS, AudioConfig.Gore.Squelch, limb)
	end
end

-- ── a body falls ────────────────────────────────────────────────────────────

--[[ Lets a Humanoid go. Every one of these matters: one left enabled will fight the
     constraints, try to stand its corpse back up, and keep playing the walk animation
     on a body lying face down. ]]
local function letGo(model: Model): Humanoid?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Running, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			track:Stop(0)
		end
	end
	return humanoid
end

--[[ A limited ball socket between two attachments, with the limits this file
     tunes for that joint's name. ]]
local function buildSocket(
	jointName: string,
	a0: Attachment,
	a1: Attachment,
	parent: BasePart
): BallSocketConstraint
	local limit = JOINT_LIMITS[jointName] or DEFAULT_JOINT_LIMIT
	local socket = Instance.new("BallSocketConstraint")
	socket.Name = "FL_Ragdoll"
	socket.Attachment0 = a0
	socket.Attachment1 = a1
	socket.LimitsEnabled = true
	socket.TwistLimitsEnabled = true
	socket.UpperAngle = limit.upper
	socket.TwistLowerAngle = limit.twistLow
	socket.TwistUpperAngle = limit.twistHigh
	socket.Parent = parent
	return socket
end

--[[
	One Motor6D becomes one BallSocketConstraint at exactly the same place. The
	attachments are built from C0/C1 so the joint sits where the rig's author
	put it, whatever the rig type or scale.

	The motor is DISABLED rather than destroyed. It stops holding its joint exactly as
	a destroyed one would, and leaves the door open to un-ragdolling a body later —
	which RigUtil's comments assume is possible.
]]
local function replaceMotor(motor: Motor6D, child: BasePart, jointName: string): BallSocketConstraint?
	local part0, part1 = motor.Part0, motor.Part1
	if not part0 or not part1 then
		return nil
	end

	local a0 = Instance.new("Attachment")
	a0.Name = "FL_RagdollA0"
	a0.CFrame = motor.C0
	a0.Parent = part0

	local a1 = Instance.new("Attachment")
	a1.Name = "FL_RagdollA1"
	a1.CFrame = motor.C1
	a1.Parent = part1

	-- Parented to the CHILD part so that whatever takes the limb takes its joint with
	-- it. On a backwards-wired rig that is Part0, not Part1 — leaving the socket on
	-- the torso is a constraint that outlives the limb it was holding.
	local socket = buildSocket(jointName, a0, a1, child)

	motor.Enabled = false
	return socket
end

--[[ The same for one joint of a newer avatar: its AnimationConstraint lets go, and the socket
     Roblox put beside it holds the limb. One is built only where there is none. ]]
local function freeUpgraded(model: Model, joint: AnimationConstraint, child: BasePart): BallSocketConstraint?
	local a0, a1 = joint.Attachment0, joint.Attachment1
	if not a0 or not a1 then
		return nil
	end
	joint.Enabled = false
	for _, other in model:GetDescendants() do
		if other:IsA("BallSocketConstraint") and other.Attachment0 and other.Attachment1 then
			local p, q = other.Attachment0.Parent, other.Attachment1.Parent
			if (p == a0.Parent and q == a1.Parent) or (p == a1.Parent and q == a0.Parent) then
				other.Enabled = true
				return other
			end
		end
	end
	return buildSocket(JOINT_OF[child.Name] or joint.Name, a0, a1, child)
end

--[[
	How the shot turns the body: what of its push went in at `at` (FALL.Spot) works on
	the body round its middle, as it would on anything that heavy and that long.

	Worked out for the whole body and given to every piece, rather than pushed into the
	part that was hit. That part is loose by now, and all of it would go into a leg torn
	from under the body and not into the body.
]]
local function turnFrom(
	pieces: BodyPieces.Pieces,
	centre: Vector3,
	mass: number,
	at: Vector3?,
	way: Vector3,
	speed: number
): Vector3
	if not at then
		return Vector3.zero
	end
	local push = (at - centre):Cross(way) * (math.min(speed * 0.6, FALL.Spot) * mass)
	if push.Magnitude < 1e-3 then
		return Vector3.zero
	end
	local axis = push.Unit
	local inertia = 0
	for _, part in pieces.parts do
		local arm = part.Position - centre
		local along = arm:Dot(axis)
		local size = part.Size
		-- As far out as it is, and as big as it is round its own middle.
		inertia += part:GetMass() * (arm:Dot(arm) - along * along + size:Dot(size) / 18)
	end
	return axis * math.min(push.Magnitude / math.max(inertia, 0.01), TURN_MAX)
end

--[[
	Turns a rig into a corpse and returns the launch speed actually applied.

	`impulse` is which way it was pushed, as long as the weapon's knockback. `region` is
	the hit region the kill landed on, and the only thing it decides is how long the
	body stays — see GoreConfig.Corpse. `hit` is the rest of the shot: `at`, where it
	landed; `cuts`, the limbs it takes off; `stiff`, for a body that is to fall in one
	piece (see `gib`); `lies`, for one that is on the floor already; and `fling`, how one
	that stays whole is thrown, instead of the push. All optional,
	because plenty of callers ragdoll a body no shot was responsible for.
]]
function GoreService:ragdoll(
	model: Model,
	impulse: Vector3?,
	region: string?,
	hit: {
		at: Vector3?,
		cuts: { string }?,
		stiff: boolean?,
		lies: boolean?,
		fling: Fling?,
	}?
): number
	if not model or not model.Parent then
		return 0
	end
	local avatar = RigUtil.isSurvivor(model)
	-- In EVERY MAN FOR THEMSELVES nobody comes back for a body, and a player's falls, lies
	-- there and is counted like any other.
	if avatar and not Rivals.isOn() then
		return self:_ragdollSurvivor(model, impulse)
	end
	local body = self._bodies[model]
	if not body then
		body = newBody(model)
		self._bodies[model] = body
	elseif body.fell then
		return 0
	end
	body.fell = true

	--[[ Here a limb is let go, whoever asks and why, so here it is refused. What a blast of
	     Roblox's own has broken is put together first: it is read as it is found. ]]
	local whole = GoreConfig.staysWhole() or BoneSkin.isWhole(model)
	if whole then
		BodyPieces.mend(model)
	end
	local pieces = piecesOf(body)
	local trunk = pieces.trunk
	local root = pieces.root
	body.trunk = trunk
	--[[ What it was doing when it died. Held to what a body may be thrown at: a blast of
	     Roblox's own has thrown it already, and out of the map. ]]
	local carried = if trunk then trunk.AssemblyLinearVelocity else Vector3.zero
	local fast = flat(carried).Magnitude
	if fast > FALL.MaxSpeed then
		carried = flat(carried) * (FALL.MaxSpeed / fast) + Vector3.yAxis * math.min(carried.Y, FALL.MaxSpeed)
	end

	local humanoid = letGo(model)

	-- What comes off first, while the joints still say where it was. And what had come
	-- off before it got here.
	for _, name in pieces.off do
		body.limbs[name] = BodyPieces.below(pieces, pieces.bones[name])
		table.insert(body.cuts, name)
	end
	for _, name in if whole then EMPTY_LIST else hit and hit.cuts or EMPTY_LIST do
		local inside = BodyPieces.cut(pieces, name)
		if inside then
			body.limbs[name] = inside
			table.insert(body.cuts, name)
		end
	end
	local limp = not (hit and hit.stiff)
	BodyPieces.hold(pieces, limp)
	if limp then
		BodyPieces.goLimp(pieces, function(motor: Motor6D, bone: BasePart)
			local socket = if motor:IsA("AnimationConstraint")
				then freeUpgraded(model, motor, bone)
				else replaceMotor(motor, bone, JOINT_OF[bone.Name] or motor.Name)
			if socket then
				table.insert(body.sockets, socket)
			end
		end)

		--[[ A rig that yielded no constraints cannot ragdoll — there is nothing to
		     bend. It stays one rigid slab and tips over as a statue, which is exactly
		     what "they don't ragdoll" looks like.

		     This used to fail in complete silence. PlaceholderFactory audits every
		     rig's joints when it prepares the template and says so loudly, but that
		     check runs once per KIND at boot. Warned once per kind, because the
		     alternative is one line per corpse for the rest of the round. ]]
		if #body.sockets == 0 and #body.cuts == 0 and #pieces.off == 0 then
			local rigKind = tostring(model:GetAttribute(Attributes.Infected.Kind) or model.Name)
			warnOnce(
				"noragdoll:" .. rigKind,
				string.format(
					"%s produced no ragdoll joints, so its corpses stay rigid. Every Motor6D on the "
						.. "rig was either absent, missing a Part0/Part1, or on the root. "
						.. "Check the rig has Motor6Ds joining its limbs to the torso.",
					rigKind
				)
			)
		end
	end

	--[[ Corpses must never block a doorway, answer a raycast meant for a live target, or
	     shove a survivor off a ledge: the Debris group stops them colliding with
	     survivors, infected, gibs and each other, and leaves the floor. What it wears
	     goes with it, and a hat on a dead zombie stopped rounds like a live one's. ]]
	for _, part in pieces.worn do
		part.Anchored = false
		part.CollisionGroup = "Debris"
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	end
	--[[ And its own parts weigh again, the root too: a living rig is Massless in all but
	     that one, and an arm that weighs nothing is thrown by nothing. ]]
	local mass = 0
	local centre = Vector3.zero
	for _, part in pieces.parts do
		part.Anchored = false
		part.CollisionGroup = "Debris"
		part.CanCollide = part ~= root
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = false
		part.CustomPhysicalProperties = FLESH
		local weight = part:GetMass()
		mass += weight
		centre += part.Position * weight
	end
	mass = math.max(mass, 0.01)
	centre /= mass

	--[[ The state machine is off for good, and before the pieces are thrown. While it
	     runs it sets which parts are solid, every step: the arms and legs of a body it
	     still held went through the floor as soon as they had been made solid. Nothing
	     in a ragdoll needs it, because constraints do the falling. ]]
	if humanoid then
		humanoid.EvaluateStateMachine = false
		if avatar then
			-- Roblox would go on writing the name over it once it is nobody's.
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end

	body.loose = BodyPieces.loosePieces(pieces, limp)
	local speed = 0
	local thrown = Vector3.zero
	local turn = Vector3.zero
	local fling = hit and hit.fling
	if fling then
		thrown, turn = self:_flung(fling, centre, mass)
		speed = thrown.Magnitude
		carried = Vector3.new(
			carried.X * FALL.Keep,
			if carried.Y > 0 then carried.Y * FALL.Keep else carried.Y,
			carried.Z * FALL.Keep
		)
	elseif impulse and impulse.Magnitude > 0 then
		-- Mass decides how much of the weapon's knockback the body actually takes: a
		-- Common and a Charger have to answer the same shot differently.
		speed = math.min(impulse.Magnitude * (REFERENCE_BODY_MASS / mass), FALL.MaxSpeed)
		-- Down is the floor's, which gives nothing back: a zombie shot from above
		-- would only be pressed against it.
		local way = impulse.Unit
		way = Vector3.new(way.X, math.max(way.Y, 0) + FALL.Lift, way.Z)
		thrown = way * speed
		-- And only a share of the run it was in goes on. Falling goes on.
		carried = Vector3.new(
			carried.X * FALL.Keep,
			if carried.Y > 0 then carried.Y * FALL.Keep else carried.Y,
			carried.Z * FALL.Keep
		)
		turn = turnFrom(pieces, centre, mass, hit and hit.at, way, speed)
	end
	body.carried = carried

	local size = (mass / REFERENCE_BODY_MASS) ^ (1 / 3)
	local pace = flat(carried + thrown).Magnitude
	if pace < TIP_BELOW and not (hit and hit.lies) then
		-- Over its own feet, and the way it was going if it was going anywhere.
		local over = unitOr(flat(carried + thrown), unitOr(flat(randomSpin(1)), Vector3.xAxis))
		local tip = Vector3.yAxis:Cross(over) * (TIP * (1 - pace / TIP_BELOW) / math.sqrt(size))
		turn += tip
		thrown += tip:Cross(Vector3.yAxis * (HIPS * size))
	end

	--[[ The whole of it moves as one thing in the first instant, whatever has just come
	     loose: one speed, and a turn round the middle of the body. Handing each piece
	     its share of that is what stops a corpse tearing itself inside out on the frame
	     it dies. ]]
	for _, top in body.loose do
		--[[ The server works out every piece itself. Left alone, a loose part near a
		     player goes to that player's device to simulate, and a tablet would be
		     moving the bodies as well as drawing them. ]]
		pcall(top.SetNetworkOwner, top, nil)
		top.AssemblyLinearVelocity = carried + thrown + turn:Cross(top.AssemblyCenterOfMass - centre)
		top.AssemblyAngularVelocity = turn
	end

	local stiffness = math.max(mass / REFERENCE_BODY_MASS, 0.2)
	for _, socket in body.sockets do
		-- A headshot cuts the strings: nothing holds it up for that first moment.
		socket.MaxFrictionTorque = (if fling and fling.head then FALL.JointSlack else FALL.JointFriction)
			* stiffness
	end
	if fling and fling.head then
		self:_snapHead(body, pieces, fling.way)
	end

	local definition = InfectedConfig.get(model:GetAttribute(Attributes.Infected.Kind) or "")
	local base = if definition then definition.corpseLifetime else FALLBACK_CORPSE_LIFETIME
	--[[ A headshot body lies there longer. GoreConfig owns the rule because
	     InfectedService's fallback Debris timer has to reach the same answer —
	     two timers watch every corpse and the shorter one wins. ]]
	local lifetime = GoreConfig.corpseLifetime(base, region)
	--[[ Every headshot body, not only the ones the floor actually lengthened. The
	     Tank already lies there for 60, so the clock does nothing for it — but
	     how full the floor is really decides how long a body lasts during a horde, and
	     a Tank you put down with a headshot is the single corpse most worth
	     keeping. ]]
	body.protected = region == REGION.Head

	local now = os.clock()
	body.fellAt = now
	body.slackAt = now + FALL.SlackAfter
	body.slack = FALL.JointSlack * stiffness
	body.expiresAt = now + lifetime
	table.insert(self._ragdolls, body)
	Debris:AddItem(model, lifetime + LEAVING.Patience + LEAVING.Gone + DEBRIS_GRACE)

	return speed
end

-- ── staying whole ───────────────────────────────────────────────────────────

local function mixed(from: number, to: number, share: number): number
	return from + (to - from) * share
end

--[[
	How a body that stays whole is thrown, by what killed it, and whether that is the heavy
	kind. Nil for a boss and for a death that nothing pushed (fire, a fall, claws): those go
	down as they always have.

	`heavy` on the way in is a kill that was to burst it, whatever the weapon: SAVAGE's.
]]
function GoreService:_flingFor(
	model: Model,
	ctx: any,
	cause: string,
	plan: MeleeKills.Plan?,
	direction: Vector3,
	push: number,
	at: Vector3,
	heavy: boolean
): (Fling?, boolean)
	local definition = InfectedConfig.get(model:GetAttribute(Attributes.Infected.Kind) or "")
	if cause == "Fire" or push <= 0 or (definition and definition.isBoss) then
		return nil, false
	end
	local root = RigUtil.getRoot(model)
	local way = unitOr(flat(direction), unitOr(flat(randomSpin(1)), Vector3.xAxis))
	local head = ctx.region == REGION.Head
	local scale = if plan and plan.finisher then THROW.Finisher else 1
	if plan and heavy then
		scale = THROW.Savage
	end

	local row: GoreConfig.Throw
	-- 1 or -1: which way about its own height.
	local side = if random:NextNumber() < 0.5 then -1 else 1
	if plan and plan.kind == "Smash" then
		row = THROW.Blunt
		way = unitOr(way * MELEE.Along + plan.across * MELEE.Aside, way)
		heavy = true
	elseif plan then
		row = if plan.kind == "Jab" then THROW.Stab else THROW.Blade
		-- The near side of it goes with the blade.
		side = if way:Cross(plan.across).Y > 0 then -1 else 1
		heavy = heavy or plan.finisher
	elseif cause == "Explosion" then
		row = THROW.Explosion
		heavy = true
	elseif heavy then
		row = THROW.Near
	elseif cause == "Shotgun" and ctx.distance < SCORING.ShotgunGibRange then
		row = THROW.Near
		heavy = true
	elseif head then
		row = THROW.Head
	elseif cause == "Shotgun" then
		row = THROW.Far
	else
		row = if cause == "Small" then THROW.Small else THROW.Rifle
	end

	if root and row.Push then
		-- The side it went in at is pushed back, and dead center is either.
		local turns = (at - root.Position):Cross(way).Y
		if math.abs(turns) > 0.1 then
			side = math.sign(turns)
		end
	end
	local out = row.Out or math.clamp(push, (row.Push :: { number })[1], (row.Push :: { number })[2])
	local up, over = row.Up, row.Over
	if row == THROW.Near and ctx.distance > SCORING.ShotgunGibRange * 0.5 then
		-- Heels over head at the closest, and less of it with every step back.
		local share = math.clamp(ctx.distance / SCORING.ShotgunGibRange - 0.5, 0, 0.5)
		out, up, over =
			mixed(out, THROW.Far.Out :: number, share),
			mixed(up, THROW.Far.Up, share),
			mixed(over, THROW.Far.Over, share)
	end
	return {
		way = way,
		out = out * scale,
		up = up * scale,
		over = over * scale,
		round = row.Round * side * scale,
		head = head and not heavy and (plan == nil or plan.kind ~= "Smash"),
	},
		heavy
end

--[[
	The speed and the turn a fling comes to for a body of that weight, where it stands.

	What it may not do is leave the room: up no further than there is air over it, and not
	over a wall that it would hit lower down. The rays go by the rules of a dead body, so
	they stop on what would stop it.
]]
local flightRay = RaycastParams.new()
flightRay.CollisionGroup = "Debris"
flightRay.IgnoreWater = true

function GoreService:_flung(fling: Fling, centre: Vector3, mass: number): (Vector3, Vector3)
	local share = math.clamp(REFERENCE_BODY_MASS / mass, 0.1, 1.15)
	local gravity = math.max(Workspace.Gravity, 1)
	local out = math.min(fling.out * share, FALL.MaxSpeed)
	local rise = math.min((fling.up * share) ^ 2 / (2 * gravity), THROW.MaxRise)
	if rise > 0.5 then
		local over = Workspace:Raycast(centre, Vector3.yAxis * (rise + THROW.Overhead), flightRay)
		if over then
			rise = math.max(over.Distance - THROW.Overhead, 0)
		end
	end
	local up = math.sqrt(2 * gravity * rise)
	if up > THROW.LowWall then
		-- As far as it flies, and the length of a body.
		local far = fling.way * (out * (2 * up / gravity + 0.2) + 2)
		local low = Workspace:Raycast(centre, far, flightRay)
		if low and not Workspace:Raycast(centre + Vector3.yAxis * (rise + 2), far, flightRay) then
			up = THROW.LowWall
		end
	end
	-- A heavy one turns less too, though not as much less.
	local eased = math.sqrt(share)
	return fling.way * out + Vector3.yAxis * up,
		Vector3.yAxis:Cross(fling.way) * (fling.over * eased) + Vector3.yAxis * (fling.round * eased)
end

--[[ Lets it go, in one piece. In a crowd it does not bend either: the budget for what moves
     is the same one a burst has (see `gib`), and one that cannot bend has to be tipped. ]]
function GoreService:_topple(
	model: Model,
	impulse: Vector3,
	region: string?,
	at: Vector3,
	fling: Fling?
): number
	local crowded = self:_countMoving() >= BUDGET.MaxMovingPieces
	if crowded and fling then
		fling.over = math.max(fling.over, TOPPLE)
		fling.head = false
	end
	return self:ragdoll(model, impulse, region, { at = at, stiff = crowded and fling ~= nil, fling = fling })
end

-- A headshot: the head goes back the way the round went, with nothing in the neck to stop it early.
function GoreService:_snapHead(body: Body, pieces: BodyPieces.Pieces, way: Vector3)
	local head = pieces.bones.Head
	if not head or not table.find(body.loose, head) then
		return
	end
	for _, socket in body.sockets do
		if socket.Parent == head then
			socket.UpperAngle = THROW.SnapAngle
			socket.MaxFrictionTorque = 0
		end
	end
	head.AssemblyAngularVelocity += Vector3.yAxis:Cross(way) * THROW.Snap
end

-- What a blast of Roblox's own has broken within reach of it, the living and the dead.
function GoreService:_mendRound(at: Vector3, reach: number)
	local function mend(model: Model?, limp: boolean)
		local root = if model then RigUtil.getRoot(model) else nil
		if model and root and (root.Position - at).Magnitude <= reach then
			BodyPieces.mend(model, limp)
		end
	end
	local infected = Registry.find("InfectedService")
	if infected then
		for _, model in infected:getAlive() do
			mend(model, false)
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character and not table.find(self._survivorBodies, character) then
			mend(character, false)
		end
	end
	for _, body in self._ragdolls do
		if not body.settled then
			mend(body.model, true)
		end
	end
end

-- Whoever makes a body says so, for the day a blast takes its joints (BodyPieces.remember).
function GoreService:remember(model: Model)
	if GoreConfig.staysWhole() or BoneSkin.isWhole(model) then
		BodyPieces.remember(model)
	end
end

-- ── coming apart ────────────────────────────────────────────────────────────

--[[ A spin for a piece of that size, any way at all or more or less about `axis`. A
     boss's arm turned as fast as a Common's has its hand going at ninety studs a
     second. ]]
local function spinFor(piece: BasePart, magnitude: number, axis: Vector3?): Vector3
	local way = if axis then unitOr(axis + randomSpin(0.4), axis) else randomSpin(1)
	return way * (magnitude * math.min(1, COMMON_LIMB / math.max(piece.Size.Magnitude, 0.1)))
end

--[[ Throws what has come off, the forearm and the hand with the arm, as one thing. ]]
local function throwPiece(body: Body, inside: { [BasePart]: boolean }, velocity: Vector3, spin: Vector3)
	local middle: Vector3? = nil
	for _, top in body.loose do
		if inside[top] then
			middle = middle or top.AssemblyCenterOfMass
			top.AssemblyLinearVelocity = velocity + spin:Cross(top.AssemblyCenterOfMass - (middle :: Vector3))
			top.AssemblyAngularVelocity = spin
		end
	end
end

--[[ To one side of a shot that goes `along`: the side this piece was on, and either for
     one that was in the middle, as a head is. The body goes down along the shot, and a
     head thrown the same way lay inside the chest it came off, more often than not. ]]
local function sideOf(limb: BasePart, trunk: BasePart, along: Vector3): Vector3
	local out = flat(limb.Position - trunk.Position)
	if along == Vector3.zero then
		return unitOr(out, unitOr(flat(randomSpin(1)), Vector3.xAxis))
	end
	local side = Vector3.yAxis:Cross(along)
	local on = side:Dot(out)
	if math.abs(on) < IN_THE_MIDDLE then
		on = random:NextNumber(-1, 1)
	end
	return if on < 0 then -side else side
end

--[[ One limb leaves a body that stays whole otherwise: down the shot, out to the side,
     and up, so that it lands beside it and not across the street. `toward` is the side, for
     what a blade took along. ]]
function GoreService:_throwLimb(body: Body, name: string, direction: Vector3, push: number, toward: Vector3?)
	local limb = piecesOf(body).bones[name]
	local trunk = body.trunk
	if not limb or not trunk then
		return
	end
	local along = unitOr(flat(direction), Vector3.zero)
	local aside = toward or sideOf(limb, trunk, along)
	local speed = math.clamp(push, LIMBS.LimbImpulse, LIMBS.LimbImpulseMax)
	throwPiece(
		body,
		body.limbs[name],
		body.carried
			+ (along * LIMBS.LimbAlong + aside * LIMBS.LimbAside + Vector3.yAxis * LIMBS.LimbUp) * speed,
		spinFor(limb, LIMBS.LimbSpin)
	)
end

--[[
	A melee weapon's kill (MeleeKills says which). Returns the launch speed, and the parts a
	burst head was made of: each screen that shows gore hides those and puts meat in their
	place, and one with GORE at OFF keeps a head that has only snapped round.

	A crowd's kills are not worth hundreds of loose pieces: past the budget one cut is made
	and the rest of the body goes over in one, as in `gib`.
]]
function GoreService:_melee(
	body: Body,
	plan: MeleeKills.Plan,
	cuts: { string },
	blow: { at: Vector3, way: Vector3, push: number, region: string }
): (number, { BasePart }?)
	local model = body.model
	if GoreConfig.staysWhole() then
		return self:ragdoll(model, blow.way * blow.push, blow.region, { at = blow.at }), nil
	end
	local pieces = piecesOf(body)
	local across = plan.across
	local along = unitOr(flat(blow.way), Vector3.zero)
	local crowded = self:_countMoving() >= BUDGET.MaxMovingPieces

	local taken: { string } = {}
	local waist = if plan.halves then BodyPieces.waist(pieces) else nil
	for _, name in if waist and #cuts > 0 then { waist } else cuts do
		if #taken == 0 or not crowded then
			table.insert(taken, name)
		end
	end

	local gone: { BasePart }? = nil
	if plan.kind == "Burst" and pieces.bones.Head and not self:_staysWhole(model) then
		BodyPieces.mark(pieces, "Head")
		gone = BodyPieces.partsOf(pieces, { [pieces.bones.Head] = true })
	end

	-- A blunt one throws the body the way the swing went; the others only push it over.
	local way, push = blow.way, blow.push
	if plan.kind == "Cut" or plan.kind == "Throat" or plan.kind == "Stab" then
		push *= MELEE.EdgePush
	else
		way = unitOr(along * MELEE.Along + across * MELEE.Aside, along)
	end
	local speed =
		self:ragdoll(model, way * push, blow.region, { at = blow.at, cuts = taken, stiff = crowded })
	local trunk = body.trunk
	if not trunk then
		return speed, gone
	end

	-- Everything that did not come off, as `throwPiece` wants it.
	local rest: { [BasePart]: boolean } = {}
	for _, top in body.loose do
		rest[top] = true
		for _, inside in body.limbs do
			if inside[top] then
				rest[top] = nil
				break
			end
		end
	end

	if plan.halves and #body.cuts > 0 then
		--[[ The upper half slides off along the cut and tips over that way; the legs stay about
		     where they were, and give way. Which of the two is "what came off" is the rig's. ]]
		local upper, lower = rest, {}
		for _, name in taken do
			for bone in body.limbs[name] or {} do
				lower[bone] = true
			end
		end
		if waist == "UpperTorso" then
			upper, lower = lower, upper
		end
		local carried = body.carried * FALL.Keep
		local chest = pieces.bones.UpperTorso or trunk
		local slide = carried
			+ across * MELEE.HalfAcross
			+ along * MELEE.LegsDrag
			+ Vector3.yAxis * MELEE.HalfUp
		local roll = Vector3.yAxis:Cross(across) * MELEE.HalfRoll
		local hips = pieces.bones.LowerTorso or trunk
		local feet = hips.Position - Vector3.yAxis * (HIPS * hips.Size.X / 2)
		local sink = Vector3.yAxis:Cross(unitOr(-across - along, -across)) * (MELEE.LegsTip * 0.28)
		for _, top in body.loose do
			if lower[top] then
				if waist then
					-- Hips and legs as one thing, over the feet it still stands on.
					top.AssemblyLinearVelocity = carried + sink:Cross(top.AssemblyCenterOfMass - feet)
					top.AssemblyAngularVelocity = sink
					continue
				end
				--[[ A leg that is one box: over the outside of its foot, away from the other leg, since
				     two that lean on each other stay up. It stands there for good if it is tipped
				     any slower, or over a corner. ]]
				local over = unitOr(flat(top.Position - trunk.Position), -across)
				local tip = Vector3.yAxis:Cross(over) * MELEE.LegsTip
				top.AssemblyLinearVelocity = carried + tip:Cross(Vector3.yAxis * (top.Size.Y / 2))
				top.AssemblyAngularVelocity = tip
			elseif upper[top] then
				-- As one thing round its own chest, the head and the arms with it.
				top.AssemblyLinearVelocity = slide + roll:Cross(top.AssemblyCenterOfMass - chest.Position)
				top.AssemblyAngularVelocity = roll
			end
		end
		return speed, gone
	end

	for _, name in taken do
		local limb = pieces.bones[name]
		if not body.limbs[name] or not limb then
			continue
		elseif name == "Head" then
			throwPiece(
				body,
				body.limbs[name],
				body.carried * FALL.Keep
					+ across * MELEE.HeadAcross
					+ along * MELEE.LegsDrag
					+ Vector3.yAxis * MELEE.HeadUp,
				spinFor(limb, LIMBS.LimbSpin, Vector3.yAxis:Cross(across))
			)
		else
			self:_throwLimb(body, name, blow.way, push)
		end
	end

	if plan.kind == "Snap" or plan.kind == "Burst" then
		-- Round the neck, the way the bat went on through it.
		local head = pieces.bones.Head
		for _, socket in body.sockets do
			if socket.Parent == head then
				socket.TwistLowerAngle, socket.TwistUpperAngle = -MELEE.SnapTwist, MELEE.SnapTwist
				socket.MaxFrictionTorque = 0
			end
		end
		if head and rest[head] then
			local round = math.sign(along:Cross(across).Y)
			head.AssemblyAngularVelocity += Vector3.yAxis * (round * MELEE.SnapSpin)
		end
	elseif plan.kind == "Fold" and not crowded then
		-- The middle goes with the bat and its ends come after: that is a body folding over it.
		local thrown = trunk.AssemblyLinearVelocity - body.carried
		for _, top in body.loose do
			local off = math.abs(top.Position.Y - blow.at.Y) / math.max(trunk.Size.Magnitude, 0.5)
			top.AssemblyLinearVelocity -= thrown * (MELEE.Trail * math.clamp(off, 0, 1))
		end
	end
	return speed, gone
end

-- How many loose pieces the server is moving, over every body still falling.
function GoreService:_countMoving(): number
	local moving = 0
	for _, body in self._ragdolls do
		if not body.settled then
			moving += #body.loose
		end
	end
	return moving
end

--[[
	The body comes apart into its own head, arms, legs and trunk, and they stay.
	Returns the speed of the trunk. How many joints let go and how the pieces fly is
	GoreConfig.Tear's, by what did it.

	Which joints is a roll, but the limb that was struck is always one of them, and a
	pipe that burst a skull has the head off whatever else goes.
]]
function GoreService:gib(model: Model, direction: Vector3, cause: string, ctx: any): number
	local body = self._bodies[model]
	if not body then
		body = newBody(model)
		self._bodies[model] = body
	end
	if self:_staysWhole(model) then
		-- Whoever asks: `processKill` never does.
		return self:ragdoll(model, unitOr(direction, Vector3.zero) * TEAR.Other.Out[1], ctx and ctx.region)
	end
	local plan = TEAR[cause] or TEAR.Other
	local pieces = piecesOf(body)

	local names: { string } = {}
	for _, name in TEAR_AT do
		local bone = pieces.bones[name]
		if bone and pieces.motor[bone] then
			table.insert(names, random:NextInteger(1, #names + 1), name)
		end
	end
	local first = pieces.boneOf[ctx.hitPart]
	while first and not table.find(TEAR_AT, first.Name) do
		first = pieces.parent[first]
	end
	local firstName = if first then first.Name elseif cause == "Blunt" then "Head" else nil
	local index = if firstName then table.find(names, firstName) else nil
	if index then
		table.remove(names, index)
		table.insert(names, 1, firstName :: string)
	end

	--[[ A horde under a bomb asks for hundreds of loose pieces in one step. Past the
	     budget each body loses one limb and the rest of it goes over in one piece: two
	     things for the server to move, and still nobody vanishes. ]]
	local crowded = self:_countMoving() >= BUDGET.MaxMovingPieces
	local count = if crowded then 1 else random:NextInteger(plan.Joints[1], plan.Joints[2])

	--[[ One that has no limbs to lose is a skin full of something (see `evaluate`), and
	     the skin is what bursts: its head, its arms and its legs are what lands. ]]
	local kind = InfectedConfig.get(model:GetAttribute(Attributes.Infected.Kind) or "")
	local pops = kind ~= nil and kind.dismemberable ~= true
	if pops then
		count = #names
	end

	local taken: { string } = {}
	for which = 1, math.min(count, #names) do
		taken[which] = names[which]
	end
	self:ragdoll(model, nil, ctx.region, { cuts = taken, stiff = crowded })

	local trunk = body.trunk
	if not trunk then
		return 0
	end
	-- Each piece out from the body and on down the shot, and up.
	local along = unitOr(flat(direction), Vector3.zero)
	local carried = body.carried * FALL.Keep
	for name, inside in body.limbs do
		local limb = pieces.bones[name]
		local out = flat(limb.Position - trunk.Position)
		if out.Magnitude < IN_THE_MIDDLE then
			out = sideOf(limb, trunk, along)
		end
		out = unitOr(out + along * 0.3, unitOr(flat(randomSpin(1)), Vector3.xAxis))
		local velocity = carried
			+ (out * 0.55 + along * 0.45) * between(plan.Out)
			+ Vector3.yAxis * between(plan.Up)
		throwPiece(body, inside, velocity, spinFor(limb, between(TEAR.Spin)))
	end

	if pops and #body.cuts > 0 then
		self:_burstTrunk(body, pieces)
		return 0
	end

	--[[ The rest of it goes at half of that and a third of the way up, and over, away
	     from what hit it. With its legs still on it and any spin at all, one now and
	     then came down sitting. ]]
	local rest: { [BasePart]: boolean } = {}
	for _, top in body.loose do
		rest[top] = true
		for _, inside in body.limbs do
			if inside[top] then
				rest[top] = nil
				break
			end
		end
	end
	local velocity = carried + along * (between(plan.Out) * 0.5) + Vector3.yAxis * (between(plan.Up) * 0.35)
	local over = unitOr(Vector3.yAxis:Cross(along), Vector3.xAxis)
	local spin = spinFor(trunk, TEAR.Spin[1] * 0.4, over)
	if crowded then
		-- Nothing in it bends, so it needs more than that, and may as well go forwards.
		local side = if random:NextNumber() < 0.5 then -over else over
		spin = unitOr(side + randomSpin(0.4), side) * TOPPLE
	end
	throwPiece(body, rest, velocity, spin)
	return velocity.Magnitude
end

-- Whether this is drawn whatever its part's Transparency says.
local function shows(thing: Instance): boolean
	return thing:IsA("Decal")
		or thing:IsA("ParticleEmitter")
		or thing:IsA("Fire")
		or thing:IsA("Smoke")
		or thing:IsA("Light")
		or thing:IsA("Beam")
		or thing:IsA("LayerCollector")
end

--[[
	The trunk of something that pops is gone, with everything that was on it.

	Not destroyed: hidden where it burst and anchored there, which is what tells the
	clients to start the pool under it, and the root it is on is what the sound of the
	burst is playing on. Whatever else was on it does go.
]]
function GoreService:_burstTrunk(body: Body, pieces: BodyPieces.Pieces)
	local off: { [BasePart]: boolean } = {}
	for _, inside in body.limbs do
		for bone in inside do
			off[bone] = true
		end
	end
	for part, bone in pieces.boneOf do
		if off[bone] then
			continue
		end
		if part ~= bone and part ~= pieces.root then
			part:Destroy()
			continue
		end
		part.Anchored = true
		part.CanCollide = false
		part.Transparency = 1
		for _, thing in part:GetDescendants() do
			if shows(thing) and thing:FindFirstAncestorWhichIsA("BasePart") == part then
				thing:Destroy()
			end
		end
	end
	local loose: { BasePart } = {}
	for _, top in body.loose do
		if off[top] then
			table.insert(loose, top)
		end
	end
	body.loose = loose
	body.popped = true
end

-- ── going, when nobody looks ────────────────────────────────────────────────

--[[
	Everybody who may be looking, and which way. Nil is everywhere: somebody only
	watching has a camera of their own, and so has a film, and nothing says where.

	A survivor's root faces where their camera does, so it needs no word from their own
	screen. That is not so for one who is down, hanging, pinned or on a turret, nor for
	an infected player in Versus, and those look all round.
]]
local function lookouts(): { Eye }?
	if Workspace:GetAttribute(Attributes.Game.CampaignState) == "Cutscene" then
		return nil
	end
	local eyes: { Eye } = {}
	for _, player in Players:GetPlayers() do
		if Remotes.isWatching(player) then
			return nil
		elseif player:GetAttribute(Attributes.Player.LeftMatch) == true then
			continue
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local state = player:GetAttribute(Attributes.Player.State)
			local ahead = (state == Enums.SurvivorState.Healthy or state == Enums.SurvivorState.Hurt)
				and player:GetAttribute(Attributes.Player.ManningTurret) ~= true
			table.insert(eyes, {
				at = root.Position,
				look = if ahead then unitOr(flat(root.CFrame.LookVector), Vector3.zAxis) else nil,
			})
		end
	end
	return eyes
end

--[[ Whether any piece of this body may be in somebody's sight. Walls are not asked:
     behind one it only fades for nobody. ]]
local function isSeen(body: Body, eyes: { Eye }?): boolean
	if not eyes then
		return true
	end
	for _, top in body.loose do
		if not top.Parent then
			continue
		end
		for _, eye in eyes do
			local to = top.Position - eye.at
			local far = to.Magnitude
			if far < LEAVING.Near then
				return true
			elseif far < BUDGET.CullDistance then
				local ahead = flat(to)
				-- From a roof, looking down, one is seen that lies behind the feet.
				if not eye.look or math.abs(to.Y) > ahead.Magnitude then
					return true
				end
				-- It is longer than the spot it is asked for by, hence Reach.
				if unitOr(ahead + eye.look * LEAVING.Reach, eye.look):Dot(eye.look) > LEAVING.Facing then
					return true
				end
			end
		end
	end
	return false
end

--[[
	Turns a settled corpse from a physics body into scenery.

	A ragdoll that has stopped moving is still a full simulation: a dozen parts
	with BallSocketConstraints between them, solved every frame and replicated to
	every client, for a body that is not going anywhere. That cost is why the
	corpse ceiling was 26, and 26 is a few seconds during a horde — which is the
	whole of "bodies disappear instantly".

	Anchoring is invisible at the moment it happens, because the only bodies that
	reach here have been below SETTLE_SPEED for SETTLE_TIME. What it buys is that
	a corpse past this point costs draw calls and nothing else, which is what
	makes keeping them for thirty-five seconds affordable rather than a trade
	against the frame rate.

	The constraints are left in place rather than destroyed. They are inert
	against anchored parts, removing them is a dozen more Instance operations on
	a frame that just did some, and leaving them means a corpse can be unfrozen
	later — for a body a Tank punts across the room, if that is ever wanted —
	without rebuilding the ragdoll.
]]
local function freezeCorpse(body: Body)
	body.settled = true
	for _, descendant in body.model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			--[[ And no longer solid. Anchored, it needs no floor under it, and CanQuery
			     = false only counts on a part that is not CanCollide: until now every
			     body on the floor still stopped every ray. ]]
			descendant.CanCollide = false
		end
	end
	-- Nobody asks about its joints again, and the list names every one of its parts.
	body.pieces = nil
	table.clear(body.sockets)
end

--[[ A fallen player's body is still theirs until they come back, and for somebody who is out
     that is never: it is taken from them before it goes. True for a body that was a
     player's, theirs still or not. ]]
local function disown(model: Model): boolean
	local owner = Players:GetPlayerFromCharacter(model)
	if owner then
		owner.Character = nil
	end
	return model:GetAttribute(Attributes.Infected.Kind) == nil
end

function GoreService:_drop(body: Body)
	self._bodies[body.model] = nil
	disown(body.model)
	body.model:Destroy()
end

--[[ Somebody is looking, so it does not blink out: every screen lets it sink into the
     floor and fade (the attribute is what tells them), and then the server takes it. ]]
function GoreService:_fade(body: Body, now: number)
	if not body.settled then
		freezeCorpse(body)
	end
	-- Where every screen watches for the ones that are going. A zombie's is there already.
	if disown(body.model) then
		local folder = Workspace:FindFirstChild("Infected")
		if folder and body.model.Parent == Workspace then
			body.model.Parent = folder
		end
	end
	body.model:SetAttribute(Attributes.Infected.Going, true)
	table.insert(self._leaving, { body = body, at = now + LEAVING.Gone })
end

--[[
	Which body makes room, and whether anybody will see it go.

	The oldest that nobody can see, and never one that somebody can while there is
	another. The body a player is looking at right now is the one that matters.

	Headshot bodies are passed over while anything else is available. Without that the
	longer lifetime is decorative — a horde fills all 48 slots in seconds, so how full
	the floor is, not the clock, is what actually decides how long a body lasts, and the
	one the player earned would go at the same moment as the one that fell over in a
	doorway.

	Passed over rather than exempt, and only while they are under their share of the
	floor — GoreConfig.Corpse.ProtectedShare, which exists because an unlimited
	protection emptied the floor of everything else. Past it this reverts to plain
	oldest-first, so the worst case is exactly the behaviour it replaced rather than
	something new to go wrong.
]]
function GoreService:_pickLeaver(eyes: { Eye }?): (number, boolean)
	local held = 0
	for _, body in self._ragdolls do
		if body.protected then
			held += 1
		end
	end
	local spared = held <= MAX_RAGDOLLS * CORPSE.ProtectedShare
	local unseen, plain = nil :: number?, nil :: number?
	for index, body in self._ragdolls do
		if not (spared and body.protected) then
			plain = plain or index
			if not isSeen(body, eyes) then
				return index, false
			end
		elseif not unseen and not isSeen(body, eyes) then
			unseen = index
		end
	end
	if unseen then
		return unseen, false
	end
	return plain or 1, true
end

--[[
	Makes room on a full floor, and sees off the bodies whose time is up.

	Those wait for backs to turn, for as long as LEAVING.Patience. A full floor cannot
	wait: with all of it in view the oldest fades, a few at a time, and while they do
	the floor holds up to LEAVING.Spare more than it should.
]]
function GoreService:_makeRoom(now: number)
	local bodies = self._ragdolls
	local over = #bodies - MAX_RAGDOLLS
	local oldest = math.huge
	for _, body in bodies do
		oldest = math.min(oldest, body.expiresAt)
	end
	if over <= 0 and now < oldest then
		return
	end

	local eyes = lookouts()
	local gone = 0
	while over > 0 do
		local index, seen = self:_pickLeaver(eyes)
		if seen then
			if #self._leaving >= LEAVING.MaxFading and #bodies <= MAX_RAGDOLLS + LEAVING.Spare then
				break
			end
			self:_fade(table.remove(bodies, index) :: Body, now)
		else
			if gone >= GONE_A_SWEEP then
				break
			end
			gone += 1
			self:_drop(table.remove(bodies, index) :: Body)
		end
		over -= 1
	end

	for index = #bodies, 1, -1 do
		local body = bodies[index]
		if now < body.expiresAt then
			continue
		end
		if not isSeen(body, eyes) then
			if gone < GONE_A_SWEEP then
				gone += 1
				table.remove(bodies, index)
				self:_drop(body)
			end
		elseif now >= body.expiresAt + LEAVING.Patience and #self._leaving < LEAVING.MaxFading then
			table.remove(bodies, index)
			self:_fade(body, now)
		end
	end
end

-- Every body at once.
function GoreService:clear()
	for model in self._bodies do
		disown(model)
		model:Destroy()
	end
	table.clear(self._bodies)
	table.clear(self._ragdolls)
	table.clear(self._leaving)
end

-- ── a survivor's body ───────────────────────────────────────────────────────

--[[ Goes limp like anybody's and otherwise is nothing like a zombie's: it never comes
     apart, it is never recycled and never destroyed, and it answers raycasts, because
     somebody is coming with a defibrillator. ]]
function GoreService:_ragdollSurvivor(model: Model, impulse: Vector3?): number
	if table.find(self._survivorBodies, model) then
		return 0
	end

	if GoreConfig.staysWhole() then
		BodyPieces.mend(model)
	end
	local parts, motors, children = collectRig(model)
	-- Mass is read BEFORE makeDebris, which marks parts massless.
	local mass = RigUtil.getMass(model)
	letGo(model)

	local limp = false
	for _, motor in motors do
		local child = children[motor]
		if not ROOT_JOINTS[motor.Name] and child then
			limp = replaceMotor(motor, child, motor.Name) ~= nil or limp
		end
	end
	if not limp then
		self:_releaseUpgradedJoints(model)
	end

	RigUtil.makeDebris(model)
	local root = RigUtil.getRoot(model)
	for _, part in parts do
		part.CanCollide = part ~= root
		-- An interaction target for the rest of the round: the defib prompt could
		-- never find one that is not queryable.
		part.CanQuery = true
	end
	table.insert(self._survivorBodies, model)

	if not impulse or impulse.Magnitude <= 0 then
		return 0
	end
	local speed = math.min(impulse.Magnitude * (REFERENCE_BODY_MASS / mass), FALL.MaxSpeed)
	local velocity = impulse.Unit * speed + Vector3.yAxis * speed * FALL.Lift
	-- Added to what it had, and once per ASSEMBLY: parts that are still joined share
	-- one velocity, and per part it would be multiplied by the number of them.
	local boosted: { [BasePart]: boolean } = {}
	for _, part in parts do
		local assembly = part.AssemblyRootPart
		if assembly and not boosted[assembly] then
			boosted[assembly] = true
			assembly.AssemblyLinearVelocity += velocity
		end
	end
	return speed
end

--[[
	The ragdoll for an avatar on Roblox's upgraded joints, which has no Motor6Ds
	at all.

	Under StarterPlayer.AvatarJointUpgrade (on by default since mid-2026) an R15
	avatar's joints are AnimationConstraints, which the Animator drives the way
	it used to drive Motor6Ds, and each comes with a BallSocketConstraint for
	the physics. Survivors ARE avatars, so every survivor body reached ragdoll
	with nothing collectRig could find: no sockets, the "produced no ragdoll
	joints" warning, and a dead teammate who tipped over stiff as a plank.

	Only reached when the Motor6D pass produced nothing, so a rig built the old
	way can never take this path. Freeing a joint is turning off its
	AnimationConstraint: the BallSocketConstraint Roblox paired with it then
	holds the limb with Roblox's own limits. One is built only where no socket
	already joins the pair.

	A joint touching the root part is left alone, judged by the parts and not
	by name, for the same reason as ROOT_JOINTS: the root is a collision box,
	and freeing it drops a loose brick through the floor beside the body.
]]
function GoreService:_releaseUpgradedJoints(model: Model)
	local root = RigUtil.getRoot(model)
	local sockets: { [BasePart]: { [BasePart]: BallSocketConstraint } } = {}
	local animated: { AnimationConstraint } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BallSocketConstraint") then
			local a0, a1 = descendant.Attachment0, descendant.Attachment1
			local p0 = a0 and a0.Parent
			local p1 = a1 and a1.Parent
			if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
				sockets[p0] = sockets[p0] or {}
				sockets[p0][p1] = descendant
				sockets[p1] = sockets[p1] or {}
				sockets[p1][p0] = descendant
			end
		elseif descendant:IsA("AnimationConstraint") then
			table.insert(animated, descendant)
		end
	end

	for _, joint in animated do
		local a0, a1 = joint.Attachment0, joint.Attachment1
		local part0 = a0 and a0.Parent
		local part1 = a1 and a1.Parent
		if not (part0 and part1 and part0:IsA("BasePart") and part1:IsA("BasePart")) then
			continue
		end
		if part0 == root or part1 == root or ROOT_JOINTS[joint.Name] then
			continue
		end
		local socket = sockets[part0] and sockets[part0][part1]
		if socket then
			socket.Enabled = true
		else
			buildSocket(joint.Name, a0, a1, part1)
		end
		joint.Enabled = false
	end
end

-- ── blood ───────────────────────────────────────────────────────────────────

--[[
	A hit that did not kill. DamageService calls it for every flesh hit, with the body
	and the shot's context, so that the hole is drawn on whoever was hit and stays
	there. Kills send their own richer event rather than calling through here, so a
	single death is one packet and not three.
]]
function GoreService:spawnBlood(
	position: Vector3,
	normal: Vector3,
	direction: Vector3,
	scale: number,
	model: Model?,
	ctx: any
)
	if not GoreConfig.Enabled then
		return
	end
	local weapon = if ctx and ctx.weaponId then WeaponConfig.get(ctx.weaponId) else nil
	local cause = if ctx then causeOf(ctx, weapon) else "Other"
	-- Burning does not bleed, and it hurts everybody it holds four times a second.
	if cause == "Fire" then
		return
	end
	local part, offset = nil, nil
	if model and ctx then
		part, offset = struckAt(model, ctx)
	end
	self:_emit({
		model = model,
		level = LEVEL.None,
		cause = cause,
		cuts = EMPTY_LIST,
		part = part,
		offset = offset,
		position = position,
		normal = unitOr(normal, Vector3.yAxis),
		direction = unitOr(direction, -unitOr(normal, Vector3.yAxis)),
		force = 0,
		scale = (scale or 1) * BLOOD_SCALE_HIT,
		seed = random:NextInteger(1, 2 ^ 31 - 1),
		decal = self:_rollDecal(BLOOD.DecalChanceOnHit),
		kill = false,
		hitStop = if HITSTOP.Enabled then HITSTOP.NormalHitSeconds else 0,
		timeScale = HITSTOP.TimeScale,
		attacker = nil,
		shooter = if ctx and ctx.seed and ctx.attacker then ctx.attacker.UserId else nil,
		shot = if ctx then ctx.seed else nil,
	}, PRIORITY_BLOOD)
end

--[[ Rolls the decal chance ONCE, on the server, so every client in range agrees
     on whether this hit left a mark. The projection raycast itself happens on the
     client — it is the same geometry there and it costs the server nothing — and so
     does the ceiling on how many marks there are. ]]
function GoreService:_rollDecal(chance: number): boolean
	return BLOOD.DecalEnabled and random:NextNumber() <= chance
end

-- ── throttle and sweep ──────────────────────────────────────────────────────

--[[
	MaxGoreEventsPerSecond, as a token bucket with an overdraft.

	During a 46-strong horde dying to an auto shotgun this is the difference
	between a firefight and a network stall. But a throttle that drops kills
	would delete the payoff exactly when there is most of it, so kills may
	overdraw the bucket by a full second's worth and incidental spray may not.
	The debt is real: a horde wipe borrows against the next second, and what goes
	quiet is background blood, which nobody was looking at anyway.
]]
function GoreService:_takeToken(priority: number): boolean
	local now = os.clock()
	local rate = BUDGET.MaxGoreEventsPerSecond
	self._tokens = math.min(rate, self._tokens + (now - self._tokensAt) * rate)
	self._tokensAt = now

	local floor = if priority >= PRIORITY_KILL then -rate else 0
	if self._tokens - 1 < floor then
		self._suppressed += 1
		return false
	end
	self._tokens -= 1
	return true
end

function GoreService:_emit(payload, priority: number): boolean
	if not self:_takeToken(priority) then
		return false
	end
	-- Gore beyond CullDistance is never sent: a firefight across the map must
	-- not cost a client bandwidth and particles for something it cannot see.
	Remotes.fireInRange("GoreEvent", payload.position, BUDGET.CullDistance, payload)
	return true
end

--[[
	Whether a body has come to rest, and what happens when it has.

	Every loose piece is asked, not the trunk alone. Letting the motors go makes every
	limb its own assembly: the torso is the heaviest and most constrained of them and
	comes to rest first, while the arms and legs are still swinging, and one that was
	torn off is still in the air. Watching only the trunk froze bodies mid-collapse.

	It is then ANCHORED, always. This is the budget: MAX_RAGDOLLS is 48 because a
	settled corpse costs draw calls and nothing else. If freezing were optional then so
	is that ceiling, and a room full of bodies is 48 live simulations.
]]
function GoreService:_settle(body: Body, now: number, deltaTime: number)
	if now >= body.slackAt then
		body.slackAt = math.huge
		for _, socket in body.sockets do
			socket.MaxFrictionTorque = body.slack
		end
	end
	if now < body.fellAt + RAGDOLL_MIN_FALL then
		return
	end
	local fastest = 0
	for _, top in body.loose do
		if top.Parent then
			fastest = math.max(fastest, top.AssemblyLinearVelocity.Magnitude)
		end
	end
	if fastest >= (if now >= body.fellAt + FALL.MaxSettle then ROCKING_SPEED else SETTLE_SPEED) then
		body.stillFor = 0
		return
	end
	body.stillFor += deltaTime
	if body.stillFor >= SETTLE_TIME then
		freezeCorpse(body)
	end
end

-- Whether there is anything of it left. What falls out of the world is destroyed by
-- Roblox, part by part, and leaves an empty model.
local function isThere(body: Body): boolean
	if body.model.Parent == nil then
		return false
	elseif body.settled then
		return true
	end
	for _, top in body.loose do
		if top.Parent then
			return true
		end
	end
	return not body.fell
end

--[[ The one loop, a few dozen records at 5Hz. It allocates nothing except where a body
     leaves. ]]
function GoreService:_sweep(deltaTime: number)
	local now = os.clock()

	for index = #self._ragdolls, 1, -1 do
		local body = self._ragdolls[index]
		if not isThere(body) then
			table.remove(self._ragdolls, index)
			self:_drop(body)
		elseif not body.settled then
			self:_settle(body, now, deltaTime)
		end
	end

	self:_makeRoom(now)

	for index = #self._leaving, 1, -1 do
		local going = self._leaving[index]
		if now >= going.at or going.body.model.Parent == nil then
			table.remove(self._leaving, index)
			self:_drop(going.body)
		end
	end

	-- And whatever somebody else took away, from the list that would keep it for good.
	for model in self._bodies do
		if model.Parent == nil then
			self._bodies[model] = nil
		end
	end

	for index = #self._survivorBodies, 1, -1 do
		local body = self._survivorBodies[index]
		if not body or not body.Parent then
			table.remove(self._survivorBodies, index)
		end
	end
end

-- ── introspection ───────────────────────────────────────────────────────────

--[[ What the budget is currently holding. Cheap enough for a debug overlay to
     poll; `suppressed` is the count of gore events the throttle has ever
     dropped, which is the number to watch if a horde ever looks bloodless. ]]
function GoreService:getActiveCounts()
	return {
		ragdolls = #self._ragdolls + #self._survivorBodies,
		leaving = #self._leaving,
		moving = self:_countMoving(),
		suppressed = self._suppressed,
	}
end

Registry.register("GoreService", GoreService)

return GoreService
