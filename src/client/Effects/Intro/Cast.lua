--!nonstrict
--[[
	Cast — everybody in THE LAST QUIET NIGHT who is not on television: the team on the couch, in
	their own avatars, and the one in the street.

	── WHO ─────────────────────────────────────────────────────────────────────
	You are in the middle of the couch, and the rest of the round is round you (Intro/Room says
	where: the couch, an armchair, the rug, behind the couch). Each is a copy of the real body,
	made the way the escape makes its own (CutsceneController), with whatever it carries for the
	round left out: nobody watches TV with a rifle on their knees. A body that is not there yet,
	or will not copy, is built from the avatar's description off the frame, and takes its place
	at the next cut, never in the middle of a shot. One that never comes leaves an empty seat.

	── HOW ─────────────────────────────────────────────────────────────────────
	No clip is played. The poses are numbers (Intro/CastPoses) that Shared/Util/PoseRig turns
	into joints, R6 or R15, of either kind of joint, so everybody can sit in a way of their own.
	What happens to somebody is a list of times: at each they go over from one pose into the
	next. On top of that they breathe, their feet find the floor, their hands go where a hand is
	wanted, and their heads turn to what there is to look at, which is a list of its own. All of
	it is worked out from the film's time, so it can begin anywhere.

	Written into the joints just before the physics step, which is where the engine takes them
	from (see SurvivorPoseController). `step` works out, `write` writes.

	── OUT OF YOUR OWN EYES ────────────────────────────────────────────────────
	Where the camera is your own eyes your head is not drawn, and your arm goes where it can be
	seen: the remote held toward the TV with a thumb on it, and the torch, later.

	── THE ONE IN THE STREET ───────────────────────────────────────────────────
	One of the owner's own zombies, if the server put any out (Round/Campaign/Intro), otherwise
	a plain figure. He never walks. He is somewhere else each time the light comes back.
	`Cast.zombie` gives the news one as well, stood still for good.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)
local PoseRig = require(Shared.Util.PoseRig)
local Registry = require(Shared.Util.Registry)

local CastPoses = require(script.Parent.CastPoses)
local CastProps = require(script.Parent.CastProps)
local Shots = require(script.Parent.Shots)

local EVENTS = IntroConfig.Events
local ROOM = IntroConfig.Room
local PRESS = IntroConfig.PressAt
local LISTEN = 29.6
for _, shot in IntroConfig.Shots do
	if shot.name == "Listening" then
		LISTEN = shot.from
	end
end

local V, C = Vector3.new, CFrame.new
local rad, deg = math.rad, math.deg
local IDENTITY = CFrame.identity

-- How much of a leg is above the knee, and how far a cushion gives.
local THIGH = 0.415
local SINK = 0.18
-- How far a head turns on its neck, and how much of the way it goes: eyes do the rest.
local TURN_MOST, UP_MOST, DOWN_MOST = 66, 32, 38
local TURN_SHARE = 0.88
-- Out of the way, for a body that is not to be seen: under the house, and not under the world, where the place's own
-- FallenPartsDestroyHeight would take it to pieces.
local AWAY = ROOM.At * C(0, -60, 0)
-- How long a body is tried for that is not there, in seconds between two tries.
local AGAIN = 0.4

local CARRIED = "FL_Carried"
-- What you do not see of yourself: all but the one arm that is held up.
local BARE = {
	"UpperTorso",
	"Torso",
	"RightUpperArm",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"Left Arm",
	"LowerTorso",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
	"Right Leg",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"Left Leg",
}
-- How far your own shoulder is out of the way of your own eyes, in the camera's frame: for an R6 arm, and for one with an elbow.
local STIFF, BENT = V(0.55, -0.95, -0.1), V(0.5, -0.9, 0.3)
-- Which arm a part is of, on either kind of body.
local ARM = table.freeze({
	RightUpperArm = "R",
	RightLowerArm = "R",
	RightHand = "R",
	["Right Arm"] = "R",
	LeftUpperArm = "L",
	LeftLowerArm = "L",
	LeftHand = "L",
	["Left Arm"] = "L",
})

local Cast = {}
Cast.__index = Cast

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Past the end and back, once: somebody who has been frightened.
local function sprung(x: number): number
	if x <= 0 then
		return 0
	elseif x >= 1 then
		return 1
	end
	local u = x - 1
	return 1 + 2.4 * u * u * u + 1.4 * u * u
end

-- ── a pose between two poses ────────────────────────────────────────────────

--[[ Into `out`, `share` of the way from one compiled pose to another. A hand that has a place
     in only one of them goes there from wherever its arm has it: `reachR` is how far. ]]
local function blend(out: any, from: any, to: any, share: number)
	for key, value in from do
		local other = to[key]
		if typeof(value) == "Vector3" and typeof(other) == "Vector3" then
			out[key] = value:Lerp(other, share)
		elseif type(value) == "number" and type(other) == "number" then
			out[key] = value + (other - value) * share
		else
			out[key] = value
		end
	end
	for _, side in { "R", "L" } do
		local a, b = from["hand" .. side] or nil, to["hand" .. side] or nil
		out["reach" .. side] = (if a then 1 - share else 0) + (if b then share else 0)
		out["hand" .. side] = if a and b then a:Lerp(b, share) else a or b
		out["floor" .. side] = (from["floor" .. side] or 0)
			+ ((to["floor" .. side] or 0) - (from["floor" .. side] or 0)) * share
	end
end

--[[ The legs of an R15 body whose hips are `high` over the floor, in units of its own leg.
     On a seat the shin is as the pose has it and the thigh gives; on the floor the knee is
     where the pose has it and the shin comes down to the ground. ]]
local function plant(pose: any, side: string, high: number, onFloor: boolean)
	local weight = pose["floor" .. side] or 0
	if weight <= 0 then
		return
	end
	local hip, knee = pose["hip" .. side], pose["knee" .. side]
	local lean = pose.trunk.X
	local thigh = hip.X + lean
	local shin
	if onFloor then
		shin = deg(math.acos(math.clamp((high - THIGH * math.cos(rad(thigh))) / (1 - THIGH), 0.1, 1)))
	else
		shin = math.clamp(thigh - knee, -35, 35)
		thigh = deg(math.acos(math.clamp((high - (1 - THIGH) * math.cos(rad(shin))) / THIGH, 0.02, 0.86)))
	end
	pose["hip" .. side] = V(hip.X + (thigh - lean - hip.X) * weight, hip.Y, hip.Z)
	pose["knee" .. side] = knee + (thigh - shin - knee) * weight
	local ankle = pose["ankle" .. side]
	-- Flat on the floor, or on its heel where the leg lies along it.
	pose["ankle" .. side] = V(ankle.X + (-math.min(shin, 32) - ankle.X) * weight, ankle.Y, ankle.Z)
end

-- ── bodies ──────────────────────────────────────────────────────────────────

local function flight(): any
	local controller = Registry.find("CutsceneController")
	return if controller and controller.prepareStandIn then controller else nil
end

-- What is carried for the round stays in the round.
local function disarm(model: Model)
	for _, child in model:GetChildren() do
		if string.sub(child.Name, 1, #CARRIED) == CARRIED or child:IsA("Tool") then
			child:Destroy()
		end
	end
end

--[[ What is not drawn where the camera is your own eyes: the head, a face, a hat, hair, and the
     chest and the other arm. A hat by what it is welded to, because it is a part like any other. ]]
local function unseen(model: Model): { any }
	local head = model:FindFirstChild("Head")
	local out = {}
	if not head then
		return out
	end
	local function with(piece: Instance)
		for _, each in piece:GetDescendants() do
			if each:IsA("BasePart") or each:IsA("Decal") then
				table.insert(out, each)
			end
		end
	end
	table.insert(out, head)
	with(head)
	-- And what those eyes would look down on from so near.
	for _, name in BARE do
		local part = model:FindFirstChild(name)
		if part then
			table.insert(out, part)
			with(part)
		end
	end
	for _, worn in model:GetChildren() do
		if worn:IsA("Accoutrement") then
			local handle = worn:FindFirstChild("Handle")
			local welded = false
			for _, joint in if handle then handle:GetDescendants() else {} do
				if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
					welded = welded or joint.Part0 == head or joint.Part1 == head
				elseif joint:IsA("RigidConstraint") then
					local a, b = joint.Attachment0, joint.Attachment1
					welded = welded or (a and a.Parent == head) or (b and b.Parent == head)
				end
			end
			if welded then
				with(worn)
			end
		end
	end
	return out
end

local function show(body: any, on: boolean)
	if body.shown ~= on then
		body.shown = on
		for _, piece in body.visuals do
			piece.LocalTransparencyModifier = if on then 0 else 1
		end
	end
end

local function hideHead(body: any, hidden: boolean)
	if body.headless ~= hidden then
		body.headless = hidden
		for _, piece in body.head do
			piece.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

--[[ A body out of a stand-in: its rig, and how it is put together. A rig PoseRig will not have
     (somebody's avatar with a limb of its own invention) sits with Roblox's own clip. ]]
local function bodyOf(standIn: any): any
	local model = standIn.model
	local rig, why = PoseRig.resolve(model)
	local body = {
		model = model,
		root = standIn.root,
		rig = rig,
		joints = standIn.joints,
		visuals = standIn.visuals,
		head = unseen(model),
		shown = false,
		headless = false,
		scale = 1,
		leg = 2,
		lift = 0.5,
		transforms = nil,
	}
	if not rig then
		local sit = standIn.tracks and standIn.tracks.sit
		if sit then
			sit:Play(0)
		end
		warn(string.format("[Intro] %s sits as Roblox has it: %s", model.Name, tostring(why)))
		return body
	end
	body.scale = PoseRig.scale(rig)
	body.leg = PoseRig.measure(rig).legLen
	local thigh = model:FindFirstChild("RightUpperLeg") or model:FindFirstChild("Right Leg")
	body.lift = if thigh and thigh:IsA("BasePart") then math.clamp(thigh.Size.Z / 2, 0.2, 1.2) else 0.5
	return body
end

-- ── what happens to whom ────────────────────────────────────────────────────

local function targets(room: any): { [string]: Vector3 }
	local at = room.at
	return {
		Tv = at * ROOM.Tv,
		Window = at * (ROOM.Window + V(-2, 0.4, 0)),
		Door = at * (ROOM.Door + V(0, 4.4, 0)),
		Bulb = at * ROOM.Bulb,
	}
end

--[[ One evening for one person: when they go over into which pose, and when they look at what.
     Everybody has their own few tenths of a second, or it is a row of dolls. ]]
local function lifeOf(person: any, others: { Vector3 }, rng: Random)
	local late = rng:NextNumber(0, 0.22)
	person.acts = {
		{ at = -10, over = 0 },
		{ at = EVENTS.SirenNear - 1.2 + late * 6, over = 1.1, what = "tense" },
		{ at = EVENTS.Crash + 0.05 + late * 0.4, over = 0.16, what = "flinch", sprung = true },
		{ at = EVENTS.Crash + 0.7 + late, over = 0.75, what = "stare" },
		{ at = EVENTS.Slam + 0.03 + late * 0.25, over = 0.2, what = "thrown", sprung = true },
		{ at = EVENTS.Slam + 1.25 + late, over = 0.6, what = "brace" },
	}
	if not person.you then
		-- Out of your light, and out of your way: from between them you look for the window and the door.
		table.insert(person.acts, { at = EVENTS.BulbDies[2] - 0.3 + late, over = 0.4, what = "duck" })
	end
	local looks = { { at = -10, to = "Tv" } }
	local function look(at: number, to: any)
		table.insert(looks, { at = at, to = to })
	end
	local function glance(from: number, to: number, long: number)
		if #others > 0 then
			local at = rng:NextNumber(from, to)
			look(at, others[rng:NextInteger(1, #others)])
			look(at + rng:NextNumber(long * 0.7, long), "Tv")
		end
	end
	glance(2.4, 5.4, 1.3)
	if not person.you then
		glance(6.7, 7.6, 1)
	end
	glance(12, 13.2, 0.9)
	-- What the newsreader says last is said to somebody, and by then there is a siren.
	glance(LISTEN - 0.4, LISTEN + 0.8, 1)
	look(LISTEN + 1.7 + late * 3, "Window")
	look(EVENTS.SirenNear + 0.5 + late * 3, "Tv")
	look(EVENTS.SirenNear + 1.7 + late * 2, "Window")
	if #others > 0 and rng:NextNumber() < 0.6 then
		look(EVENTS.Slam + 1 + late, others[rng:NextInteger(1, #others)])
	end
	look(EVENTS.Pounds[1] + 0.12 + late, "Door")
	look(EVENTS.BulbDies[1] + 0.35 + late, "Bulb")
	look(EVENTS.BulbDies[2] + 0.4, "Door")
	table.sort(looks, function(a, b)
		return a.at < b.at
	end)
	person.looks = looks
	person.breath = rng:NextNumber(0, 6)
	person.pace = rng:NextNumber(1.35, 1.75)
	person.big = rng:NextNumber(0.8, 1.15)
end

local function current(list: { any }, t: number): (any, any)
	local now, before = list[1], list[1]
	for _, each in list do
		if each.at > t then
			break
		end
		before, now = now, each
	end
	return now, before
end

-- ── making it ───────────────────────────────────────────────────────────────

--[[ Seats for `roster`, you first. `parent` holds everything. The bodies come with `fill`. ]]
function Cast.new(room: any, roster: { Player }, options: any, parent: Instance)
	local self = setmetatable({
		room = room,
		at = room.at,
		parent = parent,
		options = options,
		people = {},
		targets = targets(room),
		eyes = nil,
		done = false,
		triedAt = -math.huge,
		shot = 0,
		pose = {},
		props = CastProps.new(room, parent, options),
		walker = nil,
	}, Cast)
	local me = Players.LocalPlayer
	local order = { me }
	for _, player in roster do
		if player ~= me then
			table.insert(order, player)
		end
	end
	-- The same people in the same places on every screen would need a word from the server; near enough is each screen's own.
	local taken: { [string]: number } = {}
	local heads: { Vector3 } = {}
	for index, player in order do
		local seat = room.seats[index]
		if not seat then
			break
		end
		local up = if seat.kind == "Stand" then 4.4 else 2.5
		heads[index] = seat.cframe * V(0, up, -0.2)
		local mine = index == 1
		local ways = CastPoses.ByKind[seat.kind] or CastPoses.ByKind.Couch
		local count = taken[seat.kind] or 0
		if not mine then
			taken[seat.kind] = count + 1
		end
		local manner = if mine then "Remote" else ways[count % #ways + 1]
		local side = self.at:PointToObjectSpace(seat.cframe.Position).X
		table.insert(self.people, {
			player = player,
			you = mine,
			seat = seat,
			manner = manner,
			-- An arm along the back goes behind the others, not over the end of the couch.
			mirrored = not mine and manner ~= "Popcorn" and side < -0.5,
			poses = {},
			body = nil,
			making = false,
			-- Alone there is nobody to hold the bowl but you, and your right hand has the remote.
			eats = if manner == "Popcorn" then "R" elseif mine and #order == 1 then "L" else nil,
		})
	end
	for index, person in self.people do
		local others = {}
		for other, head in heads do
			if other ~= index and math.abs(other - index) < 4 then
				table.insert(others, head)
			end
		end
		lifeOf(person, others, Random.new(person.player.UserId % 100000 + index * 7))
	end
	return self
end

-- A body has come. It waits out of sight for the next cut.
function Cast:_take(person: any, standIn: any)
	-- With the film's own things first, so that it goes with them whatever comes of the rest.
	standIn.model.Parent = self.parent
	local body = bodyOf(standIn)
	person.body = body
	body.root.CFrame = AWAY
	for _, what in { "", "tense", "flinch", "stare", "thrown", "brace", "duck" } do
		local raw = CastPoses.laid(person.manner, person.seat.kind, if what == "" then nil else what)
		if person.mirrored then
			raw = CastPoses.mirrored(raw)
		end
		if body.rig then
			local pose = PoseRig.compile(raw, body.rig.kind)
			-- From where they rest, which is not where PoseRig has them standing.
			if not raw.pelvis then
				pose.pelvis = Vector3.zero
			end
			person.poses[what] = pose
		end
	end
end

--[[ One try at everybody who has no body yet. The copy is made at once; anything slower is on a
     thread of its own, and what comes too late for the film is thrown away. ]]
function Cast:fill(breathe: (() -> ())?)
	local maker = flight()
	local camera = Workspace.CurrentCamera
	if self.done or not maker or not camera then
		return
	end
	for _, person in self.people do
		local character = person.player.Character
		if person.body or person.making or not person.player.Parent then
			continue
		end
		local standIn, why = nil, "it is not here"
		local whole = character ~= nil
			and character:FindFirstChild("HumanoidRootPart") ~= nil
			and character:FindFirstChildOfClass("Humanoid") ~= nil
		if whole and PoseRig.resolve(character) then
			local copy, reason = maker.copyCharacter(character)
			why = reason
			if copy then
				disarm(copy)
				standIn, why = maker.prepareStandIn(copy, character, camera)
			end
		end
		person.tries = (person.tries or 0) + 1
		if standIn then
			self:_take(person, standIn)
			if breathe then
				breathe()
			end
		elseif person.tries >= (if whole then 2 else 5) then
			-- It has had its time to arrive: built from what Roblox knows of them.
			person.making = true
			task.spawn(function()
				local ok, failure = pcall(function()
					local body
					if whole then
						body, why = maker.bodyFromDescription(character)
					else
						local description =
							Players:GetHumanoidDescriptionFromUserId(math.max(person.player.UserId, 1))
						body =
							Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
					end
					if not body then
						error(why, 0)
					end
					if self.done then
						body:Destroy()
						return
					end
					local made, reason = maker.prepareStandIn(body, body, camera)
					if not made then
						error(reason, 0)
					end
					self:_take(person, made)
				end)
				if not ok then
					warn(
						string.format(
							"[Intro] an empty place for %s: %s",
							person.player.Name,
							tostring(failure)
						)
					)
				end
			end)
		end
	end
end

-- Whether everybody has come who is going to come by waiting: the black may lift.
function Cast:full(): boolean
	for _, person in self.people do
		if not person.body and person.player.Parent then
			return false
		end
	end
	return true
end

-- ── the one in the street ───────────────────────────────────────────────────

local function supplied(): { Instance }
	local folder = ReplicatedStorage:FindFirstChild(IntroConfig.Bodies)
	return if folder then folder:GetChildren() else {}
end

local taken = 0
local function bodyFromStreet(): Model?
	local bodies = supplied()
	if #bodies == 0 then
		return nil
	end
	taken += 1
	local copy = bodies[(taken - 1) % #bodies + 1]:Clone()
	return copy
end

function Cast:street()
	local model = bodyFromStreet() or CastProps.figure()
	local rig = PoseRig.resolve(model)
	if not rig then
		-- One of his with joints of its own: the plain one can be stood wrong, and he could not.
		model:Destroy()
		model = CastProps.figure()
		rig = PoseRig.resolve(model)
	end
	model.Name = "FL_IntroWalker"
	for _, piece in model:GetDescendants() do
		if piece:IsA("BasePart") then
			piece.Anchored = piece == rig.root
			piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		pcall(function()
			humanoid.EvaluateStateMachine = false
		end)
	end
	rig.root.CFrame = AWAY
	model.Parent = self.parent
	local poses = {}
	for place, raw in CastPoses.Walker do
		poses[place] = PoseRig.compile(raw, rig.kind)
	end
	self.walker = { model = model, rig = rig, root = rig.root, poses = poses, transforms = nil, place = "" }
end

--[[ A copy of one of the owner's zombies, walking and stopped in the middle of a step, every
     part of it anchored where it is: for a picture on the news. Nil with none of his. ]]
function Cast.zombie(): Model?
	local model = bodyFromStreet()
	if not model then
		return nil
	end
	local rig = PoseRig.resolve(model)
	if rig then
		local ways = CastPoses.Walking
		local pose = PoseRig.compile(ways[(taken - 1) % #ways + 1], rig.kind)
		local scale = PoseRig.scale(rig)
		local stand = C(0, 3 * scale, 0)
		CastProps.bake(model, rig, PoseRig.solve(rig, pose, IDENTITY, stand), stand)
	end
	for _, piece in model:GetDescendants() do
		if piece:IsA("BasePart") then
			piece.Anchored = true
		end
	end
	model.WorldPivot = IDENTITY
	return model
end

-- ── every frame ─────────────────────────────────────────────────────────────

-- The way a head has to turn, on this pose's chest, to look from `from` toward `to`.
local function towards(pose: any, frame: CFrame, from: Vector3, to: Vector3): (number, number)
	local trunk, waist = pose.trunk, pose.waist
	local chest = CFrame.Angles(rad(trunk.X), rad(trunk.Y), rad(trunk.Z))
		* CFrame.Angles(rad(waist.X), rad(waist.Y), rad(waist.Z))
	local way = chest:VectorToObjectSpace(frame:VectorToObjectSpace(to - from))
	local yaw = deg(math.atan2(-way.X, -way.Z))
	local pitch = deg(math.atan2(way.Y, math.sqrt(way.X * way.X + way.Z * way.Z)))
	return math.clamp(pitch, -DOWN_MOST, UP_MOST), math.clamp(yaw, -TURN_MOST, TURN_MOST)
end

--[[ `pose` as joints, with the hands where they are wanted. `reach` gives places in the world
     over the pose's own: { R = Vector3?, L = Vector3? }. ]]
local function solve(body: any, pose: any, frame: CFrame, root: CFrame, reach: any?): any
	local rig = body.rig
	local out = PoseRig.solve(rig, pose, frame, root)
	local hips = frame * C(pose.pelvis * body.scale)
	local overrides, share = nil, { R = 0, L = 0 }
	local frames = nil
	for _, side in { "R", "L" } do
		local wanted = reach and reach[side]
		local weight = if wanted then 1 else pose["reach" .. side] or 0
		local place = wanted
		if not place and weight > 0 and pose["hand" .. side] then
			place = hips * (pose["hand" .. side] * body.scale)
		end
		if place and weight > 0.001 then
			frames = frames or PoseRig.fk(rig, out, root)
			local shoulder = PoseRig.shoulder(rig, frames, side)
			if shoulder then
				-- Elbows out and down, where there is no couch and no chest.
				-- (Held up to be seen, straight down: the hand is what is to be seen, and not the arm.)
				local pole = frame:VectorToWorldSpace(
					if wanted then V(0.1, -1, 0.1) else V(if side == "R" then 0.8 else -0.8, -1, 0.35)
				)
				local arm = PoseRig.twoBone(rig, side, shoulder, place, pole, frame)
				overrides = overrides or {}
				for key, value in arm do
					overrides[key] = value
				end
				share[side] = weight
			end
		end
	end
	if overrides then
		local held = PoseRig.solve(rig, pose, frame, root, overrides)
		for name, transform in held do
			local side = ARM[name]
			local weight = if side then share[side] else 0
			if weight > 0 then
				out[name] = if weight >= 1 then transform else out[name]:Lerp(transform, weight)
			end
		end
	end
	return out
end

--[[ One person at `t`. `view` is the camera when it is these eyes, and nil otherwise. ]]
function Cast:_sit(person: any, t: number, waited: number, view: CFrame?)
	local body = person.body
	local seat = person.seat
	local kind = seat.kind
	local frame = seat.cframe
	if view then
		-- Your eyes are on the way up, and the arm with the torch comes with them.
		frame += self.at:VectorToWorldSpace(Shots.risen(t, self.options.reduced))
		-- An arm that does not bend is a wall from behind: its shoulder goes down and out of the picture.
		frame += view:VectorToWorldSpace(if body.rig and body.rig.kind == "R6" then STIFF else BENT)
	end
	if not body.rig then
		body.root.CFrame = frame * C(0, body.root.Size.Y / 2 + 0.5, 0)
		return
	end

	local act, before = current(person.acts, t)
	local through = (t - act.at) / math.max(act.over, 0.01)
	local share = if act.sprung and not self.options.reduced then sprung(through) else smooth(through)
	local pose = self.pose
	blend(pose, person.poses[before.what or ""], person.poses[act.what or ""], share)

	-- Breath: slow, and quick and high once there is something to be afraid of.
	local afraid = smooth((t - EVENTS.Crash) / 1.5)
	local breath = math.sin((t + person.breath) * (person.pace + afraid * 2.2))
	pose.waist += V(breath * (0.9 + afraid * 0.9), 0, 0)
	pose.shoulderR += V(breath * 0.8, 0, breath * 0.5)
	pose.shoulderL += V(breath * 0.8, 0, -breath * 0.5)
	-- Each pound on the door goes through everybody.
	for _, at in EVENTS.Pounds do
		local since = t - at - 0.06
		if since > 0 and since < 0.6 then
			local jump = (1 - since / 0.6) ^ 2 * person.big
			pose.waist -= V(9 * jump, 0, 0)
			pose.shoulderR += V(14 * jump, 0, 5 * jump)
			pose.shoulderL += V(14 * jump, 0, -5 * jump)
			pose.pelvis += V(0, 0.08 * jump, 0)
		end
	end

	-- And the hands on the window, which go on after the first, a little.
	if not self.options.reduced then
		for _, bang in EVENTS.Bangs do
			local since = t - bang.at - 0.06
			if since > 0 and since < 0.4 then
				local jump = (1 - since / 0.4) ^ 2 * person.big * bang.hard
				pose.waist -= V(8 * jump, 0, 0)
				pose.shoulderR += V(10 * jump, 0, 4 * jump)
				pose.shoulderL += V(10 * jump, 0, -4 * jump)
			end
		end
	end

	-- Where the hips are: as deep in the cushion as it gives, on the floor, or a leg over it.
	local rest = if kind == "Stand" then body.leg elseif kind == "Rug" then body.lift else body.lift - SINK
	pose.pelvis = V(pose.pelvis.X, rest / body.scale + pose.pelvis.Y, pose.pelvis.Z)
	if body.rig.kind ~= "R6" and kind ~= "Stand" then
		local floor = self.at:PointToObjectSpace(frame.Position).Y
		local high = (floor + pose.pelvis.Y * body.scale) / body.leg
		plant(pose, "R", high, kind == "Rug")
		plant(pose, "L", high, kind == "Rug")
	end

	-- What there is to look at.
	local head = frame * V(0, if kind == "Stand" then 4.4 else 2.5, -0.2)
	local gaze, last = current(person.looks, t)
	local function way(what: any): (number, number)
		return towards(pose, frame, head, if typeof(what) == "Vector3" then what else self.targets[what])
	end
	local pitch, yaw = way(gaze.to)
	local turn = smooth((t - gaze.at) / (if t > EVENTS.Crash then 0.22 else 0.42))
	if turn < 1 then
		local oldPitch, oldYaw = way(last.to)
		pitch, yaw = oldPitch + (pitch - oldPitch) * turn, oldYaw + (yaw - oldYaw) * turn
	end
	-- A head is never quite still, and goes with what the body does.
	local idle = math.noise(t * 0.4, person.breath, 0.5) * 5
	local thrown = if act.what == "thrown" or act.what == "flinch" then 0.6 else 1
	pose.neck = V(
		pitch * TURN_SHARE * thrown + pose.neck.X * (1 - thrown),
		yaw * TURN_SHARE + idle,
		pose.neck.Z + idle * 0.5
	)

	-- A hand to the bowl and a hand to the mouth, while it is that kind of evening.
	local eats = person.eats
	if eats then
		local bite = self.props:bite(t)
		local sign = if eats == "R" then 1 else -1
		local bowl = if person.you then V(sign * 1.45, 0.55, -0.55) else V(0.12, 0.72, -0.9)
		local mouth = V(sign * 0.12, 2.0, -0.95)
		if t < EVENTS.SirenNear - 1 then
			pose["reach" .. eats] = 1
			pose["hand" .. eats] = bowl:Lerp(mouth, bite)
		end
		self.props:bowl(
			t,
			frame * C(0, 0, 0) * C(if person.you then bowl - V(0, 0.5, 0) else V(-0.05, 0.62, -0.95))
		)
	end

	local root = frame * C(0, 2.5 * body.scale, 0)
	body.root.CFrame = root
	local reach = nil
	if view then
		reach = { R = self.props:hold(t, waited, view, body.rig.kind == "R6") }
	end
	body.transforms = solve(body, pose, frame, root, reach)
	if person.you then
		local frames = PoseRig.fk(body.rig, body.transforms, root)
		self.props:inHand(t, waited, view, PoseRig.limbEnd(body.rig, frames, "R", "arm"), frames, body)
	end
end

-- How long before each bang on the window his hands begin to come off it.
local DRAWN = 0.3

function Cast:_stand(t: number)
	local walker = self.walker
	if not walker then
		return
	end
	local place, since = "None", 0
	for _, row in IntroConfig.Walker do
		if t >= row.at then
			place, since = row.place, t - row.at
		end
	end
	if place == "Behind" and self.options.wayOut then
		-- Nobody: the hallway is what is behind that one.
		place = "None"
	end
	local mark = self.room.marks[place]
	local pose = walker.poses[place]
	if not mark or not pose or t >= EVENTS.Burst + 1 then
		if walker.place ~= "None" then
			walker.place = "None"
			walker.root.CFrame = AWAY
		end
		return
	end
	walker.place = place
	local rig = walker.rig
	local scale = PoseRig.scale(rig)
	local out = self.pose
	blend(out, pose, pose, 0)
	-- He hangs there. It is the head that is not still.
	out.neck += V(math.noise(t * 0.7, 3.1) * 5, math.noise(t * 0.9, 8.2) * 7, math.noise(t * 0.5, 5.5) * 6)
	out.waist += V(0, 0, math.sin(t * 0.8) * 1.5)
	out.pelvis = V(0, PoseRig.measure(rig).legLen / scale - 0.02, 0)
	local reach = nil
	if place == "Glass" then
		-- Hands first, and the rest of him behind them.
		local hit = math.exp(-since * 7) * math.cos(since * 22)
		-- And again. Both hands come off the glass, one farther than the other, and are on it with the bang.
		local backR, backL, last = 0, 0, EVENTS.Slam + 0.5
		for index, bang in EVENTS.Bangs do
			local after = t - bang.at
			if after >= 0 then
				hit += bang.hard * math.exp(-after * 7) * math.cos(after * 22)
				last = bang.at + 0.3
			elseif after > -DRAWN then
				-- Slowly away from it and fast onto it.
				local back = math.sin(math.pi * (1 + after / DRAWN) ^ 1.7) * (0.95 + 0.6 * bang.hard)
				local right = index % 2 == 1
				backR += back * (if right then 1 else 0.45)
				backL += back * (if right then 0.45 else 1)
			end
		end
		out.trunk += V(7 * math.max(backR, backL) - 6 * hit, 0, 0)
		out.neck += V(12 * hit, 0, 0)
		local pane = self.at * ROOM.Window
		local away = (pane - mark.Position):Dot(mark.LookVector) - 0.12
		-- The left one slides down once he is done.
		local slid = math.max(t - last, 0)
		reach = {
			R = mark * V(1.08, (4.3 + backR * 0.35) * scale, backR - away),
			L = mark * V(-1.3, (3.85 + backL * 0.35 - math.min(slid * 0.35, 0.5)) * scale, backL - away),
		}
	elseif place == "Behind" then
		-- He is still coming.
		mark *= C(0, -0.25, -math.min(since * 11, 3))
	end
	local root = mark * C(0, 3 * scale, 0)
	walker.root.CFrame = root
	walker.transforms = solve({ rig = rig, scale = scale }, out, mark, root, reach)
end

-- Shots with nobody of the team in them: nothing of theirs is worked out while those last.
local EMPTY = {
	Advert = true,
	Screen = true,
	Warning = true,
	Door = true,
	Bulb = true,
	Black = true,
	Title = true,
	Out = true,
}

--[[ The film is at `t`, in shot number `shot`; the remote has been waited for `waited` seconds;
     `view` is the camera, in the world. ]]
function Cast:step(t: number, shot: number, waited: number, view: CFrame?)
	local row = IntroConfig.Shots[shot]
	local cut = self.shot ~= shot
	self.shot = shot
	if t < EVENTS.Slam and os.clock() - self.triedAt > AGAIN then
		self.triedAt = os.clock()
		if not self:full() then
			self:fill()
		end
	end
	for _, person in self.people do
		local body = person.body
		if not body then
			continue
		end
		if not body.shown and (cut or t < 0.05) then
			show(body, true)
		end
		if body.shown and not EMPTY[row.name] then
			local mine = person.you and row.you == true
			self:_sit(person, t, waited, if mine then view else nil)
			if person.you then
				hideHead(body, mine)
			end
		end
	end
	self:_stand(t)
	self.props:step(t, row, view)
end

-- Into the joints, just before the physics step.
function Cast:write()
	for _, person in self.people do
		local body = person.body
		if body and body.transforms then
			for _, joint in body.rig.joints do
				joint.inst.Transform = body.transforms[joint.name]
			end
		end
	end
	local walker = self.walker
	if walker and walker.transforms then
		for _, joint in walker.rig.joints do
			joint.inst.Transform = walker.transforms[joint.name]
		end
	end
end

--[[ Where your own eyes are, in the room's frame: a little behind and over your avatar's own as
     it sits there, within what the shots can do with. In front of its eyes there is no room for
     an arm: it filled half the picture. ]]
function Cast:eye(): Vector3
	if self.eyes then
		return self.eyes
	end
	local person = self.people[1]
	local seat = person.seat.cframe
	local base = self.at:PointToObjectSpace(seat * V(0, 2.75, -0.35))
	local body = person.body
	if not body or not body.rig then
		return base
	end
	self:_sit(person, PRESS, 0, nil)
	local frames = PoseRig.fk(body.rig, body.transforms, body.root.CFrame)
	local head = frames.Head
	if head then
		local at = self.at:PointToObjectSpace(head * V(0, 0.1, -0.25))
		base = V(at.X, math.clamp(at.Y, 3.3, 4.5), math.clamp(at.Z, base.Z - 0.7, base.Z + 0.6))
	end
	base += V(0, 0.25, 1.25)
	self.eyes = base
	return base
end

function Cast:destroy()
	if self.done then
		return
	end
	self.done = true
	for _, person in self.people do
		local body = person.body
		if body then
			pcall(function()
				body.joints:destroy()
			end)
			body.model:Destroy()
			person.body = nil
		end
	end
	if self.walker then
		self.walker.model:Destroy()
		self.walker = nil
	end
	self.props:destroy()
end

return Cast
