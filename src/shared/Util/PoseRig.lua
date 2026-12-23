--!strict
--[[
	PoseRig — the arithmetic behind the code-built survivor poses.

	Nobody on this project can publish an animation, so a downed, hanging or
	pinned teammate is posed by writing each joint's Transform from code
	(SurvivorPoseController does the writing). This module is the maths that
	decides WHAT to write: it finds the joints on a real avatar, turns a pose
	from SurvivorPoseConfig into one Transform per joint, and answers the few
	geometric questions the fits ask (where the shoulders are, how low the
	lowest corner sits, how to reach a hand to a point).

	── PURE, ON PURPOSE ────────────────────────────────────────────────────────
	No RunService, no Players, no Workspace. It reads only the rig it is handed
	and the config, so studio-scripts/PoseSelfTest.lua can run it from the
	command bar and a plain Luau harness can run it with a CFrame stand-in.
	scripts/pose_previz.py ports these same formulas to Python to check and draw
	every pose offline; the --compare loop proves the two agree on real rigs.

	── HOW A POSE BECOMES TRANSFORMS ───────────────────────────────────────────
	The engine places every body part as Part1 = Part0 * C0 * Transform * C1⁻¹.
	A pose says how each SEGMENT (pelvis, chest, head, upper arm, forearm, ...)
	is turned in the pose frame F, the frame on the floor under the body. For a
	joint from P0 to P1 the Transform that produces that is

		T = Q⁻¹ * (S[P0]⁻¹ * S[P1]) * Q,   Q = rest rotation of P0 * C0.Rotation

	which turns the limb about its own pivot and stays right on a rig whose
	joints are turned at rest (R6's are a quarter-turn; R15's are not), so the
	same pose reads the same on both. The root joint is solved the other way
	round: decide where the pelvis part must be in the world, and work the
	Transform back out of the joint equation. That is what lets a pose lie a
	body on the floor wherever the invisible root actually stands.

	R6 has one part per limb, so a bent elbow or knee is drawn by aiming the
	whole limb along the chord from the joint to the hand or sole of the bent
	R15 limb (R6Fold in the config holds the proportions).

	── RULES THE PYTHON PORT MUST MATCH ────────────────────────────────────────
	Everything below that is geometry rather than engine plumbing is a pure
	function here, so the offline cross-check can run it beside its Python port
	value for value. Each one's comment states the rule to that precision:
	  * segments: the aim yaw turns the right arm about F's vertical (aimYaw);
	    a slide's twist turns the chest and what hangs from it back about the
	    same vertical, and arms "hold" hang from the facing, not the chest;
	  * holdTurn: what keeps a gun pointing where the avatar's own animation
	    points it while the chest under it leans and turns;
	  * twoBone: the elbow's rest direction comes from the elbow hinge, never
	    from the shoulder-to-elbow vector;
	  * wallFold: the slide-first wall fold for a body lying on the floor;
	  * liftToFloor: the root lifted so a blended body never sinks too deep;
	  * ledgeHang: where a hanging body goes and its hands hold on, from the
	    rig's own arms;
	  * ledgeTargets: the hand targets on the lip, with R6's outward slide;
	  * shoulders: the shoulder pivots, worked down the trunk chain only.
	"F" is the pose frame (x right, y up, z BACK) and "s" the rig's scale.

	── COST ────────────────────────────────────────────────────────────────────
	Reading a joint's C0 or C1 on a real avatar makes a fresh CFrame each time,
	so the rest data is checked against the joints at most once per frame once
	the caller numbers its frames (newFrame). Without that (the command-bar
	self-test, the offline harness) every call checks, as before.

	── WHAT IT REFUSES ─────────────────────────────────────────────────────────
	resolve() turns down any rig it cannot pose honestly (a missing limb, two
	joints on one part, a ragdolled body, joints that physics drives) and says
	why in a short sentence. A refused body is simply left to its animations.
]]

local SurvivorPoseConfig = require(script.Parent.Parent.Config.SurvivorPoseConfig)
local RigUtil = require(script.Parent.RigUtil)

local FIT = SurvivorPoseConfig.Fit
local LEDGE = SurvivorPoseConfig.Ledge
local FOLD = SurvivorPoseConfig.R6Fold

local PoseRig = {}

export type Rig = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	kind: string,
	jointType: string,
	joints: { any },
}
export type Pose = { [string]: any }
export type Targets = { [string]: Vector3 }

type Arm = { u: Vector3, f: Vector3, c: Vector3, front: Vector3, reach: number, deep: number }
type Measure = { legLen: number, torsoLen: number, arms: { [string]: Arm } }
type Derived = {
	revision: number,
	checked: number,
	scale: number,
	c0: { [any]: CFrame },
	c1: { [any]: CFrame },
	c0inv: { [any]: CFrame },
	c1inv: { [any]: CFrame },
	q: { [any]: CFrame },
	qinv: { [any]: CFrame },
	plain: { [any]: boolean },
	rest: { [string]: CFrame },
	restRot: { [string]: CFrame },
	parts: { [string]: BasePart },
	sizes: { [string]: Vector3 },
	byName: { [string]: any },
	chains: { [string]: { any } },
	hip: Vector3,
	hipShift: CFrame,
	measure: Measure?,
}

local rad = math.rad
local deg = math.deg
local IDENTITY = CFrame.identity

--[[ Where the hip centre sits on a standing body of standard size, in the pose
     frame: on the floor's vertical under the root, two studs up. A pose that
     gives no pelvis is standing. ]]
local STANDING_PELVIS = Vector3.new(0, 2, 0)

--[[ The R15 wall fold's limits (spec delta D4): past these a folded knee
     turns the shin through the thigh and a folded thigh lies in the chest.
     R6's thigh limit is Fit.FoldHipMaxR6. ]]
local FOLD_KNEE_MAX = 150
local FOLD_HIP_MAX = 140
--[[ How far out from its shoulder, in studs times scale, an R6 hand may slide
     along the lip while the rigid arm is pulled up past it (ledgeTargets). ]]
local R6_SPREAD_MAX = 1.5

--[[ Which segment of the pose each body part follows, keyed by the part's own
     name (the end Roblox's own animations address). R6's single torso is the
     chest, so an R6 waist bend lands in the torso and the legs counter-turn on
     their own; its single arm and leg carry the folded elbow and knee. ]]
local R15_SEGMENT: { [string]: string } = table.freeze({
	LowerTorso = "pelvis",
	UpperTorso = "chest",
	Head = "head",
	RightUpperArm = "armR",
	RightLowerArm = "foreR",
	RightHand = "handR",
	LeftUpperArm = "armL",
	LeftLowerArm = "foreL",
	LeftHand = "handL",
	RightUpperLeg = "legR",
	RightLowerLeg = "shinR",
	RightFoot = "footR",
	LeftUpperLeg = "legL",
	LeftLowerLeg = "shinL",
	LeftFoot = "footL",
})
local R6_SEGMENT: { [string]: string } = table.freeze({
	Torso = "chest",
	Head = "head",
	["Right Arm"] = "armR",
	["Left Arm"] = "armL",
	["Right Leg"] = "legR",
	["Left Leg"] = "legL",
})

--[[ Hands and feet are optional on R15: plenty of avatars end the arm at the
     forearm, and a pose still reads without them. Nothing on R6 is optional. ]]
local R15_REQUIRED = table.freeze({
	"LowerTorso",
	"UpperTorso",
	"Head",
	"RightUpperArm",
	"RightLowerArm",
	"LeftUpperArm",
	"LeftLowerArm",
	"RightUpperLeg",
	"RightLowerLeg",
	"LeftUpperLeg",
	"LeftLowerLeg",
})
local R6_REQUIRED = table.freeze({ "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" })

--[[ The joints an "upper" pose takes over (the Jockey's claw, the struggle),
     by the part each one drives. Everything else, the legs above all, stays
     on the avatar's own walk. ]]
PoseRig.UPPER_R15 = table.freeze({
	"UpperTorso",
	"Head",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
})
PoseRig.UPPER_R6 = table.freeze({ "Head", "Right Arm", "Left Arm" })

--[[ Whether a pose leaves this arm on the avatar's own animation, which is
     where the gun is held: `arms` "hold" leaves both, "holdR" the right alone
     (a one-handed weapon, with the left arm the pose's). Nothing below such an
     arm's shoulder is written, and the shoulder is only turned by what keeps
     the arm as that animation has it (holdTurn). ]]
local function holds(arms: any, side: string): boolean
	return arms == "hold" or (arms == "holdR" and side == "R")
end

--[[ The field names one side of the body uses, built once rather than glued
     together with .. every frame. ]]
local SIDE_KEYS: { [string]: { [string]: string } } = table.freeze({
	R = table.freeze({
		shoulder = "shoulderR",
		elbow = "elbowR",
		wrist = "wristR",
		hip = "hipR",
		knee = "kneeR",
		ankle = "ankleR",
		arm = "armR",
		fore = "foreR",
		hand = "handR",
		leg = "legR",
		shin = "shinR",
		foot = "footR",
		upperArm = "RightUpperArm",
		lowerArm = "RightLowerArm",
		handPart = "RightHand",
		upperLeg = "RightUpperLeg",
		lowerLeg = "RightLowerLeg",
		footPart = "RightFoot",
		r6Arm = "Right Arm",
		r6Leg = "Right Leg",
	}),
	L = table.freeze({
		shoulder = "shoulderL",
		elbow = "elbowL",
		wrist = "wristL",
		hip = "hipL",
		knee = "kneeL",
		ankle = "ankleL",
		arm = "armL",
		fore = "foreL",
		hand = "handL",
		leg = "legL",
		shin = "shinL",
		foot = "footL",
		upperArm = "LeftUpperArm",
		lowerArm = "LeftLowerArm",
		handPart = "LeftHand",
		upperLeg = "LeftUpperLeg",
		lowerLeg = "LeftLowerLeg",
		footPart = "LeftFoot",
		r6Arm = "Left Arm",
		r6Leg = "Left Leg",
	}),
})
local SIDES = table.freeze({ "R", "L" })

--[[ Every field a compiled pose carries, with its value when the config block
     leaves it out. Filling them all in once, at compile, is what lets the
     per-frame code add motion to any field without asking whether it exists. ]]
local VECTOR_FIELDS = table.freeze({
	"trunk",
	"waist",
	"neck",
	"shoulderR",
	"shoulderL",
	"wristR",
	"wristL",
	"hipR",
	"hipL",
	"ankleR",
	"ankleL",
})
local BEND_FIELDS = table.freeze({ "elbowR", "elbowL", "kneeR", "kneeL" })

--[[ Rest data per rig, rebuilt whenever any C0 or C1 differs from the copy
     taken last time. Keyed weakly, so a rig nobody holds any more takes its
     cache with it. ]]
local derivedOf: { [any]: Derived } = setmetatable({}, { __mode = "k" }) :: any
local maskCache: { [any]: { [string]: { [string]: boolean } } } = setmetatable({}, { __mode = "k" }) :: any
local revisionCounter = 0
--[[ The caller's frame number (newFrame). Zero until a caller starts counting:
     then every lookup re-checks the joints, which is what a one-off caller
     such as the command-bar self-test wants. ]]
local frameStamp = 0
--[[ One segment's inverse per solve, shared by every joint that hangs off it.
     solve() is never re-entered, so one scratch table serves every call. ]]
local solveInverses: { [string]: CFrame } = {}

-- ── small maths ─────────────────────────────────────────────────────────────

local function angles(v: Vector3): CFrame
	return CFrame.Angles(rad(v.X), rad(v.Y), rad(v.Z))
end

local function bend(degrees: number): CFrame
	return CFrame.Angles(rad(degrees), 0, 0)
end

--[[ The R6 fold: the angle at the shoulder (or hip) between the straight limb
     and the chord from the joint to the end of an R15 limb bent by phi, whose
     two bones are a and b long. ]]
local function chord(phi: number, a: number, b: number): number
	local t = rad(phi)
	return deg(math.atan2(b * math.sin(t), a + b * math.cos(t)))
end

-- A vector turned about X by phi degrees: the elbow bend, without a CFrame.
local function turnX(v: Vector3, phi: number): Vector3
	local t = rad(phi)
	local c, s = math.cos(t), math.sin(t)
	return Vector3.new(v.X, v.Y * c - v.Z * s, v.Y * s + v.Z * c)
end

local function vec(pose: Pose, key: string, default: Vector3?): Vector3
	local value = pose[key]
	if typeof(value) == "Vector3" then
		return value
	end
	return default or Vector3.zero
end

local function num(pose: Pose, key: string): number
	local value = pose[key]
	return if typeof(value) == "number" then value else 0
end

-- The unit part of v square to the unit axis, or nil when v runs along it.
local function across(v: Vector3, axis: Vector3): Vector3?
	local w = v - axis * v:Dot(axis)
	if w.Magnitude < 1e-6 then
		return nil
	end
	return w.Unit
end

--[[
	The rotation that lays one bone chain onto a target: `chain` (shoulder to
	hand end, at rest) onto `target`, with the rest direction `side` turned to
	face `pole`. Two orthonormal frames, one built on each pair, and the
	rotation between them:

		[t̂, ê_w, t̂ × ê_w] · [ĉ, ê_l, ĉ × ê_l]ᵀ

	with ê_l = side square to ĉ and ê_w = pole square to t̂. If a pair runs
	parallel the frame falls back to a fixed axis (-Z, then X, then Y) rather
	than dividing by nothing; no real arm reaches that case.
]]
local function align(chain: Vector3, side: Vector3, target: Vector3, pole: Vector3): CFrame
	if chain.Magnitude < 1e-6 or target.Magnitude < 1e-6 then
		return IDENTITY
	end
	local c = chain.Unit
	local t = target.Unit
	local fromSide = across(side, c)
		or across(Vector3.new(0, 0, -1), c)
		or across(Vector3.xAxis, c)
		or Vector3.yAxis
	local toSide = across(pole, t)
		or across(Vector3.new(0, 0, -1), t)
		or across(Vector3.xAxis, t)
		or Vector3.yAxis
	local from = CFrame.fromMatrix(Vector3.zero, c, fromSide, c:Cross(fromSide))
	local to = CFrame.fromMatrix(Vector3.zero, t, toSide, t:Cross(toSide))
	return to * from:Inverse()
end

--[[ True when a rotation is exactly the identity. A joint whose Q is (every
     R15 joint on an avatar with square-on attachments) needs no Q⁻¹ * ... * Q
     around its turn, and leaving the two products out changes no digit. ]]
local function isIdentity(cf: CFrame): boolean
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return x == 0
		and y == 0
		and z == 0
		and r00 == 1
		and r11 == 1
		and r22 == 1
		and r01 == 0
		and r02 == 0
		and r10 == 0
		and r12 == 0
		and r20 == 0
		and r21 == 0
end

-- ── joints and rest data ────────────────────────────────────────────────────

--[[ C0 and C1 as the joint equation uses them. An AnimationConstraint (the
     newer avatar joint) keeps them on its two attachments, and its own C0/C1
     are read-only copies, so the attachments are the source. ]]
local function jointFrames(joint: any): (CFrame, CFrame)
	local att0, att1 = joint.att0, joint.att1
	if att0 and att1 then
		return att0.CFrame, att1.CFrame
	end
	return joint.inst.C0, joint.inst.C1
end

local function segmentsOf(kind: string): { [string]: string }
	return if kind == "R6" then R6_SEGMENT else R15_SEGMENT
end

local function pelvisName(kind: string): string
	return if kind == "R6" then "Torso" else "LowerTorso"
end

local function chestName(kind: string): string
	return if kind == "R6" then "Torso" else "UpperTorso"
end

--[[
	The rest pose, rebuilt only when a joint's C0 or C1 has changed since the
	last look (an avatar refit, a scale change). Rest[root] is the identity and
	every part's rest frame is its parent's times C0 * C1⁻¹, walked from the
	root out, which is the order resolve() stored the joints in.

	With frames numbered (newFrame), the joints are looked at once per frame
	and every later call that frame reuses the answer; the scale is re-read
	at that same look, since a HipHeight change moves it without touching any
	joint.
]]
local function refresh(rig: Rig): Derived
	local current = derivedOf[rig]
	if current then
		if frameStamp ~= 0 and current.checked == frameStamp then
			return current
		end
		local stale = false
		for _, joint in rig.joints do
			local c0, c1 = jointFrames(joint)
			if c0 ~= current.c0[joint] or c1 ~= current.c1[joint] then
				stale = true
				break
			end
		end
		if not stale then
			current.checked = frameStamp
			current.scale = SurvivorPoseConfig.standHeight(rig.model) / 3
			return current
		end
	end

	revisionCounter += 1
	local rootName = rig.root.Name
	local d: Derived = {
		revision = revisionCounter,
		checked = frameStamp,
		scale = SurvivorPoseConfig.standHeight(rig.model) / 3,
		c0 = {},
		c1 = {},
		c0inv = {},
		c1inv = {},
		q = {},
		qinv = {},
		plain = {},
		rest = { [rootName] = IDENTITY },
		restRot = { [rootName] = IDENTITY },
		parts = { [rootName] = rig.root },
		sizes = { [rootName] = rig.root.Size },
		byName = {},
		chains = {},
		hip = Vector3.zero,
		hipShift = IDENTITY,
		measure = nil,
	}
	for _, joint in rig.joints do
		local c0, c1 = jointFrames(joint)
		d.c0[joint] = c0
		d.c1[joint] = c1
		d.c0inv[joint] = c0:Inverse()
		d.c1inv[joint] = c1:Inverse()
		local parentRest = d.rest[joint.parent] or IDENTITY
		local rest = parentRest * c0 * d.c1inv[joint]
		d.rest[joint.name] = rest
		d.restRot[joint.name] = rest.Rotation
		d.parts[joint.name] = joint.part1
		d.sizes[joint.name] = joint.part1.Size
		d.byName[joint.name] = joint
		local q = parentRest.Rotation * c0.Rotation
		d.q[joint] = q
		d.qinv[joint] = q:Inverse()
		d.plain[joint] = isIdentity(q)
	end

	--[[ The hip centre, in the pelvis part's own space: the midpoint of the two
	     hip pivots. Worked through the rest frames rather than read straight
	     off the C0s, so it is still right on a rig whose hips hang off some
	     other part. ]]
	local keys = SIDE_KEYS
	local legR = if rig.kind == "R6" then keys.R.r6Leg else keys.R.upperLeg
	local legL = if rig.kind == "R6" then keys.L.r6Leg else keys.L.upperLeg
	local sum, count = Vector3.zero, 0
	for _, joint in rig.joints do
		if joint.name == legR or joint.name == legL then
			sum += (d.rest[joint.parent] or IDENTITY) * d.c0[joint].Position
			count += 1
		end
	end
	local pelvisRest = d.rest[pelvisName(rig.kind)] or IDENTITY
	if count > 0 then
		d.hip = pelvisRest:PointToObjectSpace(sum / count)
	else
		local part = d.parts[pelvisName(rig.kind)]
		d.hip = Vector3.new(0, if part then -part.Size.Y / 2 else 0, 0)
	end
	d.hipShift = CFrame.new(-d.hip)

	--[[ Each shoulder's chain: the joints from the root down to the part the
	     shoulder hangs off (root and waist on R15, the root alone on R6), so
	     the ledge can find its shoulders without solving the whole body. ]]
	for _, side in SIDES do
		local shoulder = d.byName[if rig.kind == "R6" then keys[side].r6Arm else keys[side].upperArm]
		local chain = {}
		local link = if shoulder then d.byName[shoulder.parent] else nil
		while link do
			table.insert(chain, 1, link)
			link = if link.root then nil else d.byName[link.parent]
		end
		d.chains[side] = chain
	end

	derivedOf[rig] = d
	return d
end

local function jointNamed(rig: Rig, name: string): any
	for _, joint in rig.joints do
		if joint.name == name then
			return joint
		end
	end
	return nil
end

-- The lowest point of a box of `size` placed at `cf`, along `axis` (any unit direction).
local function boxLow(size: Vector3, cf: CFrame, axis: Vector3): number
	local reach = math.abs(cf.XVector:Dot(axis)) * size.X
		+ math.abs(cf.YVector:Dot(axis)) * size.Y
		+ math.abs(cf.ZVector:Dot(axis)) * size.Z
	return cf.Position:Dot(axis) - reach / 2
end

--[[ How thick the end of a hanging R15 arm (a hand of `size`, or a forearm
     with no hand) is toward the wall. An arm raised overhead with its elbow out
     at the side has turned a quarter turn, which brings its X round to the wall;
     but the elbow's pole leans back off the wall as well (PoleBack against
     PoleOut), and that takes some of the turn back and lets its Z in. So the two
     are weighed by the pole, and a square arm, the block body's, comes out as
     thick as it is. Taking Z alone, as alpha61 did, or X alone put the arms of
     broad- or narrow-handed avatars through the wall, or left them hovering. ]]
local function wallSide(size: Vector3): number
	return (size.X * LEDGE.PoleOut + size.Z * LEDGE.PoleBack) / (LEDGE.PoleOut + LEDGE.PoleBack)
end

--[[
	The rig's own measurements, from its rest pose: how long the legs and the
	trunk are, and per side what the ledge needs of the arm. Cached with the rest
	data and rebuilt with it.

	  u, f   the two bones the grip reaches with: shoulder pivot to elbow pivot,
	         elbow pivot to the hand's end (R6: the whole arm, and nothing)
	  c      the arm laid straight, shoulder pivot to the hand's end
	  reach  how far the hand's end gets from the shoulder with the elbow kept
	         at Ledge.ElbowBend: |u + Rx(ElbowBend) f| (R6: |c|)
	  deep   half of what the arm's end is thick toward the wall: wallSide of the
	         hand, or of the forearm where there is no hand (R6: the arm's Z,
	         since aim turns that arm's front to the wall)
	  front  the arm's rest front, for aim
]]
local function measure(rig: Rig): Measure
	local d = refresh(rig)
	local cached = d.measure
	if cached then
		return cached
	end
	local kind = rig.kind
	local arms: { [string]: Arm } = {}
	for _, side in SIDES do
		local keys = SIDE_KEYS[side]
		if kind == "R6" then
			local shoulder = jointNamed(rig, keys.r6Arm)
			local size = d.sizes[keys.r6Arm]
			if shoulder and size then
				local pivot = (d.rest[shoulder.parent] or IDENTITY) * d.c0[shoulder].Position
				local tip = d.rest[keys.r6Arm] * Vector3.new(0, -size.Y / 2, 0)
				local c = tip - pivot
				arms[side] = {
					u = c,
					f = Vector3.zero,
					c = c,
					front = d.restRot[keys.r6Arm] * Vector3.new(0, 0, -1),
					reach = c.Magnitude,
					deep = size.Z / 2,
				}
			end
		else
			local shoulder = jointNamed(rig, keys.upperArm)
			local elbow = jointNamed(rig, keys.lowerArm)
			local lower = d.sizes[keys.lowerArm]
			if shoulder and elbow and lower then
				local pivot = (d.rest[shoulder.parent] or IDENTITY) * d.c0[shoulder].Position
				local elbowPivot = (d.rest[elbow.parent] or IDENTITY) * d.c0[elbow].Position
				local hand = d.sizes[keys.handPart]
				local tip = if hand
					then d.rest[keys.handPart] * Vector3.new(0, -hand.Y / 2, 0)
					else d.rest[keys.lowerArm] * Vector3.new(0, -lower.Y / 2, 0)
				local u = elbowPivot - pivot
				local f = tip - elbowPivot
				arms[side] = {
					u = u,
					f = f,
					c = u + f,
					front = d.restRot[keys.upperArm] * Vector3.new(0, 0, -1),
					reach = (u + turnX(f, LEDGE.ElbowBend)).Magnitude,
					deep = wallSide(hand or lower) / 2,
				}
			end
		end
	end

	-- Leg and trunk lengths, standing: hip centre to sole, hip centre to crown.
	local hipRest = (d.rest[pelvisName(kind)] or IDENTITY) * d.hip
	local sole = math.huge
	for _, side in SIDES do
		local keys = SIDE_KEYS[side]
		local name = if kind == "R6"
			then keys.r6Leg
			elseif d.sizes[keys.footPart] then keys.footPart
			else keys.lowerLeg
		local size = d.sizes[name]
		if size then
			sole = math.min(sole, boxLow(size, d.rest[name], Vector3.yAxis))
		end
	end
	if sole == math.huge then
		sole = hipRest.Y - 2
	end
	local head = d.sizes.Head
	local crown = if head then -boxLow(head, d.rest.Head, -Vector3.yAxis) else hipRest.Y + 3

	local result: Measure = {
		legLen = math.max(hipRest.Y - sole, 0.5),
		torsoLen = math.max(crown - hipRest.Y, 0.5),
		arms = arms,
	}
	d.measure = result
	return result
end

-- ── segments ────────────────────────────────────────────────────────────────

--[[
	Each segment's rotation in the pose frame, from the pose's angles (spec B1:
	degrees, in the PARENT segment's axes). An IK override replaces an arm
	outright: with the upper arm overridden, a forearm or hand the override
	leaves out follows the segment above it straight.

	The downed aim's yaw (spec delta D6) is the pose's `aimYaw` field, in
	degrees, already weighted and clamped: it turns the right upper arm about
	F's vertical BEFORE the shoulder angles act, so the forearm and pistol
	swing round with it instead of the arm rolling about its own length:

		S.armR = Ry(aimYaw) * (S.chest * A(shoulderR))       (aimYaw absent: 0)

	On R6 the elbow's chord fold is applied after that, on the turned arm.

	A slide's `twist`, in degrees, is how far F is turned away from where the
	body faces, because its legs point where it is going. The chest is turned
	back by it about the same vertical, so the head and the gun stay on the
	facing whichever way the legs go:

		S.chest = Ry(-twist) * (S.pelvis * A(waist))        (twist absent: 0)

	An arm the pose leaves in the avatar's own hold (`arms`, see holds) hangs
	from the facing instead of the chest, since that hold does not lean with
	the body: its angles here only stand in for the hold, for the floor fit and
	the offline pictures, and the controller writes the live one (holdTurn).

		S.arm = Ry(-twist) * A(shoulder)
]]
local function segments(kind: string, pose: Pose, overrides: { [string]: CFrame }?): { [string]: CFrame }
	local pelvis = angles(vec(pose, "trunk"))
	local chest = pelvis * angles(vec(pose, "waist"))
	local twist = num(pose, "twist")
	local facing = IDENTITY
	if twist ~= 0 then
		facing = CFrame.Angles(0, -rad(twist), 0)
		chest = facing * chest
	end
	local out: { [string]: CFrame } = {
		pelvis = pelvis,
		chest = chest,
		head = chest * angles(vec(pose, "neck")),
	}
	local r6 = kind == "R6"
	local aimYaw = num(pose, "aimYaw")
	for _, side in SIDES do
		local keys = SIDE_KEYS[side]
		local held = if overrides then overrides[keys.arm] else nil
		local arm = held
		if not arm then
			arm = (if holds(pose.arms, side) then facing else chest) * angles(vec(pose, keys.shoulder))
			if side == "R" and aimYaw ~= 0 then
				arm = CFrame.Angles(0, rad(aimYaw), 0) * arm
			end
		end
		local leg = pelvis * angles(vec(pose, keys.hip))
		if r6 then
			out[keys.arm] = held or arm * bend(chord(num(pose, keys.elbow), FOLD.ArmUpper, FOLD.ArmLower))
			out[keys.leg] = leg * bend(-chord(num(pose, keys.knee), FOLD.LegUpper, FOLD.LegLower))
		else
			local fore, hand
			if held then
				fore = (overrides :: { [string]: CFrame })[keys.fore] or held
				hand = (overrides :: { [string]: CFrame })[keys.hand] or fore
			else
				fore = arm * bend(num(pose, keys.elbow))
				hand = fore * angles(vec(pose, keys.wrist))
			end
			local shin = leg * bend(-num(pose, keys.knee))
			out[keys.arm] = arm
			out[keys.fore] = fore
			out[keys.hand] = hand
			out[keys.leg] = leg
			out[keys.shin] = shin
			out[keys.foot] = shin * angles(vec(pose, keys.ankle))
		end
	end
	return out
end

--[[ The root joint's Transform (spec A4): put the pelvis part's hip centre on
     the pose's pelvis point in F, turned as its segment says on top of its own
     rest turn, then read the Transform back out of
     Part1 = Part0 * C0 * T * C1⁻¹. ]]
local function rootTransform(
	d: Derived,
	joint: any,
	seg1: CFrame,
	pose: Pose,
	frame: CFrame,
	rootInverse: CFrame,
	scale: number
): CFrame
	local hip = frame * (vec(pose, "pelvis", STANDING_PELVIS) * scale)
	local world = frame.Rotation * seg1 * d.restRot[joint.name]
	local desired = CFrame.new(hip) * world * d.hipShift
	return d.c0inv[joint] * (rootInverse * desired) * d.c1[joint]
end

--[[ Any other joint (spec A4): the turn from its parent segment to its own,
     T = Q⁻¹ * (S[P0]⁻¹ * S[P1]) * Q, rotation only, so the limb turns about
     its own pivot. `inverse0` is S[P0]⁻¹, worked out once per solve. ]]
local function childTransform(d: Derived, joint: any, inverse0: CFrame, seg1: CFrame): CFrame
	local relative = inverse0 * seg1
	if d.plain[joint] then
		return relative
	end
	return d.qinv[joint] * relative * d.q[joint]
end

-- S[name]⁻¹ for this solve, worked out the first time a joint asks for it.
local function inverseOf(S: { [string]: CFrame }, name: string?): CFrame
	local key = name or ""
	local cached = solveInverses[key]
	if cached then
		return cached
	end
	local segment = (if name then S[name] else nil) or IDENTITY
	local inverse = segment:Inverse()
	solveInverses[key] = inverse
	return inverse
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ Starts a new frame for the per-frame caller (SurvivorPoseController calls
     it once at the top of each PreSimulation step): from now on each rig's
     joints are compared with the cached rest data once per frame, not once
     per question. ]]
function PoseRig.newFrame()
	frameStamp += 1
end

--[[
	Finds the body joints of a character, or says why it will not pose it.

	One pass over the descendants. AnimationConstraint is asked for first, as
	the engine's own docs advise; its parts are its attachments' parents. Each
	joint is keyed by the part it drives, because that is what the engine
	matches animations by and joint NAMES under the newer avatar joints are not
	something to rely on. Anything inside an accessory is skipped, and so is a
	joint whose part is no longer in the body (a limb torn off and left
	dangling from its joint): that limb simply counts as missing.

	A reason that begins "missing" or "no " is a body still arriving over the
	network, or a part of it in flux: the controller retries those for a while.
	Every other reason is a rig this will not touch.
]]
function PoseRig.resolve(model: Model): (Rig?, string?)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil, "no Humanoid"
	end
	local root = RigUtil.getRoot(model)
	if not root then
		return nil, "no root part"
	end
	local kind = RigUtil.rigTypeOf(model)
	local segOf = segmentsOf(kind)

	local found: { [string]: any } = {}
	local jointType: string? = nil
	local mixed = false
	for _, descendant in model:GetDescendants() do
		local d = descendant :: any
		local part0: any, part1: any, att0: any, att1: any, class: string = nil, nil, nil, nil, ""
		if d:IsA("AnimationConstraint") then
			att0, att1 = d.Attachment0, d.Attachment1
			part0 = if att0 then att0.Parent else nil
			part1 = if att1 then att1.Parent else nil
			class = "AnimationConstraint"
		elseif d:IsA("Motor6D") then
			part0, part1 = d.Part0, d.Part1
			class = "Motor6D"
		elseif d.Name == "FL_Ragdoll" and d:IsA("BallSocketConstraint") then
			return nil, "ragdolled (FL_Ragdoll)"
		else
			continue
		end
		if d:FindFirstAncestorWhichIsA("Accoutrement") then
			continue
		end
		if not part1 or not part1:IsA("BasePart") or segOf[part1.Name] == nil then
			continue
		end
		if not part1:IsDescendantOf(model) then
			continue
		end
		local name = part1.Name
		if found[name] then
			return nil, "two joints drive " .. name
		end
		if not part0 or not part0:IsA("BasePart") or not part0:IsDescendantOf(model) then
			return nil, "missing the Part0 of the " .. name .. " joint"
		end
		if jointType and jointType ~= class then
			mixed = true
		end
		jointType = jointType or class
		if d.Enabled == false then
			return nil, name .. " joint is disabled"
		end
		if class == "AnimationConstraint" and d.IsKinematic == false then
			return nil, name .. " AnimationConstraint is not kinematic"
		end
		found[name] = {
			inst = d,
			name = name,
			parent = part0.Name,
			part0 = part0,
			part1 = part1,
			att0 = att0,
			att1 = att1,
			root = false,
		}
	end
	if mixed then
		return nil, "Motor6D and AnimationConstraint mixed"
	end

	local missing = {}
	for _, name in (if kind == "R6" then R6_REQUIRED else R15_REQUIRED) do
		if not found[name] then
			table.insert(missing, name)
		end
	end
	if #missing > 0 then
		return nil, "missing " .. table.concat(missing, ", ")
	end

	local pelvis = found[pelvisName(kind)]
	if pelvis.part0 ~= root then
		return nil, "missing the root joint from " .. root.Name .. " to " .. pelvis.name
	end
	pelvis.root = true

	-- Walk out from the root so every joint comes after its parent.
	local ordered = {}
	local reached: { [Instance]: boolean } = { [root] = true }
	local progressed = true
	while progressed do
		progressed = false
		for name, joint in found do
			if not joint.queued and reached[joint.part0] then
				if joint.part0 == root and not joint.root then
					return nil,
						"missing the joint between " .. name .. " and the body (it hangs off the root)"
				end
				joint.queued = true
				reached[joint.part1] = true
				table.insert(ordered, joint)
				progressed = true
			end
		end
	end
	for name, joint in found do
		if not joint.queued then
			return nil, "missing a joint chain from " .. name .. " to the root"
		end
		joint.queued = nil
	end

	local rig: Rig = {
		model = model,
		humanoid = humanoid,
		root = root,
		kind = kind,
		jointType = jointType or "Motor6D",
		joints = ordered,
	}
	return rig, nil
end

--[[ Whether every joint is still there, switched on and (for the newer
     avatar joints) still kinematic, with its part still in the body. Asked
     every frame before anything is written: a constraint that physics has
     taken over would turn every write into a force pulling against it. ]]
function PoseRig.valid(rig: Rig): (boolean, string?)
	if rig.root.Parent == nil then
		return false, "root removed"
	end
	for _, joint in rig.joints do
		local inst = joint.inst
		if inst.Parent == nil or joint.part1.Parent == nil then
			return false, joint.name .. " joint removed"
		end
		if inst.Enabled == false then
			return false, joint.name .. " joint disabled"
		end
		if joint.att0 then
			if joint.att0.Parent == nil or joint.att1.Parent == nil then
				return false, joint.name .. " attachment removed"
			end
			if inst.IsKinematic == false then
				return false, joint.name .. " AnimationConstraint is not kinematic"
			end
		end
	end
	return true, nil
end

--[[
	A config block as a pose for one rig kind: vectors become Vector3, bends
	and strings pass through, `r6_<field>` replaces `<field>` on R6 and is
	dropped on R15, and every field the block leaves out is filled with its
	rest value (pelvis standing, angles zero, anchor "root", mask "full").
	The result is a fresh table the caller may change.
]]
function PoseRig.compile(raw: { [string]: any }, kind: string): Pose
	local pose: Pose = {
		anchor = "root",
		mask = "full",
		face = "root",
		arms = "",
		pelvis = STANDING_PELVIS,
	}
	for _, field in VECTOR_FIELDS do
		pose[field] = Vector3.zero
	end
	for _, field in BEND_FIELDS do
		pose[field] = 0
	end
	local r6 = kind == "R6"
	for key, value in raw do
		local field = key
		local prefixed = string.match(key, "^r6_(.+)$")
		if prefixed then
			if not r6 then
				continue
			end
			field = prefixed
		elseif r6 and raw["r6_" .. key] ~= nil then
			continue
		end
		if type(value) == "table" then
			pose[field] = Vector3.new(value[1] or 0, value[2] or 0, value[3] or 0)
		else
			pose[field] = value
		end
	end
	return pose
end

--[[ standHeight / 3: how much bigger than the standard body this one is. Pose
     translations are multiplied by it and angles are not. Re-read once per
     frame with the rest data. ]]
function PoseRig.scale(rig: Rig): number
	return refresh(rig).scale
end

--[[
	The Transform for every joint of the rig, keyed by the name of the part it
	drives, that puts the body in `pose` in the pose frame `frame`, with the
	root where `rootCFrame` says it is drawn. `overrides` replaces segment
	rotations (armR, foreR, handR and the left ones) with IK answers.
]]
function PoseRig.solve(
	rig: Rig,
	pose: Pose,
	frame: CFrame,
	rootCFrame: CFrame,
	overrides: { [string]: CFrame }?
): { [string]: CFrame }
	local d = refresh(rig)
	local S = segments(rig.kind, pose, overrides)
	local segOf = segmentsOf(rig.kind)
	local scale = d.scale
	local rootInverse = rootCFrame:Inverse()
	table.clear(solveInverses)
	local out: { [string]: CFrame } = {}
	for _, joint in rig.joints do
		local seg1 = S[segOf[joint.name]] or IDENTITY
		if joint.root then
			out[joint.name] = rootTransform(d, joint, seg1, pose, frame, rootInverse, scale)
		else
			out[joint.name] = childTransform(d, joint, inverseOf(S, segOf[joint.parent]), seg1)
		end
	end
	return out
end

--[[ Where every part lands, given Transforms (a missing one counts as the
     identity) and the root's CFrame. Keyed by part name, the root included. ]]
function PoseRig.fk(rig: Rig, transforms: { [string]: CFrame }, rootCFrame: CFrame): { [string]: CFrame }
	local d = refresh(rig)
	local frames: { [string]: CFrame } = { [rig.root.Name] = rootCFrame }
	for _, joint in rig.joints do
		local parent = frames[joint.parent]
		if parent then
			frames[joint.name] = parent * d.c0[joint] * (transforms[joint.name] or IDENTITY) * d.c1inv[joint]
		end
	end
	return frames
end

--[[
	The lowest point, along `axis` (world up when nil), of the named parts'
	boxes, or of every body part but the root when `names` is nil. The floor
	fit asks it for heights and the ledge fit for depth into the wall.
]]
function PoseRig.lowest(rig: Rig, frames: { [string]: CFrame }, names: { string }?, axis: Vector3?): number
	local d = refresh(rig)
	local direction = axis or Vector3.yAxis
	local low = math.huge
	if names then
		for _, name in names do
			local size, cf = d.sizes[name], frames[name]
			if size and cf then
				low = math.min(low, boxLow(size, cf, direction))
			end
		end
	else
		for _, joint in rig.joints do
			local cf = frames[joint.name]
			if cf then
				low = math.min(low, boxLow(d.sizes[joint.name], cf, direction))
			end
		end
	end
	return low
end

--[[ The pelvis part, the chest part and the head: the parts that must never
     sink into the floor or push into a wall. One entry for R6's single torso. ]]
function PoseRig.coreNames(rig: Rig): { string }
	if rig.kind == "R6" then
		return { "Torso", "Head" }
	end
	return { "LowerTorso", "UpperTorso", "Head" }
end

--[[
	The fitted pelvis height for a pose lying or standing on the floor at
	floorY, returned in the pose's own units (the same units as pose.pelvis:
	studs on a standard body, multiplied by standHeight / 3 when drawn), so it
	can be put straight back into pelvis.y.

	1. The lowest corner of the pelvis part, chest part or head goes to
	   Fit.FloorClearance above the floor.
	2. Any other limb may then sink at most LimbDip (R15 0.25, R6 0.35) below
	   it; deeper than that and the whole body is lifted by the difference.
	raiseOnly skips step 1, which is the root-anchored poses' clamp.
]]
function PoseRig.floorFit(
	rig: Rig,
	pose: Pose,
	frame: CFrame,
	rootCFrame: CFrame,
	floorY: number,
	raiseOnly: boolean
): number
	local frames = PoseRig.fk(rig, PoseRig.solve(rig, pose, frame, rootCFrame), rootCFrame)
	local core = PoseRig.coreNames(rig)
	local isCore: { [string]: boolean } = {}
	for _, name in core do
		isCore[name] = true
	end
	local limbs = {}
	for _, joint in rig.joints do
		if not isCore[joint.name] then
			table.insert(limbs, joint.name)
		end
	end
	-- How far one unit of pelvis.y moves the body up the world.
	local lift = math.max(frame.UpVector.Y, 0.2) * PoseRig.scale(rig)
	local y = vec(pose, "pelvis", STANDING_PELVIS).Y
	local lowLimb = PoseRig.lowest(rig, frames, limbs)
	if not raiseOnly then
		local shift = floorY + FIT.FloorClearance - PoseRig.lowest(rig, frames, core)
		y += shift / lift
		lowLimb += shift
	end
	local dip = if rig.kind == "R6" then FIT.LimbDipR6 else FIT.LimbDipR15
	if lowLimb < floorY - dip then
		y += (floorY - dip - lowLimb) / lift
	end
	return y
end

--[[
	PoseRig.liftToFloor(rig, transforms, rootCFrame, floorY) -> transforms
	(spec delta D5)

	Per-joint blending between two poses can swing a limb through the floor
	mid-way even when both ends sit on it. This lifts the whole body, never
	lowers it:

	  frames = fk(transforms, rootCFrame)             (a missing Transform is the identity)
	  low    = the lowest box corner over every body part (each joint's Part1;
	           never the root part)
	  dip    = Fit.LimbDipR6 on R6, Fit.LimbDipR15 on R15
	  if low < floorY - dip:
	      lift = floorY - dip - low
	      M    = rootCFrame * C0 of the root joint
	      T'   = CFrame.new(M:VectorToObjectSpace(Vector3.new(0, lift, 0))) * T
	  for the root joint's Transform T, which moves every part up by exactly
	  `lift` and changes nothing else. A new table in that case (only the root
	  joint's entry differs); the very same table when nothing sinks that far.
]]
function PoseRig.liftToFloor(
	rig: Rig,
	transforms: { [string]: CFrame },
	rootCFrame: CFrame,
	floorY: number
): { [string]: CFrame }
	local d = refresh(rig)
	local low = PoseRig.lowest(rig, PoseRig.fk(rig, transforms, rootCFrame))
	local dip = if rig.kind == "R6" then FIT.LimbDipR6 else FIT.LimbDipR15
	local floor = floorY - dip
	if low >= floor then
		return transforms
	end
	local rootJoint = d.byName[pelvisName(rig.kind)]
	if not rootJoint or not rootJoint.root then
		return transforms
	end
	local base = rootCFrame * d.c0[rootJoint]
	local out = table.clone(transforms)
	out[rootJoint.name] = CFrame.new(base:VectorToObjectSpace(Vector3.new(0, floor - low, 0)))
		* (transforms[rootJoint.name] or IDENTITY)
	return out
end

--[[
	PoseRig.wallFold(rig, pose, frontDist, backDist, scale) -> (folded, shift)
	(spec delta D4)

	The wall fold for a body lying on the floor (Downed, DownedRevive, Corpse).
	frontDist is where the feet ray hit a wall, backDist the head ray; nil means
	that ray hit nothing. Both rays leave the hip centre of the body as fitted
	at rest, before any slide, level with the floor: the feet ray along F's -Z
	at floorY + 0.5 s, the head ray along F's +Z at floorY + 0.8 s. The runtime
	casts them legLen + FoldMargin*s + SlideMax*s and torsoLen + FoldMargin*s +
	SlideMax*s long, so it also sees a wall the slide could run into; a port
	that knows its walls in closed form passes their distances directly.

	With legLen and torsoLen from measure() (standing: hip centre to sole, hip
	centre to crown) and m = Fit.FoldMargin * s:

	  frontRaw = legLen + m - frontDist        backRaw = torsoLen + m - backDist
	  (a ray that hit nothing: no overlap on that side and no limit to the room)
	  front = max(0, frontRaw)                 back = max(0, backRaw)

	  1. SLIDE away from the deeper overlap, positive toward +Z (away from a
	     wall in front):
	       slide = clamp(front - back, -SlideMax*s, SlideMax*s)
	     but never into the other wall, keeping m clear of it:
	       slide > 0: slide = min(slide, max(0, -backRaw))
	       slide < 0: slide = max(slide, -max(0, -frontRaw))
	  2. What the slide could not clear (0 on a side with no wall):
	       remainingFront = max(0, frontRaw - slide)
	       remainingBack  = max(0, backRaw + slide)
	       f  = clamp(remainingFront / legLen, 0, 1)
	       f2 = clamp(remainingBack / torsoLen, 0, 1)
	  3. FOLD the legs by f, never lowering a value the pose already has:
	       R15, each side: knee  = max(knee,  min(knee  + Fit.FoldKnee*f, 150))
	                       hip.x = max(hip.x, min(hip.x + Fit.FoldHip*f,  140))
	       R6,  each side: hip.x = max(hip.x, min(hip.x + Fit.FoldHip*f,  Fit.FoldHipMaxR6))
	                       (no knee term: an R6 knee bend turns the one-part
	                       leg back to its chord and undoes the hip fold)
	  4. The head wall never sits the trunk up: neck.x += Fit.FoldNeck * f2.

	Returns a copy of the pose with those angles (pelvis untouched) and
	shift = slide / s, in pose units, to add to pelvis.z. The caller then refits
	the pelvis height on the folded pose with its shifted pelvis (floorFit,
	raiseOnly false, in the unpitched floor frame), so the torso is back on the
	floor and no limb dips past LimbDip. Fit.FoldTrunkTo is no longer used.
]]
function PoseRig.wallFold(
	rig: Rig,
	pose: Pose,
	frontDist: number?,
	backDist: number?,
	scale: number
): (Pose, number)
	local m = measure(rig)
	local margin = FIT.FoldMargin * scale
	local limit = FIT.SlideMax * scale
	local front, back = 0, 0
	local roomFront, roomBack = math.huge, math.huge
	local frontRaw: number?, backRaw: number? = nil, nil
	if frontDist then
		frontRaw = m.legLen + margin - frontDist
		front = math.max(0, frontRaw)
		roomFront = math.max(0, -frontRaw)
	end
	if backDist then
		backRaw = m.torsoLen + margin - backDist
		back = math.max(0, backRaw)
		roomBack = math.max(0, -backRaw)
	end

	local slide = math.clamp(front - back, -limit, limit)
	if slide > 0 then
		slide = math.min(slide, roomBack)
	elseif slide < 0 then
		slide = math.max(slide, -roomFront)
	end
	local remainingFront = if frontRaw then math.max(0, frontRaw - slide) else 0
	local remainingBack = if backRaw then math.max(0, backRaw + slide) else 0
	local f = math.clamp(remainingFront / m.legLen, 0, 1)
	local f2 = math.clamp(remainingBack / m.torsoLen, 0, 1)

	local out = table.clone(pose)
	if f > 0 then
		local r6 = rig.kind == "R6"
		local hipMax = if r6 then FIT.FoldHipMaxR6 else FOLD_HIP_MAX
		for _, side in SIDES do
			local keys = SIDE_KEYS[side]
			local hip = vec(pose, keys.hip)
			local x = math.max(hip.X, math.min(hip.X + FIT.FoldHip * f, hipMax))
			out[keys.hip] = Vector3.new(x, hip.Y, hip.Z)
			if not r6 then
				local knee = num(pose, keys.knee)
				out[keys.knee] = math.max(knee, math.min(knee + FIT.FoldKnee * f, FOLD_KNEE_MAX))
			end
		end
	end
	if f2 > 0 then
		out.neck = vec(pose, "neck") + Vector3.new(FIT.FoldNeck * f2, 0, 0)
	end
	return out, slide / scale
end

--[[
	PoseRig.shoulders(rig, pose, frame, rootCFrame) -> { R = Vector3?, L = Vector3? }

	The world positions of the two shoulder pivots for `pose` drawn in `frame`,
	exactly where solve + fk would put them, but worked down only the joints
	from the root to the part each shoulder hangs off (root and waist on R15,
	the root alone on R6). The ledge asks for them every frame to lock the
	hands while the trunk sways; a whole-body solve for two points is waste.
]]
function PoseRig.shoulders(rig: Rig, pose: Pose, frame: CFrame, rootCFrame: CFrame): Targets
	local d = refresh(rig)
	local segOf = segmentsOf(rig.kind)
	local pelvis = angles(vec(pose, "trunk"))
	local S: { [string]: CFrame } = { pelvis = pelvis, chest = pelvis * angles(vec(pose, "waist")) }
	for _, side in SIDES do
		for _, joint in d.chains[side] do
			if S[segOf[joint.name]] == nil then
				-- A rig whose shoulders hang off something past the chest: solve it all.
				S = segments(rig.kind, pose, nil)
				break
			end
		end
	end
	local rootInverse = rootCFrame:Inverse()
	table.clear(solveInverses)
	local frames: { [string]: CFrame } = { [rig.root.Name] = rootCFrame }
	local out: Targets = {}
	for _, side in SIDES do
		local keys = SIDE_KEYS[side]
		local shoulder = d.byName[if rig.kind == "R6" then keys.r6Arm else keys.upperArm]
		local chain = d.chains[side]
		if not shoulder or #chain == 0 then
			continue
		end
		for _, joint in chain do
			if frames[joint.name] == nil then
				local seg1 = S[segOf[joint.name]] or IDENTITY
				local T = if joint.root
					then rootTransform(d, joint, seg1, pose, frame, rootInverse, d.scale)
					else childTransform(d, joint, inverseOf(S, segOf[joint.parent]), seg1)
				frames[joint.name] = frames[joint.parent] * d.c0[joint] * T * d.c1inv[joint]
			end
		end
		local parent = frames[shoulder.parent]
		if parent then
			out[side] = parent * d.c0[shoulder].Position
		end
	end
	return out
end

--[[
	PoseRig.ledgeHang(rig, shoulders, nearest, push, free, late) -> (hips, targets)

	Where a body hanging from a ledge goes, and where its hands hold on, worked
	out from its own proportions so that any build hangs from the lip by its
	hands with its chest against the wall. Everything is in the edge frame F
	(origin on the lip's edge, x right, y up, -Z inland, +Z the drop), in studs:

	  shoulders  { R, L }: the shoulder pivots, and
	  nearest    the smallest z of the pelvis part, chest part and head, both
	             with the trunk posed and the hip centre on F's origin
	  push       how far a wall that juts out lower down holds the body off
	  free       no wall was found (hanging in the open)
	  late       the one-handed grip: only the right hand holds on

	With s = PoseRig.scale(rig), and each side's reach, deep and c from
	measure():

	  1. OFF THE WALL, hips.z:
	       hz = ChestGap - nearest + push          (free: 0)
	       late: hz += LateSwing * s
	     and with a wall, never so near that an arm would go through it:
	       hz = max(hz, HandGap + deep - S.z)      each gripping side
	       hz = max(hz, LateReach * |c.L| - S.L.z)     late: the free arm's flail
	  2. THE HANDS, each side, sign +1 right and -1 left:
	       W = (sign * (|S.x| + GripOut * s), GripUp, HandGap + deep)
	                                               (free: W.z = S.z + hz)
	  3. AS LOW AS THE ARMS ARE LONG, hips.y, the lower answer of the gripping
	     sides, so neither arm is asked for more than it has:
	       hy = min(W.y - S.y - sqrt(max(0, reach² - dx² - dz²)))
	       dx = W.x - S.x,  dz = W.z - (S.z + hz)

	Returns the hip centre (0, hy, hz) and { R, L } hand-end targets (both sides,
	the late grip's left too: a pull-up takes it back). The hands hold on by
	their ENDS, however long they are. The alpha61 test hung a real avatar with
	long mitts exactly so, its fingers over the lip on the other player's screen;
	laying such a hand flat over the lip instead, and hanging by its wrist, lifts
	the whole body by most of a hand's length and stands its head over the edge.
]]
function PoseRig.ledgeHang(
	rig: Rig,
	shoulders: Targets,
	nearest: number,
	push: number,
	free: boolean,
	late: boolean
): (Vector3, Targets)
	local arms = measure(rig).arms
	local scale = refresh(rig).scale
	local hz = if free then 0 else LEDGE.ChestGap - nearest + push
	if late then
		hz += LEDGE.LateSwing * scale
	end
	if not free then
		for _, side in SIDES do
			if side == "R" or not late then
				hz = math.max(hz, LEDGE.HandGap + arms[side].deep - shoulders[side].Z)
			end
		end
		if late then
			hz = math.max(hz, LEDGE.LateReach * arms.L.c.Magnitude - shoulders.L.Z)
		end
	end

	local hy = math.huge
	local targets: Targets = {}
	for _, side in SIDES do
		local arm, s = arms[side], shoulders[side]
		local sign = if side == "L" then -1 else 1
		local w = Vector3.new(
			sign * (math.abs(s.X) + LEDGE.GripOut * scale),
			LEDGE.GripUp,
			if free then s.Z + hz else LEDGE.HandGap + arm.deep
		)
		targets[side] = w
		if side == "R" or not late then
			local dx, dz = w.X - s.X, w.Z - (s.Z + hz)
			hy = math.min(hy, w.Y - s.Y - math.sqrt(math.max(0, arm.reach * arm.reach - dx * dx - dz * dz)))
		end
	end
	return Vector3.new(0, hy, hz), targets
end

--[[
	PoseRig.ledgeTargets(rig, shoulders, targets, scale) -> targets
	(spec A5 step 11 and delta D3)

	The hand-end targets for this frame, in the edge frame F (origin on the
	lip's edge, -Z inland, +Z the drop). `shoulders` holds this frame's
	shoulder pivots and `targets` the grip points after the scrabble and the
	final tremble, both { R = Vector3?, L = Vector3? } in F; a side missing from
	`targets` lets go. Returns a new table:

	  R15: every target as given (the bending arm reaches it).
	  R6, each side with a target and a shoulder: the arm cannot bend, so when
	  the pull-up has brought the shoulder nearer the target than the arm is
	  long, the hand slides OUTWARD along the lip until the arm fits:
	      c = |the arm's rest chord| (shoulder pivot to the arm's end)
	      if |W - S| < c:
	          W.x = S.x + sign * min(sqrt(max(0, c² - (W.y - S.y)² - (W.z - S.z)²)), 1.5 * s)
	      sign +1 on the right, -1 on the left; W.y and W.z (on the lip, at its
	      edge) are kept. Sliding inland instead would run the straight arm
	      through the lip's corner, because the shoulder is still below it.
]]
function PoseRig.ledgeTargets(rig: Rig, shoulders: Targets, targets: Targets, scale: number): Targets
	local arms = if rig.kind == "R6" then measure(rig).arms else nil
	local out: Targets = {}
	for side, target in targets do
		local shoulder = shoulders[side]
		local arm = if arms then arms[side] else nil
		local result = target
		if arm and shoulder and (target - shoulder).Magnitude < arm.reach then
			local reach = arm.reach
			local dy, dz = target.Y - shoulder.Y, target.Z - shoulder.Z
			local spread =
				math.min(math.sqrt(math.max(0, reach * reach - dy * dy - dz * dz)), R6_SPREAD_MAX * scale)
			local sign = if side == "L" then -1 else 1
			result = Vector3.new(shoulder.X + sign * spread, target.Y, target.Z)
		end
		out[side] = result
	end
	return out
end

-- The elbow bend at which the two bones' chord is `length` long (twoBone).
local function elbowFor(u: Vector3, f: Vector3, length: number): number
	local limit = LEDGE.ElbowMax
	local straight = (u + f).Magnitude
	local folded = (u + turnX(f, limit)).Magnitude
	-- On any real arm bending shortens the chord; the other case is kept so a port agrees on odd rigs too.
	local falling = straight >= folded
	if if falling then length >= straight else length <= straight then
		return 0
	elseif if falling then length <= folded else length >= folded then
		return limit
	end
	local lo, hi = 0, limit
	for _ = 1, 20 do
		local mid = (lo + hi) / 2
		if ((u + turnX(f, mid)).Magnitude > length) == falling then
			lo = mid
		else
			hi = mid
		end
	end
	return (lo + hi) / 2
end

--[[
	Two-bone IK for one R15 arm (side "R" or "L"). `shoulder` is the shoulder
	joint and `target` the point the hand's end must reach, both in the world;
	`pole` is a world direction the elbow should point toward. Returns the arm,
	forearm and hand segment rotations in the frame `frame`, ready to pass to
	solve() as overrides. On R6 this is aim(), since the arm cannot bend.

	In F's rotation frame, with u (shoulder pivot to elbow pivot) and f (elbow
	pivot to the hand's end) measured at rest in the arm's own frame:
	  1. φ in [0, Ledge.ElbowMax]: 20 halvings until |u + Rx(φ) f| = |t|,
	     t = target - shoulder; clamped at the ends (elbowFor).
	  2. c = u + Rx(φ) f.
	  3. The elbow's rest direction comes from the elbow HINGE, the arm's own X
	     axis, never from u (spec delta D2): ê_l = unit(c × X). On R15 u also
	     carries the shoulder pivot's sideways offset, and turning that toward
	     the pole rolled the forearm about its own length into the wall. A
	     positive bend swings the forearm forward, so ê_l points the elbow back.
	     ê_w = the pole square to t.
	  4. S.arm = [t̂, ê_w, t̂ × ê_w] · [ĉ, ê_l, ĉ × ê_l]ᵀ (align), so the chord
	     lands on the target and the elbow faces the pole, with no other roll.
	  5. S.fore = S.arm · Rx(φ); S.hand = S.fore (the wrist stays straight).
]]
function PoseRig.twoBone(
	rig: Rig,
	side: string,
	shoulder: Vector3,
	target: Vector3,
	pole: Vector3,
	frame: CFrame
): { [string]: CFrame }
	if rig.kind == "R6" then
		return PoseRig.aim(rig, side, shoulder, target, frame)
	end
	local arm = measure(rig).arms[side]
	local keys = SIDE_KEYS[side]
	if not arm or not keys then
		return {}
	end
	local t = frame:VectorToObjectSpace(target - shoulder)
	local p = frame:VectorToObjectSpace(pole)
	local phi = elbowFor(arm.u, arm.f, t.Magnitude)
	local c = arm.u + turnX(arm.f, phi)
	local upper = align(c, c:Cross(Vector3.xAxis), t, p)
	local fore = upper * bend(phi)
	return { [keys.arm] = upper, [keys.fore] = fore, [keys.hand] = fore }
end

--[[
	Points a straight arm at a target: R6's whole arm, or an R15 arm held
	straight. Same arguments as twoBone without the pole. The arm's front
	face (its rest -Z, square to its chord) turns toward the frame's -Z, which
	on the ledge is the wall: align(c, front, t, -Z).
]]
function PoseRig.aim(
	rig: Rig,
	side: string,
	shoulder: Vector3,
	target: Vector3,
	frame: CFrame
): { [string]: CFrame }
	local arm = measure(rig).arms[side]
	local keys = SIDE_KEYS[side]
	if not arm or not keys then
		return {}
	end
	local t = frame:VectorToObjectSpace(target - shoulder)
	local upper = align(arm.c, arm.front, t, Vector3.new(0, 0, -1))
	if rig.kind == "R6" then
		return { [keys.arm] = upper }
	end
	return { [keys.arm] = upper, [keys.fore] = upper, [keys.hand] = upper }
end

--[[ The rig's measurements (see measure above): legLen, torsoLen, and per
     side what the ledge needs of the arm. Read-only. ]]
function PoseRig.measure(rig: Rig): Measure
	return measure(rig)
end

--[[ A number that changes whenever the rest data is rebuilt, so a fit cached
     against this rig knows to redo itself after an avatar refit. ]]
function PoseRig.revision(rig: Rig): number
	return refresh(rig).revision
end

--[[ The world position of the pivot of the joint that drives `partName`. ]]
function PoseRig.pivot(rig: Rig, frames: { [string]: CFrame }, partName: string): Vector3?
	local d = refresh(rig)
	local joint = d.byName[partName]
	if not joint then
		return nil
	end
	local parent = frames[joint.parent]
	if not parent then
		return nil
	end
	return parent * d.c0[joint].Position
end

--[[ The shoulder pivot for a side: where an arm's IK starts. ]]
function PoseRig.shoulder(rig: Rig, frames: { [string]: CFrame }, side: string): Vector3?
	local keys = SIDE_KEYS[side]
	if not keys then
		return nil
	end
	return PoseRig.pivot(rig, frames, if rig.kind == "R6" then keys.r6Arm else keys.upperArm)
end

--[[ The far end of a limb in the world: the hand's end (limb "arm") or the
     sole (limb "leg"), falling back to the forearm or shin where an R15 rig
     has no hand or foot. ]]
function PoseRig.limbEnd(rig: Rig, frames: { [string]: CFrame }, side: string, limb: string): Vector3?
	local d = refresh(rig)
	local keys = SIDE_KEYS[side]
	if not keys then
		return nil
	end
	local name
	if rig.kind == "R6" then
		name = if limb == "arm" then keys.r6Arm else keys.r6Leg
	elseif limb == "arm" then
		name = if d.sizes[keys.handPart] then keys.handPart else keys.lowerArm
	else
		name = if d.sizes[keys.footPart] then keys.footPart else keys.lowerLeg
	end
	local size, cf = d.sizes[name], frames[name]
	if not size or not cf then
		return nil
	end
	return cf * Vector3.new(0, -size.Y / 2, 0)
end

--[[ The set of part names a mask ("full" or "upper") takes over on this rig,
     less what a held arm leaves to the avatar's animation (`arms`, see holds):
     its forearm and hand. Cached per rig. A part the rig does not have is
     simply absent. ]]
function PoseRig.maskSet(rig: Rig, mask: string, arms: string?): { [string]: boolean }
	local perRig = maskCache[rig]
	if not perRig then
		perRig = {}
		maskCache[rig] = perRig
	end
	local wanted = if holds(arms, "R") then mask .. "/" .. (arms :: string) else mask
	local cached = perRig[wanted]
	if cached then
		return cached
	end
	local set: { [string]: boolean } = {}
	if mask == "upper" then
		local has: { [string]: boolean } = {}
		for _, joint in rig.joints do
			has[joint.name] = true
		end
		for _, name in (if rig.kind == "R6" then PoseRig.UPPER_R6 else PoseRig.UPPER_R15) do
			if has[name] then
				set[name] = true
			end
		end
	else
		for _, joint in rig.joints do
			set[joint.name] = true
		end
	end
	for _, side in SIDES do
		if holds(arms, side) then
			set[SIDE_KEYS[side].lowerArm] = nil
			set[SIDE_KEYS[side].handPart] = nil
		end
	end
	perRig[wanted] = set
	return set
end

--[[ How the chest part is turned against the root, given Transforms (a missing
     one counts as the identity). Rotation only. ]]
function PoseRig.chestTurn(rig: Rig, transforms: { [string]: CFrame }): CFrame
	local chest = PoseRig.fk(rig, transforms, IDENTITY)[chestName(rig.kind)]
	return if chest then chest.Rotation else IDENTITY
end

--[[
	PoseRig.holdTurn(rig, arms, chest, hold) -> { [part name]: CFrame }

	What the live Transform of a held arm is turned by, so that the gun in it
	goes on pointing where the avatar's own animation points it. `hold` is the
	chest's turn against the root under that animation alone, `chest` its turn
	under the pose (chestTurn of each). For the joint from the chest to the
	upper arm (R15) or the arm (R6), with T its live Transform:

		T' = K * T,   K = C0⁻¹ * chest⁻¹ * hold * C0        (rotations)

	The arm keeps its turn in the world and only its shoulder moves, so the
	chest may lean back and twist under a gun that stays on its target. The
	hold itself is never read: whatever clip the weapon plays, a shot and a
	reload included, comes through as it is. One entry per held arm; empty for
	a pose that holds none.
]]
function PoseRig.holdTurn(rig: Rig, arms: string, chest: CFrame, hold: CFrame): { [string]: CFrame }
	local d = refresh(rig)
	local relative = chest:Inverse() * hold
	local out: { [string]: CFrame } = {}
	for _, side in SIDES do
		local keys = SIDE_KEYS[side]
		local joint = if holds(arms, side)
			then jointNamed(rig, if rig.kind == "R6" then keys.r6Arm else keys.upperArm)
			else nil
		if joint then
			local c0 = d.c0[joint].Rotation
			out[joint.name] = (c0:Inverse() * relative * c0).Rotation
		end
	end
	return out
end

--[[ Which part is the chest and which the pelvis, for the callers that place
     things on them. ]]
function PoseRig.partNames(rig: Rig): (string, string)
	return pelvisName(rig.kind), chestName(rig.kind)
end

return PoseRig
