--!nonstrict
--[[
	NewsGuest: the newsreader the owner of the place has brought.

	A person by the name of "News Reporter" in ReplicatedStorage > Assets reads the news in place of
	the man out of plain shapes (NewsPeople.reader), and does all that one does: reads from his
	papers, looks over to where Dana is about to be, listens with a hand at his ear, and is afraid.
	The model in the place is only copied. The Output says who reads, and why if it is not him.

	── WHAT A PAINTED FACE CANNOT DO ───────────────────────────────────────────
	Most faces in Roblox are a picture: no mouth opens in it and no eye turns. So he speaks as
	people in Roblox do, with his head, which goes with every word, and with the hand he does not
	read with. Where he looks, his head looks. A head that has a face to move (FaceControls) moves
	it as well. And a second picture in his head by the name of "Scared" is his face once he knows.

	── HOW HE IS HELD TOGETHER ─────────────────────────────────────────────────
	Nothing in a ViewportFrame is simulated. So his joints are only read (Shared/Util/PoseRig), and
	every part of him is anchored and put where the pose has it, his hair with his head. His
	Humanoid stays in him: without one Roblox draws neither a shirt nor trousers. And he stands in a
	WorldModel, which is what a ViewportFrame has for people.

	Somebody made without joints, or with ones nobody can bend, is still the one who was asked for:
	he stands behind the desk with his arms at his sides, which looks like sitting, and only his
	back and his head move.

	A desk of his own, a camera, a wall: what he was saved with and is not fixed to him is left out.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PoseRig = require(Shared.Util.PoseRig)

local CastProps = require(script.Parent.CastProps)
local NewsPeople = require(script.Parent.NewsPeople)

local V, C = Vector3.new, CFrame.new
local rad, deg = math.rad, math.deg

local NewsGuest = {}

-- What he may be called, without capitals, spaces and the like.
local NAMES = { newsreporter = true, newsreader = true, newsanchor = true, newscaster = true }

-- What a picture has no use for, and what would do something of its own accord.
local LEFT_OUT = {
	"LuaSourceContainer",
	"BackpackItem",
	"Sound",
	"Light",
	"ParticleEmitter",
	"Beam",
	"Trail",
	"Fire",
	"Smoke",
	"Sparkles",
	"LayerCollector",
	"Highlight",
	"ForceField",
	"ClickDetector",
	"ProximityPrompt",
}

-- How tall anybody is here from the hips to the top of the head, how long his legs are, and where on the picture his hips are.
local TALL, LEGS, HIPS = 3.2, 2, 0.25
-- What is as long as this, and is not fixed to him, is not a thing somebody has on.
local BIG = 3
-- The top of the desk, as TelevisionStudio has it.
local DESK = 0.72

local SITS = {
	hipR = { 84, 0, 5 },
	hipL = { 84, 0, -5 },
	kneeR = 84,
	kneeL = 84,
	r6_kneeR = 0,
	r6_kneeL = 0,
}

-- Where the ends of his arms lie, on both sides of the papers, and which way the elbows go: beside him, or out with a hand up.
local LIES = { R = V(0.9, 0, -1.52), L = V(-0.92, 0, -1.46) }
local ELBOW = { R = V(0.55, -1, 0.35), L = V(-0.55, -1, 0.35) }
local AT_EAR = V(0.8, -1, -0.15)

-- ── finding him ─────────────────────────────────────────────────────────────

local function among(parent: Instance): Model?
	for _, child in parent:GetChildren() do
		if child:IsA("Model") and NAMES[(string.gsub(string.lower(child.Name), "[^%w]", ""))] then
			return child
		end
	end
	return nil
end

-- The owner's own: in Assets, in one of its folders, or beside it, which is one slip of the mouse.
function NewsGuest.find(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local found = if assets then among(assets) else nil
	for _, child in if assets and not found then assets:GetChildren() else {} do
		found = found or (if child:IsA("Folder") then among(child) else nil)
	end
	return found or among(ReplicatedStorage)
end

local function copyOf(template: Model): Model
	-- (Somebody's avatar, saved out of a running game, is marked as nothing to be copied, part by part.)
	local shut = {}
	local function open(each: Instance)
		if not each.Archivable then
			each.Archivable = true
			table.insert(shut, each)
		end
	end
	open(template)
	for _, each in template:GetDescendants() do
		open(each)
	end
	local copy = template:Clone()
	for _, each in shut do
		each.Archivable = false
	end
	-- He himself, where he lies in a group with other things.
	local humanoid = copy:FindFirstChildWhichIsA("Humanoid", true)
	if humanoid and humanoid.Parent ~= copy and humanoid.Parent:IsA("Model") then
		copy = humanoid.Parent
		copy.Parent = nil
	end
	if humanoid then
		-- (He is made one size here, and nothing is to give him another.)
		humanoid.AutomaticScalingEnabled = false
	end
	for _, each in copy:GetDescendants() do
		for _, class in LEFT_OUT do
			if each:IsA(class) then
				each:Destroy()
				break
			end
		end
		-- One of his joints switched off, or given to the physics there is none of here, is a joint all the same.
		if each:IsA("AnimationConstraint") then
			each.Enabled, each.IsKinematic = true, true
		elseif each:IsA("Motor6D") then
			each.Enabled = true
		end
	end
	return copy
end

-- A part of his body: not a hat that is called like it, and in whatever folder of him it lies.
local function named(model: Model, name: string): BasePart?
	for _, each in model:GetDescendants() do
		if
			each.Name == name
			and each:IsA("BasePart")
			and not each:FindFirstAncestorWhichIsA("Accoutrement")
		then
			return each
		end
	end
	return nil
end

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
end

local function longest(part: BasePart): number
	return math.max(part.Size.X, part.Size.Y, part.Size.Z)
end

-- How far the middle of `part` is from the nearest point of `other`, and how far `part` itself is from it, about.
local function apart(part: BasePart, other: BasePart): (number, number)
	local function nearest(box: BasePart, point: Vector3): Vector3
		local half = box.Size / 2
		return box.CFrame * box.CFrame:PointToObjectSpace(point):Max(-half):Min(half)
	end
	local there = nearest(other, part.Position)
	return (there - part.Position).Magnitude, (nearest(part, there) - there).Magnitude
end

-- ── his face ────────────────────────────────────────────────────────────────

--[[ What a face that can move does, when his is one: `open` is the mouth, `shut` the lids, `worry` the brows, 0 to 1 each, and
     `look` where the eyes go. Nil for a face that is a picture. ]]
local function faceOf(head: Instance): ((number, number, number, Vector2) -> ())?
	local face: any = head:FindFirstChildWhichIsA("FaceControls")
	if not face then
		return nil
	end
	local written: { [string]: number } = {}
	local function set(name: string, value: number)
		value = math.clamp(value, 0, 1)
		if math.abs((written[name] or -1) - value) > 0.01 then
			written[name] = value
			face[name] = value
		end
	end
	return function(open: number, shut: number, worry: number, look: Vector2)
		set("JawDrop", 0.75 * open)
		set("LeftEyeClosed", shut)
		set("RightEyeClosed", shut)
		set("EyesLookRight", look.X)
		set("EyesLookLeft", -look.X)
		set("EyesLookUp", look.Y)
		set("EyesLookDown", -look.Y)
		set("LeftInnerBrowRaiser", worry)
		set("RightInnerBrowRaiser", worry)
	end
end

-- His second face, if somebody has given him one: a function that shows it, or the first again.
local function secondFace(head: Instance): ((boolean) -> ())?
	local scared = head:FindFirstChild("Scared")
	if not scared or not scared:IsA("Decal") then
		return nil
	end
	local faces: { [Decal]: number } = {}
	for _, each in head:GetChildren() do
		if each:IsA("Decal") and each ~= scared then
			faces[each] = each.Transparency
		end
	end
	return function(on: boolean)
		scared.Transparency = if on then 0 else 1
		for face, clear in faces do
			face.Transparency = if on then 1 else clear
		end
	end
end

-- ── how he holds himself ────────────────────────────────────────────────────

--[[ Out of what the studio says of him (NewsPeople.reader's `state`): how his back, his waist and his neck are turned, in
     degrees, and what his hands do. Both ways he can be there go by it. ]]
local function manner(): (any) -> any
	local last, open, speaks = -math.huge, 0, 0
	return function(state)
		local t = state.t
		-- What he says comes a letter at a time, and a head is heavier than that.
		local gone = math.clamp(t - last, 0, 0.1)
		last = t
		local saying = state.mouth or 0
		open += (saying - open) * (1 - math.exp(-gone * 13))
		speaks += ((if saying > 0.02 then 1 else 0) - speaks) * (1 - math.exp(-gone * 5))
		local worry, lean, hear = state.worry or 0, state.lean or 0, state.ear or 0
		local afraid = math.max(worry - 0.6, 0) / 0.4
		local look = state.look or Vector2.zero

		local breath = math.sin(t * (1.55 + 1.6 * afraid))
		local sway = math.sin(t * 0.43) * 0.7 + math.sin(t * 0.71 + 1) * 0.5
		local shiver = math.sin(t * 27) * 0.35 * afraid
		return {
			trunk = V(-7 - 8 * lean, sway, sway * 0.7),
			waist = V(breath * (0.8 + 0.8 * afraid) - 4 * afraid, shiver, -2.5 * hear),
			neck = V(
				6
					+ 3 * afraid
					- deg(state.nod or 0)
					+ 5 * look.Y
					- 6 * open
					+ math.sin(t * 2.9) * (0.6 + speaks),
				deg(state.turn or 0) - 6 * look.X + math.sin(t * 1.7) * 2.6 * speaks + shiver,
				math.sin(t * 2.3 + 0.7) * 1.8 * speaks + sway * 0.6 - 6 * hear
			),
			breath = breath,
			hear = hear,
			-- The hand he does not read with goes up and down with what he says.
			beat = speaks * (0.1 + 0.1 * math.sin(t * 2.1) + 0.14 * open),
			open = open,
			look = look,
			worry = worry,
		}
	end
end

-- The turn, and no more than that, which takes one direction to another.
local function swung(from: Vector3, to: Vector3): CFrame
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(from.Unit:Dot(to.Unit), -1, 1)))
end

--[[ `model` on a chair at the desk: a function that puts all of him where a moment (`manner`) has him. Nil and why, for one
     who cannot be bent. ]]
local function sit(model: Model): (((CFrame, any) -> ())?, string?)
	local rig, why = PoseRig.resolve(model)
	if not rig then
		return nil, why
	end
	-- Somebody may have posed him by turning his joints. As he was built, a joint is where the two attachments of its name are.
	for _, joint in rig.joints do
		local motor, name = joint.inst, joint.inst.Name .. "RigAttachment"
		local a, b = joint.part0:FindFirstChild(name), joint.part1:FindFirstChild(name)
		if motor:IsA("Motor6D") and a and b and a:IsA("Attachment") and b:IsA("Attachment") then
			motor.C0, motor.C1 = a.CFrame, b.CFrame
		end
	end
	-- One size for everybody: the picture is cut for it.
	local size = math.clamp(TALL / PoseRig.measure(rig).torsoLen, 0.1, 10)
	if math.abs(size - 1) > 0.02 then
		model:ScaleTo(model:GetScale() * size)
		rig, why = PoseRig.resolve(model)
		if not rig then
			return nil, why
		end
	end

	-- Every part of him, with the bone it goes with and its place on that.
	local hung = {}
	local on, joints = CastProps.hangs(model, rig)
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local bone = on[part]
		if part ~= rig.root and (not bone or bone == rig.root) then
			-- Nothing holds it, or only the root does, which does not bend with him: it goes with what it lies against.
			local free = not bone
			local least = math.huge
			for other, itself in on do
				if other ~= itself or other == rig.root or (free and longest(part) > BIG) then
					continue
				end
				local far, gap = apart(part, other)
				-- (Of two it lies in, the one whose middle is nearer.)
				far += 0.01 * (other.Position - part.Position).Magnitude
				if far < least and not (free and gap > 0.3) then
					least, bone = far, other
				end
			end
		end
		if not bone then
			-- A desk of his own, or a camera: what he was saved with, and not him.
			part:Destroy()
			continue
		end
		still(part)
		table.insert(hung, { part = part, bone = bone.Name, at = bone.CFrame:ToObjectSpace(part.CFrame) })
	end
	local humanoid = rig.humanoid
	humanoid.BreakJointsOnDeath, humanoid.RequiresNeck = false, false
	local bones: { [string]: BasePart } = {}
	for _, joint in rig.joints do
		bones[joint.name] = joint.part1
	end
	-- They are asked for their frames for as long as he sits, and hold nothing any more.
	for _, joint in joints do
		joint.Parent = nil
	end

	local pose = table.clone(PoseRig.compile(SITS, rig.kind))
	local head = bones.Head
	-- (The head of the older bodies is a wide part with a round mesh in it.)
	local wide = math.min(head.Size.X, head.Size.Y * 1.3)
	-- An arm ends as thick as he is made, and lies on the desk and not in it.
	local lies, thick = {}, 0
	for side, name in { R = "Right", L = "Left" } do
		local hand = bones[name .. "Hand"] or bones[name .. "LowerArm"] or bones[name .. " Arm"]
		thick = math.min(hand.Size.X, hand.Size.Z)
		lies[side] = LIES[side] + V(0, DESK + 0.45 * thick, 0)
	end
	local stiff = if rig.kind == "R6" then PoseRig.measure(rig).arms else nil
	-- At his ear: the end of a hand, or all of an arm that has no elbow, beside his face and not before it.
	local ear = if stiff
		then V(wide / 2 + 0.7 * thick, 0.2, -0.55)
		else V(wide / 2 + 0.17 * thick, 0.05, -0.12)

	return function(at: CFrame, how: any)
		pose.trunk, pose.waist, pose.neck = how.trunk, how.waist, how.neck
		pose.pelvis = V(0, HIPS / PoseRig.scale(rig), 0)
		local root = at * C(0, HIPS + 1, 0)
		local frames = PoseRig.fk(rig, PoseRig.solve(rig, pose, at, root), root)
		local beat = how.beat
		local goals = {
			R = lies.R + V(-0.08 * beat, beat, 0.3 * beat),
			L = lies.L + V(0, 0.012 * how.breath, 0),
		}
		local arms = {}
		for side, goal in goals do
			local shoulder = PoseRig.shoulder(rig, frames, side)
			if not shoulder then
				continue
			end
			if stiff then
				-- An arm with no elbow lies as far out as it reaches, or its end would be in the desk.
				local from = at:PointToObjectSpace(shoulder)
				local arm = stiff[side].c
				local down = goal.Y - from.Y
				local out = V(goal.X - from.X, 0, goal.Z - from.Z).Unit
				local way = out * math.sqrt(math.max(arm:Dot(arm) - down * down, 0.01)) + V(0, down, 0)
				if side == "R" then
					local up = at:PointToObjectSpace(frames.Head * ear) - from
					way = CFrame.identity:Lerp(swung(way, up), how.hear) * way
				end
				arms["arm" .. side] = swung(arm, way)
				continue
			end
			goal = at * goal
			local pole = ELBOW[side]
			if side == "R" then
				goal = goal:Lerp(frames.Head * ear, how.hear)
				pole = pole:Lerp(AT_EAR, how.hear)
			end
			pole = at:VectorToWorldSpace(pole)
			for key, value in PoseRig.twoBone(rig, side, shoulder, goal, pole, at) do
				arms[key] = value
			end
		end
		frames = PoseRig.fk(rig, PoseRig.solve(rig, pose, at, root, arms), root)
		for _, each in hung do
			each.part.CFrame = frames[each.bone] * each.at
		end
	end
end

--[[ `model` behind the desk, for one who cannot be bent: his hips where they would be if he sat, and what is as high as his
     head going with it. ]]
local function stand(model: Model): (((CFrame, any) -> ())?, string?)
	local parts: { BasePart } = {}
	for _, each in model:GetDescendants() do
		if each:IsA("BasePart") then
			still(each)
			table.insert(parts, each)
		end
	end
	local head = named(model, "Head")
	local body = named(model, "HumanoidRootPart")
		or named(model, "UpperTorso")
		or named(model, "Torso")
		or head
	-- Which way he looks and which way his head is. He may lie in the folder as he was dropped there: his own body says it.
	-- What has no part of a body's name stands on the floor.
	local turn = (if body then body.CFrame else model:GetPivot()).Rotation
	if not body then
		local look = V(turn.LookVector.X, 0, turn.LookVector.Z)
		turn = if look.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, look) else CFrame.identity
	end
	local up = turn.UpVector
	-- The highest and the lowest of what can be seen of some of them.
	local function span(list: { BasePart }): (number, number)
		local low, high = math.huge, -math.huge
		for _, part in list do
			if part.Transparency < 1 then
				local cf, half = part.CFrame, part.Size / 2
				local far = math.abs(cf.XVector:Dot(up)) * half.X
					+ math.abs(cf.YVector:Dot(up)) * half.Y
					+ math.abs(cf.ZVector:Dot(up)) * half.Z
				local at = cf.Position:Dot(up)
				low, high = math.min(low, at - far), math.max(high, at + far)
			end
		end
		return low, high
	end
	local function measured(): (number, number, number)
		local low, high = span(parts)
		if not head then
			return low, high, high
		end
		-- (What stands up on his head is his hat.)
		local chin, crown = span({ head })
		return low, crown, chin
	end
	local low, high = measured()
	if low >= high then
		return nil, "there is nothing in it to be seen"
	end
	model:ScaleTo(model:GetScale() * math.clamp((TALL + LEGS) / (high - low), 0.05, 20))
	local soles, _, chin = measured()
	local middle = (head or parts[1]).Position
	local from = C(middle + up * (soles - middle:Dot(up))) * turn
	local neck = chin - soles
	local stands = {}
	for _, part in parts do
		local at = from:ToObjectSpace(part.CFrame)
		table.insert(stands, { part = part, at = at, high = at.Position.Y > neck })
	end

	local function turned(angles: Vector3): CFrame
		return CFrame.Angles(rad(angles.X), rad(angles.Y), rad(angles.Z))
	end
	return function(at: CFrame, how: any)
		local below = at * C(0, HIPS, 0) * turned(how.trunk) * turned(how.waist) * C(0, -LEGS, 0)
		local above = below * C(0, neck, 0) * turned(how.neck) * C(0, -neck, 0)
		for _, each in stands do
			each.part.CFrame = (if each.high then above else below) * each.at
		end
	end
end

--[[ Puts him behind the desk that is in `frame`, and answers him with a `pose` that takes what NewsPeople.reader's does.
     Nil when the owner has brought nobody, or nobody that can be shown. ]]
function NewsGuest.reader(frame: ViewportFrame): any
	local template = NewsGuest.find()
	if not template then
		return nil
	end
	local model, put, why = nil, nil, nil
	for _, way in { sit, stand } do
		model = copyOf(template)
		local ok, answer, reason = pcall(function()
			local made, wrong = way(model)
			if made then
				-- Once, before anybody sees it: what cannot be done throws here.
				made(CFrame.identity, manner()({ t = 0 }))
			end
			return made, wrong
		end)
		if ok and answer then
			put = answer
			break
		end
		why = why or tostring(if ok then reason else answer)
		model:Destroy()
	end
	if not put then
		warn(string.format("[Intro] %s cannot read the news: %s", template:GetFullName(), why))
		return nil
	end
	if why then
		warn(string.format("[Intro] %s cannot sit down, so he stands: %s", template:GetFullName(), why))
	end
	print(string.format("[Intro] %s reads the news", template:GetFullName()))

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		pcall(function()
			humanoid.EvaluateStateMachine = false
		end)
	end
	local head = named(model, "Head") or model
	local face, second = faceOf(head), secondFace(head)
	local world = Instance.new("WorldModel")
	world.Name = "Guest"
	model.Parent = world
	world.Parent = frame
	-- His clothes, his face and his hair are asked for now: he is not drawn before he is on, and would come on without them.
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, model:GetDescendants())
	end)

	local moment, scared = manner(), nil
	local guest = { model = model }
	function guest.pose(at: CFrame, state: any)
		local how = moment(state)
		put(at, how)
		if face then
			local shut = math.max(NewsPeople.blink(state.t, 3), state.shut or 0)
			face(how.open, shut, how.worry, how.look)
		end
		-- (The second time he is on, his tie is down: that is when he knows.)
		local knows = (state.loose or 0) > 0.5
		if second and knows ~= scared then
			scared = knows
			second(knows)
		end
	end
	return guest
end

return NewsGuest
