--!nonstrict
--[[
	PoseSelfTest — the survivor pose solver (PoseRig) run in the engine on real
	rigs, and printed, so scripts/pose_previz.py can prove that its own port of
	the same maths builds the same bodies.

	Paste into the Roblox Studio COMMAND BAR and press Enter: in Edit mode, or in
	Play mode with the command bar set to Server. It keeps nothing: every rig it
	builds or copies waits in one folder far below the map and is destroyed at
	the end.

	── WHY THIS EXISTS ─────────────────────────────────────────────────────────
	The poses are checked and drawn offline by scripts/pose_previz.py, which
	carries its own Python copy of PoseRig's maths. That copy is only worth
	trusting if it gives the bodies the game gives. This script asks the game:
	it solves every pose but the Charger's carry with the real PoseRig, on the
	real default rigs and (in Play mode) on everybody's actual avatar, and
	prints where the body ends up. The previz rebuilds those same rigs from this
	output, solves them itself, and lists every point that disagrees.

	── WHAT IT PRINTS ──────────────────────────────────────────────────────────
	  [PoseSelfTest] StdR15: R15 Motor6D, 15 joints, standHeight <its own>
	      or: [PoseSelfTest] StdR15: refused (<the reason PoseRig gives>)
	      or a warning that the rig could not be built or copied, or that the
	      newer builder failed and the older one built it; each counts as an
	      error in the closing "done:" line
	  POSE_RIG StdR15 {"name":...}            the rig itself, as one JSON line
	  POSE_GOLDEN Downed StdR15 pelvis=(x,y,z) chest=(...) head=(...) handR=(...) footR=(...)
	One POSE_RIG line per rig, then one POSE_GOLDEN line for every pose that
	stands or lies on the floor, for both ledge poses (hung from a lip that is
	worked out, not built: see goldenLedge), and for three test-only probe poses
	(PROBES below). Only the Charger's carry is left to the lineup, since it
	needs a Charger. The points are where that body part ends up,
	relative to the point on the floor under the root, in studs, three
	decimals:
	  pelvis   the hip centre, midway between the two hip joints
	  chest    the UpperTorso's centre (R6: the Torso's)
	  head     the Head's centre
	  handR    the bottom of the RightHand (R6: of the Right Arm)
	  footR    the bottom of the RightFoot (R6: of the Right Leg)

	── WHAT TO DO WITH IT ──────────────────────────────────────────────────────
	Copy the whole Output into a text file and run, from the repo:
	    python3 -I scripts/pose_previz.py --compare <that file>
	It lists every value more than 0.05 studs away from the engine's (none is
	the pass), then runs every pose check on these real rigs.

	── THE RIGS ────────────────────────────────────────────────────────────────
	StdR15 and StdR6 are the engine's standard body: an empty
	HumanoidDescription with BodyTypeScale 0 (the standard R15 shape; the
	description's default leans toward the taller, slimmer type), built by
	Players:CreateHumanoidModelFromDescriptionAsync, or by the older
	CreateHumanoidModelFromDescription where the engine has only that or the
	newer one errors (that error is still printed and counted). They
	are not claimed to be the previz's built-in block tables: the previz
	rebuilds whatever this dumps, so --compare checks the real proportions. In
	Play mode it adds Live_<player> for everybody in the game: a copy of their
	character, with its real joints (Motor6D, or AnimationConstraint under the
	avatar joint upgrade) and real proportions.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TAG = "[PoseSelfTest]"

local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
local utilFolder = sharedFolder and sharedFolder:FindFirstChild("Util")
local configFolder = sharedFolder and sharedFolder:FindFirstChild("Config")
local poseRigModule = utilFolder and utilFolder:FindFirstChild("PoseRig")
local configModule = configFolder and configFolder:FindFirstChild("SurvivorPoseConfig")
local mapModule = configFolder and configFolder:FindFirstChild("MapConfig")
if not poseRigModule or not configModule or not mapModule then
	warn(
		TAG
			.. " ReplicatedStorage.Shared.Util.PoseRig, Shared.Config.SurvivorPoseConfig or Shared.Config.MapConfig is missing: sync with Rojo first."
	)
	return
end
local PoseRig = require(poseRigModule)
local SurvivorPoseConfig = require(configModule)
local HANG_DROP = require(mapModule).Ledges.HangDrop

--[[ Where the rigs wait while they are measured: far below anything a map
     builds and out of every camera. A body's position changes none of the
     printed points (they are measured from its own root), so this is only
     about keeping them out of the way. ]]
local STAGE = CFrame.new(0, -5000, 0)
local SPACING = 12

--[[ The joints an upper-mask pose writes (spec A2). The rest stay with the
     Animator, which the previz shows as the rest pose, so the golden lines
     leave them at rest too. ]]
local UPPER_MASK = {
	R15 = {
		UpperTorso = true,
		Head = true,
		RightUpperArm = true,
		RightLowerArm = true,
		RightHand = true,
		LeftUpperArm = true,
		LeftLowerArm = true,
		LeftHand = true,
	},
	R6 = { Head = true, ["Right Arm"] = true, ["Left Arm"] = true },
}
--[[ The body parts PoseRig poses (spec A3), by rig kind. PoseRig.resolve skips
     a joint driving anything else (a jointed prop, a tail), so the dump does
     too: the previz rebuilds the rig from this dump, and a stray joint that
     shares a name would refuse it ("two joints drive ...") for a reason that
     has nothing to do with the solver. ]]
local BODY_PARTS = {
	R15 = {
		LowerTorso = true,
		UpperTorso = true,
		Head = true,
		RightUpperArm = true,
		RightLowerArm = true,
		RightHand = true,
		LeftUpperArm = true,
		LeftLowerArm = true,
		LeftHand = true,
		RightUpperLeg = true,
		RightLowerLeg = true,
		RightFoot = true,
		LeftUpperLeg = true,
		LeftLowerLeg = true,
		LeftFoot = true,
	},
	R6 = {
		Torso = true,
		Head = true,
		["Right Arm"] = true,
		["Left Arm"] = true,
		["Right Leg"] = true,
		["Left Leg"] = true,
	},
}
--[[ Three test-only poses (never in SurvivorPoseConfig): on the standard rigs no
     configured pose makes the floor fit's limb-dip raise fire (spec A5 step
     3), so a bug in it could not show in --compare. The first two make it fire.
     The third is turned as a slide to the side is, which no pose at rest is.
     scripts/pose_previz.py carries the same three tables (PROBE_POSES). ]]
local PROBES = {
	ProbeLegDown = {
		anchor = "floor",
		mask = "full",
		face = "root",
		pelvis = { 0, 0.6, 0.2 },
		trunk = { 88, 0, 0 },
		hipR = { -88, 0, 0 },
	},
	ProbeLowStand = { anchor = "root", mask = "full", face = "root", pelvis = { 0, 1.3, 0 } },
	ProbeTwist = {
		anchor = "root",
		mask = "full",
		face = "root",
		arms = "holdR",
		twist = 40,
		pelvis = { 0, 1.4, 0.2 },
		trunk = { 30, 0, 0 },
		waist = { -10, 0, 0 },
		shoulderR = { 60, 0, 0 },
		shoulderL = { 20, 0, -30 },
	},
}
local HIPS = { R15 = { "RightUpperLeg", "LeftUpperLeg" }, R6 = { "Right Leg", "Left Leg" } }
local PELVIS = { R15 = "LowerTorso", R6 = "Torso" }
local CHEST = { R15 = "UpperTorso", R6 = "Torso" }
-- A hand or foot is optional on R15 (spec A3); the limb above it stands in.
local HAND = { R15 = { "RightHand", "RightLowerArm" }, R6 = { "Right Arm" } }
local FOOT = { R15 = { "RightFoot", "RightLowerLeg" }, R6 = { "Right Leg" } }

type JointInfo = { child: BasePart, parent: BasePart, c0: CFrame, c1: CFrame, class: string }
type Entry = { name: string, model: Model }

-- The rig kind PoseRig gave, or the Humanoid's own when it refused the rig.
local function kindOf(model: Model, kind: string?): string
	if kind then
		return kind
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.RigType.Name == "R6" then "R6" else "R15"
end

--[[ Every body joint, found the way PoseRig finds them (spec A3): an
     AnimationConstraint checked first (its parts and frames are its
     attachments'), then a Motor6D; nothing inside an accessory, and only
     joints that drive one of the kind's body parts. ]]
local function jointsOf(model: Model, kind: string): { JointInfo }
	local wanted = BODY_PARTS[kind] or BODY_PARTS.R15
	local out = {}
	for _, descendant in model:GetDescendants() do
		if descendant:FindFirstAncestorWhichIsA("Accoutrement") then
			continue
		end
		if descendant:IsA("AnimationConstraint") then
			local a0, a1 = descendant.Attachment0, descendant.Attachment1
			local p0 = a0 and a0.Parent
			local p1 = a1 and a1.Parent
			if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") and wanted[p1.Name] then
				table.insert(out, {
					child = p1,
					parent = p0,
					c0 = a0.CFrame,
					c1 = a1.CFrame,
					class = "AnimationConstraint",
				})
			end
		elseif descendant:IsA("Motor6D") then
			local p0, p1 = descendant.Part0, descendant.Part1
			if p0 and p1 and wanted[p1.Name] then
				table.insert(
					out,
					{ child = p1, parent = p0, c0 = descendant.C0, c1 = descendant.C1, class = "Motor6D" }
				)
			end
		end
	end
	return out
end

--[[ Five decimals: far finer than the 0.05-stud comparison, and it keeps a rig
     to one Output line of a few thousand characters. ]]
local function round5(value: number): number
	return math.round(value * 1e5) / 1e5
end

local function components(frame: CFrame): { number }
	local list = { frame:GetComponents() }
	for index, value in list do
		list[index] = round5(value)
	end
	return list
end

--[[ The POSE_RIG JSON: what the previz needs to rebuild this exact rig. kind
     and jointType are PoseRig's verdict when it resolved the rig; rigType and
     standHeight are the Humanoid's own and SurvivorPoseConfig.standHeight's,
     so the previz can check its port of standHeight too. ]]
local function dumpRig(name: string, model: Model, kind: string?, jointType: string?): string
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local parts = {}
	local joints = {}
	local function addPart(part: BasePart)
		parts[part.Name] = { round5(part.Size.X), round5(part.Size.Y), round5(part.Size.Z) }
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		addPart(root)
	end
	local seenType = nil
	for _, joint in jointsOf(model, kindOf(model, kind)) do
		addPart(joint.child)
		addPart(joint.parent)
		table.insert(joints, {
			child = joint.child.Name,
			parent = joint.parent.Name,
			c0 = components(joint.c0),
			c1 = components(joint.c1),
		})
		seenType = seenType or joint.class
	end
	local rigType = if humanoid then humanoid.RigType.Name else "R15"
	return HttpService:JSONEncode({
		name = name,
		kind = kind or rigType,
		rigType = rigType,
		jointType = jointType or seenType or "none",
		hipHeight = if humanoid then round5(humanoid.HipHeight) else 0,
		standHeight = round5(SurvivorPoseConfig.standHeight(model)),
		parts = parts,
		joints = joints,
	})
end

--[[ The hip centre in the pelvis part's own frame: the midpoint of the two hip
     joints' C0 positions (PoseRig's hipC, spec A4). ]]
local function hipCentre(model: Model, kind: string): Vector3?
	local found = {}
	for _, joint in jointsOf(model, kind) do
		found[joint.child.Name] = joint.c0.Position
	end
	local a, b = found[HIPS[kind][1]], found[HIPS[kind][2]]
	if not a or not b then
		return nil
	end
	return (a + b) / 2
end

local function bodyPart(model: Model, name: string): BasePart?
	local part = model:FindFirstChild(name) or model:FindFirstChild(name, true)
	return if part and part:IsA("BasePart") then part else nil
end

local function bottomOf(world: { [string]: CFrame }, model: Model, names: { string }): Vector3?
	for _, name in names do
		local part = bodyPart(model, name)
		if world[name] and part then
			return (world[name] * CFrame.new(0, -part.Size.Y / 2, 0)).Position
		end
	end
	return nil
end

--[[ A ledge pose on one rig: the root HangDrop under a lip whose face is
     LEDGE_GAP in front of it, facing world -Z, which is where the server hangs
     a survivor and pose_previz.py hangs its own. The steps are
     SurvivorPoseFit's ledgeFit and ledgePose with the rays that find a real
     wall left out, so what --compare checks here is PoseRig's own answer for
     this avatar's arms: how low it hangs, how near the wall, and where its hands
     hold on. ]]
local LEDGE_GAP = 1.2
local function goldenLedge(rig: any, pose: any, late: boolean): { [string]: CFrame }
	local rootCFrame = rig.root.CFrame
	local frame = CFrame.new(rootCFrame.Position + Vector3.new(0, HANG_DROP, -LEDGE_GAP))
	local function shouldersIn(p: any): { [string]: Vector3 }
		local out = PoseRig.shoulders(rig, p, frame, rootCFrame)
		return { R = frame:PointToObjectSpace(out.R), L = frame:PointToObjectSpace(out.L) }
	end
	pose.pelvis = Vector3.zero
	local trunk = PoseRig.fk(rig, PoseRig.solve(rig, pose, frame, rootCFrame), rootCFrame)
	local nearest = PoseRig.lowest(rig, trunk, PoseRig.coreNames(rig), frame.ZVector) - frame.Z
	local hips, grips = PoseRig.ledgeHang(rig, shouldersIn(pose), nearest, 0, false, late)
	pose.pelvis = hips / PoseRig.scale(rig)

	local shoulders = shouldersIn(pose)
	local wanted = if late then { R = grips.R } else grips
	local pole = SurvivorPoseConfig.Ledge
	local overrides = {}
	for side, target in PoseRig.ledgeTargets(rig, shoulders, wanted, PoseRig.scale(rig)) do
		local out = if side == "R" then pole.PoleOut else -pole.PoleOut
		local held = PoseRig.twoBone(
			rig,
			side,
			frame * shoulders[side],
			frame * target,
			Vector3.new(out, 0, pole.PoleBack),
			frame
		)
		for name, turn in held do
			overrides[name] = turn
		end
	end
	return PoseRig.solve(rig, pose, frame, rootCFrame, overrides)
end

--[[ One pose on one rig, solved the way the controller solves a body standing
     on flat ground: compile, the pose frame on the floor under the root facing
     world -Z (yaw 0), the floor fit (lying poses) or the raise-only clamp
     (standing ones), solve, FK; a ledge pose hung as goldenLedge says. Only
     PoseRig's own API is called. ]]
local function goldenLine(rigName: string, model: Model, rig: any, key: string, raw: any): string
	local pose = table.clone(PoseRig.compile(raw, rig.kind))
	if pose.pelvis == nil then
		-- An upper-mask pose names no pelvis: standing, as the previz assumes.
		pose.pelvis = Vector3.new(0, 2, 0)
	end
	local rootCFrame = rig.root.CFrame
	local floorY = rootCFrame.Y - SurvivorPoseConfig.standHeight(model)
	local frame = CFrame.new(rootCFrame.X, floorY, rootCFrame.Z)
	local transforms
	if raw.anchor == "ledge" then
		transforms = table.clone(goldenLedge(rig, pose, raw.arms == "ikR"))
	else
		local fitted = PoseRig.floorFit(rig, pose, frame, rootCFrame, floorY, raw.anchor == "root")
		pose.pelvis = Vector3.new(pose.pelvis.X, fitted, pose.pelvis.Z)
		transforms = table.clone(PoseRig.solve(rig, pose, frame, rootCFrame, nil))
	end
	if raw.mask == "upper" then
		local keep = UPPER_MASK[rig.kind]
		for name in transforms do
			if not keep[name] then
				transforms[name] = CFrame.identity
			end
		end
	end
	local world = PoseRig.fk(rig, transforms, rootCFrame)
	local hip = hipCentre(model, rig.kind)
	local pelvisFrame = world[PELVIS[rig.kind]]
	local points = {
		{ "pelvis", if hip and pelvisFrame then pelvisFrame * hip else nil },
		{ "chest", world[CHEST[rig.kind]] and world[CHEST[rig.kind]].Position },
		{ "head", world.Head and world.Head.Position },
		{ "handR", bottomOf(world, model, HAND[rig.kind]) },
		{ "footR", bottomOf(world, model, FOOT[rig.kind]) },
	}
	local base = Vector3.new(rootCFrame.X, floorY, rootCFrame.Z)
	local fields = {}
	for _, point in points do
		local position = point[2]
		if not position then
			error(point[1] .. " has no part to measure on this rig")
		end
		local p = position - base
		table.insert(fields, string.format("%s=(%.3f,%.3f,%.3f)", point[1], p.X, p.Y, p.Z))
	end
	return string.format("POSE_GOLDEN %s %s %s", key, rigName, table.concat(fields, " "))
end

local function jointCount(rig: any): number
	local count = 0
	for _ in rig.joints or {} do
		count += 1
	end
	return count
end

-- The engine's two names for building a rig from a description, newest first.
local BUILDER_ASYNC = "CreateHumanoidModelFromDescriptionAsync"
local BUILDER_OLD = "CreateHumanoidModelFromDescription"

local function hasBuilder(name: string): boolean
	local ok, value = pcall(function()
		return (Players :: any)[name]
	end)
	return ok and typeof(value) == "function"
end

-- One builder by name; a failure comes back as a reason, never thrown.
local function callBuilder(
	name: string,
	description: HumanoidDescription,
	rigType: Enum.HumanoidRigType
): (Model?, string?)
	local ok, result = pcall(function()
		return (Players :: any)[name](Players, description, rigType)
	end)
	if not ok then
		return nil, tostring(result)
	end
	if typeof(result) ~= "Instance" or not result:IsA("Model") then
		return nil, "no model came back"
	end
	return result, nil
end

--[[ The standard body as R6 or R15: an empty description with BodyTypeScale 0,
     which the docs call the standard R15 body shape (with it at 0,
     ProportionScale does nothing either). Built by the engine's newest name
     for the call first, as PoseLineup builds its rows. If that call errors
     (no avatar service in this session, an HTTP failure) and the engine still
     has the older name, the rig is built by that one instead, so the golden
     lines still come out; the newer call's error is returned as well, for the
     caller to print and count, since it is worth a report on its own. Yields
     while it builds. Returns the model (or nil and why) and that error. ]]
local function buildStandard(rigType: Enum.HumanoidRigType): (Model?, string?, string?)
	local description = Instance.new("HumanoidDescription")
	description.BodyTypeScale = 0
	local asyncError = nil
	if hasBuilder(BUILDER_ASYNC) then
		local model, why = callBuilder(BUILDER_ASYNC, description, rigType)
		if model then
			return model, nil, nil
		end
		asyncError = why
		if not hasBuilder(BUILDER_OLD) then
			return nil, why, asyncError
		end
	end
	local model, why = callBuilder(BUILDER_OLD, description, rigType)
	return model, why, asyncError
end

--[[ A straight copy of a player's character. A character is built
     non-archivable, and Clone() silently leaves out whatever is, so the model
     and everything in it is made archivable for the moment of the copy and put
     back straight after (the same as CutsceneController's copyCharacter). ]]
local function copyCharacter(character: Model): (Model?, string?)
	local changed = {}
	local function allow(instance: Instance)
		-- One by one: an engine-owned object inside a character may refuse.
		if not instance.Archivable and pcall(function()
			instance.Archivable = true
		end) then
			table.insert(changed, instance)
		end
	end
	allow(character)
	for _, descendant in character:GetDescendants() do
		allow(descendant)
	end
	local ok, copy = pcall(character.Clone, character)
	for _, instance in changed do
		pcall(function()
			instance.Archivable = false
		end)
	end
	if not ok then
		return nil, "Clone failed: " .. tostring(copy)
	end
	if not copy then
		return nil, "Clone returned nothing"
	end
	return copy, nil
end

--[[ Out of the way and inert while it is measured: scripts stripped (a copied
     character's own would start running), the root anchored so physics cannot
     drop it in Play mode, and parented under the Workspace so its Humanoid has
     a RootPart to report, which standHeight reads. ]]
local function stage(model: Model, index: number, folder: Folder)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
	model:PivotTo(STAGE * CFrame.new(index * SPACING, 0, 0))
	model.Parent = folder
end

local poseRaw = {}
for key, raw in SurvivorPoseConfig.Poses do
	if raw.anchor ~= "carry" then
		poseRaw[key] = raw
	end
end
for key, raw in PROBES do
	poseRaw[key] = raw
end
local poseKeys = {}
for key in poseRaw do
	table.insert(poseKeys, key)
end
table.sort(poseKeys)

--[[ Every rig that could not be built or copied, and a newer builder that
     failed even where the older one stepped in, counts as an error, so the
     closing line never reads "0 error(s)" over a run that lost a rig. ]]
local goldenCount, errorCount = 0, 0
local entries: { Entry } = {}
for _, spec in { { "StdR15", Enum.HumanoidRigType.R15 }, { "StdR6", Enum.HumanoidRigType.R6 } } do
	local model, why, asyncError = buildStandard(spec[2])
	if model then
		if asyncError then
			errorCount += 1
			warn(
				string.format(
					"%s %s: %s failed (%s); built with %s instead",
					TAG,
					spec[1],
					BUILDER_ASYNC,
					asyncError,
					BUILDER_OLD
				)
			)
		end
		table.insert(entries, { name = spec[1], model = model })
	else
		errorCount += 1
		local before = if asyncError and asyncError ~= why
			then string.format("; before that %s failed: %s", BUILDER_ASYNC, asyncError)
			else ""
		warn(string.format("%s %s: could not be built (%s%s)", TAG, spec[1], tostring(why), before))
	end
end
if RunService:IsRunning() then
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			local copy, why = copyCharacter(character)
			if copy then
				table.insert(entries, { name = "Live_" .. player.Name, model = copy })
			else
				errorCount += 1
				warn(string.format("%s Live_%s: could not be copied (%s)", TAG, player.Name, tostring(why)))
			end
		end
	end
end

local folder = Instance.new("Folder")
folder.Name = "FL_PoseSelfTest"
folder.Parent = Workspace
local ok, failure = pcall(function()
	print(
		string.format("%s %d rig(s), %d pose(s) each (3 of them test-only probes)", TAG, #entries, #poseKeys)
	)
	for index, entry in entries do
		stage(entry.model, index, folder)
		local okResolve, rig, reason = pcall(PoseRig.resolve, entry.model)
		if not okResolve then
			print(string.format("%s %s: resolve errored (%s)", TAG, entry.name, tostring(rig)))
			rig = nil
			errorCount += 1
		elseif not rig then
			print(string.format("%s %s: refused (%s)", TAG, entry.name, tostring(reason)))
		else
			print(
				string.format(
					"%s %s: %s %s, %d joints, standHeight %.3f",
					TAG,
					entry.name,
					tostring(rig.kind),
					tostring(rig.jointType),
					jointCount(rig),
					SurvivorPoseConfig.standHeight(entry.model)
				)
			)
		end
		print(
			"POSE_RIG "
				.. entry.name
				.. " "
				.. dumpRig(entry.name, entry.model, rig and rig.kind, rig and rig.jointType)
		)
		if rig then
			for _, key in poseKeys do
				local okLine, line = pcall(goldenLine, entry.name, entry.model, rig, key, poseRaw[key])
				if okLine then
					print(line)
					goldenCount += 1
				else
					warn(string.format("%s %s %s: %s", TAG, key, entry.name, tostring(line)))
					errorCount += 1
				end
			end
		end
	end
end)

for _, entry in entries do
	entry.model:Destroy()
end
folder:Destroy()

if not ok then
	warn(TAG .. " stopped early: " .. tostring(failure))
	errorCount += 1
end
print(
	string.format(
		"%s done: %d rig(s), %d POSE_GOLDEN line(s), %d error(s). Copy the whole Output into a file and run: "
			.. "python3 -I scripts/pose_previz.py --compare <file>",
		TAG,
		#entries,
		goldenCount,
		errorCount
	)
)
