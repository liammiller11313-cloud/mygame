--!strict
--[[
	GoreWounds — what is drawn ON a body: bullet holes, slashes, and both ends of
	whatever came off it.

	── IT IS WORN ──────────────────────────────────────────────────────────────
	Every piece is welded to the body part it is on, so a hole in a shoulder turns,
	lunges, climbs, falls and lies down with that shoulder, on a zombie that is still
	coming as well as on a dead one, and nothing here is moved by a script.

	The pieces are not put into the body's own model. A part added to a character makes
	the engine draw that whole character anew, and the server destroys the model when
	the body goes, which would take the ring's parts with it. So they stay in this
	client's folder and hold on across. The one thing that has to be watched is the
	body going away: a piece whose host is gone is loose, and `step` puts it back into
	its ring in the same frame.

	── WHERE A CUT IS ──────────────────────────────────────────────────────────
	The server marks both faces of every joint with an Attachment, FL_Joint_ and the
	limb's name, its Y pointing out of the cut. That says which face of which part, on
	any rig. Without one it is the part's own: the bottom of a head, the top of a limb,
	and the top, the side or the bottom of a trunk.

	── MORE CUTS THAN SLOTS ────────────────────────────────────────────────────
	Twenty bodies under one bomb have a hundred cut ends, and a phone has slots for ten.
	So every end is remembered for as long as its body lies there, and the slots go where
	the eye is: walk up to a body whose cuts had none, and they are there (`redress`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GoreConfig = require(Shared.Config.GoreConfig)

local GorePieces = require(script.Parent.GorePieces)
local GoreShapes = require(script.Parent.GoreShapes)

local BLOOD = GoreConfig.Blood
local INK = GoreShapes.Ink

local GoreWounds = {}

-- At most this many marks on one body, and how old the oldest has to be to make room: a
-- Tank under fire would otherwise have its holes jumping about.
local PER_BODY = 4
local KEEP = 4

local JOINT = "FL_Joint_"
local UNSEEN = 0.95

-- How near a cut has to be to get its ragged edge, in studs.
local EDGE_NEAR = 45

type Worn = {
	pieces: { GorePieces.Piece },
	used: number,
	live: boolean,
	at: Vector3,
	bornAt: number,
	goingAt: number,
	goingFor: number,
	full: { Vector3 },

	host: BasePart?,
	model: Instance?,
	-- What the host's own LocalTransparencyModifier was when last looked at.
	clear: number,
	bone: number, -- which piece is a bone, 0 when none is

	trim: Worn?,
	owner: Worn?,
	-- Which cut's end this is, on a slot that is one.
	stump: Stump?,
}

-- One end of a cut: where it is, what is drawn there, and the slot it has, if it has one.
type Stump = {
	model: Instance,
	host: BasePart,
	frame: CFrame,
	shape: GoreShapes.Cut,
	seed: number,
	worn: Worn?,
}

type Drip = {
	piece: GorePieces.Piece,
	emitter: ParticleEmitter,
	host: BasePart?,
	until_: number,
}

-- One end of a cut that blood still comes out of: a place on a part, Y out.
export type Opening = { host: BasePart, at: CFrame, size: number }

local folder: Instance
local detail = 3
local bones = true

local wounds: GorePieces.Ring
local cuts: GorePieces.Ring
local edges: GorePieces.Ring
local drips: { Drip } = {}
local dripCount = 0
local dripCursor = 0

local RINGS = {} :: { GorePieces.Ring }

local stumps: { Stump } = {}
local redressedAt = 0

-- ── slots ───────────────────────────────────────────────────────────────────

local function newWorn(count: number, name: string): () -> Worn
	return function()
		local pieces = table.create(count)
		for index = 1, count do
			pieces[index] = GorePieces.new(folder, name, true)
		end
		return {
			pieces = pieces,
			used = 0,
			live = false,
			at = Vector3.zero,
			bornAt = 0,
			goingAt = 0,
			goingFor = 1,
			full = table.create(count, Vector3.zero),
			host = nil,
			model = nil,
			clear = 0,
			bone = 0,
			trim = nil,
			owner = nil,
			stump = nil,
		}
	end
end

local function dropWorn(worn: Worn)
	worn.live = false
	worn.host = nil
	worn.model = nil
	for index = 1, worn.used do
		local piece = worn.pieces[index]
		GorePieces.hide(piece)
		if worn.clear ~= 0 then
			piece.part.LocalTransparencyModifier = 0
		end
		GorePieces.mend(folder, piece)
	end
	worn.used = 0
	worn.clear = 0
	worn.bone = 0
	local stump = worn.stump
	if stump then
		worn.stump = nil
		stump.worn = nil
	end
	local trim = worn.trim
	if trim then
		worn.trim = nil
		trim.owner = nil
		if trim.live then
			dropWorn(trim)
		end
	end
	local owner = worn.owner
	if owner then
		worn.owner = nil
		owner.trim = nil
	end
end

--[[ Puts rows on a body part, from `first` on, as many as the slot has pieces for. Returns
     the first row that did not fit. ]]
local function dress(
	worn: Worn,
	model: Instance,
	host: BasePart,
	frame: CFrame,
	rows: { GoreShapes.Row },
	first: number,
	last: number
): number
	worn.host = host
	worn.model = model
	worn.at = host.Position
	local world = host.CFrame * frame
	local index = first
	while index <= last and worn.used < #worn.pieces do
		local row = rows[index]
		index += 1
		if row.bone and not bones then
			continue
		end
		worn.used += 1
		local piece = worn.pieces[worn.used]
		GorePieces.draw(piece, row, world * row.at)
		GorePieces.wear(piece, host)
		worn.full[worn.used] = row.size
		if row.bone then
			worn.bone = worn.used
		end
	end
	return index
end

-- ── the skin of a body part ─────────────────────────────────────────────────

--[[ Half the size of what is SEEN of a part, and whether it is a block. An R6 head is a
     block two studs wide with a mesh on it that is a little over one, and a hole laid on
     the block's side floats beside the ear. ]]
local function skinOf(part: BasePart): (Vector3, string)
	local size = part.Size
	local mesh = part:FindFirstChildWhichIsA("SpecialMesh")
	if part.Name == "Head" and mesh then
		local across = math.min(size.X, size.Z) * 0.5 * math.clamp(mesh.Scale.Z, 0.8, 1.6)
		return Vector3.new(across, size.Y * 0.5 * math.clamp(mesh.Scale.Y, 0.8, 1.6) * 0.95, across), "Tube"
	end
	if part:IsA("MeshPart") then
		return size * 0.5, "Mesh"
	end
	return size * 0.5, "Block"
end

-- The axis a vector points along most, as a unit vector.
local function mainAxis(v: Vector3): Vector3
	local x, y, z = math.abs(v.X), math.abs(v.Y), math.abs(v.Z)
	if y >= x and y >= z then
		return Vector3.new(0, if v.Y < 0 then -1 else 1, 0)
	elseif x >= z then
		return Vector3.new(if v.X < 0 then -1 else 1, 0, 0)
	end
	return Vector3.new(0, 0, if v.Z < 0 then -1 else 1)
end

--[[ Where on the skin a hit is, in the part's own space, Y out of it. The hit is on the
     part's collision box already, or in it when the shot was judged from where the body
     stood a moment ago, so it only has to come out to the nearest face. With no hit to go
     by it is the middle of the face the shot met. ]]
local function onSkin(part: BasePart, offset: Vector3?, way: Vector3): CFrame
	local half, shape = skinOf(part)
	local at: Vector3
	local out: Vector3
	if offset then
		at = offset:Max(-half):Min(half)
		if shape == "Tube" then
			local flat = Vector3.new(at.X, 0, at.Z)
			if flat.Magnitude < 0.05 then
				flat = -way * Vector3.new(1, 0, 1)
			end
			if flat.Magnitude < 0.05 then
				flat = -Vector3.zAxis
			end
			out = flat.Unit
			at = out * half.X + Vector3.new(0, math.clamp(at.Y, -half.Y * 0.8, half.Y * 0.8), 0)
		elseif shape == "Mesh" then
			-- Its box's faces, rounded off: a meshed limb has no corners.
			local x, y, z = at.X / half.X, at.Y / half.Y, at.Z / half.Z
			local lean = Vector3.new(
				x * x * x * x * x / half.X,
				y * y * y * y * y / half.Y,
				z * z * z * z * z / half.Z
			)
			out = if lean.Magnitude > 1e-4 then lean.Unit else mainAxis(-way)
		else
			local near =
				Vector3.new(math.abs(at.X) - half.X, math.abs(at.Y) - half.Y, math.abs(at.Z) - half.Z)
			if near.X >= near.Y and near.X >= near.Z then
				out = Vector3.new(if at.X < 0 then -1 else 1, 0, 0)
				at = Vector3.new(half.X * out.X, at.Y, at.Z)
			elseif near.Y >= near.Z then
				out = Vector3.new(0, if at.Y < 0 then -1 else 1, 0)
				at = Vector3.new(at.X, half.Y * out.Y, at.Z)
			else
				out = Vector3.new(0, 0, if at.Z < 0 then -1 else 1)
				at = Vector3.new(at.X, at.Y, half.Z * out.Z)
			end
		end
	else
		out = mainAxis(-way * Vector3.new(1, 0.2, 1))
		at = out * half
	end
	return GoreShapes.lay(
		at + out * 0.014,
		out,
		if math.abs(out.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
	)
end

--[[ The far side of a part from a point on it, along the way a round went through. ]]
local function throughTo(part: BasePart, offset: Vector3, way: Vector3): Vector3
	local half = skinOf(part)
	local far = math.huge
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local go, from, side = way:Dot(axis), offset:Dot(axis), half:Dot(axis)
		if math.abs(go) > 1e-3 then
			far = math.min(far, ((if go > 0 then side else -side) - from) / go)
		end
	end
	return offset + way * math.clamp(far, 0, half.Magnitude * 2)
end

--[[ The part of a body a hit is drawn on. Not the root, which nobody sees; not a hat, whose
     box is wider than it looks. ]]
local function skinPart(model: Instance, name: string?, offset: Vector3?): (BasePart?, Vector3?)
	local part = if name then model:FindFirstChild(name, true) else nil
	if part and part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
		if part:FindFirstAncestorWhichIsA("Accoutrement") or part.Transparency >= UNSEEN then
			return nil, nil
		end
		return part, offset
	end
	local trunk = model:FindFirstChild("Torso", true) or model:FindFirstChild("UpperTorso", true)
	if not trunk or not trunk:IsA("BasePart") or trunk.Transparency >= UNSEEN then
		return nil, nil
	end
	if part and part:IsA("BasePart") and offset then
		return trunk, trunk.CFrame:PointToObjectSpace(part.CFrame * offset)
	end
	return trunk, nil
end

GoreWounds.partOf = skinPart

-- ── wounds ──────────────────────────────────────────────────────────────────

--[[ A slot for one more mark on this body. A body that has its share gives up its own
     oldest, if that has been there for a while, and never one of somebody else's. ]]
local function woundSlot(model: Instance, at: Vector3): Worn?
	local held, oldest = 0, nil :: Worn?
	for _, slot in wounds.slots do
		local worn = slot :: Worn
		if worn.live and worn.model == model then
			held += 1
			if not oldest or worn.bornAt < oldest.bornAt then
				oldest = worn
			end
		end
	end
	if held >= PER_BODY and oldest then
		if os.clock() - oldest.bornAt < KEEP then
			return nil
		end
		dropWorn(oldest)
	end
	return GorePieces.take(wounds, at)
end

-- Draws a wound over at most `slots` marks. What does not fit is the least of it.
local function mark(model: Instance, part: BasePart, frame: CFrame, rows: { GoreShapes.Row }, slots: number)
	local index = 1
	for _ = 1, slots do
		if index > #rows then
			return
		end
		local worn = woundSlot(model, part.Position)
		if not worn then
			return
		end
		index = dress(worn, model, part, frame, rows, index, #rows)
	end
end

--[[
	One hit on a body, alive or dead: `kind` is GoreConfig.Cause's Wound. `offset` is in the
	struck part's own space, so it is where the round went in however the body has moved
	since. `exit` is how wide it came out at the back, 0 when it did not.
]]
function GoreWounds.hit(
	model: Instance,
	name: string?,
	offset: Vector3?,
	direction: Vector3,
	kind: string,
	size: number,
	count: number,
	exit: number,
	seed: number
)
	if wounds.limit <= 0 or kind == "" then
		return
	end
	local part, at = skinPart(model, name, offset)
	if not part then
		return
	end
	local rng = Random.new(seed)
	local way = part.CFrame:VectorToObjectSpace(direction)
	local frame = onSkin(part, at, way)
	-- Bigger on somebody bigger, though not by all of it: a Tank is hit with the same gun.
	local half = skinOf(part)
	size *= math.clamp(math.sqrt(math.min(half.X, half.Z) * 2), 0.75, 1.7)
	local down = frame:VectorToObjectSpace(part.CFrame:VectorToObjectSpace(-Vector3.yAxis))

	if kind == "Slash" then
		mark(
			model,
			part,
			frame * CFrame.Angles(0, rng:NextNumber(0.5, 1.1) * (if rng:NextNumber() < 0.5 then -1 else 1), 0),
			GoreShapes.slash(math.min(size, half.Y * 1.7)),
			1
		)
		return
	elseif kind == "Throat" then
		-- Level, from side to side under the chin.
		mark(
			model,
			part,
			frame * CFrame.Angles(0, math.rad(90 + rng:NextNumber(-9, 9)), 0),
			GoreShapes.slash(half.X * 1.5),
			1
		)
		return
	elseif kind == "Bruise" then
		mark(model, part, frame, GoreShapes.bruise(rng, size), 1)
		return
	elseif count > 1 then
		-- Two marks' worth: on a phone that is the stain and three of the holes.
		mark(model, part, frame, GoreShapes.pellets(rng, size, count, down), 2)
		return
	end
	mark(model, part, frame, GoreShapes.hole(rng, size, down), 1)
	if exit > 0 and at then
		local back = onSkin(part, throughTo(part, at:Max(-half):Min(half), way), -way)
		mark(
			model,
			part,
			back,
			GoreShapes.hole(
				rng,
				exit,
				back:VectorToObjectSpace(part.CFrame:VectorToObjectSpace(-Vector3.yAxis))
			),
			1
		)
	end
end

-- ── cut ends ────────────────────────────────────────────────────────────────

--[[ What a limb comes off, when the server has not marked it. ]]
local COMES_OFF: { [string]: { string } } = {
	Head = { "Torso", "UpperTorso" },
	["Left Arm"] = { "Torso" },
	["Right Arm"] = { "Torso" },
	["Left Leg"] = { "Torso" },
	["Right Leg"] = { "Torso" },
	LeftUpperArm = { "UpperTorso" },
	RightUpperArm = { "UpperTorso" },
	LeftLowerArm = { "LeftUpperArm" },
	RightLowerArm = { "RightUpperArm" },
	LeftHand = { "LeftLowerArm" },
	RightHand = { "RightLowerArm" },
	LeftUpperLeg = { "LowerTorso" },
	RightUpperLeg = { "LowerTorso" },
	LeftLowerLeg = { "LeftUpperLeg" },
	RightLowerLeg = { "RightUpperLeg" },
	LeftFoot = { "LeftLowerLeg" },
	RightFoot = { "RightLowerLeg" },
	UpperTorso = { "LowerTorso" },
}

-- A frame looking out along one of a part's own axes, and the part's two sizes across it.
local function faceAlong(out: Vector3, at: Vector3, size: Vector3): (CFrame, number, number)
	if math.abs(out.Y) > 0.5 then
		return CFrame.fromMatrix(at, Vector3.xAxis, out, Vector3.zAxis * math.sign(out.Y)), size.X, size.Z
	elseif math.abs(out.X) > 0.5 then
		return CFrame.fromMatrix(at, Vector3.yAxis * -math.sign(out.X), out, Vector3.zAxis), size.Y, size.Z
	end
	return CFrame.fromMatrix(at, Vector3.xAxis, out, Vector3.yAxis * -math.sign(out.Z)), size.X, size.Y
end

--[[ The limb's own end: the bottom of a head, and of anything longer than it is wide the
     end nearer the joint. An R6 shoulder is on the inside of the arm and not at its top,
     so the joint says which end and not which face. ]]
local function limbEnd(limb: BasePart, joint: Vector3?): (CFrame, number, number)
	local half, shape = skinOf(limb)
	if limb.Name == "Head" then
		local frame = faceAlong(-Vector3.yAxis, Vector3.new(0, -half.Y, 0), half * 2)
		local neck = math.min(half.X, half.Z) * (if shape == "Tube" then 1.4 else 1.5)
		return frame, neck, neck
	end
	local axis = Vector3.yAxis
	if limb.Name == "UpperTorso" or limb.Name == "LowerTorso" then
		-- Half a trunk is wider than it is long, and is cut across all the same.
		axis = if joint and joint.Y < 0 then -axis else axis
		return faceAlong(axis, axis * half, half * 2)
	elseif half.X > half.Y * 1.15 and half.X >= half.Z then
		axis = Vector3.xAxis
	elseif half.Z > half.Y * 1.15 and half.Z > half.X then
		axis = Vector3.zAxis
	end
	if joint and joint:Dot(axis) < -0.05 then
		axis = -axis
	end
	return faceAlong(axis, axis * half, half * 2)
end

--[[ Where it came off the trunk. `x` and `z` are how thick the limb is, and the wound is kept
     on the face it is on: a hip's joint is at the very edge of an R6 torso. ]]
local function socket(trunk: BasePart, name: string, joint: CFrame?, x: number, z: number): (CFrame, boolean)
	local half, shape = skinOf(trunk)
	local out: Vector3
	local at: Vector3
	local left = string.sub(name, 1, 4) == "Left"
	if joint then
		out = mainAxis(joint.UpVector)
		at = joint.Position
	elseif name == "Head" or name == "UpperTorso" then
		out, at = Vector3.yAxis, Vector3.zero
	elseif string.find(name, "Upper", 1, true) or string.find(name, " ", 1, true) then
		if string.find(name, "Arm", 1, true) then
			out = if left then -Vector3.xAxis else Vector3.xAxis
			at = Vector3.new(0, half.Y * 0.55, 0)
		else
			out, at = -Vector3.yAxis, Vector3.new(if left then -half.X * 0.5 else half.X * 0.5, 0, 0)
		end
	else
		out, at = -Vector3.yAxis, Vector3.zero
	end
	local frame, wide, deep = faceAlong(out, Vector3.zero, half * 2)
	local flat = frame:PointToObjectSpace(at)
	local across = math.max(wide * 0.5 - x * 0.5, 0)
	local along = math.max(deep * 0.5 - z * 0.5, 0)
	-- A mesh trunk is narrower than its box, and the joint is where its surface is.
	local depth = math.abs(half:Dot(out))
	if joint and shape == "Mesh" then
		depth = math.clamp(at:Dot(out), depth * 0.5, depth)
	end
	return frame * CFrame.new(math.clamp(flat.X, -across, across), depth, math.clamp(flat.Z, -along, along)),
		shape == "Mesh"
end

-- The ragged edge and the threads, round an end that is drawn already.
local function trimStump(stump: Stump)
	local worn = stump.worn
	if not worn or worn.trim or edges.limit <= 0 then
		return
	end
	local trim: Worn? = GorePieces.take(edges, stump.host.Position)
	if trim then
		local rows = GoreShapes.cut(Random.new(stump.seed), stump.shape, 3)
		dress(trim, stump.model, stump.host, stump.frame, rows, GoreShapes.CutRows[2] + 1, #rows)
		trim.owner = worn
		worn.trim = trim
	end
end

local function dressStump(stump: Stump, near: boolean)
	local model, host, frame = stump.model, stump.host, stump.frame
	local worn: Worn? = GorePieces.take(cuts, host.Position)
	if not worn then
		return
	end
	worn.stump = stump
	stump.worn = worn
	local rows = GoreShapes.cut(Random.new(stump.seed), stump.shape, math.min(detail, 2))
	dress(worn, model, host, frame, rows, 1, #rows)
	if near then
		trimStump(stump)
	end
end

local function newStump(
	model: Instance,
	host: BasePart,
	frame: CFrame,
	shape: GoreShapes.Cut,
	seed: number,
	near: boolean
)
	local stump = { model = model, host = host, frame = frame, shape = shape, seed = seed, worn = nil }
	table.insert(stumps, stump)
	dressStump(stump, near)
end

--[[ Gives the nearest end that has no slot the one of the farthest that has, when it is
     nearer by a good deal: with less between them two bodies side by side would go on
     taking it from each other. One at a time, a few times a second, so they are there
     before anybody has walked up to them. The ragged edges, of which there are fewer yet,
     go round in the same way. ]]
local REDRESS_EVERY = 0.06
local REDRESS_NEARER = 4
local REDRESS_WITHIN = 110

local function redress(eye: CFrame)
	local bare, bareAway = nil :: Stump?, math.huge
	local far, farAway = nil :: Worn?, -math.huge
	local plain, plainAway = nil :: Stump?, math.huge
	local fine, fineAway = nil :: Worn?, -math.huge
	for index = #stumps, 1, -1 do
		local stump = stumps[index]
		local host = stump.host
		if stump.model.Parent == nil or host.Parent == nil or host.Transparency >= UNSEEN then
			table.remove(stumps, index)
			continue
		end
		local away = GorePieces.away(host.Position, eye)
		local worn = stump.worn
		if worn then
			if away > farAway then
				far, farAway = worn, away
			end
			if worn.trim then
				if away > fineAway then
					fine, fineAway = worn.trim, away
				end
			elseif away < plainAway then
				plain, plainAway = stump, away
			end
		elseif away < bareAway and host.LocalTransparencyModifier < 1 then
			bare, bareAway = stump, away
		end
	end
	if bare and bareAway < REDRESS_WITHIN then
		if GorePieces.count(cuts) < GorePieces.room(cuts) then
			dressStump(bare, bareAway < EDGE_NEAR)
			return
		elseif far and farAway > bareAway + REDRESS_NEARER then
			dropWorn(far)
			dressStump(bare, bareAway < EDGE_NEAR)
			return
		end
	end
	if plain and plainAway < EDGE_NEAR and edges.limit > 0 then
		if GorePieces.count(edges) >= GorePieces.room(edges) then
			if not fine or fineAway < plainAway + REDRESS_NEARER then
				return
			end
			dropWorn(fine)
		end
		trimStump(plain)
	end
end

-- Every joint the server has marked on a body: the limb's name to its attachments.
local function markedJoints(model: Instance): { [string]: { Attachment } }
	local found: { [string]: { Attachment } } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Attachment") and string.sub(descendant.Name, 1, #JOINT) == JOINT then
			local name = string.sub(descendant.Name, #JOINT + 1)
			found[name] = found[name] or {}
			table.insert(found[name], descendant)
		end
	end
	return found
end

GoreWounds.jointsOf = markedJoints

--[[
	Both ends of one cut. Answers where blood still comes out of the trunk, or nil when
	there is nothing left to draw it on.

	`far` is how far it is from the camera: only the near ones get a ragged edge.
]]
function GoreWounds.cut(
	model: Instance,
	name: string,
	joints: { [string]: { Attachment } },
	torn: boolean,
	seed: number,
	far: number
): Opening?
	local limb = model:FindFirstChild(name, true)
	local limbPart = if limb and limb:IsA("BasePart") then limb else nil
	local trunkPart: BasePart? = nil
	local onLimb: Attachment?, onTrunk: Attachment? = nil, nil
	for _, joint in joints[name] or {} do
		local parent = joint.Parent
		if parent and parent == limbPart then
			onLimb = joint
		elseif parent and parent:IsA("BasePart") then
			onTrunk, trunkPart = joint, parent
		end
	end
	if not trunkPart then
		for _, other in COMES_OFF[name] or {} do
			local found = model:FindFirstChild(other, true)
			if found and found:IsA("BasePart") then
				trunkPart = found
				break
			end
		end
	end

	local near = far < EDGE_NEAR
	local x, z = 0.95, 0.95
	local round = name == "Head"
	if limbPart then
		local frame, wide, deep = limbEnd(limbPart, if onLimb then onLimb.Position else nil)
		x, z = wide * 0.97, deep * 0.97
		if limbPart.Transparency < UNSEEN then
			newStump(model, limbPart, frame, {
				x = x,
				z = z,
				round = round,
				shell = limbPart:IsA("MeshPart"),
				torn = torn,
				skin = limbPart.Color,
			}, seed, near)
		end
	end
	if not trunkPart or trunkPart.Transparency >= UNSEEN then
		return nil
	end
	-- Never wider than the trunk it is on.
	local size = trunkPart.Size
	if round then
		x, z = math.min(x * 1.06, size.X * 0.9), math.min(z, size.Z * 0.9)
	elseif name == "UpperTorso" or name == "LowerTorso" then
		x, z = math.min(x, size.X * 0.97), math.min(z, size.Z * 0.97)
	end
	local frame, shell = socket(trunkPart, name, if onTrunk then onTrunk.CFrame else nil, x, z)
	newStump(model, trunkPart, frame, {
		x = x,
		z = z,
		round = round,
		shell = shell,
		torn = torn,
		skin = trunkPart.Color,
	}, seed + 1, near)
	return { host = trunkPart, at = frame, size = math.min(x, z) }
end

--[[ Where a cut throat bleeds from, for `drip` and the jets: under the chin, in front. ]]
function GoreWounds.throat(model: Instance): Opening?
	local head = model:FindFirstChild("Head", true)
	if not head or not head:IsA("BasePart") or head.Transparency >= UNSEEN then
		return nil
	end
	local half = skinOf(head)
	local at =
		CFrame.fromMatrix(Vector3.new(0, -half.Y * 0.8, -half.Z), Vector3.xAxis, Vector3.new(0, 0.3, -1).Unit)
	return { host = head, at = at, size = half.X }
end

--[[ A skull that did not survive the blow, on this screen: what the head was made of goes,
     and its neck is open. The meat that takes its place is GoreMeat's. ]]
function GoreWounds.burstHead(parts: { any })
	for _, part in parts do
		if typeof(part) ~= "Instance" or not part:IsA("BasePart") then
			continue
		end
		part.Transparency = 1
		for _, thing in part:GetDescendants() do
			if thing:IsA("Decal") then
				thing.Transparency = 1
			elseif
				thing:IsA("ParticleEmitter")
				or thing:IsA("Light")
				or thing:IsA("Fire")
				or thing:IsA("Beam")
			then
				thing.Enabled = false
			end
		end
	end
end

-- ── what drips ──────────────────────────────────────────────────────────────

local DRIP_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local function newDrip(): Drip
	local piece = GorePieces.new(folder, "FL_Drip", true)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Drip"
	emitter.Texture = DRIP_TEXTURE
	emitter.Enabled = false
	emitter.Rate = 9
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Speed = NumberRange.new(0.6, 2)
	emitter.SpreadAngle = Vector2.new(40, 40)
	emitter.Lifetime = NumberRange.new(0.4, 0.7)
	emitter.Size = NumberSequence.new(0.2, 0.13)
	-- Longer the longer it falls: this orientation lays the picture's WIDTH along the way.
	emitter.Squash = NumberSequence.new(-0.6, -1.6)
	emitter.Color = ColorSequence.new(INK.Fresh, INK.Blood)
	emitter.Transparency = NumberSequence.new(0, 0.2)
	emitter.Acceleration = Vector3.new(0, -70, 0)
	emitter.LightEmission = 0
	emitter.LightInfluence = 1
	emitter.Parent = piece.part
	return { piece = piece, emitter = emitter, host = nil, until_ = 0 }
end

local function stopDrip(drip: Drip)
	drip.until_ = 0
	drip.host = nil
	drip.emitter.Enabled = false
	GorePieces.hide(drip.piece)
	if drip.piece.part.Parent == nil then
		-- Gone with a body that fell out of the world, emitter and all.
		local fresh = newDrip()
		drip.piece, drip.emitter = fresh.piece, fresh.emitter
	end
end

--[[ Blood falling out of an open cut for a few seconds. Few at once, and the first to stop
     is the oldest: this is the only thing of all this that keeps an emitter running. ]]
function GoreWounds.drip(opening: Opening)
	if dripCount <= 0 then
		return
	end
	dripCursor = dripCursor % dripCount + 1
	local drip = drips[dripCursor]
	if not drip then
		drip = newDrip()
		drips[dripCursor] = drip
	end
	stopDrip(drip)
	local part = drip.piece.part
	part.Size = Vector3.new(opening.size * 0.5, 0.05, opening.size * 0.5)
	part.CFrame = opening.host.CFrame * opening.at * CFrame.new(0, 0.12, 0)
	GorePieces.wear(drip.piece, opening.host)
	drip.host = opening.host
	drip.until_ = os.clock() + BLOOD.DripSeconds
	drip.emitter.Enabled = true
end

-- ── keeping up with the bodies ──────────────────────────────────────────────

--[[ Every frame: whose body is gone. A welded piece without its host falls, so it is
     caught before it has fallen anywhere. ]]
function GoreWounds.step(now: number)
	for _, ring in RINGS do
		for _, slot in ring.slots do
			local worn = slot :: Worn
			if worn.live then
				local host, model = worn.host, worn.model
				if not host or not model or host.Parent == nil or model.Parent == nil then
					dropWorn(worn)
				end
			end
		end
	end
	for _, drip in drips do
		if drip.until_ > 0 then
			local host = drip.host
			if not host or host.Parent == nil or host.Transparency >= UNSEEN or now >= drip.until_ then
				stopDrip(drip)
			end
		end
	end
end

--[[ Twenty times a second: a body that is hidden hides what is on it. A handheld puts old
     bodies out of the picture (InfectedPoseController), the leaving ones fade
     (GoreLeaving), and in first person a player's own body is not drawn. ]]
function GoreWounds.sweep(now: number)
	for _, ring in RINGS do
		for _, slot in ring.slots do
			local worn = slot :: Worn
			local host = worn.host
			if not worn.live or not host then
				continue
			end
			if host.Transparency >= UNSEEN then
				dropWorn(worn)
				continue
			end
			worn.at = host.Position
			local clear = host.LocalTransparencyModifier
			if clear ~= worn.clear then
				if
					clear >= 1
					and worn.model
					and worn.model:GetAttribute(Attributes.Infected.IsDead) == true
				then
					-- It does not come back, and somebody else can use the slot.
					dropWorn(worn)
					continue
				end
				worn.clear = clear
				for index = 1, worn.used do
					worn.pieces[index].part.LocalTransparencyModifier = clear
				end
			end
			if worn.goingAt > 0 then
				local left = 1 - (now - worn.goingAt) / worn.goingFor
				if left <= 0 then
					dropWorn(worn)
					continue
				end
				for index = 1, worn.used do
					worn.pieces[index].part.Size = worn.full[index] * math.max(left, 0.05)
				end
			end
		end
	end
	local camera = Workspace.CurrentCamera
	-- Nearly always every cut has its slot, and then only a computer has edges to hand round.
	if
		camera
		and now - redressedAt > REDRESS_EVERY
		and (edges.limit > 0 or #stumps > GorePieces.count(cuts))
	then
		redressedAt = now
		redress(camera.CFrame)
	end
end

-- ── taking them away ────────────────────────────────────────────────────────

function GoreWounds.empty()
	table.clear(stumps)
	for _, ring in RINGS do
		GorePieces.empty(ring)
	end
	for _, drip in drips do
		stopDrip(drip)
	end
end

function GoreWounds.counts(): { wounds: number, cuts: number }
	return { wounds = GorePieces.count(wounds), cuts = GorePieces.count(cuts) }
end

--[[ `full` is the GORE setting on FULL. Below it there are no wounds and no bone, and a cut
     end is only dark. ]]
function GoreWounds.setShare(share: number, full: boolean, fineness: number)
	detail = fineness
	bones = full and INK.Bone
	GorePieces.setLimit(wounds, if full then math.max(math.floor(wounds.size * share), 4) else 0)
	GorePieces.setLimit(cuts, math.max(math.floor(cuts.size * share), 4))
	GorePieces.setLimit(edges, if full and fineness > 2 then math.floor(edges.size * share) else 0)
	if not bones then
		for _, slot in cuts.slots do
			local worn = slot :: Worn
			if worn.live and worn.bone > 0 then
				GorePieces.hide(worn.pieces[worn.bone])
				worn.bone = 0
			end
		end
	end
end

function GoreWounds.build(parent: Instance, slots: GoreConfig.Slots)
	folder = parent
	detail = slots.Detail
	bones = INK.Bone
	wounds = GorePieces.ring(slots.Wounds, newWorn(GoreShapes.WoundRows[detail], "FL_Wound"), dropWorn)
	cuts = GorePieces.ring(
		slots.Cuts,
		newWorn(GoreShapes.CutRows[math.min(detail, 2)], "FL_Stump"),
		dropWorn,
		true
	)
	edges = GorePieces.ring(
		slots.Fine,
		newWorn(GoreShapes.CutRows[3] - GoreShapes.CutRows[2], "FL_Stump"),
		dropWorn,
		true
	)
	table.clear(stumps)
	dripCount = slots.Drips
	dripCursor = 0
	table.clear(drips)
	RINGS = { wounds, cuts, edges }
end

function GoreWounds.fill(): boolean
	for _, ring in RINGS do
		if not GorePieces.fill(ring, 1) then
			return false
		end
	end
	if #drips < dripCount then
		table.insert(drips, newDrip())
		return false
	end
	return true
end

return GoreWounds
