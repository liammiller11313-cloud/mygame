--!nonstrict
--[[
	ViewmodelArms — the player's own arms, cloned onto a first-person weapon.

	Split out of ViewmodelController, which was at 167 top-level locals against
	Luau's hard limit of 200 per scope. This is the part of it that earns its own
	file rather than the part that was easiest to cut: every function here takes
	what it needs as an argument and returns instances. It reads no module state,
	writes none, and the only thing outside it that it touches is the local
	character it is handed — which is why it could move without anything having
	to be threaded through it. It does not even reach for the local player: every
	one of these takes the character to clone from as an argument.

	What stayed behind is everything that depends on the live viewmodel: which
	weapon is up, where the muzzle is, how the pair is arranged, the per-frame
	solve. Those are one object's state and splitting them would have meant
	passing that object around, which is a bigger file in two pieces rather than
	two smaller files.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModelFacing = require(Shared.Util.ModelFacing)

local ViewmodelArms = {}

-- ── arms ────────────────────────────────────────────────────────────────────

--[[
	First-person arms, cloned from the player's own avatar.

	These are the ACTUAL arm parts off the local character, not stand-ins: the
	same mesh, the same skin tone, the same shirt texture, the same accessories
	if any are welded to them. That is the whole point — a player should see their
	own hands, and a generic pair of blocks in front of a customised avatar reads
	as somebody else's arms.

	They are built as CHILDREN OF THE WEAPON MODEL rather than posed separately.
	That is what makes them cheap: the weapon is already moved once per frame with
	one PivotTo, and anything parented into it inherits every bit of the sway,
	bob, recoil kick and aim transition without a second line of maths. It also
	makes them correct by construction — hands welded to a gun cannot drift off
	it, which is exactly the failure mode of arms driven by their own IK.

	R6 and R15 both work and are handled separately, because they are genuinely
	different problems: R6 has one part per arm, so the whole limb is a single
	rigid piece placed at the grip. R15 has three (upper, lower, hand) and they
	are chained so the arm bends at the elbow.

	The shoulder end runs off the bottom of the frame on purpose. Nobody sees an
	elbow in a first-person shooter, and solving for one costs geometry for
	something the player will never look at.
]]

-- Where the two hands sit on a gun with a stock, as fractions of its own bounding
-- box, so the same numbers land correctly on a machine pistol and on a battle rifle.
local GRIP_BACK = 0.16 -- toward the shooter, along the weapon's length
local GRIP_DROP = 0.34 -- below the bore line: a grip hangs under the receiver
local SUPPORT_FORWARD = 0.28 -- the off hand, forward along the handguard
local SUPPORT_DROP = 0.22

--[[
	The hand of a weapon that has only the one: a melee weapon, a pistol, each gun of
	a pair. Nothing else in the picture holds it, so it closes ROUND the handle (see
	handleOf) and the fractions above do not place it. They put it under the weapon
	by a third of its height, which for the Fire Axe is its head, and behind it: the
	axe hung in the air, and of a pistol's hand an ordinary avatar showed nothing.

	Across is how wide it is drawn, as a share of how far off the weapon is held, so
	it is as big on the screen with a knife as with an axe. These weapons are drawn
	at a third to a half of their size in the world, and an avatar's own hand, a stud
	across, would hide the whole of one behind it. Reach is how much arm there is
	behind the hand, in hands: enough to run off the screen through a whole swing.
]]
local HAND_ACROSS = 0.24
local HAND_REACH = 6.5

--[[ Where the grip of a pistol is when no part of it says so, as shares of the
     whole gun: behind its middle, and under it. ]]
local PISTOL_BACK = 0.33
local PISTOL_DOWN = 0.17

-- Which way each arm runs back toward the camera. The right arm comes in tighter
-- than the left because the shooting hand sits behind the gun while the support
-- hand reaches across for it.
--[[
	Where the two guns of a pair sit, relative to where one gun would.

	SPREAD is sideways, so the two are far enough apart to read as two rather
	than as one gun with a doubling artefact. FORWARD pushes them out past where
	a single pistol sits, because two hands at the same depth crowd the middle of
	the frame and hide what the player is shooting at. CANT is the outward yaw —
	a few degrees each, which is the difference between "two pistols" and "one
	pistol mirrored", and it is what makes the pair look held rather than
	floating.

	Multiplied by the model's own size where that makes sense, so a pair of
	compacts and a pair of hand cannons both end up in frame.
]]

local RIGHT_RUN = Vector3.new(0.42, -0.34, 1.0)
local LEFT_RUN = Vector3.new(-0.58, -0.30, 1.0)

-- Fallback geometry, used only when the character has no arm to clone — which
-- happens for exactly as long as it takes an avatar to load.
local FALLBACK_HAND = Vector3.new(0.30, 0.30, 0.34)
local FALLBACK_THICKNESS = 0.27
local FALLBACK_LENGTH = 1.45
local FALLBACK_SKIN = Color3.fromRGB(198, 158, 122)
local FALLBACK_SLEEVE = Color3.fromRGB(64, 62, 58)

--[[ R15 arm chain, shoulder outward. Cloning the whole chain is what lets the
     arm bend rather than being one rigid stick. ]]
local R15_RIGHT = { "RightUpperArm", "RightLowerArm", "RightHand" }
local R15_LEFT = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }
-- On every part of an arm that is built here: which one it is.
local LEFT_ARM, RIGHT_ARM = "FL_LeftArm", "FL_RightArm"

--[[ Strips a cloned avatar part down to something safe to weld onto a viewmodel:
     no physics, no queries, no scripts that came in on an accessory. ]]
--[[
	Strips a cloned avatar part down to something safe to weld onto a viewmodel.

	THE JOINTS MUST GO FIRST, AND ALL OF THEM.

	Roblox's clone semantics keep references that point OUTSIDE the cloned
	subtree. A limb cloned off a live character therefore arrives still carrying
	joints whose Part0 is the real body — so anchoring the clone anchors the
	whole assembly it is still attached to, and the player's actual avatar floats
	in the air rotating to follow the camera.

	Stripping Motor6D and Weld was not enough: accessories and layered clothing
	attach with WeldConstraint, and the older rigs use Snap and ManualWeld. So
	this removes every JointInstance, every WeldConstraint and every Constraint,
	and only then changes any property.
]]
local function prepareArmPart(part: BasePart)
	for _, descendant in part:GetDescendants() do
		if
			descendant:IsA("JointInstance")
			or descendant:IsA("WeldConstraint")
			or descendant:IsA("Constraint")
			or descendant:IsA("LuaSourceContainer")
			or descendant:IsA("BodyMover")
		then
			descendant:Destroy()
		end
	end

	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
end

--[[ Clones one avatar part by name, or nil when the character has not loaded it
     yet. Everything about the original is kept: mesh, texture, colour, size. ]]
local function cloneAvatarPart(character: Model?, name: string): BasePart?
	if not character then
		return nil
	end
	local source = character:FindFirstChild(name)
	if not source or not source:IsA("BasePart") then
		return nil
	end
	local clone = source:Clone()
	prepareArmPart(clone)
	return clone
end

--[[
	Places one arm.

	`handAt` is where the hand goes, in the weapon's own frame. `run` is the
	direction the rest of the arm travels away from it. The chain is laid out by
	walking outward from the hand, each segment placed end to end, so an R15 arm
	comes out bent at roughly the angle a real one would be.

	With `across` the hand closes ROUND handAt instead of starting there, and the
	arm is drawn small enough for that hand to be so many studs wide.
]]
local function buildAvatarArm(
	built: Model,
	character: Model?,
	origin: CFrame,
	handAt: Vector3,
	run: Vector3,
	chain: { string },
	r6Name: string,
	across: number?
)
	local direction = origin:VectorToWorldSpace(run.Unit)
	local handWorld = origin * CFrame.new(handAt)
	-- Every part of it says whose it is: a reload moves the left one, and a bolt the right (Weapon/Guns/Rig).
	local function join(part: BasePart)
		part:SetAttribute(if chain == R15_LEFT then LEFT_ARM else RIGHT_ARM, true)
		part.Parent = built
	end

	--[[ How a limb lies along the arm. Its own Y is its length, and its -Y the end
	     away from the shoulder: the fingers, on a hand. So -Y points at the weapon,
	     with the thumb's side to the weapon's top. Laid the other way, every hand
	     held its gun by the wrist. ]]
	local function lie(centre: Vector3): CFrame
		return CFrame.lookAt(centre, centre - direction, origin.UpVector) * CFrame.Angles(math.pi / 2, 0, 0)
	end

	-- R15 first: three parts, hand at the weapon, upper arm furthest away.
	local parts: { BasePart } = {}
	for index = #chain, 1, -1 do
		local part = cloneAvatarPart(character, chain[index])
		if part then
			table.insert(parts, part)
		end
	end

	if #parts > 0 then
		local hand = parts[1].Size
		local scale = if across then across / math.max(hand.X, hand.Z, 0.05) else 1
		local cursor = if across then hand.Y * scale * -0.5 else 0
		-- parts[1] is the hand; each subsequent segment is pushed further back
		-- along `direction` by its own length.
		for index, part in parts do
			local length = math.max(part.Size.Y, part.Size.Z, 0.2)
			if across then
				length = part.Size.Y * scale
				if index == #parts then
					length = math.max(length, HAND_REACH * across - cursor)
				end
				part.Size = Vector3.new(part.Size.X * scale, length, part.Size.Z * scale)
			end
			cursor += length * 0.5
			part.CFrame = lie(handWorld.Position + direction * cursor)
			join(part)
			-- To the back of the part itself (a block avatar's hand is a slab a third
			-- as long as it is wide), less a slight overlap, so there is no seam.
			cursor += part.Size.Y * 0.42
		end
		return
	end

	-- R6: one part for the entire arm, placed so its lower end is at the grip.
	local single = cloneAvatarPart(character, r6Name)
	if single then
		local length = math.max(single.Size.Y, 0.4)
		local back = length * 0.42
		if across then
			local scale = across / math.max(single.Size.X, single.Size.Z, 0.05)
			length = math.max(single.Size.Y * scale, HAND_REACH * across)
			back = (length - across) * 0.5 -- its last stretch is the hand
			single.Size = Vector3.new(single.Size.X * scale, length, single.Size.Z * scale)
		end
		single.CFrame = lie(handWorld.Position + direction * back)
		join(single)
		return
	end

	--[[ Nothing to clone. This is the window between spawning and the avatar
	     replicating, and it is short — but a weapon floating with no hands at all
	     during it looks far worse than a plain pair, so one is built. ]]
	local scale = if across then across / FALLBACK_HAND.X else 1
	local length = if across then HAND_REACH * across else FALLBACK_LENGTH
	local hand = Instance.new("Part")
	hand.Name = "FL_Hand"
	hand.Size = FALLBACK_HAND * scale
	hand.Color = FALLBACK_SKIN
	hand.Material = Enum.Material.SmoothPlastic
	prepareArmPart(hand)
	hand.CFrame = handWorld
	join(hand)

	-- From inside the hand's back, and no nearer: its corners came out through the knuckles.
	local mid = handWorld.Position + direction * (length * 0.5 + 0.12 * scale)
	local forearm = Instance.new("Part")
	forearm.Name = "FL_Forearm"
	forearm.Size = Vector3.new(FALLBACK_THICKNESS * scale, FALLBACK_THICKNESS * scale, length)
	forearm.Color = FALLBACK_SLEEVE
	forearm.Material = Enum.Material.Fabric
	prepareArmPart(forearm)
	forearm.CFrame = CFrame.lookAt(mid, mid + direction)
	join(forearm)
end

--[[ The end of a melee weapon that is held, in its own frame: the middle line of the
     parts that reach it, and how far ahead of the very end the hand closes. The arm
     leaves the handle at an angle, so the end of a thick one (the Lead Pipe) came out
     through the wrist unless the hand sits nearer to it. ]]
local function buttOf(
	built: Model,
	origin: CFrame,
	across: number,
	length: number,
	back: number
): (Vector3, number)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in built:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.98 then
			local at, half = origin:ToObjectSpace(part.CFrame), part.Size * 0.5
			local x, y, z = at.XVector * half.X, at.YVector * half.Y, at.ZVector * half.Z
			local reach = Vector3.new(
				math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
				math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
				math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
			)
			if at.Position.Z + reach.Z > back - across * 0.5 then
				low, high = low:Min(at.Position - reach), high:Max(at.Position + reach)
			end
		end
	end
	local thick, ahead = math.min(high.X - low.X, high.Y - low.Y) * 0.5, math.min(across * 0.5, length * 0.15)
	if thick < across * 0.5 then -- thicker than the hand is the box of a whole mesh, which says nothing
		ahead = math.clamp((across * 0.5 - thick * 0.88) / 0.48, 0, ahead)
	end
	return (low + high) * 0.5, ahead
end

--[[
	Where the one hand of a weapon closes, in the weapon's own frame (`origin`: front
	-Z, top +Y). For melee that is round the handle at its butt; for a `pistol`, round
	the grip that hangs from the back of it. `across` is how wide the hand is.

	A Grip somebody put in the model says it. The one the server makes up does not: it
	hangs under the weapon by a share of the height. So it is worked out here, from
	the part called Handle where that is at the butt, and where it is not (the server
	puts one in the middle of a model that came without) from the whole of a pistol,
	and for melee from whatever does reach the butt.
]]
local function handleOf(built: Model, origin: CFrame, across: number, pistol: boolean): Vector3
	for _, descendant in built:GetDescendants() do
		if
			descendant:IsA("Attachment")
			and table.find(ModelFacing.GripNames, descendant.Name)
			and descendant:GetAttribute(ModelFacing.InventedAttribute) ~= true
		then
			return origin:PointToObjectSpace(descendant.WorldPosition)
		end
	end

	local low, high = ModelFacing.extents(built, origin)
	local size, middle = high - low, (low + high) * 0.5
	local handle = built:FindFirstChild("Handle", true)
	if handle and handle:IsA("BasePart") then
		local at = origin:ToObjectSpace(handle.CFrame)
		local deep = handle.Size * Vector3.new(at.XVector.Z, at.YVector.Z, at.ZVector.Z)
		local back = at.Position.Z + (math.abs(deep.X) + math.abs(deep.Y) + math.abs(deep.Z)) * 0.5
		-- A pistol's has to hang as well: the part might be its slide, or all of it.
		local hangs = at.Position.Y < middle.Y - size.Y * 0.05
		if high.Z - back < size.Z * 0.25 and (hangs or not pistol) then
			--[[ One shorter than the hand (a grip that hangs, on the game's own Machete
			     as well) is held by its middle, a longer one at its end. ]]
			local _, ahead = buttOf(built, origin, across, size.Z, back)
			return Vector3.new(at.Position.X, at.Position.Y, math.max(at.Position.Z, back - ahead))
		end
	end
	if pistol then
		return middle + Vector3.new(0, -size.Y * PISTOL_DOWN, size.Z * PISTOL_BACK)
	end
	-- The same butt the server puts its Grip on. What nobody sees is no part of it.
	local butt = ModelFacing.buttOf(built, origin) or Vector3.new(middle.X, middle.Y, high.Z)
	local _, ahead = buttOf(built, origin, across, size.Z, butt.Z)
	return butt - Vector3.new(0, 0, ahead)
end

--[[
	Safety net for the one failure this system can produce that ruins a round.

	Cloning a limb off a LIVE character and anchoring the copy is only safe while
	every joint the copy carries has been removed — Roblox preserves references
	that point outside a cloned subtree, so a surviving joint anchors the real
	body through it, and the player floats in the air rotating to follow the
	camera. prepareArmPart strips every joint type there is, and this checks that
	it worked rather than trusting it.

	Cheap: a handful of parts, once per weapon swap. And it repairs rather than
	just complaining, because a player who cannot walk does not care whose fault
	it was.
]]
local function releaseCharacter(character: Model?)
	if not character then
		return
	end
	--[[ Never the root. The SERVER anchors it on purpose (the spawn hold while a
	     new map streams in, and a ledge hang), and this used to un-anchor it on
	     every weapon swap, freeing the body during the exact window the hold
	     exists for. An arm clone's stray joint anchors the body through a limb,
	     which is what this still catches. ]]
	local root = character:FindFirstChild("HumanoidRootPart")
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part.Anchored and part ~= root then
			part.Anchored = false
			warn(
				string.format(
					"[ViewmodelController] %s was left anchored by an arm clone and has been released. "
						.. "A joint type is getting past prepareArmPart.",
					part:GetFullName()
				)
			)
		end
	end
end

--[[ The offsets the two hands are placed at, in fractions of the weapon's own
     size. Exported because buildArms in ViewmodelController decides WHICH arms a
     weapon gets — a pistol has no support hand, a pair has two grips rather than
     a grip and a forestock — and that decision belongs with the weapon, not with
     the limb-cloning. ]]
ViewmodelArms.GripBack = GRIP_BACK
ViewmodelArms.GripDrop = GRIP_DROP
ViewmodelArms.SupportForward = SUPPORT_FORWARD
ViewmodelArms.SupportDrop = SUPPORT_DROP
ViewmodelArms.RightRun = RIGHT_RUN
ViewmodelArms.LeftRun = LEFT_RUN
ViewmodelArms.RightChain = R15_RIGHT
ViewmodelArms.LeftChain = R15_LEFT
ViewmodelArms.LeftArm = LEFT_ARM
ViewmodelArms.RightArm = RIGHT_ARM
ViewmodelArms.HandAcross = HAND_ACROSS

ViewmodelArms.build = buildAvatarArm
ViewmodelArms.handleOf = handleOf
ViewmodelArms.release = releaseCharacter

return ViewmodelArms
