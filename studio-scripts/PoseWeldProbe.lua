--!nonstrict
--[[
	PoseWeldProbe — is a survivor's gun in their hand, is their body in one
	piece, and do their hands reach the ledge, on THIS screen?

	Paste into the Roblox Studio COMMAND BAR during a Play session and press
	Enter. Run it twice: once with the command bar set to Server, once set to
	Client (Test tab, "Current: Server" / "Current: Client"). It reads and
	prints; it changes nothing.

	── WHY THIS EXISTS ─────────────────────────────────────────────────────────
	The survivor poses are drawn by each client on its own screen, while the gun
	is welded to the hand by the server. The pictures of alpha61's lineup showed a
	pistol floating beside a helmet and a ridden body torn limb from limb, and
	could not say why, or whether a real teammate had it too. The numbers could.
	The pistol's weld held the wrong place, the same on both sides, and only in
	the lineup; every joint of the ridden body was whole, and only its drawing
	trailed; and a real teammate had neither fault. Run it again whenever the way
	a gun is held or a body is hung has changed.

	── WHAT IT LOOKS AT ────────────────────────────────────────────────────────
	Every stand-in in the pose lineup, every player's own character, and any
	special close enough to a pinned survivor to be holding them. For a real
	survivor use two players: put one down with the Poses switch and run this in
	the OTHER player's client (your own body is never posed on your own screen).

	── WHAT IT PRINTS ──────────────────────────────────────────────────────────
	Each line starts [PoseWeldProbe] SERVER or CLIENT. A real player is always
	printed in full; a stand-in only when something is wrong with it (set ALL to
	true below for every one of them).
	  BODY    its name, state, joint type, and whether the root is anchored
	  SIZES   its upper arm, forearm, hand, chest and head
	  GUN     one line for each hand that holds one: where it is in that hand's
	          own space, how far its grip is from the hand's, which way it points
	          (up or down, and off to a side of where the body faces), and how far
	          it is from where its weld says. The first is the same on the server
	          and on every client, and the two distances are nothing, or something
	          is wrong. (Only a gun has a grip and a barrel to measure: not a kit,
	          not a throwable.)
	  KIT     whether the kit on the back is hidden (a lying body's is, on
	          clients)
	  LEDGE   a hanging body's hands: how far the end of each is above the lip
	          (0.15 is what the poser asks for), how far its arm's near side is
	          off the wall, and the chest's gap. Only a client's are posed: the
	          server's hang down at the sides. A thing of the map's that stands
	          over the lip is named, and is not the lip: the lineup stands
	          wherever you do, so part of it can be in the scenery
	  ROOTS   the assembly root of the body, the hand and the gun
	  ARM     each right-arm joint: kinematic, enabled, its Transform
	  GAPS    the widest gap any body joint opened over two seconds, and which
	          joint. A joint in one piece stays under 0.05 studs
	Then one RESULT line for this side. Nothing wrong reads:
	  RESULT 0 guns off the hand, 0 guns in hanging hands, 0 grips off the lip,
	  0 bodies in pieces, of <n> bodies
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage.Shared.Config
-- The poser's own numbers, so this looks for a wall exactly where it does (wallOf).
local LEDGE = require(Config.SurvivorPoseConfig).Ledge
local HANG_DROP = require(Config.MapConfig).Ledges.HangDrop

-- Print every stand-in's block, not only the ones with something wrong.
local ALL = false

local SIDE = if RunService:IsServer() then "SERVER" else "CLIENT"
local TAG = "[PoseWeldProbe] " .. SIDE
local HANDS = "FL_CarriedHands"
local BACK = "FL_CarriedBack"
local HANGING = "LedgeHanging"
local SAMPLE_SECONDS = 2
local ARM = { "UpperTorso", "RightUpperArm", "RightLowerArm", "RightHand", "Torso", "Right Arm" }
local MEASURED = { "RightUpperArm", "RightLowerArm", "RightHand", "Right Arm", "UpperTorso", "Torso", "Head" }

--[[ What counts as wrong, in studs. The gun's is how far its grip is from the
     hand's, or it from where its own weld puts it; the ledge's are
     pose_previz.py's check 4, a little wider, because a hand here is caught
     mid-sway or half way through a pull-up. ]]
local GUN_OFF = 0.05
local PIECES = 0.05
local HAND_LOW = -0.15
local ARM_GAP = 0.3
local HOLDING_RANGE = 6

-- CarryVisualService's HAND_OFFSET: where a gun sits against the hand's own grip point.
local HAND_OFFSET = CFrame.new(0, 0, -0.25) * CFrame.Angles(0, math.rad(-4), 0)

local function vector(v: Vector3): string
	return string.format("(%.2f, %.2f, %.2f)", v.X, v.Y, v.Z)
end

local function nameOf(part: BasePart?): string
	return if part then part.Name else "none"
end

local function turned(frame: CFrame): string
	local _, angle = frame:ToAxisAngle()
	return string.format("moved %s turned %.0f deg", vector(frame.Position), math.deg(angle))
end

--[[ How far a box reaches from its middle along a unit direction. ]]
local function halfAlong(part: BasePart, axis: Vector3): number
	local frame, size = part.CFrame, part.Size
	return (
		math.abs(frame.XVector:Dot(axis)) * size.X
		+ math.abs(frame.YVector:Dot(axis)) * size.Y
		+ math.abs(frame.ZVector:Dot(axis)) * size.Z
	) / 2
end

local function partNamed(body: Model, ...): BasePart?
	for _, name in { ... } do
		local part = body:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

--[[ Every joint that moves a body part, as { name, gap() }. An accessory's own
     joints and the gun's are left out: only the body can come apart. ]]
local function jointsOf(body: Model): { any }
	local list = {}
	for _, joint in body:GetDescendants() do
		if joint:FindFirstAncestorWhichIsA("Accoutrement") then
			continue
		end
		if joint:IsA("Motor6D") and joint.Part0 and joint.Part1 then
			table.insert(list, {
				name = joint.Name,
				kind = "Motor6D",
				inst = joint,
				gap = function(): number
					local part0, part1 = joint.Part0, joint.Part1
					if not part0 or not part1 then
						return 0
					end
					local a = (part0.CFrame * joint.C0).Position
					local b = (part1.CFrame * joint.C1).Position
					return ((b - a) - (part0.CFrame * joint.C0):VectorToWorldSpace(joint.Transform.Position)).Magnitude
				end,
			})
		elseif joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment1 then
			table.insert(list, {
				name = joint.Name,
				kind = "AnimationConstraint",
				inst = joint,
				gap = function(): number
					local at0, at1 = joint.Attachment0, joint.Attachment1
					if not at0 or not at1 then
						return 0
					end
					local a, b = at0.WorldCFrame, at1.WorldCFrame
					return ((b.Position - a.Position) - a:VectorToWorldSpace(joint.Transform.Position)).Magnitude
				end,
			})
		end
	end
	return list
end

-- A real survivor's state, or the one a stand-in is posing.
local function stateOf(body: Model): string
	local player = Players:GetPlayerFromCharacter(body)
	local state = if player then player:GetAttribute("FL_State") else body:GetAttribute("FL_PoseState")
	return if typeof(state) == "string" then state else "-"
end

local function gunOf(body: Model): BasePart?
	local held = body:FindFirstChild(HANDS)
	if not held then
		return nil
	end
	local primary = if held:IsA("Model") then held.PrimaryPart else nil
	return primary or held:FindFirstChildWhichIsA("BasePart", true)
end

--[[ What holds the gun, as { [limb] = { every joint from that limb to a part of
     it } }. One hand, or both for a pair of pistols, which are a gun each. The
     joints a gun's own parts are held together with are left out. ]]
local function mountsOf(body: Model): { [BasePart]: { any } }
	local held = body:FindFirstChild(HANDS)
	local byLimb: { [BasePart]: { any } } = {}
	for _, joint in (if held then held:GetDescendants() else {}) do
		if joint:IsA("Weld") or joint:IsA("WeldConstraint") then
			local limb, part = joint.Part0, joint.Part1
			if limb and part and not limb:IsDescendantOf(held) then
				byLimb[limb] = byLimb[limb] or {}
				table.insert(byLimb[limb], joint)
			end
		end
	end
	return byLimb
end

--[[ How far the gun is from where its weld puts it, in the hand's own space. A
     WeldConstraint says nowhere where that is, so for one there is no answer. ]]
local function gunOff(mount: any): number?
	local part0, part1 = mount.Part0, mount.Part1
	if not mount:IsA("Weld") or not part0 or not part1 then
		return nil
	end
	local told = mount.C0 * mount.C1:Inverse()
	local drawn = part0.CFrame:ToObjectSpace(part1.CFrame)
	return (drawn.Position - told.Position).Magnitude
end

--[[ How far a gun's own grip is from where the hand should be holding it: what
     the eye sees, whatever the joint says. Worked out as CarryVisualService
     (handGrip, holdPose) and the lineup line one up. A kit or a throwable is held
     by its middle and has no grip point, so for one there is no answer. ]]
local function gripOff(body: Model, limb: BasePart, part: BasePart): number?
	local gun = body:FindFirstChild(HANDS)
	if not gun then
		return nil
	end
	for _, name in { "FL_Left", "FL_Right" } do
		-- A pair is a gun a hand, each with a grip of its own.
		local half = gun:FindFirstChild(name)
		if half and part:IsDescendantOf(half) then
			gun = half
			break
		end
	end
	local at = limb:FindFirstChild("LeftGripAttachment") or limb:FindFirstChild("RightGripAttachment")
	local palm = if at and at:IsA("Attachment") then at.CFrame else CFrame.new(0, -limb.Size.Y / 2, 0)
	for _, item in gun:GetDescendants() do
		local host = item.Parent
		if item:IsA("Attachment") and item.Name == "Grip" and host and host:IsA("BasePart") then
			local held = host.CFrame * item.CFrame
			return (held.Position - (limb.CFrame * palm * HAND_OFFSET).Position).Magnitude
		end
	end
	return nil
end

--[[ Which way a gun points, against the way the body faces. Its handle's front is
     the barrel (PlaceholderFactory ensureRoot). A rifle is held level, so a gun
     well down is a hold gone wrong, and a pair that splays shows it to the side. ]]
local function pointing(part: BasePart, root: BasePart): string
	local way = root.CFrame:VectorToObjectSpace(part.CFrame.LookVector)
	local up = math.deg(math.asin(math.clamp(way.Y, -1, 1)))
	local side = math.deg(math.atan2(way.X, -way.Z))
	return string.format(
		"points %.0f deg %s and %.0f %s",
		math.abs(up),
		if up < 0 then "down" else "up",
		math.abs(side),
		if side < 0 then "left" else "right"
	)
end

--[[ The wall and lip a hanging body faces, found by the poser's own rule and
     numbers (SurvivorPoseFit ledgeFit): from the root, HangDrop under the lip,
     along the way it faces, through whatever a survivor walks through. Nil when
     nothing is there (hanging in the open).

     A top more than LipSearch from where the root says the lip is belongs to
     something standing over the wall. The poser leaves it alone, and so must
     this: it once took any top up to 1.5 over the wall for the lip, and a thing
     of the map's one stud over one stand-in's wall read as a grip 0.85 off. What
     it is comes back as the third answer, for the line to name. ]]
local function wallOf(body: Model, root: BasePart): (Vector3?, Vector3?, string?)
	local ignore: { Instance } = { body }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local lineup = Workspace:FindFirstChild("FL_PoseLineup")
	for _, name in { "Bodies", "Partners" } do
		local folder = lineup and lineup:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.CollisionGroup = "Survivor"
	params.RespectCanCollide = true

	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local lip = root.Position + Vector3.new(0, HANG_DROP, 0)
	local face = Workspace:Raycast(lip - Vector3.new(0, LEDGE.RayTop, 0), look * LEDGE.Ray, params)
	if not face or face.Distance > LEDGE.ShiftMax then
		return nil, nil, nil
	end
	local inward = Vector3.new(-face.Normal.X, 0, -face.Normal.Z)
	local facing = if inward.Magnitude > 1e-3
			and inward.Unit:Dot(look) >= math.cos(math.rad(LEDGE.FaceYawMax))
		then inward.Unit
		else look
	local top = Workspace:Raycast(
		face.Position + facing * LEDGE.LipProbeIn + Vector3.new(0, LEDGE.LipProbeUp, 0),
		Vector3.new(0, -3, 0),
		params
	)
	local height, over = lip.Y, nil
	if top and math.abs(top.Position.Y - lip.Y) <= LEDGE.LipSearch then
		height = top.Position.Y
	elseif top then
		local rise = top.Position.Y - lip.Y
		over = string.format(
			"the map's %s is %.2f %s the lip",
			top.Instance.Name,
			math.abs(rise),
			if rise < 0 then "under" else "over"
		)
	end
	return Vector3.new(face.Position.X, height, face.Position.Z), -facing, over
end

--[[ One hanging body's hands against its lip. Returns the text and whether it
     has lost its grip. Every hang holds on with the right hand; in the last
     seconds the left lets go and flails, so a left hand off the lip on its own
     is said and not counted. ]]
local function ledgeReport(body: Model, root: BasePart): (string, boolean)
	local edge, normal, over = wallOf(body, root)
	if not edge or not normal then
		return "no wall found in front (hanging in the open)", false
	end
	local words, lost = {}, false
	for _, side in { "Right", "Left" } do
		local hand = partNamed(body, side .. "Hand", side .. "LowerArm", side .. " Arm")
		if hand then
			-- A hand holds on by its end, however long it is; so does an arm with none.
			local up = (hand.CFrame * Vector3.new(0, -hand.Size.Y / 2, 0)).Y - edge.Y
			-- The hand's near side, or a thicker forearm's: that is what rests on the wall.
			local gap = math.huge
			for _, part in { hand, partNamed(body, side .. "LowerArm") or hand } do
				gap = math.min(gap, (part.Position - edge):Dot(normal) - halfAlong(part, normal))
			end
			local bad = up < HAND_LOW or gap > ARM_GAP
			local right = side == "Right"
			lost = lost or (bad and right)
			local note = if not bad
				then ""
				elseif right then " (!)"
				else " (let go: right only in the last seconds)"
			table.insert(
				words,
				string.format("%s ends %+.2f above, %.2f off the wall%s", hand.Name, up, gap, note)
			)
		end
	end
	local chest = partNamed(body, "UpperTorso", "Torso")
	if chest then
		table.insert(
			words,
			string.format(
				"chest %.2f off the wall",
				(chest.Position - edge):Dot(normal) - halfAlong(chest, normal)
			)
		)
	end
	if over then
		table.insert(words, over)
	end
	return table.concat(words, "; "), lost
end

--[[ One body, measured: the lines to print and what is wrong with it. ]]
local function examine(body: Model, joints: { any }, widest: { [any]: number }): (any, any)
	local lines, wrong = {}, { gun = 0, hanging = 0, lip = 0, pieces = 0 }
	local function say(...)
		local words = { ... }
		for index = 1, select("#", ...) do
			words[index] = tostring(words[index])
		end
		table.insert(lines, table.concat(words, " "))
	end

	local root = partNamed(body, "HumanoidRootPart")
	local hand = partNamed(body, "RightHand", "Right Arm")
	if not root or not hand then
		say("BODY", body.Name, "has no root or no right hand")
		return lines, wrong
	end
	local state = stateOf(body)
	local kind = if #joints > 0 then joints[1].kind else "no joints"
	say(
		"BODY",
		body.Name,
		"|",
		state,
		"|",
		kind,
		#joints,
		"joints | root anchored",
		root.Anchored,
		"| root at",
		vector(root.Position)
	)

	local sizes = {}
	for _, name in MEASURED do
		local part = partNamed(body, name)
		if part then
			table.insert(sizes, name .. " " .. vector(part.Size))
		end
	end
	say("  SIZES", table.concat(sizes, ", "))

	local gun = gunOf(body)
	if gun then
		local mounts = mountsOf(body)
		for limb, list in mounts do
			--[[ The lineup's own pistol has a joint for every part. Its handle
			     says where it is, so the line reads like a real gun's, and the
			     worst of them how far off. ]]
			local mount, off = list[1], nil
			for _, joint in list do
				if joint.Part1 == gun or joint.Part1.Name == "Handle" then
					mount = joint
				end
				local far = gunOff(joint)
				if far and far > (off or -1) then
					off = far
				end
			end
			local grip = gripOff(body, limb, mount.Part1)
			say(
				"  GUN",
				mount.Part1.Name,
				"in",
				limb.Name,
				turned(limb.CFrame:ToObjectSpace(mount.Part1.CFrame)),
				if grip
					then string.format(
						"| grip %.3f studs from the hand's | %s",
						grip,
						pointing(mount.Part1, root)
					)
					else "| no grip point",
				"| held by a",
				mount.ClassName,
				if off then string.format("%.3f studs from where it says", off) else ""
			)
			if math.max(off or 0, grip or 0) > GUN_OFF then
				wrong.gun += 1
			end
		end
		if next(mounts) == nil then
			wrong.gun = 1
			say("  GUN", gun.Name, "is held by NOTHING")
		end
		if state == HANGING then
			wrong.hanging = 1
			say("  GUN in a hanging hand: it should have been put away")
		end
	else
		say("  GUN none")
	end

	local kit = body:FindFirstChild(BACK)
	local case = kit and kit:FindFirstChildWhichIsA("BasePart", true)
	if case then
		say(
			"  KIT",
			case.Name,
			"Transparency",
			case.Transparency,
			"LocalTransparencyModifier",
			case.LocalTransparencyModifier
		)
	end

	if state == HANGING then
		local text, lost = ledgeReport(body, root)
		say("  LEDGE", text)
		-- The server never poses a body, so there is nothing to hold it to there.
		if lost and SIDE == "CLIENT" and Players.LocalPlayer.Character ~= body then
			wrong.lip = 1
		end
	end

	say(
		"  ROOTS body",
		nameOf(root.AssemblyRootPart),
		"| hand",
		nameOf(hand.AssemblyRootPart),
		"| gun",
		nameOf(if gun then gun.AssemblyRootPart else nil),
		"| parts joined to the hand",
		#hand:GetConnectedParts(true)
	)

	local worst, worstName = 0, "none"
	for _, joint in joints do
		local inst = joint.inst
		local child = if joint.kind == "Motor6D"
			then inst.Part1
			else (inst.Attachment1 and inst.Attachment1.Parent)
		if child and table.find(ARM, child.Name) then
			local kinematic = if joint.kind == "AnimationConstraint" then tostring(inst.IsKinematic) else "-"
			say("  ARM", child.Name, "kinematic", kinematic, "enabled", inst.Enabled, turned(inst.Transform))
		end
		local gap = widest[joint] or 0
		if gap > worst then
			worst, worstName = gap, joint.name
		end
	end
	say("  GAPS widest", string.format("%.2f", worst), "studs at", worstName)
	if worst > PIECES then
		wrong.pieces = 1
	end
	return lines, wrong
end

local bodies: { Model } = {}
local real: { [Model]: boolean } = {}
local lineup = Workspace:FindFirstChild("FL_PoseLineup")
local stand = lineup and lineup:FindFirstChild("Bodies")
for _, body in (if stand then stand:GetChildren() else {}) do
	if body:IsA("Model") then
		table.insert(bodies, body)
	end
end
for _, player in Players:GetPlayers() do
	local body = player.Character
	if body then
		table.insert(bodies, body)
		real[body] = true
		-- Whatever is on a pinned survivor has to stay in one piece too.
		local root = partNamed(body, "HumanoidRootPart")
		local horde = Workspace:FindFirstChild("Infected")
		if root and horde and player:GetAttribute("FL_State") == "Pinned" then
			for _, special in horde:GetChildren() do
				local other = if special:IsA("Model") then partNamed(special, "HumanoidRootPart") else nil
				if other and (other.Position - root.Position).Magnitude < HOLDING_RANGE then
					table.insert(bodies, special)
					real[special] = true
				end
			end
		end
	end
end
if #bodies == 0 then
	print(TAG, "no lineup and nobody has a body: send Poses:Downed first")
	return
end

local joints, widest = {}, {}
for _, body in bodies do
	joints[body] = jointsOf(body)
end
local from = os.clock()
while os.clock() - from < SAMPLE_SECONDS do
	RunService.Heartbeat:Wait()
	for _, body in bodies do
		for _, joint in joints[body] do
			local gap = joint.gap()
			if gap > (widest[joint] or 0) then
				widest[joint] = gap
			end
		end
	end
end

local total = { gun = 0, hanging = 0, lip = 0, pieces = 0 }
for _, body in bodies do
	local lines, wrong = examine(body, joints[body], widest)
	local bad = false
	for key, count in wrong do
		total[key] += count
		bad = bad or count > 0
	end
	if ALL or bad or real[body] then
		for _, line in lines do
			print(TAG, line)
		end
	end
end
print(
	TAG,
	string.format(
		"RESULT %d guns off the hand, %d guns in hanging hands, %d grips off the lip, %d bodies in pieces, of %d bodies",
		total.gun,
		total.hanging,
		total.lip,
		total.pieces,
		#bodies
	)
)
