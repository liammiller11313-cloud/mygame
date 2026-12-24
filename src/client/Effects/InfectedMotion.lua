--!nonstrict
--[[
	InfectedMotion — what a screen adds to a zombie on top of its clips.

	A clip knows nothing of what happens to the body it plays on: that it is about to
	claw, that it has just been shoved, that its feet have stopped. Each of those is a
	few joints turned for a moment, worked out here and drawn on this screen only:

	  claw    a Common's. The server only counts it (Attributes.Infected.Claw). Both arms
	          are drawn up and swung down through the front, one hand ahead of the other,
	          the chest goes in after them, and the hands are down as the damage lands.
	  arms    a special's. The server really raises those for a wind-up and lowers them as
	          the blow lands. Here they swing up and strike down instead of jumping.
	  reel    a shove (Attributes.Infected.Shoved): thrown the way the push went with the
	          arms up, and straight again as the stumble ends.
	  sway    the chest lags behind the feet when they start, stop or turn.
	  flinch  a hit. InfectedPoseController works it out and hands it in as two turns.

	── WHERE IT GOES ───────────────────────────────────────────────────────────
	Into Motor6D.C0, with the clip playing on top. Anything put in Transform on a body
	whose clips play is gone by the next frame. What the server holds in C0 is what
	every turn is laid on: it is remembered, put back exactly when there is nothing left
	to add, and taken afresh the moment the server has written something new.

	THIS IS THE ONLY WRITER of a zombie's C0 on a client. Two of them would each take the
	other's turn for the server's, and the body would stay bent.

	── WHAT IT MAY NOT DO ──────────────────────────────────────────────────────
	Move the root: the shooting code compares exactly that between the server and each
	screen. Nor take the head far from where the server has it, because the server
	judges a headshot by its own copy, which does none of this. That is what the angles
	below are for, and why everything added up stops at MOST.

	Nothing here runs by itself. InfectedPoseController steps each body, decides from how
	far off it is what is worth drawing, and says when one has died or gone.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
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
	written: CFrame?, -- and what that made; nil while the joint is the server's own
	last: Vector3?, -- on a dying body, what it had when it died
}

type Arm = {
	joint: Joint,
	height: number, -- how far up in front the server holds it, from hanging
	lift: number, -- and how much further up it is drawn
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
	hips: { Joint },
	arms: { Arm }, -- the left one first
	raises: boolean, -- the server raises this one's arms itself
	hand: number, -- 0 or 1, which hand leads
	lazy: boolean,
	small: number, -- what LEVER makes of every tilt

	clock: number,
	swing: Swing?,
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
	return { motor = motor, base = motor.C0, turn = Vector3.zero, written = nil, last = nil }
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
     there is none left. ]]
local function put(joint: Joint?, turn: Vector3)
	if not joint then
		return
	end
	local still = turn.Magnitude < STILL
	if (still and not joint.written) or not joint.motor.Parent then
		return
	end
	look(joint)
	local ours = joint.written
	if still then
		if ours then
			joint.motor.C0 = joint.base
			joint.written = nil
			joint.turn = Vector3.zero
		end
		return
	end
	if ours and (turn - joint.turn).Magnitude < STEP then
		return
	end
	local base = joint.base
	local posed = CFrame.fromAxisAngle(turn.Unit, turn.Magnitude) * base.Rotation + base.Position
	joint.motor.C0 = posed
	joint.written = posed
	joint.turn = turn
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

local SHOULDERS = { { "Left Arm", "LeftUpperArm" }, { "Right Arm", "RightUpperArm" } }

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
		arms = {},
		raises = raises,
		hand = random:NextInteger(0, 1),
		lazy = random:NextNumber() < CLAW.LazyBodies,
		small = small,
		clock = 0,
		swing = nil,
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
			table.insert(motion.arms, { joint = joint, height = heightOf(joint), lift = 0 })
		end
	end
	if not waist then
		for _, name in { "Left Leg", "Right Leg" } do
			local hip = jointOf(motors[name])
			if hip then
				table.insert(motion.hips, hip)
			end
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
	if swing and swing.over < math.huge then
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
	motion.lean, motion.twist = lean, twist

	local over = if calm then Vector3.zero else overNow(motion, 0)
	local reeling = over ~= Vector3.zero
	for index, arm in motion.arms do
		local lift = 0
		if swing then
			lift = liftAt(swing, index, swing.age - (if index == swing.lead then 0 else CLAW.Lag))
		end
		if reeling then
			-- Whichever has the arm higher: a claw that was on its way, or the shove.
			local thrown = REEL.Arms * CLAW.Top * (if index == motion.hand + 1 then 1 else REEL.OtherArm)
			lift = math.max(lift, thrown * over.Magnitude - arm.height)
		end
		arm.lift = lift
		put(arm.joint, Vector3.xAxis * lift)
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
			-twist * CLAW.HeadTwist,
			roll * SWAY.Head
		) + overNow(motion, REEL.HeadLag) * REEL.Head
		chest = heldTo(chest, MOST) * motion.small
		head *= motion.small
	end
	-- Only for what is added here: the flinch rocks a body as one piece, legs and all.
	local tilt = math.sqrt(chest.X * chest.X + chest.Z * chest.Z)
	local back = if tilt > LEGS_FROM then LEGS_BACK * (1 - LEGS_FROM / tilt) else 0
	local legs = Vector3.new(-chest.X * back, 0, -chest.Z * back)
	put(motion.chest, heldTo(chest + chestTurn, MOST * motion.small))
	put(motion.head, heldTo(head + headTurn, MOST))
	for _, hip in motion.hips do
		put(hip, legs)
	end
end

--[[ True while something is going on that a skipped frame would show. A special standing
     there with its arms up is not. ]]
function InfectedMotion.isBusy(motion: Motion): boolean
	local swing = motion.swing
	if swing and (swing.over < math.huge or swing.age < swing.raise + CLAW.Lag) then
		return true
	end
	return motion.clock - motion.reelAt < motion.reelFor
end

--[[ One frame of a body too far off for anything but a flinch. Whatever else it was in the
     middle of is put back. ]]
function InfectedMotion.stepFar(motion: Motion, chestTurn: Vector3, headTurn: Vector3)
	if motion.at or motion.swing or motion.reelFor > 0 then
		endSway(motion)
		motion.swing = nil
		motion.lean, motion.twist = 0, 0
		motion.reelFor = 0
		for _, arm in motion.arms do
			arm.lift = 0
			put(arm.joint, Vector3.zero)
		end
		for _, hip in motion.hips do
			put(hip, Vector3.zero)
		end
	end
	put(motion.chest, chestTurn)
	put(motion.head, headTurn)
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
	return false
end

--[[ Puts every joint back as the server has it. ]]
function InfectedMotion.release(motion: Motion)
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
		local last = joint.last or joint.turn
		joint.last = last
		put(joint, last * motion.fade)
		left = left or joint.written ~= nil
	end
	fade(chest)
	fade(motion.head)
	for _, hip in motion.hips do
		fade(hip)
	end
	for _, arm in motion.arms do
		-- The server lowers a dead special's arms, and that is one more jump to take off.
		if look(arm.joint) then
			local height = heightOf(arm.joint)
			arm.lift += arm.height - height
			arm.height = height
		end
		put(arm.joint, Vector3.xAxis * (arm.lift * motion.fade))
		left = left or arm.joint.written ~= nil
	end
	return left
end

return InfectedMotion
