--!nonstrict
--[[
	InfectedMotion — what a screen adds to a zombie on top of its clips.

	A clip knows nothing of what happens to the body it plays on: that it is about to
	claw, that it has just been shoved, that its feet have stopped. Each of those is a
	few joints turned for a moment, worked out here and drawn on this screen only:

	  claw    a Common's. The server only counts it (Attributes.Infected.Claw). Both arms
	          are drawn up and swung down through the front, one hand ahead of the other,
	          the chest goes in after them, and the hands are down as the damage lands.
	  tear    a Common's at a piece of wood, counted in Attributes.Infected.Tear. Both hands go
	          up onto it and take hold, the body hauls once and once more with all it has, the
	          head shaking, and as the wood gives the hands fly up over its head.
	  arms    a special's. The server really raises those for a wind-up and lowers them as
	          the blow lands. Here they swing up and strike down instead of jumping.
	  reel    a shove (Attributes.Infected.Shoved): thrown the way the push went with the
	          arms up, and straight again as the stumble ends.
	  sway    the chest lags behind the feet when they start, stop or turn.
	  flinch  a hit. InfectedPoseController works it out and hands it in: two turns for the
	          chest and the head, and in `buckle` and `fling` what a leg or an arm of it does.

	── WHERE IT GOES ───────────────────────────────────────────────────────────
	Into Motor6D.C0, with the clip playing on top. Anything put in Transform on a body
	whose clips play is gone by the next frame. What the server holds in C0 is what
	every turn is laid on: it is remembered, put back exactly when there is nothing left
	to add, and taken afresh the moment the server has written something new.

	THIS IS THE ONLY WRITER of a zombie's C0 on a client. Two of them would each take the
	other's turn for the server's, and the body would stay bent.

	── WHAT IT MAY NOT DO ──────────────────────────────────────────────────────
	Move the root: the shooting code compares exactly that between the server and each
	screen. (A leg that gives way drops the hips under it, never the root part.) Nor take the head far from where the server has it, because the server
	judges a headshot by its own copy, which does none of this. That is what the angles
	below are for, and why everything added up stops at MOST.

	Nothing here runs by itself. InfectedPoseController steps each body, decides from how
	far off it is what is worth drawing, and says when one has died or gone.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)

local InfectedMotion = {}

-- ── tuning ──────────────────────────────────────────────────────────────────
-- Seconds and radians. A turn is written as an axis times an angle, in the axes of the
-- part the joint hangs from: about X the top goes back and a hanging arm comes up in
-- front, about Y the left shoulder goes back, about Z the top goes to the left.

local WINDUP = InfectedConfig.Definitions[Enums.Infected.Common].attack.windup

local CLAW = table.freeze({
	-- Together the wind-up of a Common's claw, so the hands are down as it hurts.
	Raise = WINDUP * 0.55,
	Strike = WINDUP * 0.45,
	Settle = 0.3,
	-- How far up, counted from hanging: past straight ahead, to the height of its head.
	Top = math.rad(130),
	-- Then through the front and behind hanging, by this share of the way they came.
	Past = 0.17,
	-- The second hand comes this much later and not quite as high, and on some bodies not
	-- half as high: those claw with one hand and let the other come along.
	Lag = 0.045,
	Second = 0.92,
	Lazy = 0.45,
	LazyBodies = 0.45, -- the share of bodies that do
	-- The chest: drawn back, then thrown in, with the shoulder of the leading hand.
	Back = math.rad(7),
	In = math.rad(17),
	Twist = math.rad(13),
	DrawnBack = 0.6, -- of the twist, the other way, while the hands go up
	-- What the head gives back of it, so that the eyes stay on whoever it is after.
	HeadLean = 0.5,
	HeadTwist = 0.7,
})

--[[
	A haul at a piece of wood, as what everything is at a moment of it. Seconds; degrees: the
	leading arm and the other one up from hanging, the chest forward, the shoulder of the
	leading hand back; how far an elbow is bent, on a body that has some; and how much it has
	its feet apart to pull from, 0 to 1. The first row is where it comes from, whatever that is.

	The wood gives on the server at ClassicConfig.Tear.Haul, which is the row marked so. The
	next haul comes about half a second later and starts from wherever this one has got to.
]]
type Pose = {
	at: number,
	lead: number,
	other: number,
	lean: number,
	pull: number,
	elbow: number,
	brace: number,
}

local HAUL = ClassicConfig.Tear.Haul

local function pose(
	at: number,
	lead: number,
	other: number,
	lean: number,
	pull: number,
	elbow: number,
	brace: number
): Pose
	return table.freeze({
		at = at,
		lead = math.rad(lead),
		other = math.rad(other),
		lean = math.rad(lean),
		pull = math.rad(pull),
		elbow = math.rad(elbow),
		brace = brace,
	}) :: Pose
end

local TEAR = table.freeze({
	pose(HAUL * 0.24, 100, 82, 15, -10, 4, 0.5), -- up onto it
	pose(HAUL * 0.35, 94, 78, 16, -4, 16, 0.8), -- and hold
	pose(HAUL * 0.58, 80, 66, -11, 12, 10, 1), -- the first haul, hanging from it with its whole weight
	pose(HAUL * 0.72, 90, 76, 8, -6, 26, 0.9), -- it holds, and pulls it back in
	pose(HAUL, 78, 66, -17, 15, 6, 1), -- with all it has: here it gives
	pose(HAUL + 0.13, 138, 122, -18, 6, 62, 0.8), -- the hands fly up over its head
	pose(HAUL + 0.34, 72, 58, 5, 0, 34, 0.5),
	pose(HAUL + 0.52, 58, 50, 7, 0, 20, 0.4), -- ready for the next
	pose(HAUL + 0.95, 0, 0, 0, 0, 0, 0),
})
-- From when to when it has hold of it: the head shakes so long, this far and this fast.
local GRIPS, GIVES = TEAR[2].at, TEAR[5].at
local SHAKE = math.rad(13)
local SHAKES = 44 -- radians a second
-- One foot out in front and the other behind it, and the knee of the front one, on a body that has some.
local BRACE = math.rad(24)
local BRACE_KNEE = math.rad(30)

local ARMS = table.freeze({
	Raise = 0.16, -- a special's, up to where the server holds them
	Raised = math.rad(40), -- the server moving an arm by more than this means a wind-up
	LetGo = 0.18, -- a claw that a shove has ended: down from wherever it was
	--[[ Of a jump the server makes, this much is taken back off. All of it would leave the
	     arm drawn exactly where the server just had it, and if the server put it back there
	     a frame later (a shove at that moment) nobody could tell that from our own. ]]
	TakenOff = 0.998,
})

local REEL = table.freeze({
	Rise = 0.07,
	Chest = math.rad(18),
	Head = math.rad(14),
	HeadLag = 0.05,
	Arms = 0.42, -- of CLAW.Top, the one arm
	OtherArm = 0.7, -- and of that, the other
	-- It rocks a little on the way back up: by this share, this many radians in all.
	Rock = 0.18,
	Rocks = 14,
})

--[[
	A leg shot from under it. The hips drop and tip to that side, that leg folds, the other
	one bends as far as the drop asks of it, and the chest leans back over, so that the head
	ends up hardly anywhere else: less far than a shot in the chest moves it.

	An R6 leg is one piece and cannot fold. It goes out behind or in front and the other one
	the other way: whichever way it was swinging, or on a body that stands, away from the
	shot. Against the swing the two would pass each other, straight, with the hips let down,
	and the feet would go through the floor. Lengths are a Common's, in studs.
]]
local BUCKLE = table.freeze({
	Drop = 0.24,
	Tip = math.rad(11),
	Back = 0.85, -- what the chest gives back of the tip
	Hip = math.rad(38),
	Knee = math.rad(88),
	OtherHip = math.rad(21),
	OtherKnee = math.rad(42),
	R6Drop = 0.2,
	R6Tip = math.rad(8),
	R6Leg = math.rad(32),
	R6Other = math.rad(20),
	R6Head = 0.6, -- the head gives this much of the tip back: there is no waist to do it
})

--[[ An arm shot: that shoulder goes with the shot and the arm after it. A twist takes the head
     nowhere, and the head gives most of it back, so the eyes stay where they were. ]]
local FLING = table.freeze({
	Twist = math.rad(15),
	Head = 0.7,
	Arm = math.rad(38),
	Out = math.rad(16),
})

-- A spring on the chest, kicked by every change in how fast the feet go.
local SWAY = table.freeze({
	Speed = 13, -- radians a second: two swings in one
	Damping = 0.55,
	Kick = 0.24, -- radians a second for every stud a second
	Smooth = 0.06, -- seconds; a steady walk does not come over the wire quite steady
	Most = math.rad(13),
	Head = 0.5, -- the head gives this much back
	Jump = 90, -- studs a second. Faster than anything goes: it was put there
	Longest = 1 / 15, -- a longer frame would throw the spring
})

--[[ The furthest the chest and the head tip, whatever is added up. On an R6 body, whose
     chest turns about its middle, 18 degrees of each is the head 0.6 studs off. ]]
local MOST = math.rad(18)
--[[ That middle is this far below the middle of the head. An R15 body bends at the waist,
     further down, and everything is made smaller by as much, so its head goes no further. ]]
local LEVER = 1.5

--[[ An R6 body's legs hang from its chest and would swing with it. They are turned back
     by most of its tilt, but not for the first few degrees, which nobody sees at the feet
     and which would cost two more joints on every body that sways. ]]
local LEGS_BACK = 0.85
local LEGS_FROM = math.rad(3)

local DEATH_FADE = 0.1

-- A turn smaller than STILL is none, and one that has not changed by STEP is not written
-- again: that is a hundredth of a stud at the head.
local STILL = math.rad(0.15)
local STEP = math.rad(0.3)
-- How near C0 has to be to what we last put there to still be ours.
local SAME = 1e-3

-- ── state ───────────────────────────────────────────────────────────────────

type Joint = {
	motor: Motor6D,
	base: CFrame, -- what the server holds there
	turn: Vector3, -- what was last laid on it
	shift: Vector3, -- and how far it was moved, in the same axes
	written: CFrame?, -- and what that made; nil while the joint is the server's own
	last: Vector3?, -- on a dying body, what it had when it died
	lastShift: Vector3?,
}

type Leg = { hip: Joint?, knee: Joint? }

type Arm = {
	joint: Joint,
	height: number, -- how far up in front the server holds it, from hanging
	lift: number, -- and how much further up it is drawn
	elbow: Joint?, -- an R15 body's, which only a haul bends
	bend: number, -- and how far it is
}

--[[ One haul at a piece of wood: how old it is, which arm leads, and where everything was. ]]
type Haul = {
	age: number,
	lead: number,
	from: { number },
	bent: { number },
	leanFrom: number,
	twistFrom: number,
	braceFrom: number,
}

--[[ One swing of the arms: up from where each is to its `top`, then down through the front
     from `strikeAt` on, if it is a strike. Lifts are per arm, in the order of `arms`. ]]
type Swing = {
	age: number,
	raise: number,
	strikeAt: number, -- huge while they are held up there
	over: number,
	lead: number, -- which arm goes first
	from: { number },
	top: { number },
	leanFrom: number,
	leanTop: number,
	twistFrom: number,
	twistTop: number,
	twistIn: number,
}

export type Motion = {
	chest: Joint?,
	head: Joint?,
	hips: { Joint }, -- an R6 body's, which hang from its chest
	pelvis: Joint?, -- what an R15 body's legs and waist hang from
	legs: { Leg }, -- the left one first
	arms: { Arm }, -- the left one first
	raises: boolean, -- the server raises this one's arms itself
	hand: number, -- 0 or 1, which hand leads
	lazy: boolean,
	small: number, -- what LEVER makes of every tilt
	size: number, -- how big it is beside a Common

	--[[ What a hit does to a limb right now, set by InfectedPoseController before each step:
	     how much, 0 to 1, below 0 for the left side; and `flingWay`, 1 for a shot that throws
	     the limb back and -1 for one from behind. ]]
	buckle: number,
	fling: number,
	flingWay: number,
	buckled: boolean, -- there is some of the first in the legs
	buckledWay: number, -- the way an R6 leg went: 1 out behind, -1 in front

	clock: number,
	swing: Swing?,
	haul: Haul?, -- and never both
	brace: number, -- how far its feet are apart, and which one is in front: 1 the right, -1 the left
	braceSide: number,
	lean: number, -- as last drawn, forward
	twist: number,

	shovedUntil: number,
	reelAt: number,
	reelFor: number,
	reelFrom: Vector3,
	reel: Vector3, -- the axis it goes over, 1 long

	pitch: number, -- the spring: forward, to the right, and how fast each is going
	roll: number,
	pitchSpeed: number,
	rollSpeed: number,
	at: Vector3?, -- where the root was, nil while there is no spring
	running: Vector3?, -- and how fast it went, smoothed

	fade: number, -- what is left of it on a dying body
}

-- ── curves ──────────────────────────────────────────────────────────────────

-- Off gently and in gently, 0 to 1.
local function smooth(share: number): number
	local u = math.clamp(share, 0, 1)
	return u * u * (3 - 2 * u)
end

-- Off at once and in gently.
local function easeOut(share: number): number
	local u = 1 - math.clamp(share, 0, 1)
	return 1 - u * u * u
end

local function between(a: number, b: number, share: number): number
	return a + (b - a) * share
end

-- ── joints ──────────────────────────────────────────────────────────────────

local function jointOf(motor: Motor6D?): Joint?
	if not motor then
		return nil
	end
	return {
		motor = motor,
		base = motor.C0,
		turn = Vector3.zero,
		shift = Vector3.zero,
		written = nil,
		last = nil,
		lastShift = nil,
	}
end

--[[ Looks whether the server has written this joint since: whatever is in it that we did
     not put there is the server's. True when it is something new. ]]
local function look(joint: Joint): boolean
	local held = joint.motor.C0
	local ours = joint.written
	if ours then
		if held == ours or held:FuzzyEq(ours, SAME) then
			return false
		end
		joint.written = nil
	elseif held == joint.base then
		return false
	end
	joint.base = held
	return true
end

--[[ Lays a turn on a joint, about the joint's own place, or puts the server's C0 back when
     there is none left. `shift` moves that place, and only a pair of hips is ever moved. ]]
local function put(joint: Joint?, turn: Vector3, shift: Vector3?)
	if not joint then
		return
	end
	local moved = shift or Vector3.zero
	local still = turn.Magnitude < STILL and moved.Magnitude < STILL
	if (still and not joint.written) or not joint.motor.Parent then
		return
	end
	look(joint)
	local ours = joint.written
	if still then
		if ours then
			joint.motor.C0 = joint.base
			joint.written = nil
			joint.turn, joint.shift = Vector3.zero, Vector3.zero
		end
		return
	end
	if ours and (turn - joint.turn).Magnitude < STEP and (moved - joint.shift).Magnitude < STEP then
		return
	end
	local base = joint.base
	local turned = if turn.Magnitude < 1e-4
		then base.Rotation
		else CFrame.fromAxisAngle(turn.Unit, turn.Magnitude) * base.Rotation
	local posed = turned + (base.Position + moved)
	joint.motor.C0 = posed
	joint.written = posed
	joint.turn, joint.shift = turn, moved
end

--[[ How far up in front a shoulder holds its arm, 0 for one that hangs: from the middle of
     the arm to the shoulder is straight up on that one. InfectedBrain:_poseArms measures it
     the same way. ]]
local function heightOf(joint: Joint): number
	local c0 = joint.base
	local rise = c0.Position - (c0 * joint.motor.C1:Inverse()).Position
	return math.atan2(rise.Z, rise.Y)
end

-- ── making one ──────────────────────────────────────────────────────────────

local LEGS = {
	{ "Left Leg", "LeftUpperLeg", "LeftLowerLeg" },
	{ "Right Leg", "RightUpperLeg", "RightLowerLeg" },
}
local SHOULDERS =
	{ { "Left Arm", "LeftUpperArm", "LeftLowerArm" }, { "Right Arm", "RightUpperArm", "RightLowerArm" } }

--[[
	A body's state, made once its joints are all here.

	`motors` is its joints by the name of the part each one moves. `seed` is the body's own,
	the same on every screen, and decides its hands. `scale` is how big it is beside a
	Common. `raises` says that the server raises its arms for a wind-up.
]]
function InfectedMotion.attach(
	motors: { [string]: Motor6D },
	seed: number,
	scale: number,
	raises: boolean
): Motion
	local random = Random.new(seed)
	local waist = motors["UpperTorso"]
	local chest, head = waist or motors["Torso"], motors["Head"]

	local small = 1
	if chest and head then
		local lever = (head.C0 * head.C1:Inverse()).Position - chest.C1.Position
		small = math.clamp(LEVER * scale / math.max(lever.Magnitude, 0.1), 0.4, 1)
	end

	local motion: Motion = {
		chest = jointOf(chest),
		head = jointOf(head),
		hips = {},
		pelvis = if waist then jointOf(motors["LowerTorso"]) else nil,
		legs = {},
		arms = {},
		raises = raises,
		hand = random:NextInteger(0, 1),
		lazy = random:NextNumber() < CLAW.LazyBodies,
		small = small,
		size = scale,
		buckle = 0,
		fling = 0,
		flingWay = 1,
		buckled = false,
		buckledWay = 1,
		clock = 0,
		swing = nil,
		haul = nil,
		brace = 0,
		braceSide = 1,
		lean = 0,
		twist = 0,
		shovedUntil = 0,
		reelAt = 0,
		reelFor = 0,
		reelFrom = Vector3.zero,
		reel = Vector3.xAxis,
		pitch = 0,
		roll = 0,
		pitchSpeed = 0,
		rollSpeed = 0,
		at = nil,
		running = nil,
		fade = 1,
	}
	for _, names in SHOULDERS do
		local joint = jointOf(motors[names[1]] or motors[names[2]])
		if joint then
			table.insert(motion.arms, {
				joint = joint,
				height = heightOf(joint),
				lift = 0,
				elbow = jointOf(motors[names[3]]),
				bend = 0,
			})
		end
	end
	for index, names in LEGS do
		local hip = jointOf(motors[if waist then names[2] else names[1]])
		motion.legs[index] = { hip = hip, knee = if waist then jointOf(motors[names[3]]) else nil }
		if hip and not waist then
			table.insert(motion.hips, hip)
		end
	end
	return motion
end

-- ── the arms ────────────────────────────────────────────────────────────────

--[[ Starts a swing from wherever the arms and the chest are drawn right now, so that
     nothing jumps, whatever it breaks into. With no `raise` it strikes at once. `drawn` is
     how much of its chest goes back with the hands. ]]
local function begin(
	motion: Motion,
	lead: number,
	raise: number,
	strikeAt: number,
	over: number,
	top: { number },
	drawn: number
)
	local from = {}
	for index, arm in motion.arms do
		from[index] = arm.lift
	end
	-- The left shoulder goes back with a turn about +Y, and the left arm is the first.
	local side = if lead == 1 then 1 else -1
	motion.haul = nil
	motion.swing = {
		age = 0,
		raise = raise,
		strikeAt = strikeAt,
		over = over + CLAW.Lag,
		lead = lead,
		from = from,
		top = top,
		leanFrom = motion.lean,
		leanTop = if raise > 0 then -CLAW.Back * drawn else motion.lean,
		twistFrom = motion.twist,
		twistTop = if raise > 0 then side * CLAW.Twist * CLAW.DrawnBack * drawn else motion.twist,
		twistIn = -side * CLAW.Twist,
	}
end

--[[ A Common claws, for the `count`-th time in its life. The hands take turns, and by the
     count, so every screen sees the same one lead. ]]
function InfectedMotion.claw(motion: Motion, count: number)
	local lead = (count + motion.hand) % 2 + 1
	local top = {}
	for index, arm in motion.arms do
		local share = if index == lead then 1 elseif motion.lazy then CLAW.Lazy else CLAW.Second
		top[index] = (CLAW.Top - arm.height) * share
	end
	begin(motion, lead, CLAW.Raise, CLAW.Raise, CLAW.Raise + CLAW.Strike + CLAW.Settle, top, 1)
end

--[[ A Common hauls at a piece of wood, for the `count`-th time in its life. ]]
function InfectedMotion.tear(motion: Motion, count: number)
	local lead = (count + motion.hand) % 2 + 1
	local from, bent = {}, {}
	for index, arm in motion.arms do
		from[index] = arm.lift
		bent[index] = arm.bend
	end
	motion.swing = nil
	motion.haul = {
		age = 0,
		lead = lead,
		from = from,
		bent = bent,
		leanFrom = motion.lean,
		twistFrom = motion.twist,
		braceFrom = motion.brace,
	}
	if motion.brace == 0 then
		motion.braceSide = if motion.hand == 1 then 1 else -1
	end
end

--[[ Which two rows of TEAR a haul is between, and how far. No row before the first. ]]
local function rowsAt(age: number): (Pose?, Pose?, number)
	local before: Pose? = nil
	for _, row in TEAR do
		if age < row.at then
			local since = if before then before.at else 0
			return before, row, smooth((age - since) / (row.at - since))
		end
		before = row
	end
	return before, nil, 1
end

local function letGo(motion: Motion)
	begin(motion, motion.hand + 1, ARMS.LetGo, math.huge, ARMS.LetGo, { 0, 0 }, 0)
end

--[[ A special's arms jump between hanging and raised as the server writes them. Each jump
     is taken back off, so that the arm stays where it is drawn, and swung from there. ]]
local function watchArms(motion: Motion)
	local moved = 0
	for _, arm in motion.arms do
		if look(arm.joint) then
			local height = heightOf(arm.joint)
			local by = height - arm.height
			arm.height = height
			if math.abs(by) > ARMS.Raised then
				arm.lift -= by * ARMS.TakenOff
				moved = by
			end
		end
	end
	if moved > 0 then
		motion.hand = 1 - motion.hand
		begin(motion, motion.hand + 1, ARMS.Raise, math.huge, math.huge, { 0, 0 }, 1)
	elseif moved < 0 and motion.clock < motion.shovedUntil then
		-- Shoved out of its wind-up: they drop, and nothing is struck.
		letGo(motion)
	elseif moved < 0 then
		local top = {}
		for index, arm in motion.arms do
			top[index] = arm.lift
		end
		begin(motion, motion.hand + 1, 0, 0, CLAW.Strike + CLAW.Settle, top, 0)
	end
end

-- How much further up than the server has it one arm is drawn, `age` into its own swing.
local function liftAt(swing: Swing, index: number, age: number): number
	local top = swing.top[index]
	if swing.raise > 0 and age < swing.raise then
		return between(swing.from[index], top, smooth(age / swing.raise))
	end
	local struck = age - swing.strikeAt
	if struck < 0 then
		return top
	end
	local past = top * CLAW.Past
	if struck < CLAW.Strike then
		local u = struck / CLAW.Strike
		return top - (top + past) * u * u
	end
	return -past * (1 - easeOut((struck - CLAW.Strike) / CLAW.Settle))
end

-- What the chest does with the arms: how far it leans in, and its twist.
local function chestAt(swing: Swing): (number, number)
	local age = swing.age
	if swing.raise > 0 and age < swing.raise then
		local u = smooth(age / swing.raise)
		return between(swing.leanFrom, swing.leanTop, u), between(swing.twistFrom, swing.twistTop, u)
	end
	local struck = age - swing.strikeAt
	if struck < 0 then
		return swing.leanTop, swing.twistTop
	end
	if struck < CLAW.Strike then
		local u = smooth(struck / CLAW.Strike)
		return between(swing.leanTop, CLAW.In, u), between(swing.twistTop, swing.twistIn, u)
	end
	local left = 1 - smooth((struck - CLAW.Strike) / CLAW.Settle)
	return CLAW.In * left, swing.twistIn * left
end

-- ── the shove ───────────────────────────────────────────────────────────────

-- How far over it is, or was `lag` seconds ago, as an axis up to 1 long.
local function overNow(motion: Motion, lag: number): Vector3
	local age = motion.clock - motion.reelAt - lag
	if age >= motion.reelFor then
		return Vector3.zero
	end
	if age < REEL.Rise then
		local left = 1 - math.clamp(age / REEL.Rise, 0, 1)
		return motion.reelFrom:Lerp(motion.reel, 1 - left * left)
	end
	local u = (age - REEL.Rise) / (motion.reelFor - REEL.Rise)
	return motion.reel * ((1 - u) * (1 - u) * (1 + REEL.Rock * math.sin(u * REEL.Rocks)))
end

--[[ A shove. `push` is the way it went, flat, in the body's own axes; `seconds` how long it
     stumbles for. `calm` is Reduce Motion, which leaves only the end of its claw. ]]
function InfectedMotion.shove(motion: Motion, push: Vector3, seconds: number, calm: boolean)
	motion.shovedUntil = motion.clock + seconds
	local swing = motion.swing
	if motion.haul or (swing and swing.over < math.huge) then
		letGo(motion)
	end
	if calm or push.Magnitude < 0.05 then
		return
	end
	-- From wherever a shove before this one still has it.
	motion.reelFrom = overNow(motion, 0)
	motion.reelAt = motion.clock
	motion.reelFor = math.max(seconds, REEL.Rise * 2)
	motion.reel = Vector3.yAxis:Cross(push.Unit)
end

-- ── a limb that is hit ──────────────────────────────────────────────────────

--[[ Which way the clip has a leg right now: 1 behind, -1 in front, nil for one that hangs. ]]
local function swungWay(hip: Joint): number?
	local motor = hip.motor
	local down = (hip.base * motor.Transform * motor.C1:Inverse()).Position - hip.base.Position
	if math.abs(down.Z) < 0.15 * down.Magnitude then
		return nil
	end
	return math.sign(down.Z)
end

--[[ The legs and the hips of a body that has been shot in a leg. `under` is what its legs
     already do under the chest, on an R6 body. Back comes what the chest and the head have to
     do about it, and how far down an R6 chest goes, which is a pair of hips as well. ]]
local function buckle(motion: Motion, under: Vector3): (Vector3, Vector3, Vector3)
	local amount = math.abs(motion.buckle)
	if amount < 0.02 then
		if motion.buckled then
			motion.buckled = false
			put(motion.pelvis, Vector3.zero)
			for _, leg in motion.legs do
				put(leg.hip, under)
				put(leg.knee, Vector3.zero)
			end
		end
		return Vector3.zero, Vector3.zero, Vector3.zero
	end
	local side = if motion.buckle > 0 then 1 else -1
	local hit = motion.legs[if side > 0 then 2 else 1]
	local other = motion.legs[if side > 0 then 1 else 2]
	if not motion.buckled then
		motion.buckled = true
		motion.buckledWay = if hit.hip then swungWay(hit.hip) or motion.flingWay else motion.flingWay
	end
	if motion.pelvis then
		-- About Z the top goes to the left, so this is a tip to the side that was hit.
		local tip = Vector3.zAxis * (-side * BUCKLE.Tip * amount)
		put(motion.pelvis, tip, Vector3.yAxis * (-BUCKLE.Drop * motion.size * amount))
		put(hit.hip, Vector3.xAxis * (BUCKLE.Hip * amount) - tip)
		put(hit.knee, Vector3.xAxis * (-BUCKLE.Knee * amount))
		put(other.hip, Vector3.xAxis * (BUCKLE.OtherHip * amount) - tip)
		put(other.knee, Vector3.xAxis * (-BUCKLE.OtherKnee * amount))
		return -tip * BUCKLE.Back, Vector3.zero, Vector3.zero
	end
	local tip = Vector3.zAxis * (-side * BUCKLE.R6Tip * amount)
	put(hit.hip, under + Vector3.xAxis * (-motion.buckledWay * BUCKLE.R6Leg * amount) - tip)
	put(other.hip, under + Vector3.xAxis * (motion.buckledWay * BUCKLE.R6Other * amount) - tip)
	return tip, -tip * BUCKLE.R6Head, Vector3.yAxis * (-BUCKLE.R6Drop * motion.size * amount)
end

--[[ What an arm that has been hit does to the chest and the head. The arm itself is turned by
     `flung`, on top of whatever else it is doing. ]]
local function flingTurns(motion: Motion): (Vector3, Vector3)
	if motion.fling == 0 then
		return Vector3.zero, Vector3.zero
	end
	-- About Y the left shoulder goes back, and `fling` is below 0 for the left.
	local twist = Vector3.yAxis * (-motion.fling * motion.flingWay * FLING.Twist)
	return twist, -twist * FLING.Head
end

local function flung(motion: Motion, index: number): Vector3
	local side = if index == 1 then -1 else 1
	local amount = motion.fling * side
	if amount <= 0 then
		return Vector3.zero
	end
	return Vector3.new(-motion.flingWay * FLING.Arm * amount, 0, side * FLING.Out * amount)
end

--[[ The feet of one that pulls at something: one out in front, the other behind it. An R6 leg is
     one piece, so it goes out half as far, or its foot is seen to leave the floor. `under` is what
     an R6 body's legs already do under the chest. ]]
local function standApart(motion: Motion, brace: number, under: Vector3)
	motion.brace = brace
	for index, leg in motion.legs do
		local front = (if index == 2 then 1 else -1) == motion.braceSide
		if motion.pelvis then
			put(leg.hip, Vector3.xAxis * (BRACE * brace * (if front then 1 else -0.7)))
			put(leg.knee, Vector3.xAxis * (if front then -BRACE_KNEE * brace else 0))
		else
			put(leg.hip, under + Vector3.xAxis * (BRACE * 0.55 * brace * (if front then 1 else -1)))
		end
	end
end

-- ── every frame ─────────────────────────────────────────────────────────────

--[[ One step of the spring. `kicked` is false while a shove carries the body: that has a
     pose of its own, and a chest left behind by the push would lean into it. ]]
local function sway(motion: Motion, dt: number, root: CFrame, kicked: boolean)
	local at, last = root.Position, motion.at
	motion.at = at
	if not last or dt <= 0 then
		return
	end
	local speed = Vector3.new(at.X - last.X, 0, at.Z - last.Z) / dt
	local running = motion.running
	if not running then
		-- What it was doing when it came near enough is not a start.
		motion.running = speed
	elseif speed.Magnitude < SWAY.Jump then
		local change = (speed - running) * math.min(dt / SWAY.Smooth, 1)
		motion.running = running + change
		if kicked then
			motion.pitchSpeed -= change:Dot(root.LookVector) * SWAY.Kick
			motion.rollSpeed -= change:Dot(root.RightVector) * SWAY.Kick
		end
	end
	local step = math.min(dt, SWAY.Longest)
	local pull, drag = SWAY.Speed * SWAY.Speed, 2 * SWAY.Damping * SWAY.Speed
	motion.pitchSpeed -= (pull * motion.pitch + drag * motion.pitchSpeed) * step
	motion.rollSpeed -= (pull * motion.roll + drag * motion.rollSpeed) * step
	motion.pitch = math.clamp(motion.pitch + motion.pitchSpeed * step, -SWAY.Most, SWAY.Most)
	motion.roll = math.clamp(motion.roll + motion.rollSpeed * step, -SWAY.Most, SWAY.Most)
end

local function endSway(motion: Motion)
	motion.at, motion.running = nil, nil
	motion.pitch, motion.roll, motion.pitchSpeed, motion.rollSpeed = 0, 0, 0, 0
end

-- A turn with its tilt held to `most`. Its twist takes the head nowhere and stays.
local function heldTo(turn: Vector3, most: number): Vector3
	local tilt = math.sqrt(turn.X * turn.X + turn.Z * turn.Z)
	if tilt <= most then
		return turn
	end
	return Vector3.new(turn.X * most / tilt, turn.Y, turn.Z * most / tilt)
end

--[[ A body has come near enough for all of it: where its arms are now is where they start. ]]
function InfectedMotion.enter(motion: Motion)
	if motion.raises then
		for _, arm in motion.arms do
			look(arm.joint)
			arm.height = heightOf(arm.joint)
		end
	end
end

--[[
	One frame of a body that is near enough for all of it.

	`root` is where its root stands on this screen. `chestTurn` and `headTurn` are the
	flinch's. `sways` is false further out, where nobody sees it. `calm` is Reduce Motion:
	the arms stay, because they say that an attack is coming, and nothing else does.
]]
function InfectedMotion.step(
	motion: Motion,
	dt: number,
	root: CFrame,
	chestTurn: Vector3,
	headTurn: Vector3,
	sways: boolean,
	calm: boolean
)
	motion.clock += dt
	if motion.raises then
		watchArms(motion)
	end

	local lean, twist = 0, 0
	local swing = motion.swing
	if swing then
		swing.age += dt
		if swing.age >= swing.over then
			motion.swing = nil
			swing = nil
		else
			lean, twist = chestAt(swing)
		end
	end
	local haul = motion.haul
	local before: Pose?, after: Pose?, share = nil, nil, 0
	local shake, brace = 0, 0
	if haul then
		haul.age += dt
		before, after, share = rowsAt(haul.age)
		if after then
			local side = if haul.lead == 1 then 1 else -1
			lean = between(if before then before.lean else haul.leanFrom, after.lean, share)
			twist = between(if before then before.pull * side else haul.twistFrom, after.pull * side, share)
			brace = between(if before then before.brace else haul.braceFrom, after.brace, share)
			if haul.age > GRIPS and haul.age < GIVES then
				local held = (haul.age - GRIPS) / (GIVES - GRIPS)
				shake = SHAKE * math.sin(motion.clock * SHAKES) * math.sin(held * math.pi)
			end
		else
			motion.haul = nil
			haul = nil
		end
	end
	motion.lean, motion.twist = lean, twist

	local over = if calm then Vector3.zero else overNow(motion, 0)
	local reeling = over ~= Vector3.zero
	for index, arm in motion.arms do
		local lift = 0
		if swing then
			lift = liftAt(swing, index, swing.age - (if index == swing.lead then 0 else CLAW.Lag))
		end
		local bend = 0
		if haul and after then
			local leads = index == haul.lead
			-- The last row is hanging, wherever the server has that; the others are up from there.
			local function up(row: Pose): number
				local angle = if leads then row.lead else row.other
				return if angle > 0 then angle - arm.height else 0
			end
			lift = between(if before then up(before) else haul.from[index], up(after), share)
			bend = between(if before then before.elbow else haul.bent[index], after.elbow, share)
		end
		if reeling then
			-- Whichever has the arm higher: a claw that was on its way, or the shove.
			local thrown = REEL.Arms * CLAW.Top * (if index == motion.hand + 1 then 1 else REEL.OtherArm)
			lift = math.max(lift, thrown * over.Magnitude - arm.height)
		end
		arm.lift = lift
		put(arm.joint, Vector3.xAxis * lift + flung(motion, index))
		if bend ~= arm.bend then
			arm.bend = bend
			put(arm.elbow, Vector3.xAxis * bend)
		end
	end

	if sways and not calm then
		sway(motion, dt, root, not reeling)
	elseif motion.at then
		endSway(motion)
	end

	local chest, head = Vector3.zero, Vector3.zero
	if not calm then
		local pitch, roll = motion.pitch, motion.roll
		chest = Vector3.new(-(pitch + lean), twist, -roll) + over * REEL.Chest
		head = Vector3.new(
			pitch * SWAY.Head + lean * CLAW.HeadLean,
			-twist * CLAW.HeadTwist + shake,
			roll * SWAY.Head
		) + overNow(motion, REEL.HeadLag) * REEL.Head
		chest = heldTo(chest, MOST) * motion.small
		head *= motion.small
	end
	-- Only for what is added here: the flinch rocks a body as one piece, legs and all.
	local tilt = math.sqrt(chest.X * chest.X + chest.Z * chest.Z)
	local back = if tilt > LEGS_FROM then LEGS_BACK * (1 - LEGS_FROM / tilt) else 0
	local legs = Vector3.new(-chest.X * back, 0, -chest.Z * back)
	local leaning, looking, down = buckle(motion, legs)
	if not motion.buckled then
		if calm then
			brace = 0
		end
		if brace ~= 0 or motion.brace ~= 0 then
			standApart(motion, brace, legs)
		else
			for _, hip in motion.hips do
				put(hip, legs)
			end
		end
	end
	local twisted, facing = flingTurns(motion)
	put(motion.chest, heldTo(chest + chestTurn + twisted + leaning, MOST * motion.small), down)
	put(motion.head, heldTo(head + headTurn + facing + looking, MOST))
end

--[[ True while something is going on that a skipped frame would show. A special standing
     there with its arms up is not. ]]
function InfectedMotion.isBusy(motion: Motion): boolean
	local swing = motion.swing
	if motion.haul or (swing and (swing.over < math.huge or swing.age < swing.raise + CLAW.Lag)) then
		return true
	end
	return motion.clock - motion.reelAt < motion.reelFor
end

--[[ One frame of a body too far off for anything but a flinch. Whatever else it was in the
     middle of is put back. ]]
function InfectedMotion.stepFar(motion: Motion, chestTurn: Vector3, headTurn: Vector3)
	if motion.at or motion.swing or motion.haul or motion.reelFor > 0 then
		endSway(motion)
		motion.swing = nil
		motion.haul = nil
		motion.lean, motion.twist = 0, 0
		motion.reelFor = 0
		for _, arm in motion.arms do
			arm.lift = 0
			arm.bend = 0
			put(arm.joint, Vector3.zero)
			put(arm.elbow, Vector3.zero)
		end
		if motion.brace ~= 0 then
			standApart(motion, 0, Vector3.zero)
		end
		for _, hip in motion.hips do
			put(hip, Vector3.zero)
		end
	end
	for index, arm in motion.arms do
		put(arm.joint, flung(motion, index))
	end
	local leaning, looking, down = buckle(motion, Vector3.zero)
	local twisted, facing = flingTurns(motion)
	put(motion.chest, chestTurn + twisted + leaning, down)
	put(motion.head, headTurn + facing + looking)
end

--[[ True while there is anything of this in the joints. ]]
function InfectedMotion.isTurned(motion: Motion): boolean
	if (motion.chest and motion.chest.written) or (motion.head and motion.head.written) then
		return true
	end
	for _, arm in motion.arms do
		if arm.joint.written then
			return true
		end
	end
	return motion.buckled
end

--[[ Puts every joint back as the server has it. ]]
function InfectedMotion.release(motion: Motion)
	motion.buckle, motion.fling = 0, 0
	InfectedMotion.stepFar(motion, Vector3.zero, Vector3.zero)
end

--[[
	A body that has died: what was added goes out over DEATH_FADE instead of all at once,
	and true comes back while there is some of it left.

	A body that has gone limp has nothing to fade. Its joints hold no longer, its parts are
	where they were drawn, and the fall takes them from there.
]]
function InfectedMotion.stepDead(motion: Motion, dt: number): boolean
	motion.fade -= dt / DEATH_FADE
	local chest = motion.chest
	local limp = chest ~= nil and not (chest.motor.Parent and chest.motor.Enabled)
	if motion.fade <= 0 or limp then
		InfectedMotion.release(motion)
		return false
	end

	local left = false
	local function fade(joint: Joint?)
		if not joint then
			return
		end
		local last, shift = joint.last or joint.turn, joint.lastShift or joint.shift
		joint.last, joint.lastShift = last, shift
		put(joint, last * motion.fade, shift * motion.fade)
		left = left or joint.written ~= nil
	end
	fade(chest)
	fade(motion.head)
	fade(motion.pelvis)
	for _, leg in motion.legs do
		fade(leg.hip)
		fade(leg.knee)
	end
	for index, arm in motion.arms do
		-- The server lowers a dead special's arms, and that is one more jump to take off.
		if look(arm.joint) then
			local height = heightOf(arm.joint)
			arm.lift += arm.height - height
			arm.height = height
		end
		put(arm.joint, (Vector3.xAxis * arm.lift + flung(motion, index)) * motion.fade)
		left = left or arm.joint.written ~= nil
		fade(arm.elbow)
	end
	return left
end

return InfectedMotion
