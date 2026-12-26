--!nonstrict
--[[
	NewsGuestDana: Dana the reporter as the owner of the place has made her.

	A person by the name of "Dana" in ReplicatedStorage > Assets reports from the street, or from the
	open closet door of the Backrooms, in place of the figure out of plain shapes
	(NewsPeople.reporter), and does all that one does: stands before the camera with the program's
	microphone, looks over her shoulder, turns round to whoever comes and holds her free hand out
	against them. The model in the place is only copied. The Output says who reports, and why if it
	is not her.

	How anybody of the owner's is found, copied, dressed and held together is in NewsGuestBody, and
	so is what a painted face cannot do. She speaks with her head and her shoulders.

	── THE MICROPHONE ──────────────────────────────────────────────────────────
	It is built here, and is the plain figure's: a stem, a ball of foam, the program's red block. She has it
	in her fist, beside her mouth and a little under it, so that both can be seen, and never so low
	that the headline is over it (LOWEST), however large her head is. The hand is bent at
	the wrist until the stem stands as it should, and the arm finds its elbow from there. An arm
	without an elbow (R6) is held out before her, and the stem leans back to her mouth.
	Somebody who cannot be bent at all has it on a stand before her.

	── AFRAID ──────────────────────────────────────────────────────────────────
	`worry` is how much. Her breath gets quick and goes up into her shoulders, she draws herself in,
	shivers, and cannot keep her eyes on us. Once she really is (SCARED) her second face is there:
	both pictures get to that while she looks over her shoulder, and she turns back to us with it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PoseRig = require(Shared.Util.PoseRig)

local NewsGuestBody = require(script.Parent.NewsGuestBody)
local NewsPeople = require(script.Parent.NewsPeople)
local TelevisionParts = require(script.Parent.TelevisionParts)

local solid = TelevisionParts.solid
local swung = NewsGuestBody.swung
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad, deg = math.rad, math.deg
local rgb = Color3.fromRGB

local NewsGuestDana = {}

-- What she may be called, in small letters and with nothing between them; a number behind it does not matter.
local NAMES = {
	dana = true,
	danareporter = true,
	danathereporter = true,
	danathenewsreporter = true,
	danathetvreporter = true,
	dananewsreporter = true,
	danatvreporter = true,
	danareporting = true,
	danalive = true,
	dananews = true,
	danamodel = true,
	danarig = true,
	dananpc = true,
	danacharacter = true,
	danar = true, -- "Dana R15"
	reporterdana = true,
	newsreporterdana = true,
	tvreporterdana = true,
	thereporterdana = true,
}

-- As tall as the plain figure is without her hair, so that her eyes are where the camera looks and her chin is over the headline.
local TALL = 5.9
-- The middle of the foam is at least this high: under it, and the headline has the program's red block, or all of it.
local LOWEST = 4.78
-- How much `worry` it takes until she has her other face.
local SCARED = 0.8

-- Which way her elbows go: down with the microphone up and out with it let down, behind her with an arm that hangs, under one held out.
local ELBOW_UP, ELBOW_LOW = V(0.55, -1, 0.15), V(1.2, -0.7, 0.1)
local ELBOW_HANGS, ELBOW_OUT = V(-0.35, 0, 1), V(-0.6, -1, 0.1)
-- Her free hand held out against somebody: its palm to them and the fingers up.
local STOP = CFrame.fromMatrix(Vector3.zero, V(0, 0, -1), V(0, -1, 0), V(-1, 0, 0))

-- ── how she holds herself ───────────────────────────────────────────────────

--[[ Out of what the picture says of her (NewsPeople.reporter's `state`): how her hips, her chest and her head are turned, in
     degrees, and what her hands do. Both ways she can be there go by it. ]]
local function manner(): (any) -> any
	local voice = NewsGuestBody.voice()
	local breathed = nil
	return function(state)
		local t = state.t
		local open, speaks, gone = voice(state)
		local worry, lean = state.worry or 0, state.lean or 0
		local afraid = math.clamp((worry - 0.25) / 0.75, 0, 1)
		-- (Added up, and not made of the time: a breath that gets quicker would race through all it has missed.)
		breathed = if breathed then breathed + gone * (2 + 2.6 * afraid) else t * 2
		local breath = math.sin(breathed) + 0.25 * math.sin(2 * breathed + 0.6)
		local shiver = (0.6 * math.sin(t * 27) + 0.4 * math.sin(t * 36 + 1)) * afraid
		local sway = math.sin(t * 0.6)
		-- A glance to the side and back, now and then.
		local glance = 5 * afraid * math.sin(t * 2.7) * math.sin(t * 1.13)

		local turn, twist = deg(state.turn or 0), deg(state.twist or 0)
		--[[ Who holds a hand out against somebody stands side-on to them, and looks at them over it. (The plain figure turns
		     her back to us for it. Behind a head and hair as large as these are, her hand would not be seen at all.) ]]
		local stay = math.clamp(state.stay or 0, 0, 1)
		local aside = 1.6 * twist * stay
		twist -= aside
		return {
			-- Most of leaning is done from the waist: hips that tip have the skirt stand off behind.
			trunk = V(-5 * lean, 0.4 * twist + 0.06 * turn, 0.6 * sway),
			waist = V(
				(0.7 + 1.1 * afraid) * breath - 15 * lean - 3 * afraid - 1.6 * open,
				0.6 * twist + 0.24 * turn + 0.6 * shiver + 1.5 * speaks * math.sin(t * 2.3),
				-0.5 * sway + 1.1 * speaks * math.sin(t * 1.9 + 1)
			),
			neck = V(
				3 * afraid
					+ 9 * lean
					+ deg(state.nod or 0) * -1
					- 5 * open
					+ (0.5 + speaks) * math.sin(t * 3.1)
					- 0.4 * breath * afraid,
				0.7 * turn + 0.9 * aside + glance + 2.4 * speaks * math.sin(t * 1.7) + shiver,
				deg(state.tilt or 0) + 1.6 * speaks * math.sin(t * 2.6 + 0.7) + 0.7 * sway + 2 * afraid
			),
			turn = 0.7 * turn + 0.9 * aside,
			breath = breath,
			afraid = afraid,
			shiver = shiver,
			mic = math.clamp(state.mic or 1, 0, 1),
			stay = stay,
			open = open,
			worry = worry,
			-- (Eyes are where the head is going before it is there.)
			look = Vector2.new(math.clamp(-1.1 * (state.turn or 0) - 0.02 * glance, -1, 1), 0),
		}
	end
end

-- ── the microphone ──────────────────────────────────────────────────────────

local UPRIGHT = A(0, 0, math.pi / 2)

--[[ The program's microphone, with its foam `far` over the hand that has it, whose half is `half` thick. `put` takes where the
     middle of that hand is, with the stem along its Y. ]]
local function microphone(parent: Instance, half: number, far: number): (CFrame) -> ()
	local model = Instance.new("Model")
	model.Name = "Microphone"
	model.Parent = parent
	local bottom, top = -half - 0.12, far - 0.1
	local pieces = {}
	local function piece(shape: string, size: Vector3, at: CFrame, color: Color3)
		table.insert(pieces, { part = solid(model, shape, size, at, color), at = at })
	end
	piece("Cylinder", V(top - bottom, 0.1, 0.1), C(0, (top + bottom) / 2, 0) * UPRIGHT, rgb(34, 34, 38))
	piece("Egg", V(0.27, 0.32, 0.27), C(0, far, 0), rgb(30, 30, 34))
	piece("Block", V(0.25, 0.2, 0.25), C(0, far - 0.23, 0), rgb(176, 34, 38))
	piece("Block", V(0.255, 0.05, 0.255), C(0, far - 0.23, 0), rgb(236, 234, 228))
	return function(at: CFrame)
		for _, each in pieces do
			each.part.CFrame = at * each.at
		end
	end
end

-- A frame at `at` whose Y goes along `up`.
local function along(at: Vector3, up: Vector3): CFrame
	local right = up:Cross(Vector3.zAxis)
	right = if right.Magnitude < 1e-3 then Vector3.xAxis else right.Unit
	return CFrame.fromMatrix(at, right, up.Unit)
end

--[[ How a fist is turned that has a stem in it: the stem goes the way the back of the thumb does, which is a hand's -Z, along
     `stem`, and the arm comes into it as straight as that allows, down `from`. ]]
local function grasp(stem: Vector3, from: Vector3): CFrame
	local up = from * -1
	up -= stem * up:Dot(stem)
	up = if up.Magnitude < 1e-3 then Vector3.yAxis else up.Unit
	return CFrame.fromMatrix(Vector3.zero, up:Cross(-stem), up, -stem)
end

-- ── standing ────────────────────────────────────────────────────────────────

--[[ `model` on her feet, with a microphone: a function that puts all of her where a moment (`manner`) has her, and answers
     whether her parts are where they were put. Nil and why, for one who cannot be bent. ]]
local function stand(model: Model): (((CFrame, any) -> boolean)?, string?)
	local rig, why = NewsGuestBody.rig(model, TALL, function(measure)
		return measure.legLen + measure.torsoLen
	end)
	if not rig then
		return nil, why
	end
	local hung, bones, joints = NewsGuestBody.hang(model, rig, { skirt = true, dressed = true })

	local pose = table.clone(PoseRig.compile({}, rig.kind))
	local measure = PoseRig.measure(rig)
	local legs = measure.legLen
	local stiff = rig.kind == "R6"
	-- Everything as it was built, in the frame of her root: what is measured there turns with its bone.
	local rest = PoseRig.fk(rig, {}, CFrame.identity)
	local chest = if stiff then "Torso" else "UpperTorso"
	local neckAt = PoseRig.pivot(rig, rest, "Head") or rest.Head.Position
	local headAt = rest.Head.Position - neckAt
	local head = bones.Head.Size
	-- (The head of the older bodies is a wide part with a round mesh in it.)
	local wide = math.min(head.X, head.Y * 1.3)
	local deep = math.clamp(head.Z, 0.9 * wide, 1.15 * wide)

	--[[ Of each arm: the bone that ends it, how far its end is from the wrist, how far the middle of the fist is, and half of how
	     thick it is along the stem. With no hand it all ends where the arm does. ]]
	local ends = {}
	for side, name in { R = "Right", L = "Left" } do
		local hand = bones[name .. "Hand"]
		local last = hand or bones[name .. "LowerArm"] or bones[name .. " Arm"]
		local tip = PoseRig.limbEnd(rig, rest, side, "arm") or rest[last.Name].Position
		local wrist = if hand then PoseRig.pivot(rig, rest, hand.Name) or tip else tip
		ends[side] = {
			bone = last.Name,
			hand = hand ~= nil,
			past = tip - wrist,
			grip = if hand then rest[last.Name].Position - wrist else Vector3.zero,
			thick = last.Size.X / 2,
			half = last.Size.Z / 2,
			turn = rest[last.Name].Rotation:Inverse(),
			long = measure.arms[side].c.Magnitude,
		}
	end
	--[[ How far out to the side something stands that she has round her hips. A hand hangs beside a skirt and not in it. (The
	     newer clothes are as large as they were made, not as they are worn: beyond this it is not believed.) ]]
	local broad = 0
	for _, each in hung do
		local bone = bones[each.bone]
		if
			each.part ~= bone
			and (each.bone == "LowerTorso" or each.bone == "Torso")
			and each.part.Transparency < 1
		then
			local at, half = each.at, each.part.Size / 2
			local low = at.Position.Y - math.abs(at.YVector.Y) * half.Y
			if low < -bone.Size.Y / 2 then
				broad = math.max(
					broad,
					math.abs(at.Position.X)
						+ math.abs(at.XVector.X) * half.X
						+ math.abs(at.YVector.X) * half.Y
						+ math.abs(at.ZVector.X) * half.Z
				)
			end
		end
	end

	local far = math.max(ends.R.half + 0.4, 0.62)
	-- (Out of the end of an arm without a hand comes only what is over it.)
	local putMicrophone = microphone(model, if ends.R.hand then ends.R.half else -0.1, far)

	--[[ The arm of `side` with its wrist where `where(fore)` says, `fore` being how its forearm is turned: the one depends a
	     little on the other, so it is asked a few times over. All of it in `at`'s own directions. ]]
	local function reach(
		side: string,
		at: CFrame,
		shoulder: Vector3,
		pole: Vector3,
		where: (CFrame) -> (Vector3, CFrame)
	): { [string]: CFrame }
		local past = ends[side].past
		local arms, hand = {}, CFrame.identity
		local target = where(CFrame.identity) + V(0, 0.2, -0.3)
		for _ = 1, 5 do
			arms = PoseRig.twoBone(rig, side, shoulder, at * target, at:VectorToWorldSpace(pole), at)
			local fore = arms["fore" .. side]
			local wrist
			wrist, hand = where(fore)
			target = wrist + fore * past
		end
		arms["hand" .. side] = hand
		return arms
	end

	return function(at: CFrame, how: any): boolean
		pose.trunk, pose.neck = how.trunk, how.neck
		pose.waist = if stiff then how.waist * V(0.7, 1, 1) else how.waist
		pose.pelvis = V(0, legs / PoseRig.scale(rig), 0)
		-- Her feet stay where they are, whatever is done over them. (An R6 body has no waist: her skirt turns with all of her, and
		-- her legs go along or they would be out of it.)
		local hips = A(rad(how.trunk.X), rad(how.trunk.Y), rad(how.trunk.Z))
		local under = CFrame.identity
		if stiff then
			under = A(0, rad(how.trunk.Y + how.waist.Y), 0) * A(rad(0.5 * (how.trunk.X + how.waist.X)), 0, 0)
		end
		local x, y, z = (hips:Inverse() * under):ToEulerAnglesXYZ()
		pose.hipR = V(deg(x), deg(y), deg(z))
		pose.hipL = pose.hipR
		local root = at * C(0, legs + 1, 0)
		local frames = PoseRig.fk(rig, PoseRig.solve(rig, pose, at, root), root)

		-- Her chest, and which way it faces with nothing of how it leans; both in `at`'s own directions.
		local trunk = at:ToObjectSpace(frames[chest]) * rest[chest]:Inverse()
		local facing = A(0, rad(how.trunk.Y + how.waist.Y), 0)
		-- Where her head is, turned half as far as she turns it: the microphone goes along a little.
		local neck = at:PointToObjectSpace(PoseRig.pivot(rig, frames, "Head") or frames.Head.Position)
		local face = CFrame.new(neck) * trunk.Rotation * A(0, rad(0.5 * how.turn), 0) * C(headAt)
		local foam = face * V(0.25 * wide, -0.27 * head.Y - 0.2, -deep / 2 - 0.46)
		local lift = LOWEST - foam.Y
		if lift > 0 then
			-- As high as her mouth, it has to be farther out beside it.
			foam += V(0, lift, 0) + facing * V(math.min(0.25 * lift, 0.1 * wide), 0, 0)
		end
		local shake = V(0.012 * how.shiver, 0.02 * how.shiver + 0.012 * how.breath, 0)
		local arms = {}

		-- ── the hand with the microphone ──
		local from = PoseRig.shoulder(rig, frames, "R")
		local shoulder = at:PointToObjectSpace(from)
		local stem = Vector3.yAxis
		if stiff then
			local high = facing * V(-0.46, -0.24, -0.86)
			local low = facing * V(-0.16, -0.8, -0.58)
			local way = low:Lerp(high, how.mic).Unit
			arms.armR = swung(measure.arms.R.c, way)
			local tip = shoulder + way * ends.R.long
			stem = (facing * V(-0.1, 0.8, -0.6)):Lerp((foam - tip).Unit, how.mic).Unit
		else
			local high = face.Rotation * V(-0.24, 0.93, 0.28)
			local low = facing * V(-0.12, 0.62, -0.78)
			stem = low:Lerp(high, how.mic).Unit
			local grip = (trunk * V(neckAt.X, neckAt.Y, neckAt.Z) + facing * V(0.78, -1.5, -1.08)):Lerp(
				foam - high.Unit * far,
				how.mic
			) + shake
			for key, value in
				reach("R", at, from, trunk.Rotation * ELBOW_LOW:Lerp(ELBOW_UP, how.mic), function(fore)
					if not ends.R.hand then
						return grip, fore
					end
					local hand = grasp(stem, fore * ends.R.past.Unit)
					return grip - hand * ends.R.grip, hand
				end)
			do
				arms[key] = value
			end
		end

		-- ── the other one ── beside her, and out against whoever comes.
		from = PoseRig.shoulder(rig, frames, "L")
		shoulder = at:PointToObjectSpace(from)
		if stiff then
			local rested = measure.arms.L.c
			local hangs = rested
				+ V(math.min(0, math.abs(neckAt.X - shoulder.X) - broad), 0, 0.06 * how.breath)
			local out = V(0.2, 0.24 + 0.02 * how.shiver, -0.96)
			arms.armL = facing * swung(rested, hangs):Lerp(swung(rested, out), how.stay)
		else
			local long = ends.L.long
			local aside =
				math.max(0.12, math.min(broad, 1.9) + ends.L.thick + 0.05 - math.abs(neckAt.X - shoulder.X))
			aside = math.min(aside, 0.5 * long)
			-- (The more afraid she is the less her arm hangs: the hand comes up before her.)
			local fold = 0.03 + 0.05 * how.afraid
			local down = math.sqrt(math.max((long * (1 - fold)) ^ 2 - aside * aside, 0.01))
			local hangs = shoulder
				+ facing * V(-aside, 0, -0.06 - 0.35 * how.afraid + 0.02 * how.breath)
				- V(0, down, 0)
			local wrist = long - ends.L.past.Magnitude
			local out = shoulder + wrist * (facing * V(0.12, 0.13, -0.98)) + shake * 1.5
			local pole = facing * ELBOW_HANGS:Lerp(ELBOW_OUT, how.stay)
			for key, value in
				reach("L", at, from, pole, function(fore)
					local hand = if ends.L.hand then fore:Lerp(facing * STOP, how.stay) else fore
					return (hangs - fore * ends.L.past):Lerp(out, how.stay), hand
				end)
			do
				arms[key] = value
			end
		end

		frames = PoseRig.fk(rig, PoseRig.solve(rig, pose, at, root, arms), root)
		NewsGuestBody.place(hung, frames)
		local right = ends.R
		if right.hand then
			putMicrophone(frames[right.bone] * right.turn * A(rad(-90), 0, 0))
		else
			local tip = at:PointToObjectSpace(PoseRig.limbEnd(rig, frames, "R", "arm"))
			putMicrophone(at * along(tip, stem))
		end
		if #joints > 0 and not NewsGuestBody.held(hung, frames, joints) then
			joints = {}
			NewsGuestBody.place(hung, frames)
			return false
		end
		return true
	end
end

--[[ `model` in one piece, for one who cannot be bent. The microphone is on a stand, which is where she first stood and stays
     there when she turns. ]]
local function statue(model: Model): (((CFrame, any) -> boolean)?, string?)
	local put, why = NewsGuestBody.statue(model, TALL, 0, 0)
	if not put then
		return nil, why
	end
	local head = NewsGuestBody.named(model, "Head")
	local high = if head then TALL - 0.77 * head.Size.Y - 0.3 else 0.72 * TALL
	local before = if head then 0.5 * head.Size.Z + 0.5 else 1.1
	local putMicrophone = microphone(model, 0.1, 0.5)
	local post = solid(model, "Cylinder", V(high - 0.5, 0.09, 0.09), CFrame.identity, rgb(40, 40, 46))
	local foot = solid(model, "Cylinder", V(0.08, 0.9, 0.9), CFrame.identity, rgb(40, 40, 46))
	local stood: CFrame? = nil
	return function(at: CFrame, how: any): boolean
		-- (About her soles, so that a little of it goes far.)
		put(at, {
			trunk = V(0.25 * how.trunk.X + 0.25 * how.waist.X, how.trunk.Y + how.waist.Y, 0.3 * how.waist.Z),
			waist = Vector3.zero,
			neck = how.neck,
		})
		local gone = at.Position.Z < -30
		if not stood and not gone then
			stood = at
		end
		local where = (if gone or not stood then at else stood) * C(0.1, 0, -before)
		putMicrophone(where * C(0, high - 0.5, 0))
		post.CFrame = where * C(0, (high - 0.5) / 2, 0) * UPRIGHT
		foot.CFrame = where * C(0, 0.04, 0) * UPRIGHT
		return true
	end
end

-- ── on the air ──────────────────────────────────────────────────────────────

--[[ Puts her into the picture `frame`, and answers her with a `pose` that takes what NewsPeople.reporter's does. `where` is what
     the Output says she reports from. Nil when the owner has brought nobody, or nobody that can be shown. ]]
function NewsGuestDana.reporter(frame: ViewportFrame, where: string): any
	local template, model, put, why = NewsGuestBody.bring(
		NewsGuestBody.find(NAMES, true),
		{ stand, statue },
		"cannot report from " .. where,
		function(made)
			made(C(0, 0, -60), manner()({ t = 0 }))
		end
	)
	if not template or not model then
		return nil
	end
	if why then
		warn(
			string.format(
				"[Intro] %s cannot be moved, so she stands still at a microphone: %s",
				template:GetFullName(),
				why
			)
		)
	end
	print(string.format("[Intro] %s reports from %s", template:GetFullName(), where))

	local head = NewsGuestBody.named(model, "Head") or model
	local face, second = NewsGuestBody.faceOf(head), NewsGuestBody.secondFace(head)
	NewsGuestBody.show(model, frame)

	local moment, scared = manner(), nil
	local guest = { model = model }
	function guest.pose(at: CFrame, state: any)
		local how = moment(state)
		put(at, how)
		if face then
			face(how.open, NewsPeople.blink(state.t, 11), how.worry, how.look)
		end
		local knows = how.worry >= SCARED
		if second and knows ~= scared then
			scared = knows
			second(knows)
		end
	end
	return guest
end

return NewsGuestDana
