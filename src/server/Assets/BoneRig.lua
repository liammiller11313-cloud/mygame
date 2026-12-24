--!strict
--[[
	BoneRig — a monster that is one skinned mesh, given a skeleton this game can use.

	The Bacteria Monster its owner brought is a single mesh with bones in it, and round it the six boxes
	of an R6 body that nobody sees, jointed as if they were its limbs. They are not: they stand where a
	Roblox avatar has its arms. A shot at its real arm went through, and every pose moved boxes in the
	air while the mesh slid along like a statue.

	So those boxes go, and in their place come new ones, made after its own bones: an upper arm as long
	as its upper arm, from its own shoulder to its own elbow. They have the names and the joints of an
	R15 body, so from here on it is a body like any other here. It is shot, posed, shoved and falls by
	those parts, and each of its bones is told which part it goes with (Shared/Util/BoneSkin). The
	screens put the bones there (Effects/BoneController).

	── HOW IT STANDS AT REST ───────────────────────────────────────────────────
	A pose here is written in degrees from a body that stands upright with its arms hanging. This one was
	saved in the middle of a movement: bent over, its elbows back. Each part therefore knows two places:
	where it is at rest, which its joints hold, and where the saved bones have it, which is only used to
	see how the bone lies in the part. After that the two always go together.

	── NO TWO OF ITS LIMBS ARE ALIKE ───────────────────────────────────────────
	Its left knee is high up and out to the side, like a spider's, with one long bone from there to the
	floor. Its right one is low. One arm bends in the middle, the other near the shoulder and again below.
	The parts are made after each as it is, so a pose for it is written for this body and never mirrored:
	Config/InfectedPoses/BacteriaMonsterWire.

	Once for each template, before it is measured and scaled (PlaceholderFactory). The model in the place
	is not touched.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BoneSkin = require(Shared.Util.BoneSkin)

local BoneRig = {}

type Sides<T> = { R: T, L: T }

--[[ A mesh this module knows, by the names of its bones: at which of them each joint is, which part each
     goes with, and what sways by itself.
     `sides` say which leg and arm are its right: the artist named them as one sees them from the front. ]]
type Skeleton = {
	mesh: string,
	poses: string,
	waist: string,
	neck: string,
	hips: Sides<string>,
	knees: Sides<string>,
	shoulders: Sides<string>,
	elbows: Sides<string>,
	wrists: Sides<string>,
	knuckles: Sides<string>,
	follows: { [string]: string },
	fingers: Sides<{ { string } }>,
	rings: { string },
}

local SKELETONS: { Skeleton } = {
	{
		mesh = "BackroomsFoundFootageMonster",
		poses = "BacteriaMonsterWire",
		waist = "spine",
		neck = "head",
		hips = { R = "lowerleg.l", L = "upperleg.r" },
		knees = { R = "foot.l", L = "lowerleg.r" },
		shoulders = { R = "lowerarm_l", L = "lowerarm_r" },
		elbows = { R = "forearm_l", L = "forearm_r" },
		wrists = { R = "hand_l", L = "hand_r" },
		knuckles = { R = "Bone.013", L = "Bone.027" },
		follows = {
			pelvis = "LowerTorso",
			["upperleg.l"] = "LowerTorso",
			spine = "UpperTorso",
			arm_l = "UpperTorso",
			arm_r = "UpperTorso",
			head = "Head",
			lowerarm_l = "RightUpperArm",
			forearm_l = "RightLowerArm",
			hand_l = "RightHand",
			lowerarm_r = "LeftUpperArm",
			forearm_r = "LeftLowerArm",
			hand_r = "LeftHand",
			["lowerleg.l"] = "RightUpperLeg",
			["foot.l"] = "RightLowerLeg",
			["upperleg.r"] = "LeftUpperLeg",
			["lowerleg.r"] = "LeftLowerLeg",
		},
		fingers = {
			R = {
				{ "Bone.013", "Bone.014", "Bone.015" },
				{ "Bone.016", "Bone.017", "Bone.018" },
				{ "Bone.019", "Bone.020", "Bone.021" },
			},
			L = {
				{ "Bone.027", "Bone.028" },
				{ "Bone.029", "Bone.030" },
				{ "Bone.031", "Bone.032", "Bone.033", "Bone.034" },
			},
		},
		rings = { "headring1", "headring2" },
	},
}

local SIDES = { "R", "L" }
local PREFIX = { R = "Right", L = "Left" }

--[[ How thick the unseen parts are, in heights of the mesh. It is made of wire, and wire cannot be aimed at:
     they are a hand's breadth wider than what they stand for. ]]
local LIMB = 0.056
local CHEST = Vector3.new(0.125, 0, 0.085)
local PELVIS = Vector3.new(0.12, 0, 0.07)
local HEAD = Vector3.new(0.22, 0, 0.17)
local PALM = Vector3.new(0.1, 0, 0.06)
local FOOT = Vector3.new(0.045, 0.014, 0.06)
-- The one that is solid, and walks: as wide as the grey one of its kind has it. No shot meets it
-- (BoneSkin.isWalkBox): most of it stands in the air between his arms and his spine.
local ROOT = Vector3.new(0.33, 0.26, 0.25)
-- What of a finger is past its last bone.
local FINGERTIP = 0.05

-- How far the fingers feel about and the rings of its head tremble, in degrees, and how often a second.
local FINGER_SWAY, FINGER_HZ = 9, 0.27
local RING_SWAY, RING_HZ = 5, 0.6

local function flat(size: Vector3, long: number): Vector3
	return Vector3.new(size.X, long, size.Z)
end

--[[ A frame that hangs: its -Y runs down `along`, and its X is as near to `hinge` as that allows. A limb at
     rest is such a frame that is not turned at all. ]]
local function hanging(at: Vector3, along: Vector3, hinge: Vector3): CFrame
	local y = -along.Unit
	local x = hinge - y * hinge:Dot(y)
	x = if x.Magnitude > 1e-3 then x.Unit else (Vector3.zAxis - y * y.Z).Unit:Cross(y)
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end

--[[ The mesh of a known skeleton in `model`, with every bone the skeleton names. Nil for any other model.
     One that has lost a bone stays what it was in the place, a statue that slides, and the Output says why. ]]
local function known(model: Model): (MeshPart?, Skeleton?, { [string]: Bone })
	for _, part in model:GetDescendants() do
		if not part:IsA("MeshPart") then
			continue
		end
		local bones: { [string]: Bone } = {}
		for _, bone in part:GetDescendants() do
			if bone:IsA("Bone") and not bones[bone.Name] then
				bones[bone.Name] = bone
			end
		end
		for _, skeleton in SKELETONS do
			if string.sub(part.Name, 1, #skeleton.mesh) ~= skeleton.mesh or next(bones) == nil then
				continue
			end
			local missing: { string } = {}
			for name in skeleton.follows do
				if not bones[name] then
					table.insert(missing, name)
				end
			end
			for _, side in SIDES do
				local name = (skeleton.knuckles :: any)[side]
				if not bones[name] then
					table.insert(missing, name)
				end
			end
			if #missing == 0 then
				return part, skeleton, bones
			end
			table.sort(missing)
			warn(
				string.format(
					'[BoneRig] the mesh %s in "%s" has no bone called %s, so its limbs cannot move. '
						.. "Bring the model in again as it came, or give the bone its name back.",
					part.Name,
					model.Name,
					table.concat(missing, ", ")
				)
			)
		end
	end
	return nil, nil, {}
end

-- Rebuilds `model` when it is one of those, and says whether it was.
function BoneRig.fit(model: Model): boolean
	local mesh, skeleton, bones = known(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not mesh or not skeleton or not humanoid then
		return false
	end

	-- Which way it looks: as the box it walked in did, or down its own -X, which is how it was built.
	local walked = model:FindFirstChild("HumanoidRootPart")
	local look = if walked and walked:IsA("BasePart")
		then mesh.CFrame:VectorToObjectSpace(walked.CFrame.LookVector)
		else -Vector3.xAxis
	look = Vector3.new(look.X, 0, look.Z)
	look = if look.Magnitude > 0.1 then look.Unit else -Vector3.xAxis

	-- Where a bone is in the mesh, down the row of those above it. (A bone's own CFrame is seen from its parent.)
	local function inMesh(bone: Instance): CFrame
		local at = CFrame.identity
		local up: Instance? = bone
		while up and up:IsA("Bone") do
			at = up.CFrame * at
			up = up.Parent
		end
		return at
	end
	--[[ The body's own space: right, up and back, from the floor under its spine. The mesh ends where its feet
	     do. ]]
	local height = mesh.Size.Y
	local spine = inMesh(bones[skeleton.waist]).Position
	local body = CFrame.fromMatrix(
		Vector3.new(spine.X, -height / 2, spine.Z),
		look:Cross(Vector3.yAxis),
		Vector3.yAxis,
		-look
	)
	local toBody = body:Inverse()
	local at: { [string]: CFrame } = {}
	for name, bone in bones do
		at[name] = toBody * inMesh(bone)
	end
	local function place(name: string): Vector3
		return at[name].Position
	end

	-- ── the parts, at rest and as the saved bones have them ─────────────────
	local rest: { [string]: CFrame } = {}
	local saved: { [string]: CFrame } = {}
	local sizes: { [string]: Vector3 } = {}
	local pivots: { [string]: Vector3 } = {}
	--[[ A limb from `top`, `long` studs down. `from` is where it begins in the saved body, which way it goes
	     there, and the line its joint folds about. ]]
	local function limb(
		name: string,
		top: Vector3,
		size: Vector3,
		from: Vector3,
		along: Vector3,
		hinge: Vector3
	)
		local half = CFrame.new(0, -size.Y / 2, 0)
		sizes[name] = size
		pivots[name] = top
		rest[name] = CFrame.new(top) * half
		saved[name] = hanging(from, along, hinge) * half
	end

	local waist, neck = place(skeleton.waist), place(skeleton.neck)
	local hipR, hipL = place(skeleton.hips.R), place(skeleton.hips.L)
	local hip = (hipR + hipL) / 2
	local low = math.min(hipR.Y, hipL.Y)

	sizes.LowerTorso = flat(PELVIS * height, waist.Y - low)
	rest.LowerTorso = CFrame.new((hip.X + waist.X) / 2, (waist.Y + low) / 2, waist.Z)
	saved.LowerTorso = rest.LowerTorso

	-- The chest stands up at rest. Saved, it is bent over.
	local long = (neck - waist).Magnitude
	local bent = hanging(waist, waist - neck, Vector3.xAxis)
	local chest = CFrame.new(0, long / 2, 0)
	sizes.UpperTorso = flat(CHEST * height, long)
	pivots.UpperTorso = waist
	rest.UpperTorso = CFrame.new(waist) * chest
	saved.UpperTorso = bent * chest
	-- (A point of the saved chest, on the one that stands up.)
	local function upright(point: Vector3): Vector3
		return waist + bent:PointToObjectSpace(point)
	end

	local top = upright(neck)
	local tall = math.max(height - neck.Y, height * 0.1)
	sizes.Head = flat(HEAD * height, tall)
	pivots.Head = top
	rest.Head = CFrame.new(top + Vector3.new(0, tall / 2, 0))
	saved.Head = hanging(neck, -at[skeleton.neck].YVector, Vector3.xAxis) * CFrame.new(0, tall / 2, 0)

	local thick = LIMB * height
	for _, side in SIDES do
		local prefix = (PREFIX :: any)[side]
		local shoulder = place((skeleton.shoulders :: any)[side])
		local elbow = place((skeleton.elbows :: any)[side])
		local wrist = place((skeleton.wrists :: any)[side])
		local knuckle = place((skeleton.knuckles :: any)[side])
		local upper, fore, palm = elbow - shoulder, wrist - elbow, knuckle - wrist
		-- An elbow folds forward: about the line that is square to both halves of the arm.
		local hinge = upper:Cross(fore)
		hinge = if hinge.Magnitude > 0.05 * upper.Magnitude * fore.Magnitude
			then hinge.Unit
			else Vector3.xAxis
		-- To the end of its longest finger.
		local reach = 0
		for _, finger in (skeleton.fingers :: any)[side] do
			local tip = at[finger[#finger]]
			if tip then
				local ends = tip.Position + tip.YVector * (FINGERTIP * height)
				reach = math.max(reach, (ends - wrist):Dot(palm.Unit))
			end
		end
		reach = math.max(reach, palm.Magnitude)

		local hangs = upright(shoulder)
		limb(prefix .. "UpperArm", hangs, Vector3.new(thick, upper.Magnitude, thick), shoulder, upper, hinge)
		hangs -= Vector3.new(0, upper.Magnitude, 0)
		limb(prefix .. "LowerArm", hangs, Vector3.new(thick, fore.Magnitude, thick), elbow, fore, hinge)
		hangs -= Vector3.new(0, fore.Magnitude, 0)
		limb(prefix .. "Hand", hangs, flat(PALM * height, reach), wrist, palm, hinge)

		-- The legs are at rest as they were saved: the feet stand where they stand.
		local thigh, knee = place((skeleton.hips :: any)[side]), place((skeleton.knees :: any)[side])
		sizes[prefix .. "UpperLeg"] = Vector3.new(
			math.abs(thigh.X - knee.X) + thick,
			math.max(thigh.Y - knee.Y, thick),
			math.abs(thigh.Z - knee.Z) + thick
		)
		pivots[prefix .. "UpperLeg"] = thigh
		rest[prefix .. "UpperLeg"] = CFrame.new((thigh + knee) / 2)
		saved[prefix .. "UpperLeg"] = rest[prefix .. "UpperLeg"]
		local foot = FOOT * height
		limb(
			prefix .. "LowerLeg",
			knee,
			Vector3.new(thick, knee.Y - foot.Y, thick),
			knee,
			at[(skeleton.knees :: any)[side]].YVector,
			Vector3.xAxis
		)
		sizes[prefix .. "Foot"] = foot
		pivots[prefix .. "Foot"] = Vector3.new(knee.X, foot.Y, knee.Z)
		rest[prefix .. "Foot"] = CFrame.new(knee.X, foot.Y / 2, knee.Z - foot.Z / 4)
		saved[prefix .. "Foot"] = rest[prefix .. "Foot"]
	end
	sizes.HumanoidRootPart = ROOT * height
	rest.HumanoidRootPart = CFrame.new(waist.X, hip.Y + ROOT.Y * height / 2, waist.Z)
	pivots.LowerTorso = rest.LowerTorso.Position

	-- ── what was round it goes, and what it needs comes ─────────────────────
	mesh.Parent = nil
	for _, child in model:GetChildren() do
		if child ~= humanoid then
			child:Destroy()
		end
	end
	for _, child in mesh:GetChildren() do
		if not child:IsA("Bone") and not child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end

	local parts: { [string]: BasePart } = {}
	for name, size in sizes do
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = rest[name]
		part.Transparency = 1
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		parts[name] = part
	end
	model.PrimaryPart = parts.HumanoidRootPart
	local function join(name: string, from: string, to: string)
		local pivot = CFrame.new(pivots[to])
		local motor = Instance.new("Motor6D")
		motor.Name = name
		motor.Part0, motor.Part1 = parts[from], parts[to]
		motor.C0 = parts[from].CFrame:Inverse() * pivot
		motor.C1 = parts[to].CFrame:Inverse() * pivot
		motor.Parent = parts[to]
	end
	join("Root", "HumanoidRootPart", "LowerTorso")
	join("Waist", "LowerTorso", "UpperTorso")
	join("Neck", "UpperTorso", "Head")
	for _, side in SIDES do
		local prefix = (PREFIX :: any)[side]
		join(prefix .. "Shoulder", "UpperTorso", prefix .. "UpperArm")
		join(prefix .. "Elbow", prefix .. "UpperArm", prefix .. "LowerArm")
		join(prefix .. "Wrist", prefix .. "LowerArm", prefix .. "Hand")
		join(prefix .. "Hip", "LowerTorso", prefix .. "UpperLeg")
		join(prefix .. "Knee", prefix .. "UpperLeg", prefix .. "LowerLeg")
		join(prefix .. "Ankle", prefix .. "LowerLeg", prefix .. "Foot")
	end

	--[[ The mesh is worn, as a hat is: that is what everything here that goes over the parts of a body leaves
	     alone. No shot stops at it, no joint is looked for in it, and dead it lies where the body lies. ]]
	local skin = Instance.new("Accessory")
	skin.Name = "Skin"
	mesh.Name = skeleton.mesh
	mesh.CFrame = toBody
	mesh.Anchored = false
	mesh.CanCollide = false
	mesh.CanTouch = false
	mesh.CanQuery = false
	mesh.Massless = true
	mesh.Parent = skin
	local weld = Instance.new("Weld")
	weld.Name = "Worn"
	weld.Part0, weld.Part1 = parts.LowerTorso, mesh
	weld.C0 = parts.LowerTorso.CFrame:Inverse() * mesh.CFrame
	weld.Parent = mesh
	skin.Parent = model

	-- ── and which bone goes where ───────────────────────────────────────────
	for name, part in skeleton.follows do
		local lies = saved[part]:Inverse() * at[name]
		bones[name]:SetAttribute(BoneSkin.Part, part)
		bones[name]:SetAttribute(BoneSkin.At, CFrame.new(lies.Position / height) * lies.Rotation)
	end
	local beat = 0
	local function sway(name: string, line: Vector3, degrees: number, hz: number)
		local bone = bones[name]
		if bone then
			beat += 1
			bone:SetAttribute(BoneSkin.Sway, at[name]:VectorToObjectSpace(line).Unit * degrees)
			-- No two together, and never the same again: each has its own time.
			bone:SetAttribute(BoneSkin.Beat, Vector2.new(hz * (1 + (beat * 0.37) % 0.6), (beat * 0.618) % 1))
		end
	end
	for _, side in SIDES do
		local across = saved[(PREFIX :: any)[side] .. "Hand"].XVector
		for _, finger in (skeleton.fingers :: any)[side] do
			for step, name in finger do
				sway(name, across, FINGER_SWAY * (0.6 + step * 0.4), FINGER_HZ)
			end
		end
	end
	for _, name in skeleton.rings do
		sway(name, Vector3.zAxis, RING_SWAY, RING_HZ)
	end
	CollectionService:AddTag(mesh, BoneSkin.Tag)
	model:SetAttribute(BoneSkin.Whole, true)
	model:SetAttribute(Attributes.Infected.Poses, skeleton.poses)

	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	-- (The bottom of the box it walks in is at its hips.)
	humanoid.HipHeight = hip.Y
	return true
end

return BoneRig
