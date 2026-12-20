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

type Arm = { u: Vector3, f: Vector3, c: Vector3, front: Vector3, reach: number }
type Measure = { legLen: number, torsoLen: number, handDepth: number, arms: { [string]: Arm } }
type Derived = {
	revision: number,
	c0: { [any]: CFrame },
	c1: { [any]: CFrame },
	c0inv: { [any]: CFrame },
	c1inv: { [any]: CFrame },
	q: { [any]: CFrame },
	qinv: { [any]: CFrame },
	rest: { [string]: CFrame },
	parts: { [string]: BasePart },
	hip: Vector3,
	measure: Measure?,
}

local rad = math.rad
local deg = math.deg
local IDENTITY = CFrame.identity

--[[ Where the hip centre sits on a standing body of standard size, in the pose
     frame: on the floor's vertical under the root, two studs up. A pose that
     gives no pelvis is standing. ]]
local STANDING_PELVIS = Vector3.new(0, 2, 0)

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
	hand end, at rest) onto `target`, with the rest side-offset `side` turned to
	face `pole`. Two orthonormal frames, one built on each pair, and the
	rotation between them. If a pair runs parallel the frame falls back to a
	fixed axis rather than dividing by nothing.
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

--[[ The rest pose, rebuilt only when a joint's C0 or C1 has changed since the
     last look (an avatar refit, a scale change). Rest[root] is the identity and
     every part's rest frame is its parent's times C0 * C1⁻¹, walked from the
     root out, which is the order resolve() stored the joints in. ]]
local function refresh(rig: Rig): Derived
	local current = derivedOf[rig]
	if current then
		local stale = false
		for _, joint in rig.joints do
			local c0, c1 = jointFrames(joint)
			if c0 ~= current.c0[joint] or c1 ~= current.c1[joint] then
				stale = true
				break
			end
		end
		if not stale then
			return current
		end
	end

	revisionCounter += 1
	local d: Derived = {
		revision = revisionCounter,
		c0 = {},
		c1 = {},
		c0inv = {},
		c1inv = {},
		q = {},
		qinv = {},
		rest = { [rig.root.Name] = IDENTITY },
		parts = { [rig.root.Name] = rig.root },
		hip = Vector3.zero,
		measure = nil,
	}
	for _, joint in rig.joints do
		local c0, c1 = jointFrames(joint)
		d.c0[joint] = c0
		d.c1[joint] = c1
		d.c0inv[joint] = c0:Inverse()
		d.c1inv[joint] = c1:Inverse()
		local parentRest = d.rest[joint.parent] or IDENTITY
		d.rest[joint.name] = parentRest * c0 * d.c1inv[joint]
		d.parts[joint.name] = joint.part1
		local q = parentRest.Rotation * c0.Rotation
		d.q[joint] = q
		d.qinv[joint] = q:Inverse()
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

-- The lowest point of a part's box along `axis` (any unit direction).
local function boxLow(part: BasePart, cf: CFrame, axis: Vector3): number
	local size = part.Size
	local reach = math.abs(cf.XVector:Dot(axis)) * size.X
		+ math.abs(cf.YVector:Dot(axis)) * size.Y
		+ math.abs(cf.ZVector:Dot(axis)) * size.Z
	return cf.Position:Dot(axis) - reach / 2
end

--[[
	The rig's own measurements, from its rest pose: the two-bone vectors the
	ledge grip reaches with, the hand's depth, and how long the legs and the
	trunk are. Cached with the rest data and rebuilt with it.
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
			local part = d.parts[keys.r6Arm]
			if shoulder and part then
				local pivot = (d.rest[shoulder.parent] or IDENTITY) * d.c0[shoulder].Position
				local tip = d.rest[keys.r6Arm] * Vector3.new(0, -part.Size.Y / 2, 0)
				local c = tip - pivot
				arms[side] = {
					u = c,
					f = Vector3.zero,
					c = c,
					front = d.rest[keys.r6Arm].Rotation * Vector3.new(0, 0, -1),
					reach = c.Magnitude,
				}
			end
		else
			local shoulder = jointNamed(rig, keys.upperArm)
			local elbow = jointNamed(rig, keys.lowerArm)
			local lower = d.parts[keys.lowerArm]
			if shoulder and elbow and lower then
				local pivot = (d.rest[shoulder.parent] or IDENTITY) * d.c0[shoulder].Position
				local elbowPivot = (d.rest[elbow.parent] or IDENTITY) * d.c0[elbow].Position
				local handPart = d.parts[keys.handPart]
				local tip = if handPart
					then d.rest[keys.handPart] * Vector3.new(0, -handPart.Size.Y / 2, 0)
					else d.rest[keys.lowerArm] * Vector3.new(0, -lower.Size.Y / 2, 0)
				local u = elbowPivot - pivot
				local f = tip - elbowPivot
				arms[side] = {
					u = u,
					f = f,
					c = u + f,
					front = d.rest[keys.upperArm].Rotation * Vector3.new(0, 0, -1),
					reach = (u + turnX(f, LEDGE.ElbowBend)).Magnitude,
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
			elseif d.parts[keys.footPart] then keys.footPart
			else keys.lowerLeg
		local part = d.parts[name]
		if part then
			sole = math.min(sole, boxLow(part, d.rest[name], Vector3.yAxis))
		end
	end
	if sole == math.huge then
		sole = hipRest.Y - 2
	end
	local head = d.parts.Head
	local crown = if head then -boxLow(head, d.rest.Head, -Vector3.yAxis) else hipRest.Y + 3
	local handName = if kind == "R6"
		then "Right Arm"
		elseif d.parts.RightHand then "RightHand"
		else "RightLowerArm"
	local handPart = d.parts[handName]

	local result: Measure = {
		legLen = math.max(hipRest.Y - sole, 0.5),
		torsoLen = math.max(crown - hipRest.Y, 0.5),
		handDepth = if handPart then handPart.Size.Z else 1,
		arms = arms,
	}
	d.measure = result
	return result
end

-- ── segments ────────────────────────────────────────────────────────────────

--[[ Each segment's rotation in the pose frame, from the pose's angles (and any
     IK override, which replaces the arm segments outright). See B1 in the
     spec: angles are degrees in the PARENT segment's axes. ]]
local function segments(kind: string, pose: Pose, overrides: { [string]: CFrame }?): { [string]: CFrame }
	local pelvis = angles(vec(pose, "trunk"))
	local chest = pelvis * angles(vec(pose, "waist"))
	local out: { [string]: CFrame } = {
		pelvis = pelvis,
		chest = chest,
		head = chest * angles(vec(pose, "neck")),
	}
	local r6 = kind == "R6"
	for _, side in SIDES do
		local keys = SIDE_KEYS[side]
		local override = if overrides then overrides[keys.arm] else nil
		local arm = chest * angles(vec(pose, keys.shoulder))
		local leg = pelvis * angles(vec(pose, keys.hip))
		if r6 then
			out[keys.arm] = override or arm * bend(chord(num(pose, keys.elbow), FOLD.ArmUpper, FOLD.ArmLower))
			out[keys.leg] = leg * bend(-chord(num(pose, keys.knee), FOLD.LegUpper, FOLD.LegLower))
		else
			arm = override or arm
			local fore = (if overrides then overrides[keys.fore] else nil)
				or arm * bend(num(pose, keys.elbow))
			local hand = (if overrides then overrides[keys.hand] else nil)
				or fore * angles(vec(pose, keys.wrist))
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

-- ── public API ──────────────────────────────────────────────────────────────

--[[
	Finds the body joints of a character, or says why it will not pose it.

	One pass over the descendants. AnimationConstraint is asked for first, as
	the engine's own docs advise; its parts are its attachments' parents. Each
	joint is keyed by the part it drives, because that is what the engine
	matches animations by and joint NAMES under the newer avatar joints are not
	something to rely on. Anything inside an accessory is skipped.

	A reason that begins "missing" or "no " is a body still arriving over the
	network: the controller retries those for a while. Every other reason is a
	rig this will not touch.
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
		local name = part1.Name
		if found[name] then
			return nil, "two joints drive " .. name
		end
		if not part0 or not part0:IsA("BasePart") then
			return nil, name .. " joint has no Part0"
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
		return nil, "root joint is not on " .. root.Name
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
					return nil, name .. " is jointed to the root"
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
			return nil, name .. " is not jointed to the body"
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

--[[ Whether every joint is still there and switched on, and its part still in
     the body. Asked every frame before anything is written. ]]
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
		if joint.att0 and (joint.att0.Parent == nil or joint.att1.Parent == nil) then
			return false, joint.name .. " attachment removed"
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
     translations are multiplied by it and angles are not. ]]
function PoseRig.scale(rig: Rig): number
	return SurvivorPoseConfig.standHeight(rig.model) / 3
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
	local scale = PoseRig.scale(rig)
	local frameRotation = frame.Rotation
	local rootInverse = rootCFrame:Inverse()
	local out: { [string]: CFrame } = {}
	for _, joint in rig.joints do
		local seg1 = S[segOf[joint.name]] or IDENTITY
		if joint.root then
			--[[ Where the pelvis part has to be: its hip centre on the pose's
			     pelvis point, turned as the pelvis segment says on top of its
			     own rest turn. Then read the Transform back out of
			     Part1 = Part0 * C0 * T * C1⁻¹. ]]
			local hip = frame * (vec(pose, "pelvis", STANDING_PELVIS) * scale)
			local world = frameRotation * seg1 * d.rest[joint.name].Rotation
			local desired = CFrame.new(hip) * world * CFrame.new(-d.hip)
			out[joint.name] = d.c0inv[joint] * (rootInverse * desired) * d.c1[joint]
		else
			local seg0 = S[segOf[joint.parent]] or IDENTITY
			out[joint.name] = d.qinv[joint] * (seg0:Inverse() * seg1) * d.q[joint]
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
			local part, cf = d.parts[name], frames[name]
			if part and cf then
				low = math.min(low, boxLow(part, cf, direction))
			end
		end
	else
		for _, joint in rig.joints do
			local cf = frames[joint.name]
			if cf then
				low = math.min(low, boxLow(joint.part1, cf, direction))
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
	Two-bone IK for one R15 arm (side "R" or "L"). `shoulder` is the shoulder
	joint and `target` the point the hand's end must reach, both in the world;
	`pole` is a world direction the elbow should point toward. Returns the arm,
	forearm and hand segment rotations in the frame `frame`, ready to pass to
	solve() as overrides. On R6 this is aim(), since the arm cannot bend.

	The elbow angle comes from a 20-step bisection on the rig's own bone
	lengths, clamped to Ledge.ElbowMax; the arm is then turned so the chord
	lands on the target with the elbow toward the pole. The wrist stays
	straight.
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
	local length = t.Magnitude
	local u, f = arm.u, arm.f
	local limit = LEDGE.ElbowMax
	local phi
	if length >= (u + f).Magnitude then
		phi = 0
	elseif length <= (u + turnX(f, limit)).Magnitude then
		phi = limit
	else
		local lo, hi = 0, limit
		for _ = 1, 20 do
			local mid = (lo + hi) / 2
			if (u + turnX(f, mid)).Magnitude > length then
				lo = mid
			else
				hi = mid
			end
		end
		phi = (lo + hi) / 2
	end
	local upper = align(u + turnX(f, phi), u, t, p)
	local fore = upper * bend(phi)
	return { [keys.arm] = upper, [keys.fore] = fore, [keys.hand] = fore }
end

--[[
	Points a straight arm at a target: R6's whole arm, or an R15 arm held
	straight. Same arguments as twoBone without the pole; the arm's front face
	turns toward the frame's -Z, which on the ledge is the wall.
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

--[[ The rig's measurements (see measure above): legLen, torsoLen, handDepth,
     and per side the rest bone vectors and the ledge reach. Read-only. ]]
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
	local joint = jointNamed(rig, partName)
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
		name = if d.parts[keys.handPart] then keys.handPart else keys.lowerArm
	else
		name = if d.parts[keys.footPart] then keys.footPart else keys.lowerLeg
	end
	local part, cf = d.parts[name], frames[name]
	if not part or not cf then
		return nil
	end
	return cf * Vector3.new(0, -part.Size.Y / 2, 0)
end

--[[ The set of part names a mask ("full" or "upper") takes over on this rig,
     cached per rig. A part the rig does not have is simply absent. ]]
function PoseRig.maskSet(rig: Rig, mask: string): { [string]: boolean }
	local perRig = maskCache[rig]
	if not perRig then
		perRig = {}
		maskCache[rig] = perRig
	end
	local cached = perRig[mask]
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
	perRig[mask] = set
	return set
end

--[[ Which part is the chest and which the pelvis, for the callers that place
     things on them. ]]
function PoseRig.partNames(rig: Rig): (string, string)
	return pelvisName(rig.kind), chestName(rig.kind)
end

return PoseRig
