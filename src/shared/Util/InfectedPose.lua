--!nonstrict
--[[
	InfectedPose — how a special infected stands, walks and attacks, as numbers.

	Nobody here can publish an animation, so a special's body is posed by code: one file of
	numbers a kind (Config/InfectedPoses/<Kind>.lua) and this module, which works out from
	it one Transform for each joint. The server does that (Infected/InfectedPoser) and so
	does every screen (Effects/SpecialPoseController), from the same few facts: which act
	the body is in and since when (Attributes.Infected.Act), how far it has come over the
	ground, and its own seed. That is what keeps the head the server judges a shot by where
	the screens draw it.

	── PURE, ON PURPOSE ────────────────────────────────────────────────────────
	No RunService, no Players. It reads the rig it is given and what it is told, and it
	never writes: the two drivers do. What only a screen knows (Reduce Motion) may still
	the body, never bend it.

	── ONE BODY, ONE FRAME ─────────────────────────────────────────────────────
	A pose is a row of numbers (FIELDS). step() adds it up:

	  1. the stance, and over it the walk or run, by how fast the ground goes by;
	  2. the act: the whole body, or only the fields its keys name;
	  3. what never stops: breathing, a tremble, looking about, the trunk that turns into
	     a bend and lags behind a start or a stop;
	  4. a short extra on top (a jolt of the shoulder);
	  5. what is left of the last pose. When an act begins or ends, the difference between
	     what was drawn and what is now asked for is kept and let go of over a moment. The
	     new motion runs from its first frame, and nothing jumps, whatever breaks into what.

	solve() turns the row into Transforms. Legs reach for where the feet are to stand and
	arms may reach for a point, so both work on a body of any size. The rig's rest is read
	once and kept: the flinch turns C0 on a screen, and must not be taken for the rig.

	The format of a kind's file is written down in Config/InfectedPoses/init.lua.
]]

local Attributes = require(script.Parent.Parent.Net.Attributes)
local BoneSkin = require(script.Parent.BoneSkin)
local PoseRig = require(script.Parent.PoseRig)

local InfectedPose = {}

local rad, deg, sin, cos, abs, min, max = math.rad, math.deg, math.sin, math.cos, math.abs, math.min, math.max
local clamp, sqrt, pi = math.clamp, math.sqrt, math.pi
local IDENTITY = CFrame.identity

-- ── the row of numbers ──────────────────────────────────────────────────────

--[[ Every field of a pose. `turn` is an angle in degrees about x, y and z, `place` a point.
     Mirrored, a turn about y or z and a point's x change their sign, and right and left
     change places. ]]
local FIELDS = {
	{ "hips", "place" },
	{ "trunk", "turn" },
	{ "waist", "turn" },
	{ "neck", "turn" },
	{ "shoulderR", "turn" },
	{ "shoulderL", "turn" },
	{ "wristR", "turn" },
	{ "wristL", "turn" },
	{ "handR", "place" },
	{ "handL", "place" },
	{ "poleR", "place" },
	{ "poleL", "place" },
	{ "footR", "place" },
	{ "footL", "place" },
	{ "turnR", "turn" },
	{ "turnL", "turn" },
	{ "hipR", "turn" },
	{ "hipL", "turn" },
	{ "elbowR", "bend" },
	{ "elbowL", "bend" },
	{ "reachR", "share" },
	{ "reachL", "share" },
	{ "kneeR", "bend" },
	{ "kneeL", "bend" },
	{ "loose", "share" },
}

local AT: { [string]: number } = {} -- where a field's first number is in the row
local WIDE: { [string]: number } = {} -- and how many it has
local COUNT = 0
for _, field in FIELDS do
	AT[field[1]] = COUNT + 1
	WIDE[field[1]] = if field[2] == "turn" or field[2] == "place" then 3 else 1
	COUNT += WIDE[field[1]]
end

-- Which number the other side's is, and whether it changes its sign.
local OTHER, SIGN = {}, {}
for _, field in FIELDS do
	local name, kind = field[1], field[2]
	local base, side = string.match(name, "^(.-)([RL])$")
	local twin = if side
			and AT[(base :: string) .. "R"]
			and AT[(base :: string) .. "L"]
		then base .. (if side == "R" then "L" else "R")
		else name
	for index = 0, WIDE[name] - 1 do
		OTHER[AT[name] + index] = AT[twin] + index
		local flips = (kind == "turn" and index > 0) or (kind == "place" and index == 0)
		SIGN[AT[name] + index] = if flips then -1 else 1
	end
end

local HIPS, TRUNK, WAIST, NECK = AT.hips, AT.trunk, AT.waist, AT.neck
local FOOT = { R = AT.footR, L = AT.footL }
local TURN = { R = AT.turnR, L = AT.turnL }
local HAND = { R = AT.handR, L = AT.handL }
local REACH = { R = AT.reachR, L = AT.reachL }
local SIDES = { "R", "L" }

-- What Reduce Motion holds at its middle while a body walks: the bounce and the sway.
local BOB = {}
for _, first in { HIPS, TRUNK, WAIST, NECK } do
	for index = first, first + 2 do
		table.insert(BOB, index)
	end
end

-- Where the elbows point when a file does not say: back, a little out and down.
local POLE = { R = { 0.45, -0.35, 1 }, L = { -0.45, -0.35, 1 } }

--[[ An R6 limb is one part. The bend of its elbow or knee is drawn as the straight line
     from shoulder to hand, or hip to sole, of a limb with these two halves (PoseRig's). ]]
local ARM_UPPER, ARM_LOWER, LEG_UPPER, LEG_LOWER = 0.728, 1.035, 0.829, 1.27

-- ── curves ──────────────────────────────────────────────────────────────────

--[[ How one key goes into the next, 0 to 1. "through" is not here: it does not stop at the
     key, and is worked out from the keys on both sides. ]]
local EASE: { [string]: (number) -> number } = {
	linear = function(u)
		return u
	end,
	smooth = function(u)
		return u * u * (3 - 2 * u)
	end,
	-- Slow to start, still going when it arrives: a blow.
	into = function(u)
		return u * u
	end,
	slam = function(u)
		return u * u * u * u
	end,
	-- Off at once, gently home: what follows a blow.
	out = function(u)
		return 1 - (1 - u) * (1 - u)
	end,
	snap = function(u)
		local v = 1 - u
		return 1 - v * v * v * v
	end,
	-- Past the key and back to it: something heavy that has to be stopped.
	over = function(u)
		local v = u - 1
		return 1 + 2.4 * v * v * v + 1.4 * v * v
	end,
	hold = function(u)
		return if u >= 1 then 1 else 0
	end,
}
EASE.through = EASE.smooth -- so that the name is known; see lay

local function smooth(u: number): number
	local v = clamp(u, 0, 1)
	return v * v * (3 - 2 * v)
end

-- ── reading a file ──────────────────────────────────────────────────────────

local ACT_FIELDS = {
	keys = true,
	part = true,
	gait = true,
	hold = true,
	loop = true,
	into = true,
	out = true,
	lands = true,
	fits = true,
	thrown = true,
	adds = true,
	layers = true,
	still = true,
}
local GAIT_FIELDS = {
	stride = true,
	speed = true,
	least = true,
	from = true,
	full = true,
	keys = true,
	feet = true,
	steps = true,
	back = true,
}
local KIND_FIELDS = {
	big = true,
	mirror = true,
	stance = true,
	walk = true,
	run = true,
	gaits = true,
	acts = true,
	layers = true,
	look = true,
	turning = true,
	lag = true,
}

local function known(list: any, given: any, where: string)
	for name in given do
		assert(list[name], string.format("%s: there is no %q", where, tostring(name)))
	end
end

-- Lays what a pose of the file names over a row, and marks which numbers those were.
local function lay(row: { number }, pose: any, build: string, named: any, where: string)
	for key, value in pose do
		local field = string.match(key, "^r6_(.+)$")
		if field and build ~= "R6" then
			continue
		elseif not field then
			field = key
			if build == "R6" and pose["r6_" .. key] ~= nil then
				continue
			end
		end
		local first = AT[field :: string]
		assert(first, string.format("%s: there is no field %q", where, tostring(key)))
		if WIDE[field :: string] == 1 then
			assert(type(value) == "number", string.format("%s: %s takes one number", where, key))
			row[first] = value
			named[first] = true
		else
			assert(type(value) == "table" and #value == 3, string.format("%s: %s takes three", where, key))
			for index = 1, 3 do
				row[first + index - 1] = value[index]
				named[first + index - 1] = true
			end
		end
	end
end

--[[ A list of keys as rows of numbers. A key says only what changes: the rest is as the key
     before has it, and before the first, as the stance has it (or nothing, for an act that
     is added on top). ]]
local function track(keys: any, under: { number }, build: string, where: string)
	local out = { at = {}, ease = {}, rows = {}, named = {} }
	local row = table.clone(under)
	local last = -math.huge
	for index, key in keys do
		local here = string.format("%s, key %d", where, index)
		local at, ease = key.at or 0, key.ease or "smooth"
		assert(at > last, here .. ": the keys are not in the order of their times")
		assert(EASE[ease], here .. ": there is no ease " .. tostring(ease))
		last = at
		row = table.clone(if key.fresh then under else row)
		lay(row, key.pose or {}, build, out.named, here)
		table.insert(out.at, at)
		table.insert(out.ease, ease)
		table.insert(out.rows, row)
	end
	--[[ A hand on its way to a point: before the arm reaches for anything, the point is
	     already the one it is going to reach for, or it would set out from between its feet. ]]
	for _, side in SIDES do
		for index = #out.rows - 1, 1, -1 do
			if out.rows[index][REACH[side]] <= 0 and out.rows[index + 1][REACH[side]] > 0 then
				for number = HAND[side], HAND[side] + 2 do
					out.rows[index][number] = out.rows[index + 1][number]
				end
			end
		end
	end
	return out
end

-- The rows on either side of `at`, and how far it is between them.
local function lerpRow(out: { number }, a: { number }, b: { number }, u: number)
	for index = 1, COUNT do
		local from = a[index]
		out[index] = from + (b[index] - from) * u
	end
end

-- Between a and b, `len` apart: how fast it goes at each end is taken from the rows before
-- and after, over the time between those (`overA`, `overB` are one over it; 0 is a stop).
local function hermite(
	out: { number },
	p: { number },
	a: { number },
	b: { number },
	n: { number },
	len: number,
	overA: number,
	overB: number,
	u: number
)
	local u2 = u * u
	local u3 = u2 * u
	local h00, h01 = 2 * u3 - 3 * u2 + 1, 3 * u2 - 2 * u3
	local h10, h11 = (u3 - 2 * u2 + u) * len * overA, (u3 - u2) * len * overB
	for index = 1, COUNT do
		local va, vb = a[index], b[index]
		out[index] = h00 * va + h01 * vb + h10 * (vb - p[index]) + h11 * (n[index] - va)
	end
end

--[[ An act's row at `t`. Before its first key it is on its way there from `under`. ]]
local function sample(line: any, under: { number }, t: number, out: { number })
	local at, rows, eases = line.at, line.rows, line.ease
	local count = #at
	if t >= at[count] then
		table.move(rows[count], 1, COUNT, 1, out)
		return
	end
	local index = 1
	while t >= at[index] do
		index += 1
	end
	local fromAt = if index > 1 then at[index - 1] else 0
	local from = if index > 1 then rows[index - 1] else under
	local len = at[index] - fromAt
	local u = if len > 0 then clamp((t - fromAt) / len, 0, 1) else 1
	-- A key it goes "through" is passed at speed. The last one is always a stop.
	local passed = index > 1 and eases[index - 1] == "through"
	local passes = eases[index] == "through" and index < count
	if not passed and not passes then
		lerpRow(out, from, rows[index], EASE[eases[index]](u))
		return
	end
	local before = if index > 2 then rows[index - 2] else under
	local beforeAt = if index > 2 then at[index - 2] else 0
	hermite(
		out,
		before,
		from,
		rows[index],
		if passes then rows[index + 1] else from,
		len,
		if passed then 1 / (at[index] - beforeAt) else 0,
		if passes then 1 / (at[index + 1] - fromAt) else 0,
		u
	)
end

-- A cycle's row at the share `phase` of its stride: round and round, never stopping at a key.
local function sampleRound(line: any, phase: number, out: { number })
	local at, rows = line.at, line.rows
	local count = #at
	if count == 1 then
		return lerpRow(out, rows[1], rows[1], 0)
	end
	local index = count
	while index > 1 and phase < at[index] do
		index -= 1
	end
	if phase < at[1] then
		index = count
	end
	local function gap(from: number, to: number): number
		local d = at[to] - at[from]
		return if d <= 0 then d + 1 else d
	end
	local nextOne = index % count + 1
	local past = (index - 2) % count + 1
	local further = nextOne % count + 1
	local len = gap(index, nextOne)
	local into = phase - at[index]
	if into < 0 then
		into += 1
	end
	hermite(
		out,
		rows[past],
		rows[index],
		rows[nextOne],
		rows[further],
		len,
		1 / (gap(past, index) + len),
		1 / (len + gap(nextOne, further)),
		into / len
	)
end

local function readFeet(feet: any, where: string)
	local out = {}
	for _, side in SIDES do
		local foot = feet[side]
		assert(foot and foot.down and foot.up, where .. ": both feet need down and up")
		local standing = (foot.up - foot.down) % 1
		out[side] = {
			down = foot.down % 1,
			standing = if standing == 0 then 0.5 else standing,
			ahead = foot.ahead or 0,
			out = foot.out or 0,
			lift = foot.lift or 0.4,
			heel = foot.heel or 25,
			toe = foot.toe or 12,
			knee = foot.knee or 0,
		}
	end
	return out
end

local function readLayers(layers: any, where: string)
	local out = {}
	for index, layer in layers or {} do
		local field, axis, amount, hz = layer[1], layer[2], layer[3], layer[4]
		assert(AT[field] and axis <= WIDE[field], string.format("%s, layer %d: no such field", where, index))
		table.insert(out, {
			index = AT[field] + axis - 1,
			amount = amount,
			hz = hz,
			phase = layer.phase or 0,
			shakes = layer.shakes == true,
			walks = layer.walks == true,
		})
	end
	return out
end

local function readGait(raw: any, stance: { number }, build: string, where: string)
	known(GAIT_FIELDS, raw, where)
	assert(raw.stride and raw.stride > 0, where .. ": how long is a stride?")
	local keys = track(raw.keys or { { at = 0 } }, stance, build, where)
	local middle = table.create(COUNT, 0)
	for _, row in keys.rows do
		for index = 1, COUNT do
			middle[index] += row[index] / #keys.rows
		end
	end
	return {
		stride = raw.stride,
		speed = raw.speed or 16,
		least = raw.least or 0.6,
		from = raw.from or 0,
		full = raw.full or raw.from or 0,
		keys = keys,
		middle = middle,
		feet = readFeet(raw.feet, where),
		steps = raw.steps or {},
		back = raw.back == true,
	}
end

local function readAct(raw: any, stance: { number }, build: string, where: string)
	known(ACT_FIELDS, raw, where)
	local under = if raw.adds then table.create(COUNT, 0) else stance
	local keys = track(raw.keys or { { at = 0 } }, under, build, where)
	local length = keys.at[#keys.at]
	local whole = raw.part ~= "named" and not raw.adds and raw.gait == nil
	local named = {}
	for index in keys.named do
		table.insert(named, index)
	end
	table.sort(named)
	return {
		keys = keys,
		under = under,
		whole = whole,
		named = named,
		adds = raw.adds == true,
		gait = raw.gait,
		holds = raw.hold == true,
		loop = raw.loop,
		length = length,
		into = raw.into or 0.12,
		out = raw.out or 0.2,
		lands = raw.lands,
		fits = raw.fits == true,
		thrown = raw.thrown == true,
		still = raw.still == true,
		layers = readLayers(raw.layers, where),
	}
end

local function readBuild(raw: any, shared: any, build: string, where: string)
	local set = { gaits = {}, acts = {} }
	local stance = table.create(COUNT, 0)
	for _, side in SIDES do
		for index = 1, 3 do
			stance[AT["pole" .. side] + index - 1] = POLE[side][index]
		end
	end
	lay(stance, raw.stance or {}, build, {}, where .. ", stance")
	set.stance = stance
	set.walk = readGait(raw.walk, stance, build, where .. ", walk")
	set.run = if raw.run then readGait(raw.run, stance, build, where .. ", run") else nil
	for name, gait in raw.gaits or {} do
		set.gaits[name] = readGait(gait, stance, build, where .. ", " .. name)
	end
	set.gaits.walk, set.gaits.run = set.walk, set.run
	for _, acts in { shared or {}, raw.acts or {} } do
		for name, act in acts do
			set.acts[name] = readAct(act, stance, build, where .. ", " .. name)
			local gait = set.acts[name].gait
			assert(
				gait == nil or set.gaits[gait],
				where .. ", " .. name .. ": there is no gait " .. tostring(gait)
			)
		end
	end
	return set
end

--[[
	A kind's file, read and checked. Whatever is wrong in it stops here, with the place it is
	at, and not in the middle of a round: InfectedPoses then leaves that kind to its clips.
	`shared` are the acts every kind has when its own file does not (Config/InfectedPoses).
]]
function InfectedPose.compile(name: string, raw: any, shared: any): any
	known(KIND_FIELDS, raw, name)
	assert(raw.walk, name .. ": a kind needs a walk")
	local look = raw.look
	return {
		name = name,
		mirror = raw.mirror or (if raw.big then "big" else nil),
		R15 = readBuild(raw, shared, "R15", name),
		R6 = readBuild(raw, shared, "R6", name),
		layers = readLayers(raw.layers, name),
		look = if look
			then {
				every = look.every or 4,
				turn = look.turn or 30,
				nod = look.nod or 6,
				trunk = look.trunk or 0.3,
			}
			else nil,
		turning = {
			waist = raw.turning and raw.turning.waist or 0,
			neck = raw.turning and raw.turning.neck or 0,
			lean = raw.turning and raw.turning.lean or 0,
			steps = raw.turning and raw.turning.steps or 0.35,
			hands = raw.turning ~= nil and raw.turning.hands == true,
			most = raw.turning and raw.turning.most or 25,
		},
		lag = { trunk = raw.lag and raw.lag.trunk or 0.35, most = raw.lag and raw.lag.most or 8 },
	}
end

-- ── the act a body is in ────────────────────────────────────────────────────

--[[ "name|when|arg", and after it, for something short on top of that, the same again. ]]
function InfectedPose.write(name: string, at: number, arg: any?): string
	return string.format("%s|%.3f|%s", name, at, if arg == nil then "" else tostring(arg))
end

function InfectedPose.read(text: any): (string, number, string, string, number, string)
	if type(text) ~= "string" or text == "" then
		return "", 0, "", "", 0, ""
	end
	local parts = string.split(text, "|")
	return parts[1] or "",
		tonumber(parts[2]) or 0,
		parts[3] or "",
		parts[4] or "",
		tonumber(parts[5]) or 0,
		parts[6] or ""
end

--[[
	The clock every act and every breath runs by: the server's, less the time the horde has
	been held in a solo pause, and standing still while it is. `folder` is Workspace.Infected,
	where InfectedService writes both; `serverNow` is Workspace:GetServerTimeNow().
]]
function InfectedPose.clock(folder: Instance?, serverNow: number): number
	if not folder then
		return serverNow
	end
	local held = folder:GetAttribute(Attributes.Horde.HeldAt)
	local lost = folder:GetAttribute(Attributes.Horde.HeldFor)
	return (if type(held) == "number" then held else serverNow) - (if type(lost) == "number" then lost else 0)
end

-- ── a body ──────────────────────────────────────────────────────────────────

-- How low the box of a part reaches, and how far forward its half does.
local function boxDown(part: BasePart, cf: CFrame): number
	local size = part.Size
	return cf.Position.Y
		- (abs(cf.XVector.Y) * size.X + abs(cf.YVector.Y) * size.Y + abs(cf.ZVector.Y) * size.Z) / 2
end
local function boxLong(part: BasePart, cf: CFrame): number
	local size = part.Size
	return (abs(cf.XVector.Z) * size.X + abs(cf.YVector.Z) * size.Y + abs(cf.ZVector.Z) * size.Z) / 2
end

local function volume(part: BasePart?): number
	return if part then part.Size.X * part.Size.Y * part.Size.Z else 0
end

local ARMS = {
	R = { "RightUpperArm", "RightLowerArm", "RightHand", "Right Arm" },
	L = { "LeftUpperArm", "LeftLowerArm", "LeftHand", "Left Arm" },
}
--[[ Which arm of a lopsided body is the big one, "R" when they are as good as the same. By
     the size of the parts: the owner's model says it by nothing else. ]]
function InfectedPose.bigSide(model: Model): string
	local sizes = { R = 0, L = 0 }
	for side, names in ARMS do
		for _, name in names do
			local part = model:FindFirstChild(name, true)
			sizes[side] += volume(if part and part:IsA("BasePart") then part else nil)
		end
	end
	return if sizes.L > sizes.R * 1.15 then "L" else "R"
end

-- A frame with one axis along a bone and one along its hinge.
local function frameOf(bone: Vector3, hinge: Vector3): CFrame
	local along = bone.Unit
	local across = hinge - along * hinge:Dot(along)
	across = if across.Magnitude > 1e-4 then across.Unit else (Vector3.zAxis - along * along.Z).Unit
	return CFrame.fromMatrix(Vector3.zero, along, across, along:Cross(across))
end

--[[ A knee this far beside the line from hip to sole, as a share of it, is where the bones of a body that is
     one skin have it: it goes on pointing that way, and this much of the way forward. On any other body
     that is only how somebody set its joints, and its knees fold forward as they always have. ]]
local KNEE_OUT, KNEE_AHEAD = 0.1, 0.55

type Bone = { long: number, back: CFrame }
local function bone(along: Vector3): Bone
	return { long = max(along.Magnitude, 0.01), back = frameOf(along, Vector3.xAxis):Inverse() }
end

--[[ The rig's rest, in the axes of its root, taken once. Nothing is read from the joints
     after this: on a screen the flinch turns their C0, and that must stay on top. ]]
local function restOf(rig: any, skinned: boolean): any
	local r6 = rig.kind == "R6"
	local rest: { [string]: CFrame } = { [rig.root.Name] = IDENTITY }
	local pivot: { [string]: Vector3 } = {}
	local part: { [string]: BasePart } = {}
	local joints = {}
	for _, joint in rig.joints do
		local c0, c1 = joint.inst.C0, joint.inst.C1
		local parent = rest[joint.parent] or IDENTITY
		local here = parent * c0 * c1:Inverse()
		rest[joint.name] = here
		pivot[joint.name] = (parent * c0).Position
		part[joint.name] = joint.part1
		local q = (parent * c0).Rotation
		table.insert(joints, {
			inst = joint.inst,
			name = joint.name,
			parent = joint.parent,
			part = joint.part1,
			root = joint.root,
			c0 = c0,
			c1 = c1,
			c0inv = c0:Inverse(),
			c1inv = c1:Inverse(),
			q = q,
			qinv = q:Inverse(),
			plain = q:FuzzyEq(IDENTITY, 1e-5),
		})
	end
	local names = if r6
		then {
			R = { "Right Leg", "Right Leg", nil, "Right Arm" },
			L = { "Left Leg", "Left Leg", nil, "Left Arm" },
		}
		else {
			R = {
				"RightUpperLeg",
				"RightLowerLeg",
				"RightFoot",
				"RightUpperArm",
				"RightLowerArm",
				"RightHand",
			},
			L = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftUpperArm", "LeftLowerArm", "LeftHand" },
		}
	local pelvis = if r6 then "Torso" else "LowerTorso"
	local hip = (pivot[names.R[1]] + pivot[names.L[1]]) / 2
	local floor = math.huge
	local legs, arms = {}, {}
	for _, side in SIDES do
		local list = names[side]
		local foot = if list[3] and rest[list[3]] then list[3] else list[2]
		floor = min(floor, boxDown(part[foot], rest[foot]))
	end
	for _, side in SIDES do
		local list = names[side]
		local top = pivot[list[1]]
		local foot = if list[3] and rest[list[3]] then list[3] else nil
		local last = foot or list[2]
		local sole = Vector3.new(rest[last].X, floor, rest[last].Z)
		local ankle = if foot then pivot[foot] else sole
		local knee = pivot[list[2]]
		-- Which way the knee points: forward, or where this body has it, when that is far out of the line.
		local down = (sole - top).Unit
		local out = if skinned then (knee - top) - down * (knee - top):Dot(down) else Vector3.zero
		local spread = out.Magnitude > KNEE_OUT * (sole - top).Magnitude
		legs[side] = {
			top = top - hip,
			whole = bone(sole - top),
			thigh = if r6 then nil else bone(knee - top),
			shin = if r6 then nil else bone(ankle - knee),
			sole = sole,
			ankle = ankle - sole,
			long = if foot or r6 then boxLong(part[last], rest[last]) else 0,
			pole = if spread then out.Unit + Vector3.new(0, 0, -KNEE_AHEAD) else nil,
		}
		local shoulder = pivot[list[4]]
		if r6 then
			local size = part[list[4]].Size
			local tip = rest[list[4]] * Vector3.new(0, -size.Y * 0.4, 0)
			arms[side] = {
				top = shoulder,
				whole = bone(tip - shoulder),
				line = tip - shoulder,
				size = Vector3.new(size.X, size.Y * 0.2, size.Z),
				turn = rest[list[4]].Rotation,
			}
		else
			local elbow = pivot[list[5]]
			local fist = if rest[list[6]]
				then rest[list[6]].Position
				else rest[list[5]] * Vector3.new(0, -part[list[5]].Size.Y / 2, 0)
			arms[side] = {
				top = shoulder,
				whole = bone(fist - shoulder),
				upper = bone(elbow - shoulder),
				lower = bone(fist - elbow),
				line = elbow - shoulder,
				fore = fist - elbow,
				size = part[list[6]] and part[list[6]].Size or Vector3.zero,
				turn = if rest[list[6]] then rest[list[6]].Rotation else IDENTITY,
			}
		end
	end
	return {
		r6 = r6,
		joints = joints,
		names = names,
		hip = hip,
		floor = floor,
		-- What a file's lengths are counted in: half the height of the hips, one stud on a
		-- plain body.
		unit = max((hip.Y - floor) / 2, 0.1),
		waist = if r6 then hip else pivot.UpperTorso,
		legs = legs,
		arms = arms,
		pelvisTurn = rest[pelvis].Rotation,
		pelvisHip = CFrame.new(-(rest[pelvis]:PointToObjectSpace(hip))),
	}
end

local SEGMENT = {
	LowerTorso = "pelvis",
	UpperTorso = "chest",
	Torso = "chest",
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
	["Right Arm"] = "armR",
	["Left Arm"] = "armL",
	["Right Leg"] = "legR",
	["Left Leg"] = "legL",
}

--[[
	A body to pose, or nil and why not: PoseRig.resolve's answer, a sentence. One that begins
	"missing" or "no " may only not have arrived yet.
]]
function InfectedPose.bind(model: Model, kind: any, seed: number): (any?, string?)
	local rig, why = PoseRig.resolve(model)
	if not rig then
		return nil, why
	end
	if rig.jointType ~= "Motor6D" then
		return nil, "its joints are " .. rig.jointType
	end
	local random = Random.new(seed)
	local mirrored = false
	if kind.mirror == "big" then
		mirrored = InfectedPose.bigSide(model) == "L"
	elseif kind.mirror == "seed" then
		mirrored = random:NextInteger(0, 1) == 1
	end
	return {
		model = model,
		kind = kind,
		set = kind[rig.kind],
		rest = restOf(rig, BoneSkin.isWhole(model)),
		seed = seed % 100003,
		whole = seed,
		drift = random:NextNumber(0, 60), -- so that two of a kind do not breathe together
		mirrored = mirrored,
		row = table.create(COUNT, 0), -- as drawn, before the mirror
		over = table.create(COUNT, 0), -- what is left of the pose before
		overFor = 0,
		overAge = 0,
		overLift = { R = 0, L = 0 },
		base = table.create(COUNT, 0),
		other = table.create(COUNT, 0),
		started = false,
		text = nil,
		act = nil,
		actAt = 0,
		actName = "",
		scale = 1,
		thrown = 0,
		wait = nil,
		extra = nil,
		extraAt = 0,
		air = "",
		airAt = 0,
		at = nil,
		velocity = Vector3.zero,
		slow = Vector3.zero,
		facing = nil,
		yaw = 0,
		stride = random:NextNumber(),
		owed = 0,
		moving = 0,
		footing = 0,
		landed = nil, -- the foot that came down in this step, "R" or "L", and in which gait
		landedIn = nil,
		S = {},
		transforms = table.create(#rig.joints, IDENTITY),
	},
		nil
end

-- ── what the body does over the ground ──────────────────────────────────────

local QUICK, SLOW = 0.06, 0.22 -- seconds its speed is smoothed over, and what lags behind it
local TELEPORT = 160 -- studs a second: it was put there
local MOVING_FROM, MOVING_FULL = 0.6, 5 -- studs a second: from a stand into a walk
local RISE, FALL = 0.1, 0.26 -- seconds the walk takes to come in and to go

local function sense(body: any, root: CFrame, dt: number)
	local at, last = root.Position, body.at
	body.at = at
	local look = root.LookVector
	local facing = math.atan2(-look.X, -look.Z)
	local before = body.facing
	body.facing = facing
	if not last or dt <= 0 then
		body.velocity, body.slow, body.yaw = Vector3.zero, Vector3.zero, 0
		return 0
	end
	local gone = Vector3.new(at.X - last.X, 0, at.Z - last.Z)
	local far = gone.Magnitude
	if far / dt > TELEPORT then
		return 0
	end
	body.velocity += (gone / dt - body.velocity) * (1 - math.exp(-dt / QUICK))
	body.slow += (body.velocity - body.slow) * (1 - math.exp(-dt / SLOW))
	local turned = (facing - before + pi) % (2 * pi) - pi
	body.yaw += (clamp(turned / dt, -8, 8) - body.yaw) * (1 - math.exp(-dt / 0.12))
	return far
end

-- How long a stride is right now, in studs.
local function strideOf(body: any, gait: any, speed: number): number
	return gait.stride
		* body.rest.unit
		* clamp(gait.least + (1 - gait.least) * speed / gait.speed, gait.least, 1)
end

--[[ Where one foot is at the share `phase` of a stride of `long` units: on the ground it goes
     back exactly as fast as the body goes forward, and in the air it swings through. ]]
local function footAt(foot: any, phase: number, long: number): (number, number, number)
	local since = (phase - foot.down) % 1
	local half = long * foot.standing / 2
	if since < foot.standing then
		local u = since / foot.standing
		local pitch = if u < 0.18
			then foot.toe * (1 - u / 0.18)
			elseif u > 0.62 then -foot.heel * ((u - 0.62) / 0.38) ^ 2
			else 0
		return -half + long * since - foot.ahead, 0, pitch
	end
	local u = (since - foot.standing) / (1 - foot.standing)
	-- It leaves the ground and comes back to it at the speed the ground has.
	local rate = long * (1 - foot.standing)
	local u2, u3 = u * u, u * u * u
	local z = (2 * u3 - 3 * u2 + 1) * half
		+ (u3 - 2 * u2 + u) * rate
		+ (3 * u2 - 2 * u3) * -half
		+ (u3 - u2) * rate
	local pitch = if u < 0.45
		then -foot.heel * (1 + 0.5 * sin(pi * u / 0.45)) * (1 - smooth(u / 0.45))
		else foot.toe * smooth((u - 0.45) / 0.5)
	return z - foot.ahead, foot.lift * sin(pi * u) ^ 0.85, pitch
end

--[[ One gait's row, its feet with it. `long` is its stride in units, 0 for a body that turns
     where it stands and only lifts its feet. ]]
local function gaitRow(
	gait: any,
	phase: number,
	long: number,
	calm: boolean,
	out: { number },
	wayX: number?,
	wayZ: number?
)
	sampleRound(gait.keys, phase, out)
	if calm then
		for _, index in BOB do
			out[index] = gait.middle[index]
		end
	end
	for _, side in SIDES do
		local foot = gait.feet[side]
		local z, lift, pitch = footAt(foot, phase, long)
		local first = FOOT[side]
		out[first] = if side == "R" then foot.out else -foot.out
		out[first + 1] = lift
		out[first + 2] = z
		out[TURN[side]] = if long > 0 then pitch else pitch * 0.4
		if gait.back and wayX and wayZ then
			-- It goes there, and looks here: what stands on the ground goes the other way.
			local reach = out[first + 2] + foot.ahead
			out[first] -= wayX * reach
			out[first + 2] = -wayZ * reach - foot.ahead
			out[TURN[side]] *= -wayZ
		end
	end
end

-- ── one frame ───────────────────────────────────────────────────────────────

local function second(arg: string, index: number): number?
	return tonumber(string.split(arg, ",")[index])
end

-- The body has been told something new.
local function hear(body: any, text: any)
	body.text = text
	local name, at, arg, extra, extraAt = InfectedPose.read(text)
	local act = body.set.acts[name]
	if act and act.adds then
		act = nil
	end
	local again = act ~= nil and act == body.act and act.loop ~= nil
	if act ~= body.act or at ~= body.actAt or name ~= body.actName then
		local seconds = second(arg, 1)
		body.wait = nil
		if act and act.lands and seconds then
			body.wait = max(seconds, 0.01)
		end
		body.scale = if act and act.fits and seconds then act.length / max(seconds, 0.05) else 1
		body.thrown = if act and act.thrown then rad(second(arg, 2) or 0) else 0
		body.into = if again then 0.08 elseif act then act.into else (if body.act then body.act.out else 0.2)
		body.breaks = true
		body.act, body.actAt, body.actName = act, at, name
		body.ended = false
	end
	if body.extra and extraAt ~= body.extraAt then
		-- One jolt into another: from where the first has it, and not from nothing again.
		body.breaks = true
		body.into = 0.12
	end
	local short = body.set.acts[extra]
	body.extra = if short and short.adds then short else nil
	body.extraAt = extraAt
end

-- How far into its act the body is, by the act's own clock, or nil when it has run out.
local function timeIn(body: any, act: any, at: number, now: number): number?
	local t = max(now - at, 0) * body.scale
	local wait = body.wait
	if wait then
		-- The blow lands when the game says, whatever the file was written for.
		t = if t < wait then t * act.lands / wait else act.lands + (t - wait)
	end
	if act.loop then
		return t % act.loop
	end
	if t >= act.length and not act.holds then
		return nil
	end
	return t
end

local function turnFlat(row: { number }, first: number, c: number, s: number)
	local x, z = row[first], row[first + 2]
	row[first] = x * c + z * s
	row[first + 2] = z * c - x * s
end

-- A number from -1 to 1 that belongs to this body and this stretch of time.
local function chance(seed: number, slot: number, salt: number): number
	local v = sin(seed * 12.9898 + slot * 78.233 + salt * 37.719) * 43758.5453
	return (v - math.floor(v)) * 2 - 1
end

--[[
	One frame. `now` is the horde's clock (InfectedPose.clock), `root` where its root stands,
	`text` its act, `gait` what the server says it plays ("jump" and "fall" are read from
	it), `calm` Reduce Motion. What comes out is kept in the body, for solve().
]]
function InfectedPose.step(
	body: any,
	now: number,
	dt: number,
	root: CFrame,
	text: any,
	gait: string?,
	calm: boolean
)
	local set, row, base, other = body.set, body.row, body.base, body.other
	local kind = body.kind
	local far = sense(body, root, dt)
	local speed = body.velocity.Magnitude
	if text ~= body.text then
		hear(body, text)
	end

	-- In the air, unless an act says otherwise.
	local air = if gait == "jump" or gait == "fall" then gait else ""
	-- (A landing runs out by itself, further down: on the ground it is not told of again.)
	if air ~= body.air and not (air == "" and body.air == "land") then
		body.air = if air == ""
			then (if body.air == "" or body.air == "land" then body.air else "land")
			else air
		if body.air ~= air or air ~= "" then
			body.airAt = now
			body.breaks = true
			body.into = 0.12
		end
	end

	local act = body.act
	local t = nil
	if act then
		t = timeIn(body, act, body.actAt, now)
		if not t and not body.ended then
			-- It has run its course.
			body.ended = true
			body.breaks = true
			body.into = act.out
		end
	end
	if not t then
		act = nil
		local flying = set.acts[body.air]
		if flying then
			local since = max(now - body.airAt, 0)
			if since < flying.length or flying.holds then
				act, t = flying, since
			elseif body.air == "land" then
				body.air = ""
				body.breaks = true
				body.into = flying.out
			end
		end
	end

	-- 1. Standing, and walking over it.
	local own = act and act.gait
	local walk = if own then set.gaits[own] else set.walk
	local run = if own then nil else set.run
	local running = if run then smooth((speed - run.from) / max(run.full - run.from, 0.1)) else 0
	local goal = if act and act.whole
		then 0
		else clamp((speed - MOVING_FROM) / (MOVING_FULL - MOVING_FROM), 0, 1)
	local was = body.moving
	local rate = if goal > was then RISE else FALL
	local moving = was + clamp(goal - was, -dt / rate, dt / rate)
	body.moving = moving
	local spin = abs(body.yaw)
	local turning = clamp(spin / 1.2, 0, 1) * (1 - moving) * (if act and act.whole then 0 else 1)
	body.footing += (turning - body.footing) * (1 - math.exp(-dt / 0.1))

	local long = strideOf(body, walk, speed)
	if run and running > 0 then
		long += (strideOf(body, run, speed) - long) * running
	end
	body.long = long
	local step = far / long
	if goal < 0.5 then
		step = max(step, spin * dt * kind.turning.steps * (1 - moving))
	end
	if body.owed ~= 0 then
		local pay = clamp(body.owed, -dt * 1.2, dt * 1.2)
		body.owed -= pay
		step += pay
	end
	local before = body.stride
	local phase = (before + step) % 1
	body.stride = phase

	body.landed, body.landedIn = nil, nil
	if step > 0 and moving > 0.3 then
		local lead = if running > 0.5 then run else walk
		for _, side in SIDES do
			if (phase - lead.feet[side].down) % 1 < step then
				body.landed, body.landedIn = side, lead
			end
		end
	end

	local stance = set.stance
	local shown = max(smooth(moving), 0)
	if shown > 0 or body.footing > 0.01 then
		local unit = body.rest.unit
		local wayX, wayZ = 0, -1
		if walk.back and speed > 0.1 then
			local way = root:VectorToObjectSpace(body.velocity / speed)
			wayX, wayZ = (if body.mirrored then -way.X else way.X), way.Z
		end
		gaitRow(walk, phase, long / unit, calm, base, wayX, wayZ)
		if running > 0 then
			gaitRow(run, phase, long / unit, calm, other)
			lerpRow(base, base, other, running)
		end
		lerpRow(base, stance, base, shown)
		-- Coming to a stop, the feet are lifted home and not dragged.
		local home = if goal < moving then 1.6 * shown * (1 - shown) else 0
		for _, side in SIDES do
			local first = FOOT[side]
			if home > 0 then
				base[first + 1] += home * min(abs(base[first + 2] - stance[first + 2]), 0.6)
			end
			if body.footing > 0.01 and shown < 1 then
				-- Turning where it stands: one foot, then the other.
				local _, lift, pitch = footAt(walk.feet[side], phase, 0)
				base[first + 1] += lift * 0.6 * body.footing * (1 - shown)
				base[TURN[side]] += pitch * 0.4 * body.footing * (1 - shown)
			end
			-- Whoever leans on a hand moves it the same way, half a step after the foot.
			if kind.turning.hands and stance[REACH[side]] > 0.5 then
				local hand = HAND[side]
				if home > 0 then
					base[hand + 1] += home * min(abs(base[hand + 2] - stance[hand + 2]), 1.5)
				end
				if body.footing > 0.01 and shown < 1 then
					local _, up = footAt(walk.feet[side], (phase + 0.5) % 1, 0)
					base[hand + 1] += up * unit * 0.6 * body.footing * (1 - shown)
				end
			end
		end
	else
		table.move(stance, 1, COUNT, 1, base)
	end

	-- 2. What it is doing.
	if act and t then
		sample(act.keys, act.under, t, other)
		if act.thrown and body.thrown ~= 0 then
			local turn = if body.mirrored then -body.thrown else body.thrown
			local c, s = cos(turn), sin(turn)
			turnFlat(other, HIPS, c, s)
			turnFlat(other, TRUNK, c, s)
			turnFlat(other, WAIST, c, s)
			turnFlat(other, NECK, c, s)
		end
		if act.whole then
			table.move(other, 1, COUNT, 1, base)
		else
			for _, index in act.named do
				base[index] = other[index]
			end
		end
	end

	-- 3. What never stops.
	local clock = (now + body.drift) % 7200
	local still = 1 - shown
	for _, layers in { kind.layers, if act then act.layers else nil } do
		for _, layer in layers do
			if not (calm and layer.shakes) then
				local share = if layer.walks or layers ~= kind.layers then 1 else still
				base[layer.index] += layer.amount * share * sin(2 * pi * (layer.hz * clock + layer.phase))
			end
		end
	end
	local side = if body.mirrored then -1 else 1
	local free = if act and (act.whole or act.still) then 0 else 1
	local look = kind.look
	if look and free > 0 and still > 0 then
		local slot = math.floor(clock / look.every)
		local into = smooth((clock - slot * look.every) / 0.7)
		local function at(which: number, salt: number): number
			-- One in three it looks straight ahead, and else far enough to be seen to look.
			if chance(body.seed, which, 3) < -0.35 then
				return 0
			end
			local far = chance(body.seed, which, salt)
			return if far < 0 then far * 0.6 - 0.4 else far * 0.6 + 0.4
		end
		local turn = (at(slot - 1, 1) + (at(slot, 1) - at(slot - 1, 1)) * into) * look.turn * still
		local nod = (at(slot - 1, 2) + (at(slot, 2) - at(slot - 1, 2)) * into) * look.nod * still
		base[WAIST + 1] += turn * look.trunk
		base[NECK + 1] += turn * (1 - look.trunk)
		base[NECK] += nod
	end
	if free > 0 then
		local turning_ = kind.turning
		local most = turning_.most
		local yaw = deg(body.yaw) * side
		base[WAIST + 1] += clamp(yaw * turning_.waist, -most, most)
		base[NECK + 1] += clamp(yaw * turning_.neck, -most, most)
		if not calm then
			base[TRUNK + 2] += clamp(yaw * turning_.lean, -most / 2, most / 2) * shown
			-- Heavy: the trunk is late at a start and goes on at a stop.
			local lag = kind.lag
			local gap = root:VectorToObjectSpace(body.velocity - body.slow)
			base[WAIST] += clamp(-gap.Z * lag.trunk, -lag.most, lag.most)
			base[WAIST + 2] += clamp(gap.X * side * lag.trunk, -lag.most, lag.most)
		end
	end

	-- 4. Something short on top.
	local extra = body.extra
	if extra then
		local since = max(now - body.extraAt, 0)
		if since < extra.length then
			sample(extra.keys, extra.under, since, other)
			for _, index in extra.named do
				base[index] += other[index]
			end
		else
			body.extra = nil
		end
	end

	-- 5. What is left of the pose before.
	local over = body.over
	if not body.started then
		body.started = true
		body.breaks = false
		body.overFor = 0
	elseif body.breaks then
		body.breaks = false
		body.overFor, body.overAge = body.into or 0.12, dt
		for index = 1, COUNT do
			over[index] = row[index] - base[index]
		end
		-- A body that was on its way right round (a roll) comes upright the short way.
		for index = TRUNK, TRUNK + 2 do
			over[index] = (over[index] + 180) % 360 - 180
		end
		for _, name in SIDES do
			--[[ A hand that was not reaching has no place to come from, and one that stops
			     reaching stays on what it held until the arm has left it. ]]
			local first = HAND[name]
			if row[REACH[name]] < 0.02 then
				over[first], over[first + 1], over[first + 2] = 0, 0, 0
			end
		end
	end
	if body.overFor > 0 then
		local u = body.overAge / body.overFor
		body.overAge += dt
		if u >= 1 then
			body.overFor = 0
		else
			local left = 1 - smooth(u)
			for index = 1, COUNT do
				base[index] += over[index] * left
			end
			for _, name in SIDES do
				-- A foot that has to be somewhere else is lifted there.
				local first = FOOT[name]
				local gap = sqrt(over[first] ^ 2 + over[first + 2] ^ 2)
				base[first + 1] += 1.4 * left * (1 - left) * min(gap, 1)
			end
		end
	end
	for _, name in SIDES do
		if base[REACH[name]] <= 0 then
			local first = HAND[name]
			table.move(row, first, first + 2, first, base)
		end
	end
	table.move(base, 1, COUNT, 1, row)
end

--[[ The server's word for how far through its stride the body is, and where it was then: x and
     z are the place, y the stride (InfectedPose.mark). Two machines measure the same ground and
     still drift apart. It is held against where this one has the body now, so it does not
     matter how late the word is, and what is owed is paid off over the next steps. ]]
function InfectedPose.agree(body: any, mark: Vector3)
	local stride = mark.Y
	local speed = body.velocity.Magnitude
	local at = body.at
	if at and speed > 1 and body.long then
		local since = Vector3.new(at.X - mark.X, 0, at.Z - mark.Z)
		stride += since:Dot(body.velocity / speed) / body.long
	end
	if body.started then
		body.owed = (stride - body.stride + 0.5) % 1 - 0.5
	else
		body.stride = stride % 1
	end
end

function InfectedPose.mark(body: any): Vector3
	local at = body.at or Vector3.zero
	return Vector3.new(at.X, body.stride, at.Z)
end

--[[ Forgets where it was and what it was doing: a body that comes back from too far off to be
     posed starts from what it does now. ]]
function InfectedPose.reset(body: any)
	body.started = false
	body.at, body.facing = nil, nil
	body.velocity, body.slow, body.yaw = Vector3.zero, Vector3.zero, 0
	body.text, body.act, body.actName, body.actAt = nil, nil, "", 0
	body.extra = nil
	body.air = ""
	body.moving, body.footing, body.owed = 0, 0, 0
	body.overFor = 0
end

-- How far below its middle a box of this size reaches, turned like this.
local function reachDown(size: Vector3, turn: CFrame): number
	return (abs(turn.XVector.Y) * size.X + abs(turn.YVector.Y) * size.Y + abs(turn.ZVector.Y) * size.Z) / 2
end

-- ── from numbers to joints ──────────────────────────────────────────────────

local function angles(x: number, y: number, z: number): CFrame
	return CFrame.Angles(rad(x), rad(y), rad(z))
end

local function chord(bend: number, a: number, b: number): number
	local v = rad(bend)
	return math.atan2(b * sin(v), a + b * cos(v))
end

--[[ Two bones from `top` to a point, the joint between them toward `pole`. `way` is 1 for a
     knee and -1 for an elbow: which way about its hinge the lower bone folds. ]]
local function reach(upper: Bone, lower: Bone, line: Vector3, pole: Vector3, way: number): (CFrame, CFrame)
	local a, b = upper.long, lower.long
	local d = clamp(line.Magnitude, abs(a - b) + 0.05, (a + b) * 0.9985)
	local along = if line.Magnitude > 1e-4 then line.Unit else -Vector3.yAxis
	local side = pole - along * pole:Dot(along)
	side = if side.Magnitude > 1e-4 then side.Unit else (Vector3.zAxis - along * along.Z).Unit
	local x = (a * a - b * b + d * d) / (2 * d)
	local y = sqrt(max(a * a - x * x, 0))
	local mid = along * x + side * y
	local hinge = along:Cross(side) * way
	return frameOf(mid, hinge) * upper.back, frameOf(along * d - mid, hinge) * lower.back
end

--[[
	The row as Transforms, one a joint, in body.transforms: the same order as
	body.rest.joints. Everything is worked out in the axes of the root.
]]
function InfectedPose.solve(body: any): { CFrame }
	local rest = body.rest
	local row = body.row
	if body.mirrored then
		local flipped = body.flipped
		if not flipped then
			flipped = table.create(COUNT, 0)
			body.flipped = flipped
		end
		for index = 1, COUNT do
			flipped[index] = row[OTHER[index]] * SIGN[index]
		end
		row = flipped
	end
	local unit, r6 = rest.unit, rest.r6
	local S = body.S

	local pelvis = angles(row[TRUNK], row[TRUNK + 1], row[TRUNK + 2])
	local chest = pelvis * angles(row[WAIST], row[WAIST + 1], row[WAIST + 2])
	if r6 then
		pelvis = chest
	end
	S.pelvis, S.chest = pelvis, chest
	S.head = chest * angles(row[NECK], row[NECK + 1], row[NECK + 2])

	local hips = rest.hip + Vector3.new(row[HIPS], row[HIPS + 1], row[HIPS + 2]) * unit
	local loose = clamp(row[AT.loose], 0, 1)

	-- The legs: to where the feet stand, or let hang.
	local sink = 0
	for _, side in SIDES do
		local leg = rest.legs[side]
		local foot, turn = FOOT[side], TURN[side]
		local top = hips + pelvis * leg.top
		local thigh, shin, sole
		if loose < 1 then
			local pitch = rad(row[turn])
			local flat = angles(row[turn], row[turn + 1], row[turn + 2])
			-- On its toes or its heel the middle of the sole is that much higher.
			local lift = row[foot + 1] * unit + (if r6 then 0 else leg.long * abs(sin(pitch)))
			local stand = leg.sole + Vector3.new(row[foot] * unit, lift, row[foot + 2] * unit)
			if r6 then
				local line = stand - top
				local hinge = Vector3.xAxis
				thigh = frameOf(line, hinge) * leg.whole.back
				-- One stiff part: where it is too long for the height of the hips it lifts them.
				local low = rest.floor - leg.whole.long * 0.06 - row[foot + 1] * unit * 0.25
				local down = line.Unit.Y
				local corner = sqrt(max(1 - down * down, 0)) * leg.long
				sink = max(sink, low - (top.Y + down * leg.whole.long - corner))
			else
				local out = if side == "R" then 0.22 else -0.22
				local pole = angles(0, row[turn + 1], 0) * (leg.pole or Vector3.new(out, 0, -1))
				thigh, shin = reach(leg.thigh, leg.shin, stand + flat * leg.ankle - top, pole, 1)
				sole = flat
			end
		end
		if loose > 0 then
			local hip = AT["hip" .. side]
			local knee = row[AT["knee" .. side]]
			local free = pelvis * angles(row[hip], row[hip + 1], row[hip + 2])
			if r6 then
				free *= CFrame.Angles(-chord(knee, LEG_UPPER, LEG_LOWER), 0, 0)
				thigh = if thigh then thigh:Lerp(free, loose) else free
			else
				local bent = free * CFrame.Angles(-rad(knee), 0, 0)
				local hang = bent * angles(row[turn], row[turn + 1], row[turn + 2])
				thigh = if thigh then thigh:Lerp(free, loose) else free
				shin = if shin then shin:Lerp(bent, loose) else bent
				sole = if sole then sole:Lerp(hang, loose) else hang
			end
		end
		S["leg" .. side], S["shin" .. side], S["foot" .. side] = thigh, shin, sole
	end
	if sink > 0 then
		hips += Vector3.new(0, sink * (1 - loose), 0)
	end

	-- The arms: as the shoulders are turned, or to a point.
	local waist = if r6 then hips else hips + pelvis * (rest.waist - rest.hip)
	for _, side in SIDES do
		local arm = rest.arms[side]
		local shoulder, elbow = AT["shoulder" .. side], row[AT["elbow" .. side]]
		local wrist = AT["wrist" .. side]
		local upper = chest * angles(row[shoulder], row[shoulder + 1], row[shoulder + 2])
		local lower
		if r6 then
			upper *= CFrame.Angles(chord(elbow, ARM_UPPER, ARM_LOWER), 0, 0)
		else
			lower = upper * CFrame.Angles(rad(elbow), 0, 0)
		end
		local top = waist + chest * (arm.top - rest.waist)
		local share = clamp(row[REACH[side]], 0, 1)
		if share > 0 then
			local hand, pole = HAND[side], AT["pole" .. side]
			local point = Vector3.new(row[hand], rest.floor + row[hand + 1], row[hand + 2])
			local toward = Vector3.new(row[pole], row[pole + 1], row[pole + 2])
			if r6 then
				local aimed = frameOf(point - top, Vector3.xAxis) * arm.whole.back
				upper = upper:Lerp(aimed, share)
			else
				local a, b = reach(arm.upper, arm.lower, point - top, toward, -1)
				upper, lower = upper:Lerp(a, share), lower:Lerp(b, share)
			end
		end
		local bent = angles(row[wrist], row[wrist + 1], row[wrist + 2])
		--[[ Nobody knows how long the arm of the owner's own model is. A fist that would go into
		     the floor lies on it, and the elbow makes room. ]]
		if r6 then
			local tip = top + upper * arm.line
			local low = rest.floor + reachDown(arm.size, upper * arm.turn)
			if tip.Y < low then
				local drop = min(low - top.Y, 0)
				local way = Vector3.new(tip.X - top.X, 0, tip.Z - top.Z)
				way = if way.Magnitude > 0.05 then way.Unit else Vector3.new(0, 0, -1)
				local flat = sqrt(max(arm.whole.long ^ 2 - drop * drop, 0))
				upper = frameOf(way * flat + Vector3.new(0, drop, 0), Vector3.xAxis) * arm.whole.back
			end
		else
			-- Raised, it lies otherwise and may reach lower again: a second look is enough.
			for _ = 1, 2 do
				local elbowAt = top + upper * arm.line
				local fist = elbowAt + lower * arm.fore
				local low = rest.floor + reachDown(arm.size, lower * bent * arm.turn)
				if fist.Y >= low - 0.01 then
					break
				end
				local toward = elbowAt - (top + fist) / 2
				upper, lower = reach(arm.upper, arm.lower, Vector3.new(fist.X, low, fist.Z) - top, toward, -1)
			end
		end
		S["arm" .. side] = upper
		if lower then
			S["fore" .. side] = lower
			S["hand" .. side] = lower * bent
		end
	end

	local out = body.transforms
	for index, joint in rest.joints do
		local turn = S[SEGMENT[joint.name]] or IDENTITY
		if joint.root then
			local where = CFrame.new(hips) * turn * rest.pelvisTurn * rest.pelvisHip
			out[index] = joint.c0inv * where * joint.c1
		else
			local from = S[SEGMENT[joint.parent]]
			local by = if from then from:Inverse() * turn else turn
			out[index] = if joint.plain then by else joint.qinv * by * joint.q
		end
	end
	return out
end

--[[ Where a part is drawn, from its root, with the Transforms solve() left: the server asks
     about the head, and the tests about hands and feet. ]]
function InfectedPose.partAt(body: any, name: string): CFrame?
	local chain = {}
	local looking: string? = name
	while looking do
		local found = nil
		for index, joint in body.rest.joints do
			if joint.name == looking then
				found = index
			end
		end
		if not found then
			break
		end
		table.insert(chain, 1, found)
		looking = body.rest.joints[found].parent
	end
	if #chain == 0 then
		return nil
	end
	local where = IDENTITY
	for _, index in chain do
		local joint = body.rest.joints[index]
		where = where * joint.c0 * body.transforms[index] * joint.c1inv
	end
	return where
end

--[[ Whether the rig is still what it was bound as. A torn-off arm or leg is let go of and the
     rest goes on; without its trunk or its neck there is no body to pose. ]]
function InfectedPose.sound(body: any): boolean
	for _, joint in body.rest.joints do
		local inst = joint.inst
		if inst.Parent == nil or inst.Enabled == false or joint.part.Parent == nil then
			if joint.root or joint.name == "UpperTorso" or joint.name == "Head" then
				return false
			end
			joint.gone = true
			body.torn = true
		end
	end
	return true
end

--[[ True when the joints no longer hold what they held at rest: the server has mended the rig
     since. Never asked while a screen has a flinch in them. ]]
function InfectedPose.isStale(body: any): boolean
	for _, joint in body.rest.joints do
		if not joint.gone and not joint.inst.C0:FuzzyEq(joint.c0, 1e-3) then
			return true
		end
	end
	return false
end

InfectedPose.Fields = AT
InfectedPose.Count = COUNT
InfectedPose.Eases = EASE

return InfectedPose
