--!nonstrict
--[[
	BodyPieces — which part of a zombie belongs to which piece of it.

	Six boxes and a root is the smallest a zombie gets. The ones somebody built by
	hand are that plus whatever was hung on it: hair, a hat, a hump, a visible head
	over a hidden one, a sleeve welded to the arm and to the chest both. GoreService
	lets their joints go, and before it can it has to know two things: when this arm
	leaves, what leaves with it, and what is still holding it on?

	Both answers are read off the joints. A BONE is a part that a Motor6D moves (see
	RigUtil.mapMotorChildren for which end that is, however the rig was wired), and
	every other part goes with the bone it is fastened to. Anything worn on the head
	goes with the head, whatever it is fastened to: a visible head jointed to the
	chest stayed on the shoulders of a zombie whose real one had come off.

	It reads a body, once, and lets its joints go. How hard the pieces fly, how long
	they lie there and what they bleed is GoreService's.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoneSkin = require(Shared.Util.BoneSkin)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local RigUtil = require(Shared.Util.RigUtil)

local BodyPieces = {}

--[[ Both faces of a cut carry an Attachment by this name and the limb's, its Y axis
     pointing out of the flesh. The clients dress every cut from them, and a body
     nobody told them about says by them where it was cut. ]]
BodyPieces.CutName = "FL_Joint_"

--[[ A dead hand hangs from its wrist whether it bends there or not, and every joint
     left whole is one loose piece fewer for the server to move. ]]
local STIFF = table.freeze({ LeftHand = true, RightHand = true, LeftFoot = true, RightFoot = true })

local TORSOS = table.freeze({ "LowerTorso", "Torso", "UpperTorso" })

-- Which side of the piece it hung from a limb is cut off. The rest hang from below.
local CUT_FROM = table.freeze({
	Head = "Top",
	["Left Arm"] = "Side",
	["Right Arm"] = "Side",
	LeftUpperArm = "Side",
	RightUpperArm = "Side",
	UpperTorso = "Top",
})

export type Joint = {
	instance: Instance,
	a: BasePart, -- the bones its two ends belong to
	b: BasePart,
	rigid: boolean, -- a motor or a weld, which holds; a constraint only keeps them together
}

export type Pieces = {
	model: Model,
	root: BasePart?, -- the box it walked in
	trunk: BasePart?, -- the bone all the others hang off
	parts: { BasePart }, -- the body's own
	worn: { BasePart }, -- and what is in its accessories
	bones: { [string]: BasePart }, -- by name, the names every rig agrees on
	order: { BasePart }, -- every bone, the trunk first
	parent: { [BasePart]: BasePart }, -- bone -> the bone it hangs from
	motor: { [BasePart]: Motor6D }, -- bone -> the joint that holds it there (an AnimationConstraint on the newer avatars)
	boneOf: { [BasePart]: BasePart }, -- every part, worn ones too -> its bone
	joints: { Joint }, -- everything that spans two bones
	off: { string }, -- what had come off before anybody asked
}

local function isWorn(part: BasePart): boolean
	return part:FindFirstAncestorWhichIsA("Accoutrement") ~= nil
end

--[[ Whether this part is something ON a head: the visible one over a hidden one, a
     tongue, hair, a hood. Named in GameConfig, because a hit has to know it too. ]]
local function isOnHead(part: BasePart): boolean
	if part.Name == "Head" then
		return false
	end
	return RigUtil.getHitRegion(part) == Enums.HitRegion.Head
		or (GameConfig.PassThroughParts[part.Name] == true and part.Name ~= "Handle")
end

--[[ The two parts a joint spans, and whether it is a rigid one. Nil for one that spans nothing.
     Roblox's newer avatars have an AnimationConstraint where the old ones have a Motor6D, with
     a socket of its own beside it: only the first of the two holds the limb where it is. ]]
local function endsOf(joint: any): (BasePart?, BasePart?, boolean)
	if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
		return joint.Part0, joint.Part1, true
	elseif joint:IsA("Constraint") then
		local a0, a1 = joint.Attachment0, joint.Attachment1
		local p0, p1 = a0 and a0.Parent, a1 and a1.Parent
		if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
			return p0, p1, joint:IsA("AnimationConstraint")
		end
	end
	return nil, nil, false
end

--[[ Every part that a chain of these links leads to from the ones it starts at. ]]
local function reach(links: { [BasePart]: { BasePart } }, from: { BasePart }): { [BasePart]: boolean }
	local held: { [BasePart]: boolean } = {}
	for _, part in from do
		held[part] = true
	end
	while #from > 0 do
		for _, other in links[table.remove(from) :: BasePart] or {} do
			if not held[other] then
				held[other] = true
				table.insert(from, other)
			end
		end
	end
	return held
end

local function link(links: { [BasePart]: { BasePart } }, p: BasePart, q: BasePart)
	links[p] = links[p] or {}
	links[q] = links[q] or {}
	table.insert(links[p], q)
	table.insert(links[q], p)
end

-- A WeldConstraint keeps the two as they are, wherever that is.
local function fasten(part: BasePart, to: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Name = "FL_Worn"
	weld.Part0 = to
	weld.Part1 = part
	weld.Parent = part
end

-- ── held together, whatever happens ─────────────────────────────────────────

--[[
	Roblox's own Explosion breaks every joint it reaches, the living's too. A Classic rocket
	was one of those until NativeToolService took that out of it, and any script in the place
	can make another. Where bodies stay whole (GoreConfig.staysWhole) a rig is written down
	when it is made and put together again when that has happened to it: a joint made anew
	pulls its two parts back to where they belong.

	Parts by their place among the model's own and by name, and never the parts themselves:
	a weak table whose value holds its key lets go of neither.
]]
type Held = {
	p: number,
	pName: string,
	q: number,
	qName: string,
	name: string,
	motor: boolean,
	c0: CFrame,
	c1: CFrame,
	-- An avatar's newer joint, an AnimationConstraint: its two attachments by name, and its settings.
	newer: { a: string, b: string, onQ: boolean, set: { [string]: any } }?,
}
local SETTINGS = {
	"IsKinematic",
	"MaxForce",
	"MaxTorque",
	"AngularDamping",
	"AngularStrength",
	"LinearDamping",
	"LinearStrength",
}
local remembered: { [Model]: { Held } } = setmetatable({}, { __mode = "k" }) :: any

--[[ A hat that a blast has taken is gone. The mesh of a body that is one skin (Shared/Util/BoneSkin) is
     worn as well, and it is all that anybody sees of him: that one is put back. ]]
local function ownParts(model: Model): { BasePart }
	local parts: { BasePart } = {}
	for _, descendant in model:GetDescendants() do
		if
			descendant:IsA("BasePart")
			and (not isWorn(descendant) or CollectionService:HasTag(descendant, BoneSkin.Tag))
		then
			table.insert(parts, descendant)
		end
	end
	return parts
end

function BodyPieces.remember(model: Model)
	local index: { [Instance]: number } = {}
	for which, part in ownParts(model) do
		index[part] = which
	end
	local list: { Held } = {}
	for _, joint in model:GetDescendants() do
		if joint:IsA("AnimationConstraint") then
			local a, b = joint.Attachment0, joint.Attachment1
			local p, q = a and a.Parent, b and b.Parent
			if a and b and p and q and index[p] and index[q] then
				local set = {}
				for _, name in SETTINGS do
					set[name] = (joint :: any)[name]
				end
				table.insert(list, {
					p = index[p],
					pName = p.Name,
					q = index[q],
					qName = q.Name,
					name = joint.Name,
					motor = false,
					c0 = a.CFrame,
					c1 = b.CFrame,
					newer = { a = a.Name, b = b.Name, onQ = joint.Parent == q, set = set },
				})
			end
			continue
		end
		if not (joint:IsA("JointInstance") or joint:IsA("WeldConstraint")) then
			continue
		end
		local p, q = joint.Part0, joint.Part1
		if p and q and index[p] and index[q] then
			local rigid = joint:IsA("JointInstance")
			table.insert(list, {
				p = index[p],
				pName = p.Name,
				q = index[q],
				qName = q.Name,
				name = joint.Name,
				motor = joint:IsA("Motor6D"),
				c0 = if rigid then (joint :: any).C0 else p.CFrame:ToObjectSpace(q.CFrame),
				c1 = if rigid then (joint :: any).C1 else CFrame.identity,
			})
		end
	end
	remembered[model] = list
end

--[[ Puts back what is missing, and says how many joints that was. `limp` is a body that has
     been let go: what bends hangs by its sockets, and only a piece that nothing holds any
     more is put back, a hand, a foot, hair, or all of one that fell stiff in a crowd. ]]
function BodyPieces.mend(model: Model, limp: boolean?): number
	local list = remembered[model]
	if not list then
		return 0
	end
	local parts = ownParts(model)
	local joined: { [Instance]: { [Instance]: boolean } } = {}
	-- For a limp one: any one part of the piece that this part is in.
	local up: { [Instance]: Instance } = {}
	local function pieceOf(part: Instance): Instance
		while up[part] do
			part = up[part]
		end
		return part
	end
	local function join(p: Instance, q: Instance)
		joined[p] = joined[p] or {}
		joined[p][q] = true
		local one, other = pieceOf(p), pieceOf(q)
		if one ~= other then
			up[one] = other
		end
	end
	for _, joint in model:GetDescendants() do
		if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
			local p, q = joint.Part0, joint.Part1
			if p and q then
				join(p, q)
			end
		elseif joint:IsA("BallSocketConstraint") or joint:IsA("AnimationConstraint") then
			--[[ The newer avatars have both between the same two parts. On a living one the
			     sockets alone are no joint: it would hang in them like a doll. ]]
			local a, b = joint.Attachment0, joint.Attachment1
			local holds = if joint:IsA("AnimationConstraint") then joint.Enabled else limp
			if holds and a and b and a.Parent and b.Parent then
				join(a.Parent, b.Parent)
			end
		end
	end
	local made = 0
	for _, held in list do
		local p, q = parts[held.p], parts[held.q]
		if not p or not q or p.Name ~= held.pName or q.Name ~= held.qName then
			continue
		end
		if (joined[p] and joined[p][q]) or (joined[q] and joined[q][p]) then
			continue
		elseif limp and pieceOf(p) == pieceOf(q) then
			continue
		end
		local newer = if limp then nil else held.newer
		local a = newer and p:FindFirstChild(newer.a)
		local b = newer and q:FindFirstChild(newer.b)
		local joint: any
		if newer and a and b and a:IsA("Attachment") and b:IsA("Attachment") then
			joint = Instance.new("AnimationConstraint")
			for name, value in newer.set do
				joint[name] = value
			end
			joint.Attachment0, joint.Attachment1 = a, b
		else
			joint = Instance.new(if held.motor then "Motor6D" else "Weld")
			joint.C0, joint.C1 = held.c0, held.c1
			joint.Part0, joint.Part1 = p, q
		end
		joint.Name = held.name
		joint.Parent = if newer and newer.onQ then q else p
		join(p, q)
		made += 1
	end
	return made
end

--[[ Reads a body, once, when it dies: what is worn on the head is fastened to the
     head here, so this is not a question to ask of a living one. ]]
function BodyPieces.read(model: Model): Pieces
	local root = RigUtil.getRoot(model)
	local pieces: Pieces = {
		model = model,
		root = root,
		trunk = nil,
		parts = {},
		worn = {},
		bones = {},
		order = {},
		parent = {},
		motor = {},
		boneOf = {},
		joints = {},
		off = {},
	}
	local bones, boneOf = pieces.bones, pieces.boneOf

	local head = model:FindFirstChild("Head")
	head = if head and head:IsA("BasePart") then head else nil
	local everything: { BasePart } = {}
	local spans: { { joint: any, p: BasePart, q: BasePart, rigid: boolean } } = {}
	local rigid: { [BasePart]: { BasePart } } = {}
	local linked: { [BasePart]: { BasePart } } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(everything, descendant)
			table.insert(if isWorn(descendant) then pieces.worn else pieces.parts, descendant)
		else
			local p, q, holds = endsOf(descendant)
			if p and q and p ~= q then
				table.insert(spans, { joint = descendant, p = p, q = q, rigid = holds })
				link(linked, p, q)
				if holds then
					link(rigid, p, q)
				end
			end
		end
	end

	-- ── the bones ───────────────────────────────────────────────────────────
	local hangsFrom: { [BasePart]: BasePart } = {}
	local firstOffRoot: BasePart? = nil
	for motor, child in RigUtil.mapMotorChildren(model) do
		local from = if motor.Part0 == child then motor.Part1 else motor.Part0
		if not from or child == root or isWorn(child) or (head and isOnHead(child)) then
			continue
		end
		pieces.motor[child] = motor
		boneOf[child] = child
		hangsFrom[child] = from
		if RigUtil.isStandardPart(child.Name) then
			bones[child.Name] = child
		end
		if from == root and not firstOffRoot then
			firstOffRoot = child
		end
	end
	-- And of an avatar with the newer joints: Attachment1's part is the one that is moved.
	for _, span in spans do
		local child, from = span.q, span.p
		if child == root then
			child, from = from, child
		end
		if span.joint:IsA("AnimationConstraint") and not pieces.motor[child] and not isWorn(child) then
			pieces.motor[child] = span.joint
			boneOf[child] = child
			hangsFrom[child] = from
			if RigUtil.isStandardPart(child.Name) then
				bones[child.Name] = child
			end
			if from == root and not firstOffRoot then
				firstOffRoot = child
			end
		end
	end
	--[[ The root is a collision box and not a body part. It stays on the trunk for
	     good: freed, it is a loose brick under every corpse. So the trunk is the
	     torso the root is jointed to, and any torso when none of them is. ]]
	local trunk: BasePart? = nil
	for _, name in TORSOS do
		local torso = bones[name]
		if torso and (not trunk or (hangsFrom[torso] == root and hangsFrom[trunk] ~= root)) then
			trunk = torso
		end
	end
	for _, name in TORSOS do
		if not trunk then
			local torso = model:FindFirstChild(name, true)
			trunk = if torso and torso:IsA("BasePart") and not isWorn(torso) then torso else nil
		end
	end
	trunk = trunk or firstOffRoot or root
	pieces.trunk = trunk
	if not trunk then
		return pieces
	end
	boneOf[trunk] = trunk
	table.insert(pieces.order, trunk)

	--[[ What is off already. Roblox's own Explosion breaks every joint it reaches, and
	     a Classic rocket is one of those. A body part that nothing leads to any more is
	     a piece by itself, and a bone with nothing above it. ]]
	local held = reach(linked, { trunk })
	if root and root ~= trunk then
		boneOf[root] = trunk
		local newer = pieces.motor[trunk] :: any
		newer = if newer and newer:IsA("AnimationConstraint") then newer else nil
		if not held[root] or newer then
			-- The trunk carries it, and not the other way round.
			root.RootPriority = -1
			fasten(root, trunk)
			if newer then
				newer.Enabled = false
			end
		end
	end
	for _, part in pieces.parts do
		if
			not held[part]
			and not hangsFrom[part]
			and part ~= root
			and RigUtil.isStandardPart(part.Name)
			and not bones[part.Name]
		then
			bones[part.Name] = part
			boneOf[part] = part
			table.insert(pieces.order, part)
			table.insert(pieces.off, part.Name)
		end
	end

	-- ── everything else goes with a bone ────────────────────────────────────
	local headBone = bones.Head
	local loose: { [BasePart]: boolean } = {} -- on the head, but not fastened to it
	if headBone then
		for _, part in everything do
			if boneOf[part] == nil and isOnHead(part) then
				boneOf[part] = headBone
				loose[part] = true
			end
		end
	end
	local queue: { BasePart } = {}
	for part in boneOf do
		if not loose[part] then
			table.insert(queue, part)
		end
	end
	for part in loose do
		table.insert(queue, part)
	end
	local at = 1
	while at <= #queue do
		local part = queue[at]
		at += 1
		for _, other in rigid[part] or {} do
			if boneOf[other] == nil then
				boneOf[other] = boneOf[part]
				table.insert(queue, other)
			elseif loose[other] and not loose[part] and boneOf[part] == headBone then
				loose[other] = nil -- it is fastened to the head after all
			end
		end
	end
	for _, part in everything do
		if boneOf[part] == nil then
			boneOf[part] = trunk
		end
	end

	-- ── what hangs from what, and what spans two bones ──────────────────────
	for bone, from in hangsFrom do
		if bone ~= trunk then
			table.insert(pieces.order, bone)
			local parent = boneOf[from] or trunk
			pieces.parent[bone] = if parent == bone then trunk else parent
		end
	end
	for _, span in spans do
		local a, b = boneOf[span.p], boneOf[span.q]
		if a and b and a ~= b then
			table.insert(pieces.joints, { instance = span.joint, a = a, b = b, rigid = span.rigid })
		end
	end
	-- Held to the head from here on, now that nothing else will hold them.
	for part in loose do
		fasten(part, headBone :: BasePart)
	end
	return pieces
end

--[[ Whether these two stay in one piece however limp the body gets: a hand and its
     forearm, a foot and its shin. ]]
function BodyPieces.isStiff(pieces: Pieces, a: BasePart, b: BasePart): boolean
	return (STIFF[a.Name] == true and pieces.parent[a] == b)
		or (STIFF[b.Name] == true and pieces.parent[b] == a)
end

--[[ A bone and everything that hangs from it: the arm with its forearm and hand,
     never the hand alone in the air. ]]
function BodyPieces.below(pieces: Pieces, bone: BasePart): { [BasePart]: boolean }
	local inside: { [BasePart]: boolean } = { [bone] = true }
	for _, other in pieces.order do
		local up: BasePart? = other
		local steps = 0
		while up and steps < 16 do
			if up == bone then
				inside[other] = true
				break
			end
			up = pieces.parent[up]
			steps += 1
		end
	end
	return inside
end

--[[ Every part of those bones, the hair and the hat with them. ]]
function BodyPieces.partsOf(pieces: Pieces, inside: { [BasePart]: boolean }): { BasePart }
	local parts: { BasePart } = {}
	for part, bone in pieces.boneOf do
		if inside[bone] and part.Parent then
			table.insert(parts, part)
		end
	end
	return parts
end

--[[ Where a face of a part really is. A box ends where its size says. A mesh is drawn
     inside its box, and a cut that floats off a round shoulder is worse than none, so
     that one is looked for from outside. A head drawn by a SpecialMesh is bigger than
     its part by the mesh's scale. ]]
local function faceOf(part: BasePart, spot: Vector3, out: Vector3): Vector3
	local half = part.Size / 2
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	if mesh and mesh.MeshType == Enum.MeshType.Head then
		half *= mesh.Scale
	end
	local across = Vector3.one - out:Abs()
	local face = spot * across + out * half
	if part:IsA("MeshPart") then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { part }
		local from = part.CFrame:PointToWorldSpace(face + out * 0.5)
		local reach = part.CFrame:VectorToWorldSpace(-out * (half * out:Abs()).Magnitude * 1.5)
		local hit = Workspace:Raycast(from, reach, params)
		if hit then
			return part.CFrame:PointToObjectSpace(hit.Position)
		end
	end
	return face
end

local function markFace(part: BasePart, name: string, spot: Vector3, out: Vector3)
	local mark = Instance.new("Attachment")
	mark.Name = BodyPieces.CutName .. name
	-- Y along `out`. The X is anything that is not that.
	local side = if math.abs(out.X) > 0.5 then Vector3.zAxis else Vector3.xAxis
	mark.CFrame = CFrame.fromMatrix(faceOf(part, spot, out), side, out)
	mark.Parent = part
end

-- Both faces of one cut. Before the joint goes, which is what says where they are.
local function markCut(pieces: Pieces, bone: BasePart)
	local from = pieces.parent[bone]
	local motor = pieces.motor[bone]
	if not from or not motor then
		return
	end
	-- The joint, seen from the limb and from what it hung on.
	local inLimb, inBody, other = motor.C1, motor.C0, motor.Part0
	if motor.Part0 == bone then
		inLimb, inBody, other = motor.C0, motor.C1, motor.Part1
	end
	if other and other ~= from then
		inBody = from.CFrame:ToObjectSpace(other.CFrame * inBody)
	end
	--[[ The limb is cut across the end its joint is at, and the body on the side the
	     limb hung from, level with the middle of it or with the shoulder. By name and
	     not by where the joint is: an R6 hip sits on the corner of the torso. ]]
	local up = bone.Name ~= "Head" and inLimb.Y >= 0
	-- The two halves of a trunk, whichever of them hangs from the other.
	if bone.Name == "UpperTorso" then
		up = false
	elseif bone.Name == "LowerTorso" then
		up = true
	end
	markFace(bone, bone.Name, Vector3.zero, Vector3.new(0, if up then 1 else -1, 0))
	local rest = (inBody * inLimb:Inverse()).Position
	local side = CUT_FROM[bone.Name]
	if side == "Side" then
		markFace(
			from,
			bone.Name,
			Vector3.new(0, inBody.Y, inBody.Z),
			Vector3.new(if rest.X >= 0 then 1 else -1, 0, 0)
		)
	else
		local half = from.Size / 2
		local spot = Vector3.new(math.clamp(rest.X, -half.X, half.X), 0, math.clamp(rest.Z, -half.Z, half.Z))
		markFace(from, bone.Name, spot, Vector3.new(0, if side == "Top" then 1 else -1, 0))
	end
end

--[[ The bone that comes away when this body is cut in two at the waist: whichever half of
     the trunk hangs from the other. Nil on a rig whose trunk is one box. ]]
function BodyPieces.waist(pieces: Pieces): string?
	for _, name in { "UpperTorso", "LowerTorso" } do
		local bone = pieces.bones[name]
		if bone and bone ~= pieces.trunk and pieces.motor[bone] and pieces.parent[bone] then
			return name
		end
	end
	return nil
end

--[[ Says where a limb would have come off, and leaves it on: a head that bursts has a neck
     to bleed from. Before the body falls, like a cut. ]]
function BodyPieces.mark(pieces: Pieces, name: string)
	local bone = pieces.bones[name]
	if bone and bone ~= pieces.trunk and bone.Parent then
		markCut(pieces, bone)
	end
end

--[[
	Takes one limb off, with all that hangs from it, and returns the bones that left.

	Everything between it and the rest goes, not its own joint alone. A rig put
	together by hand has a weld from the arm to the root as often as not, and one of
	those left behind is an arm that has come off and stays where it was.
]]
function BodyPieces.cut(pieces: Pieces, name: string): { [BasePart]: boolean }?
	local bone = pieces.bones[name]
	if not bone or bone == pieces.trunk or not bone.Parent or not pieces.motor[bone] then
		return nil
	end
	local inside = BodyPieces.below(pieces, bone)
	markCut(pieces, bone)
	for index = #pieces.joints, 1, -1 do
		local joint = pieces.joints[index]
		if (inside[joint.a] == true) ~= (inside[joint.b] == true) then
			joint.instance:Destroy()
			table.remove(pieces.joints, index)
		end
	end
	pieces.parent[bone] = nil
	return inside
end

--[[
	Lets the rest go limp: `bend` is given every joint a body may bend at, with the
	bone it moves, and any other rigid joint between two bones is destroyed, because
	one weld beside a bent joint holds the limb out like a statue's.
]]
function BodyPieces.goLimp(pieces: Pieces, bend: (motor: Motor6D, bone: BasePart) -> ())
	for index = #pieces.joints, 1, -1 do
		local joint = pieces.joints[index]
		if not joint.rigid or BodyPieces.isStiff(pieces, joint.a, joint.b) then
			continue
		end
		local bone = if pieces.motor[joint.a] == joint.instance
			then joint.a
			elseif pieces.motor[joint.b] == joint.instance then joint.b
			else nil
		if bone then
			bend(joint.instance :: Motor6D, bone)
		else
			joint.instance:Destroy()
		end
		table.remove(pieces.joints, index)
	end
end

--[[ An AnimationConstraint holds two parts together without making one piece of them. What is
     not going to bend, all of it when the body is not `limp`, is made one here, so that what
     is thrown takes its hands along. Nothing to do on any other rig. ]]
function BodyPieces.hold(pieces: Pieces, limp: boolean)
	for index = #pieces.joints, 1, -1 do
		local joint = pieces.joints[index]
		if
			joint.instance:IsA("AnimationConstraint")
			and (not limp or BodyPieces.isStiff(pieces, joint.a, joint.b))
		then
			fasten(joint.b, joint.a);
			(joint.instance :: any).Enabled = false
			table.remove(pieces.joints, index)
		end
	end
end

--[[ The first bone of every piece that moves on its own, `limp` or in one: what has
     to be thrown, what has to come to rest, and how many the server is moving. ]]
function BodyPieces.loosePieces(pieces: Pieces, limp: boolean): { BasePart }
	local tops: { BasePart } = {}
	for _, bone in pieces.order do
		local parent = pieces.parent[bone]
		if bone.Parent and (not parent or (limp and not BodyPieces.isStiff(pieces, bone, parent))) then
			table.insert(tops, bone)
		end
	end
	return tops
end

return BodyPieces
