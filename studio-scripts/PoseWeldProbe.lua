--!nonstrict
--[[
	PoseWeldProbe — is a survivor's gun still in their hand, and is their body
	still in one piece, on THIS screen?

	Paste into the Roblox Studio COMMAND BAR during a Play session and press
	Enter. Run it twice: once with the command bar set to Server, once set to
	Client (Test tab, "Current: Server" / "Current: Client"). It reads and
	prints; it changes nothing.

	── WHY THIS EXISTS ─────────────────────────────────────────────────────────
	The survivor poses are drawn by each client on its own screen, while the gun
	is welded to the hand by the server. In alpha61's lineup the pistol of a
	downed survivor on the avatar joint upgrade floated two studs from an empty
	hand. Either the weld itself holds the wrong offset (both sides print the
	same wrong number), or the weld is right and this client draws the gun where
	the server's hand is (the two sides print different numbers). Those need
	different fixes, and only the engine can say which it is.

	── WHAT IT LOOKS AT ────────────────────────────────────────────────────────
	Every stand-in in the pose lineup, and every player's own character. For a
	real survivor use two players: put one down with the Poses switch and run
	this in the OTHER player's client.

	── WHAT IT PRINTS ──────────────────────────────────────────────────────────
	One block per body, each line starting [PoseWeldProbe] SERVER or CLIENT:
	  BODY    its name, the joint type, whether the root is anchored
	  GUN     how far the held model is from the hand, and each weld on the
	          hand as the second part's place in the first part's space
	  ROOTS   the assembly root of the body, the arm and the gun
	  ARM     each right-arm joint: kinematic, enabled, its Transform
	  GAPS    the widest gap any body joint opened over two seconds, and which
	          joint. A joint in one piece stays under 0.05 studs.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SIDE = if RunService:IsServer() then "SERVER" else "CLIENT"
local TAG = "[PoseWeldProbe] " .. SIDE
local HANDS = "FL_CarriedHands"
local SAMPLE_SECONDS = 2
local ARM = { "UpperTorso", "RightUpperArm", "RightLowerArm", "RightHand", "Torso", "Right Arm" }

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

local function report(body: Model, joints: { any }, widest: { [any]: number })
	local root = body:FindFirstChild("HumanoidRootPart")
	local hand = body:FindFirstChild("RightHand") or body:FindFirstChild("Right Arm")
	if not root or not hand or not root:IsA("BasePart") or not hand:IsA("BasePart") then
		print(TAG, "BODY", body.Name, "has no root or no right hand")
		return
	end
	local kind = if #joints > 0 then joints[1].kind else "no joints"
	print(
		TAG,
		"BODY",
		body.Name,
		"|",
		kind,
		#joints,
		"joints | root anchored",
		root.Anchored,
		"| root at",
		vector(root.Position)
	)

	local held = body:FindFirstChild(HANDS)
	local gun = held and (if held:IsA("Model") then held.PrimaryPart else nil)
	if held and not gun then
		gun = held:FindFirstChildWhichIsA("BasePart", true)
	end
	if gun then
		print(
			TAG,
			"  GUN",
			gun.Name,
			"is",
			string.format("%.2f", (gun.Position - hand.Position).Magnitude),
			"studs from the hand; in the hand's space",
			vector(hand.CFrame:PointToObjectSpace(gun.Position))
		)
	else
		print(TAG, "  GUN none")
	end
	for _, weld in body:GetDescendants() do
		if weld:IsA("WeldConstraint") and (weld.Part0 == hand or weld.Part1 == hand) then
			local part0, part1 = weld.Part0, weld.Part1
			if part0 and part1 then
				print(
					TAG,
					"  GUN weld",
					part0.Name,
					"->",
					part1.Name,
					"active",
					weld.Active,
					turned(part0.CFrame:ToObjectSpace(part1.CFrame))
				)
				break
			end
		end
	end
	print(
		TAG,
		"  ROOTS body",
		nameOf(root.AssemblyRootPart),
		"| hand",
		nameOf(hand.AssemblyRootPart),
		"| gun",
		nameOf(if gun then gun.AssemblyRootPart else nil),
		"| parts joined to the hand",
		#hand:GetConnectedParts(true)
	)

	for _, joint in joints do
		local inst = joint.inst
		local child = if joint.kind == "Motor6D"
			then inst.Part1
			else (inst.Attachment1 and inst.Attachment1.Parent)
		if child and table.find(ARM, child.Name) then
			local kinematic = if joint.kind == "AnimationConstraint" then tostring(inst.IsKinematic) else "-"
			print(
				TAG,
				"  ARM",
				child.Name,
				"kinematic",
				kinematic,
				"enabled",
				inst.Enabled,
				turned(inst.Transform)
			)
		end
	end

	local worst, worstName = 0, "none"
	for _, joint in joints do
		local gap = widest[joint] or 0
		if gap > worst then
			worst, worstName = gap, joint.name
		end
	end
	print(TAG, "  GAPS widest", string.format("%.2f", worst), "studs at", worstName)
end

local bodies: { Model } = {}
local lineup = Workspace:FindFirstChild("FL_PoseLineup")
local stand = lineup and lineup:FindFirstChild("Bodies")
for _, body in (if stand then stand:GetChildren() else {}) do
	if body:IsA("Model") then
		table.insert(bodies, body)
	end
end
for _, player in Players:GetPlayers() do
	if player.Character then
		table.insert(bodies, player.Character)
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
for _, body in bodies do
	report(body, joints[body], widest)
end
print(TAG, "done:", #bodies, "bodies")
