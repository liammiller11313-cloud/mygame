--!nonstrict
--[[
	CastProps — what the people in THE LAST QUIET NIGHT have in their hands: the remote with a
	thumb on it, a bowl of popcorn, the torch; and two things Intro/Cast needs of any body, a
	plain figure for when the owner has no zombie, and a way to stand a body still for good.

	Everything is placed from the film's time. The popcorn as well: at the slam it goes up, and
	where each piece is then is worked out from how long ago that was.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)
local PoseRig = require(Shared.Util.PoseRig)

local EVENTS = IntroConfig.Events
local ROOM = IntroConfig.Room
local PRESS = IntroConfig.PressAt

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb = Color3.fromRGB
local PLASTIC = Enum.Material.SmoothPlastic
local UPRIGHT = A(0, 0, math.pi / 2)

-- Where your right hand is when it is held up to be seen, from the camera.
local REMOTE_AT = V(0.62, -0.92, -2.5)
local TORCH_AT = V(0.85, -0.95, -2.5)
local LOWERED = V(1.1, -2.5, -1.7)
-- An R6 arm has no elbow to let down out of the picture: all of it goes lower.
local STIFF = V(0.12, -0.36, -0.2)
local RAISE = 0.45
local DARK = 50.2 -- the torch is found in the dark, and comes on in the hand

-- Under the house, for what is not to be seen (see Intro/Cast).
local AWAY = ROOM.At * C(0, -60, 0)

--[[ The bowl goes over with the last of the bangs on the window. The slam itself nobody sees from in here, and by the
     time their faces are in the picture it would be on the floor already. ]]
local SPILLS = EVENTS.Bangs[#EVENTS.Bangs].at
-- Popcorn thrown up: how fast, and what brings it down.
local GRAVITY = 32
local FLOOR = 0.14

local CastProps = {}
CastProps.__index = CastProps

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	extra: { [string]: any }?
): any
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.Color = color
	made.Material = PLASTIC
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in extra or {} do
		(made :: any)[key] = value
	end
	made.Parent = parent
	return made
end

-- The mesh of one of these things (RoomImported) in the place of what would be built, if there is one.
local function meshed(whole: any, pieces: any, name: string, loose: boolean?): boolean
	local mesh = pieces and pieces[name]
	for _, each in if mesh then mesh:put(AWAY, whole.folder) else {} do
		each.part.CastShadow = false
		each.loose = loose
		table.insert(whole.pieces, each)
	end
	return mesh ~= nil
end

-- Some parts that move as one: each with its place in the whole.
local function group(name: string, parent: Instance)
	local folder = Instance.new("Model")
	folder.Name = name
	folder.Parent = parent
	return { folder = folder, pieces = {}, at = nil }
end
local function piece(whole: any, offset: CFrame, name: string, size: Vector3, color: Color3, extra: any?): any
	local made = part(whole.folder, name, size, color, extra)
	table.insert(whole.pieces, { part = made, offset = offset })
	return made
end
local function put(whole: any, at: CFrame)
	if whole.at ~= at then
		whole.at = at
		for _, each in whole.pieces do
			each.part.CFrame = at * each.offset
		end
	end
end

-- ── building ────────────────────────────────────────────────────────────────

local function remote(parent: Instance, pieces: any)
	local whole = group("FL_IntroRemote", parent)
	if meshed(whole, pieces, "Remote") then
		-- Of its lamp only what is seen when it is on.
		whole.lamp = piece(whole, C(0.1, 0.07, -0.4), "Lamp", V(0.04, 0.02, 0.04), rgb(60, 14, 14))
		whole.lamp.Transparency = 1
		whole.unlit = 1
		return whole
	end
	local case = rgb(30, 30, 34)
	piece(whole, C(0, 0, 0), "Case", V(0.34, 0.12, 0.98), case)
	piece(whole, C(0, 0.02, -0.5), "Window", V(0.28, 0.09, 0.05), rgb(52, 12, 14))
	-- The red one at the top, a ring of four, and rows of numbers.
	whole.power = piece(whole, C(-0.08, 0.07, -0.37), "Power", V(0.09, 0.05, 0.09), rgb(176, 40, 34))
	for row = 0, 2 do
		for column = -1, 1 do
			piece(
				whole,
				C(column * 0.1, 0.065, 0.14 + row * 0.12),
				"Button",
				V(0.07, 0.03, 0.07),
				rgb(148, 146, 140)
			)
		end
	end
	piece(whole, C(0, 0.06, -0.12) * UPRIGHT, "Ring", V(0.03, 0.2, 0.2), rgb(84, 84, 88), {
		Shape = Enum.PartType.Cylinder,
	})
	whole.lamp = piece(whole, C(0.1, 0.065, -0.4), "Lamp", V(0.04, 0.02, 0.04), rgb(60, 14, 14))
	return whole
end

local function thumb(parent: Instance)
	local whole = group("FL_IntroThumb", parent)
	piece(whole, C(0, 0, 0.12), "Joint", V(0.19, 0.17, 0.34), rgb(200, 160, 130))
	piece(whole, C(0, -0.015, -0.12) * A(math.rad(-10), 0, 0), "Tip", V(0.18, 0.13, 0.24), rgb(200, 160, 130))
	piece(whole, C(0, 0.055, -0.17) * A(math.rad(-10), 0, 0), "Nail", V(0.12, 0.02, 0.12), rgb(222, 188, 168))
	return whole
end

local function torch(parent: Instance, pieces: any)
	local whole = group("FL_IntroTorch", parent)
	local along = A(0, math.pi / 2, 0)
	local round = { Shape = Enum.PartType.Cylinder }
	if meshed(whole, pieces, "Torch") then
		whole.unlit = 0.8 -- its mirror is seen through the glass while it is off
		-- Behind the mirror, or the lit glass is seen from the back where the head is screwed on.
		piece(whole, C(0, 0, -0.58) * along, "Back", V(0.04, 0.42, 0.42), rgb(20, 20, 22), round)
	else
		piece(whole, along, "Handle", V(0.95, 0.28, 0.28), rgb(44, 46, 50), round)
		for ring = 0, 2 do
			local at = C(0, 0, 0.1 + ring * 0.14) * along
			piece(whole, at, "Grip", V(0.05, 0.31, 0.31), rgb(24, 24, 27), round)
		end
		piece(whole, C(0, 0.14, -0.2), "Switch", V(0.1, 0.05, 0.18), rgb(170, 60, 36))
		piece(whole, C(0, 0, -0.56) * along, "Head", V(0.3, 0.46, 0.46), rgb(54, 56, 60), round)
		piece(whole, C(0, 0, -0.71) * along, "Rim", V(0.05, 0.5, 0.5), rgb(30, 31, 34), round)
	end
	whole.lens = piece(whole, C(0, 0, -0.735) * along, "Lens", V(0.03, 0.4, 0.4), rgb(90, 92, 94), round)
	local mouth = piece(whole, C(0, 0, -0.76), "Mouth", V(0.1, 0.1, 0.02), rgb(0, 0, 0), { Transparency = 1 })
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Angle = 48
	beam.Range = 46
	beam.Brightness = 0
	beam.Color = rgb(255, 240, 212)
	-- None: a friend's head and your own arm hid whoever is in the door, and he is what it is for.
	beam.Shadows = false
	beam.Enabled = false
	beam.Parent = mouth
	whole.beam = beam
	return whole
end

local function bowl(parent: Instance, kernels: number, rng: Random, pieces: any)
	local whole = group("FL_IntroBowl", parent)
	if pieces and pieces.PopcornBowl and pieces.Popcorn then
		meshed(whole, pieces, "PopcornBowl")
		meshed(whole, pieces, "Popcorn", true)
		return whole
	end
	local round = { Shape = Enum.PartType.Cylinder }
	piece(whole, C(0, 0.1, 0) * UPRIGHT, "Foot", V(0.2, 0.7, 0.7), rgb(150, 44, 38), round)
	piece(whole, C(0, 0.3, 0) * UPRIGHT, "Bowl", V(0.3, 1.02, 1.02), rgb(176, 52, 44), round)
	piece(whole, C(0, 0.47, 0) * UPRIGHT, "Rim", V(0.06, 1.12, 1.12), rgb(222, 214, 196), round)
	piece(whole, C(0, 0.47, 0) * UPRIGHT, "Heap", V(0.1, 0.94, 0.94), rgb(236, 212, 150), round)
	for index = 1, kernels do
		local turn = index * 2.4
		local out = 0.42 * math.sqrt(index / kernels)
		local size = rng:NextNumber(0.13, 0.2)
		piece(
			whole,
			C(math.cos(turn) * out, 0.56 + (0.42 - out) * 0.35, math.sin(turn) * out),
			"Popcorn",
			V(size, size, size),
			rgb(246, 232, 194):Lerp(rgb(232, 188, 104), rng:NextNumber(0, 0.7)),
			{ Shape = Enum.PartType.Ball }
		)
	end
	for index = 4, #whole.pieces do
		whole.pieces[index].loose = true
	end
	return whole
end

--[[ The film's own things, all out of sight until they are placed. ]]
function CastProps.new(room: any, parent: Instance, options: any)
	local rng = Random.new(71)
	local folder = Instance.new("Folder")
	folder.Name = "FL_IntroProps"
	folder.Parent = parent
	local self = setmetatable({
		at = room.at,
		marks = room.marks,
		folder = folder,
		pieces = options.pieces,
		remote = remote(folder, options.pieces),
		thumb = thumb(folder),
		torch = torch(folder, options.pieces),
		dish = nil,
		tossed = {},
		skinned = false,
		reduced = options.reduced,
		kernels = if options.phone then 7 else 13,
		rng = rng,
	}, CastProps)
	--[[ What is held up between your eyes and the only lamps has its dark side to you. This is a little of the light that
	     would come back off the walls, and is only on while you look out of your own eyes. ]]
	local near = Instance.new("PointLight")
	near.Name = "FL_IntroNear"
	near.Range = 7
	near.Shadows = false
	near.Enabled = false
	self.nearAt = part(folder, "Near", V(0.1, 0.1, 0.1), rgb(0, 0, 0), { Transparency = 1, CFrame = AWAY })
	near.Parent = self.nearAt
	self.near = near
	put(self.thumb, AWAY)
	put(self.remote, self.marks.Remote or AWAY)
	put(self.torch, self.marks.Torch or AWAY)
	return self
end

-- ── the popcorn ─────────────────────────────────────────────────────────────

--[[ How near the mouth the hand is at `t`, 0 to 1: up, a moment there, and down again to
     look for the next one. ]]
function CastProps:bite(t: number): number
	local round = (t + 0.9) % 2.9
	return smooth((round - 0.7) / 0.5) * (1 - smooth((round - 1.6) / 0.5))
end

function CastProps:bowl(t: number, where: CFrame)
	if not self.dish then
		self.dish = bowl(self.folder, self.kernels, self.rng, self.pieces)
		local mesh = self.pieces and self.pieces.Kernel
		for index = 1, self.kernels do
			local size = self.rng:NextNumber(0.13, 0.19)
			local turn = self.rng:NextNumber(0, math.pi * 2)
			local out = self.rng:NextNumber(1, 4.5)
			local flying = if mesh
				then mesh:put(AWAY, self.folder)[1].part
				else part(
					self.folder,
					"Tossed" .. index,
					V(size, size, size),
					rgb(244, 226, 180),
					{ Shape = Enum.PartType.Ball, CFrame = AWAY }
				)
			-- Not drawn until it flies.
			flying.Transparency = 1
			table.insert(self.tossed, {
				part = flying,
				turn = A(turn, size * 40, 0),
				speed = V(math.cos(turn) * out, self.rng:NextNumber(8, 15), math.sin(turn) * out - 2),
			})
		end
	end
	if t < SPILLS then
		self.lap = where
		put(self.dish, where)
	end
end

function CastProps:_toss(t: number)
	if not self.dish or t < SPILLS then
		return
	end
	local since = t - SPILLS
	local from = self.lap or self.at * C(2.4, 1.9, 2)
	local floor = self.at.Position.Y + FLOOR
	for _, each in self.tossed do
		local place = from.Position + V(0, 0.6, 0) + each.speed * since - V(0, GRAVITY / 2 * since * since, 0)
		if place.Y < floor then
			-- Down where it came down: the time it took, worked back from the way it went.
			local up, high = each.speed.Y, from.Position.Y + 0.6 - floor
			local fell = (up + math.sqrt(up * up + 2 * GRAVITY * high)) / GRAVITY
			place = from.Position + V(each.speed.X, 0, each.speed.Z) * fell
			place = V(place.X, floor, place.Z)
		end
		each.part.CFrame = C(place) * each.turn
		each.part.Transparency = 0
	end
	-- The bowl goes over the knees, turns once and lies on its side.
	local go = math.min(since / 0.62, 1)
	local start = from.Position
	local over = from:VectorToWorldSpace(V(0.4, 0, -1.5))
	local height = start.Y + 9 * go * 0.62 - GRAVITY / 2 * (go * 0.62) ^ 2
	local low = floor + 0.36
	put(
		self.dish,
		C(start.X + over.X * go, math.max(if go >= 1 then low else height, low), start.Z + over.Z * go)
			* from.Rotation
			* A(math.rad(-105 * go), 0, math.rad(20 * go))
	)
	for _, each in self.dish.pieces do
		if each.loose then
			-- What was in it is in the air.
			each.part.Transparency = 1
		end
	end
end

-- ── the remote and the torch ────────────────────────────────────────────────

local function held(t: number): string
	return if t >= DARK then "Torch" elseif t < EVENTS.Slam then "Remote" else ""
end

-- How far up the arm is: it comes up as the shot begins, and stands there while the clock does.
local function raised(self: any, t: number, waited: number): number
	if self.reduced then
		return 1
	elseif t >= DARK then
		return smooth((t - DARK) / 0.6)
	end
	return if t > PRESS + 0.001 then 1 else smooth(waited / RAISE)
end

--[[ Where your right hand is wanted while the camera is your eyes. `stiff` for an arm that does not bend. ]]
function CastProps:hold(t: number, waited: number, view: CFrame, stiff: boolean): Vector3
	local what = held(t)
	if what == "" then
		what = "Torch"
	end
	local up = (if what == "Torch" then TORCH_AT else REMOTE_AT) + (if stiff then STIFF else Vector3.zero)
	return view * LOWERED:Lerp(up, raised(self, t, waited))
end

--[[ And what is in it: `tip` is the end of that hand, `view` the camera when it is your eyes. ]]
function CastProps:inHand(t: number, _waited: number, view: CFrame?, tip: Vector3?, frames: any, body: any)
	local what = held(t)
	if not tip or what == "" then
		return
	end
	if not self.skinned then
		self.skinned = true
		local hand = body.model:FindFirstChild("RightHand") or body.model:FindFirstChild("Right Arm")
		if hand then
			for index, each in self.thumb.pieces do
				each.part.Color = if index == 3 then hand.Color:Lerp(rgb(255, 236, 226), 0.35) else hand.Color
			end
		end
	end
	if what == "Torch" then
		if view then
			-- It points where you look, and a little after you do.
			local sway = A(math.noise(t * 1.3, 4) * 0.05, math.noise(t * 1.1, 9) * 0.07, 0)
			put(self.torch, C(tip + view.LookVector * 0.3 + view.UpVector * 0.06) * view.Rotation * sway)
		end
		return
	end
	local tv = self.at * ROOM.Tv
	if view then
		local at = CFrame.lookAt(tip, tv)
		-- Out of the fist and a little across it, so that the buttons are to be seen.
		local remote = at * C(-0.02, 0.2, -0.32) * A(math.rad(16), math.rad(6), math.rad(8))
		local pressed = if t > PRESS then math.clamp(1 - (t - PRESS) / 0.24, 0, 1) else 0
		put(self.remote, remote)
		put(self.thumb, remote * C(-0.07, 0.17 - 0.055 * pressed, -0.22))
		local on = t > PRESS and t < PRESS + 0.3
		self.remote.lamp.Color = if on then rgb(255, 60, 40) else rgb(60, 14, 14)
		self.remote.lamp.Material = if on then Enum.Material.Neon else PLASTIC
		self.remote.lamp.Transparency = if on then 0 else self.remote.unlit or 0
	else
		-- Lying in it, on a leg.
		local hand = frames.RightHand or frames["Right Arm"]
		local way = body.root.CFrame.LookVector
		local at = CFrame.lookAt(tip, tip + way + V(0, -0.12, 0))
		put(self.remote, at * C(0, if hand then 0.12 else 0, -0.28))
		put(self.thumb, at * C(-0.03, 0.26, -0.16))
	end
end

--[[ The rest of it: what is in nobody's hand, the torch's light, and what the slam threw up. `view` is the camera when it
     is your own eyes. ]]
function CastProps:step(t: number, row: any, view: CFrame?)
	local what = held(t)
	local near = self.near
	near.Enabled = view ~= nil and row.you == true
	if near.Enabled then
		self.nearAt.CFrame = view * C(-1, 1.3, -0.2)
		near.Brightness = if what == "Torch" then 0.1 else 0.24
		near.Color = if what == "Torch" then rgb(170, 190, 230) else rgb(255, 208, 156)
	end
	if what ~= "Remote" then
		put(self.thumb, AWAY)
		if self.marks.Remote then
			put(self.remote, self.marks.Remote)
		end
	end
	if what ~= "Torch" and self.marks.Torch then
		put(self.torch, self.marks.Torch)
	end
	self:_toss(t)

	-- It has to be thumped once: on, off, and on.
	local since = t - EVENTS.TorchOn
	local on = since >= 0 and t < 53.7 and row.you == true
	local strength = 0
	if on then
		strength = if self.reduced
			then math.min(since / 0.25, 1)
			elseif since < 0.09 then 0.8
			elseif since < 0.3 then 0
			else 1
		strength *= 1 - 0.06 * math.abs(math.noise(t * 6, 2))
	end
	local torch = self.torch
	torch.beam.Enabled = strength > 0
	torch.beam.Brightness = 0.62 * strength
	torch.lens.Material = if strength > 0 then Enum.Material.Neon else PLASTIC
	torch.lens.Color = if strength > 0 then rgb(255, 246, 226) else rgb(90, 92, 94)
	torch.lens.Transparency = if strength > 0 then 0 else torch.unlit or 0
end

function CastProps:destroy()
	self.folder:Destroy()
end

-- ── any body ────────────────────────────────────────────────────────────────

--[[ Somebody in a coat, for a place with none of the owner's zombies in it: put together like
     an R6 avatar and round like the ones on the news. What he has to be is a shape under a lamp,
     and then two hands and a face at a window: the hands are large, their fingers are spread, and
     they stand square to the arm, so that an arm held out has its palm flat on the glass. ]]
function CastProps.figure(): Model
	local model = Instance.new("Model")
	local skin, shade = rgb(150, 158, 140), rgb(112, 118, 104)
	local coat, dark = rgb(70, 74, 82), rgb(40, 41, 47)
	local ink = rgb(14, 13, 14)
	local function egg(on: Instance)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = on
	end
	local function limb(name: string, size: Vector3, at: Vector3, color: Color3, clear: number?): BasePart
		local made =
			part(model, name, size, color, { CFrame = C(at), CastShadow = true, Transparency = clear or 0 })
		egg(made)
		return made
	end
	local root = limb("HumanoidRootPart", V(2, 2, 1), V(0, 3, 0), coat, 1)
	local torso = limb("Torso", V(1.86, 2.5, 1.06), V(0, 3, 0), coat)
	local head = limb("Head", V(1.02, 1.3, 1.12), V(0, 4.62, 0), skin)
	local arms = {
		limb("Right Arm", V(0.62, 2.3, 0.66), V(1.24, 2.95, 0), coat),
		limb("Left Arm", V(0.62, 2.3, 0.66), V(-1.24, 2.95, 0), coat),
	}
	local legs = {
		limb("Right Leg", V(0.8, 2.3, 0.84), V(0.44, 1.1, 0), dark),
		limb("Left Leg", V(0.8, 2.3, 0.84), V(-0.44, 1.1, 0), dark),
	}
	local function joint(name: string, a: BasePart, b: BasePart, at: Vector3)
		local motor = Instance.new("Motor6D")
		motor.Name = name
		motor.Part0, motor.Part1 = a, b
		motor.C0, motor.C1 = a.CFrame:Inverse() * C(at), b.CFrame:Inverse() * C(at)
		motor.Parent = a
	end
	joint("RootJoint", root, torso, V(0, 3, 0))
	joint("Neck", torso, head, V(0, 4.06, 0))
	joint("Right Shoulder", torso, arms[1], V(0.95, 3.66, 0))
	joint("Left Shoulder", torso, arms[2], V(-0.95, 3.66, 0))
	joint("Right Hip", torso, legs[1], V(0.44, 2, 0))
	joint("Left Hip", torso, legs[2], V(-0.44, 2, 0))
	local function worn(
		on: BasePart,
		name: string,
		size: Vector3,
		at: CFrame,
		color: Color3,
		extra: any?
	): any
		local made = part(model, name, size, color, extra)
		made.CFrame = on.CFrame * at
		if not extra or not extra.Shape then
			egg(made)
		end
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = on, made
		weld.C0 = at
		weld.Parent = made
		return made
	end
	-- A face with too little in it: two holes with something pale at the back of them, and a jaw that hangs.
	worn(torso, "Collar", V(0.6, 0.9, 0.62), C(0, 1.12, 0.02), shade)
	worn(head, "Jaw", V(0.74, 0.72, 0.8), C(0.05, -0.5, -0.12) * A(0, 0, -0.12), skin)
	worn(head, "Mouth", V(0.36, 0.44, 0.2), C(0.05, -0.46, -0.46) * A(0, 0, -0.12), ink)
	worn(head, "Nose", V(0.18, 0.34, 0.24), C(0, -0.06, -0.55), shade)
	for side = -1, 1, 2 do
		local socket = C(0.24 * side, 0.12, -0.45) * A(0, -0.24 * side, 0.1 * side)
		worn(head, "Socket", V(0.36, 0.34, 0.2), socket, ink)
		worn(head, "Eye", V(0.13, 0.13, 0.06), socket * C(0.02, 0.01, -0.09), rgb(226, 232, 206), {
			Material = Enum.Material.Neon,
		})
		worn(head, "Cheek", V(0.24, 0.42, 0.16), C(0.3 * side, -0.22, -0.4) * A(0, -0.4 * side, 0), shade)
		worn(head, "Ear", V(0.14, 0.32, 0.24), C(0.52 * side, 0, 0.06), shade)
	end
	local hair = rgb(38, 33, 31)
	worn(head, "Hair", V(1.12, 1.02, 1.16), C(0, 0.24, 0.14) * A(-0.16, 0, 0), hair)
	for index, x in { -0.34, -0.1, 0.2 } do
		worn(
			head,
			"Lock",
			V(0.2, 0.62, 0.12),
			C(x, 0.42 - 0.05 * index, -0.5) * A(0.34, 0, 0.5 - index * 0.28),
			hair
		)
	end
	-- Trousers as wide at the ankle as at the knee, and shoes: an egg for a leg ends in a point, over the ground.
	for _, leg in legs do
		worn(
			leg,
			"Trouser",
			V(1.3, 0.56, 0.6),
			C(0, -0.38, 0) * UPRIGHT,
			dark,
			{ Shape = Enum.PartType.Cylinder }
		)
		worn(leg, "Shoe", V(0.58, 0.4, 1.06), C(0, -0.92, -0.16), ink)
	end
	-- The coat: its shoulders, a shirt where it hangs open, two flaps and a tear.
	worn(torso, "Shoulders", V(2.32, 0.76, 0.92), C(0, 0.72, 0.02), coat)
	worn(torso, "Shirt", V(0.66, 1.9, 0.3), C(0, 0, -0.42), rgb(98, 96, 92))
	for side = -1, 1, 2 do
		local on = arms[if side == 1 then 1 else 2]
		worn(torso, "Flap", V(0.86, 1.7, 0.34), C(0.48 * side, -1.05, -0.16) * A(0.05, 0, 0.09 * side), coat)
		worn(on, "Cuff", V(0.6, 0.34, 0.64), C(0, -0.86, 0), dark)
		-- (An arm hangs down -Y, so what is up on the glass is its +Z.)
		worn(on, "Palm", V(0.58, 0.24, 0.62), C(0, -1.08, 0.06), skin)
		for finger = 0, 3 do
			local across = (finger - 1.5) * 0.17
			local long = if finger == 0 or finger == 3 then 0.56 else 0.68
			worn(
				on,
				"Finger",
				V(0.17, 0.17, long),
				C(across, -1.1, 0.12) * A(0, across * 1.15, 0) * C(0, 0, long * 0.46),
				skin
			)
		end
		worn(
			on,
			"Thumb",
			V(0.17, 0.16, 0.46),
			C(-0.14 * side, -1.1, 0.02) * A(0, -0.95 * side, 0) * C(0, 0, 0.24),
			skin
		)
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.HipHeight = 0
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

--[[ Which bone of the rig every part of `model` goes with: a bone with itself, and everything else with the
     one it is nearest to along the welds and constraints there are, a hat with the head. And those, which
     whoever has this can do without. ]]
function CastProps.hangs(model: Model, rig: any): ({ [BasePart]: BasePart }, { Instance })
	-- What hangs on what: every weld and constraint there is, both ways.
	local ties: { [Instance]: { Instance } } = {}
	local function tie(a: Instance?, b: Instance?)
		if a and b then
			ties[a] = ties[a] or {}
			ties[b] = ties[b] or {}
			table.insert(ties[a], b)
			table.insert(ties[b], a)
		end
	end
	local joints = {}
	for _, each in model:GetDescendants() do
		if each:IsA("JointInstance") or each:IsA("WeldConstraint") then
			tie(each.Part0, each.Part1)
			table.insert(joints, each)
		elseif each:IsA("Constraint") then
			local a, b = (each :: any).Attachment0, (each :: any).Attachment1
			tie(a and a.Parent, b and b.Parent)
			table.insert(joints, each)
		end
	end
	local bones: { [Instance]: boolean } = { [rig.root] = true }
	for _, joint in rig.joints do
		bones[joint.part1] = true
	end
	local on: { [BasePart]: BasePart } = {}
	for bone in bones do
		on[bone :: BasePart] = bone :: BasePart
		local queue: { Instance } = { bone }
		while #queue > 0 do
			local at = table.remove(queue) :: Instance
			for _, other in ties[at] or {} do
				if not bones[other] and other:IsA("BasePart") and not on[other] then
					on[other] = bone :: BasePart
					table.insert(queue, other)
				end
			end
		end
	end
	return on, joints
end

--[[ `model` stood for good as `transforms` have it, every part where it belongs, and nothing
     left that would move it: for a ViewportFrame, which has no joints to speak of. ]]
function CastProps.bake(model: Model, rig: any, transforms: any, root: CFrame)
	local on, joints = CastProps.hangs(model, rig)
	local frames = PoseRig.fk(rig, transforms, root)
	local moved: { [BasePart]: CFrame } = {}
	for part, bone in on do
		local frame = frames[bone.Name]
		if frame then
			moved[part] = frame * bone.CFrame:Inverse() * part.CFrame
		end
	end
	for _, joint in joints do
		joint:Destroy()
	end
	for part, place in moved do
		part.Anchored = true
		part.CFrame = place
	end
end

return CastProps
