--!nonstrict
--[[
	NewsGuest: the newsreader the owner of the place has brought.

	A person by the name of "News Reporter" in ReplicatedStorage > Assets reads the news in place of
	the man out of plain shapes (NewsPeople.reader), and does all that one does: reads from his
	papers, looks over to where Dana is about to be, listens with a hand at his ear, and is afraid.
	The model in the place is only copied. The Output says who reads, and why if it is not him.

	How anybody of the owner's is found, copied, dressed and held together is in NewsGuestBody, and
	so is what a painted face cannot do. He speaks with his head and with the hand he does not read
	with, and his "Scared" face is there once he knows.

	Somebody made without joints, or with ones nobody can bend, stands behind the desk with his arms
	at his sides, which looks like sitting, and only his back and his head move.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PoseRig = require(Shared.Util.PoseRig)

local NewsGuestBody = require(script.Parent.NewsGuestBody)
local NewsPeople = require(script.Parent.NewsPeople)

local swung = NewsGuestBody.swung
local V, C = Vector3.new, CFrame.new
local deg = math.deg

local NewsGuest = {}

-- What he may be called, without capitals, spaces and the like.
local NAMES = { newsreporter = true, newsreader = true, newsanchor = true, newscaster = true }

-- How tall anybody is here from the hips to the top of the head, how long his legs are, and where on the picture his hips are.
local TALL, LEGS, HIPS = 3.2, 2, 0.25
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

-- ── how he holds himself ────────────────────────────────────────────────────

--[[ Out of what the studio says of him (NewsPeople.reader's `state`): how his back, his waist and his neck are turned, in
     degrees, and what his hands do. Both ways he can be there go by it. ]]
local function manner(): (any) -> any
	local voice = NewsGuestBody.voice()
	return function(state)
		local t = state.t
		local open, speaks = voice(state)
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

--[[ `model` on a chair at the desk: a function that puts all of him where a moment (`manner`) has him. Nil and why, for one
     who cannot be bent. ]]
local function sit(model: Model): (((CFrame, any) -> ())?, string?)
	local rig, why = NewsGuestBody.rig(model, TALL, function(measure)
		return measure.torsoLen
	end)
	if not rig then
		return nil, why
	end
	local hung, bones = NewsGuestBody.hang(model, rig)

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
		NewsGuestBody.place(hung, frames)
	end
end

-- `model` behind the desk, for one who cannot be bent: his hips where they would be if he sat.
local function stand(model: Model): (((CFrame, any) -> ())?, string?)
	return NewsGuestBody.statue(model, TALL + LEGS, HIPS, LEGS)
end

--[[ Puts him behind the desk that is in `frame`, and answers him with a `pose` that takes what NewsPeople.reader's does.
     Nil when the owner has brought nobody, or nobody that can be shown. ]]
function NewsGuest.reader(frame: ViewportFrame): any
	local template, model, put, why = NewsGuestBody.bring(
		NewsGuestBody.find(NAMES),
		{ sit, stand },
		"cannot read the news",
		function(made)
			made(CFrame.identity, manner()({ t = 0 }))
		end
	)
	if not template or not model then
		return nil
	end
	if why then
		warn(string.format("[Intro] %s cannot sit down, so he stands: %s", template:GetFullName(), why))
	end
	print(string.format("[Intro] %s reads the news", template:GetFullName()))

	local head = NewsGuestBody.named(model, "Head") or model
	local face, second = NewsGuestBody.faceOf(head), NewsGuestBody.secondFace(head)
	NewsGuestBody.show(model, frame)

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
