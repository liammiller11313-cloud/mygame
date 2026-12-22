--!nonstrict
--[[
	ModelFacing — which way a weapon somebody else built is pointing, which side
	of it is the top, and what it is held by.

	── ONE ANSWER, FOR EVERY PLACE THAT DRAWS A GUN ────────────────────────────
	A gun is drawn on its hotbar tile, in its owner's hands and in a teammate's.
	All three pose it on the same assumption: the barrel runs down its own -Z and
	its top is +Y. That is a perfectly reasonable convention and it is not
	enforceable. A gun modelled along X, or upside down, is an ordinary way to
	build one.

	So the assumption is MEASURED, here, by read(), and nowhere else. It used to
	be measured three times. The tile and first person read the artist's model
	from its own pivot; the server read its prepared copy from the Handle it had
	just added, with a different idea of which side was up. In alpha61 one rifle
	was upside down in its owner's hands and a quarter turn over on a teammate,
	and another pointed at its owner on every screen.

	UI/ItemIcon, Weapon/ViewmodelController and PlaceholderFactory now all take
	this answer, WeaponConfig.modelRotation included, and none of them decides
	anything for itself. UI/WeaponPreview, the gun turning in the shop and the
	loadout, takes it too. The server asks before it adds a Handle, welds, names a
	PrimaryPart or scales, because a part the game added says nothing about how
	the artist built the gun.

	── HOW IT DECIDES ──────────────────────────────────────────────────────────
	  1. A HOLD POINT in the model: an attachment called Grip, or one of the
	     three names other kits give the same thing. It carries the barrel, the
	     top and the place of the hand, so nothing else is asked.
	  2. A MUZZLE ATTACHMENT THE ARTIST PLACED. Exact about the barrel, and this
	     game's documented convention: an artist whose gun comes out wrong fixes
	     it by putting one at the end of the barrel. An INVENTED one does not
	     count and must not; see InventedAttribute below for the circle that
	     caused.
	  3. The LONGEST SIDE, pointed away from the part it is held by. A gun is
	     longer than it is wide, and the end furthest from the hand is the end
	     the rounds come out of.
	  4. Otherwise it is taken as built, barrel down -Z.

	The top is the pivot's own +Y, or its +Z for a barrel that runs along Y,
	where there is no +Y left to use.

	── AND WHERE IT IS WRONG, SOMEBODY SAYS SO BY HAND ─────────────────────────
	Two of those are guesses. The biggest part of a rifle can sit nearer its
	muzzle than its stock, and nothing measurable from outside says which side of
	a barrel is the top. WeaponConfig.modelRotation is the correction, and it is
	applied here, on top of the rule, so it turns the gun the same way everywhere
	and exactly once.

	Every modelRotation was written down by looking at what this rule answers for
	that model, on the tester's contact sheet and in the probe's report. Change
	the rule and each of those numbers is about a different starting point, so do
	not improve it without a fresh pass of studio-scripts/GunFacingProbe.lua.

	A model already close to forward is left exactly as its author made it.
	Overruling a deliberate cant is worse than the bug this fixes.
]]

local ModelFacing = {}

--[[ The attachment names an artist might have used for the muzzle, in the order
     they are believed. ]]
ModelFacing.MuzzleNames = table.freeze({ "Muzzle", "MuzzlePoint", "MuzzleAttachment", "FirePoint", "Tip" })

--[[ And for the hold point: this game's own Grip, then the three names other
     kits give the same attachment. ]]
ModelFacing.GripNames = table.freeze({ "Grip", "GripAttachment", "RightGripAttachment", "HandGrip" })

--[[ How far off forward a model has to be before this overrules the artist.
     Thirty-five degrees is well past any deliberate cant and well short of the
     ninety a gun modelled on the wrong axis lands at. ]]
ModelFacing.Tolerance = math.cos(math.rad(35))

--[[ How much longer the longest side has to be than the forward one before it is
     believed to be the barrel. A model 1.05 times as wide as it is long is not
     telling us anything. ]]
local AXIS_MARGIN = 1.3

--[[ How far from the middle, in studs, the part a gun is held by has to be to say
     which end it is at. The combat knife is ONE part, so its hold part is exactly
     in the middle and the sign of the difference is rounding, which a phone and
     the server are free to round differently. Inside this the answer is the axis
     itself, on every machine. ]]
local MIDDLE = 1e-3

--[[
	The attribute an INVENTED muzzle carries, and the reason this module has to
	know about it at all.

	── THE CIRCLE THIS BREAKS ──────────────────────────────────────────────────
	PlaceholderFactory guarantees every weapon a Muzzle, inventing one when the
	art shipped none. For a long time it then asked this module which way the gun
	pointed, and step 2 found that invented attachment and answered "-Z" — which
	is not a measurement, it is the assumption that placed it, handed back. No
	supplied model without an artist's own Muzzle was ever straightened, and
	nothing said so.

	The server asks before it invents anything now, so it can no longer hear its
	own answer. The mark stays because a prepared copy is published where a
	client can read it: only an attachment a PERSON placed is evidence about what
	a person built.
]]
ModelFacing.InventedAttribute = "FL_Invented"

--[[ On a Grip that already has WeaponConfig.modelRotation in it, or is not to have
     it. The server puts it on every Grip it prepares, a grey-box's included, so
     a client reading that copy never turns the gun a second time. ]]
ModelFacing.TurnedAttribute = "FL_ModelRotationApplied"

--[[ What the server calls the two guns of a pair in the copies it prepares. ]]
local PREPARED_HALVES = { "FL_Right", "FL_Left" }

--[[
	What read() answers.

	`frame` is in the world, as the model stands: -Z down the barrel, +Y out of
	the top, modelRotation already in it. It sits at the hold point when the
	model has one and at the middle of its box when it does not.

	`forward` and `up` say the same thing as directions in the model's own pivot,
	for a person to read in the boot report or the probe.
]]
export type Reading = {
	frame: CFrame,
	hold: Attachment?,
	how: string, -- what decided it, in words
	guessed: boolean, -- it went by the longest side
	turned: boolean, -- modelRotation was applied
	forward: Vector3,
	up: Vector3,
}

--[[ One gun of a pair, and the part it is held by. ]]
export type Half = { model: Model, handle: BasePart }

--[[
	A model's own extents, measured in `frame` rather than in world axes.

	GetBoundingBox answers in the pivot's axes and only in those. This walks the
	eight corners of every part through any frame it is given, which is what lets
	a gun be measured along its own barrel once that is known.
]]
function ModelFacing.extents(model: Model, frame: CFrame): (Vector3, Vector3)
	local inverse = frame:Inverse()
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local at = inverse * part.CFrame
			local half = part.Size * 0.5
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local corner = at * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
						low = low:Min(corner)
						high = high:Max(corner)
					end
				end
			end
		end
	end
	return low, high
end

--[[
	A turn from WeaponConfig, as something to multiply a gun's frame by.

	The numbers say what the GUN does where it is held, in degrees: x first,
	which lifts the muzzle, then y, which swings it to the holder's left, then z,
	which rolls its right side up to the top. 0, 0, 180 rolls it over, 0, 180, 0
	swaps its ends, 180, 0, 0 does both.

	The three lines it turns about are the HAND'S (across it, straight up, and
	the way it points), or the picture's, and they stay where they are while the
	gun goes round. So the second of two numbers is not about the gun's own
	sides: after 90, 0, 0 the muzzle points at the sky, and y then spins the gun
	like a top instead of swinging it. studio-scripts/IconSheet.lua shows every
	quarter turn with its numbers, which is the way to find one that needs two.

	NEGATED, and that is not a typo. Every place that draws a gun lines this frame
	up with something (a hand, the camera, a picture), so turning the frame one
	way turns the gun in it the other way. modelRotation and the pictures' own
	iconRotation both come through here, so one number can never mean two things.
]]
function ModelFacing.turn(rotation: any): CFrame
	if typeof(rotation) ~= "Vector3" then
		return CFrame.identity
	end
	return CFrame.Angles(math.rad(-rotation.X), math.rad(-rotation.Y), math.rad(-rotation.Z))
end

--[[ The first attachment by any of `names`, ranked by the list rather than by
     where it sits in the tree, so a Grip deep in the model still beats an alias
     near the top of it. `real` skips the ones this game made up. ]]
local function named(model: Instance, names: { string }, real: boolean?): Attachment?
	local best: Attachment? = nil
	local bestRank = math.huge
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Attachment") then
			local rank = table.find(names, descendant.Name)
			local parent = descendant.Parent
			if
				rank
				and rank < bestRank
				and parent
				and parent:IsA("BasePart")
				and not (real and descendant:GetAttribute(ModelFacing.InventedAttribute) == true)
			then
				best, bestRank = descendant, rank
			end
		end
	end
	return best
end

--[[ What a gun with no hold point is taken to be held by: its PrimaryPart, a part
     called Handle, or simply the biggest thing in it. It only settles which END
     is the muzzle. ]]
local function heldPart(model: Model): BasePart?
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	local handle = model:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		return handle
	end
	local best: BasePart? = nil
	local bestVolume = -1
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local size = descendant.Size
			local volume = size.X * size.Y * size.Z
			if volume > bestVolume then
				best, bestVolume = descendant, volume
			end
		end
	end
	return best
end

--[[
	The barrel in `pivot` space off the artist's own Muzzle, or nil without one.

	Snapped to the box axis it is plainly along. A muzzle sits at the top front of
	the box, above a centre dragged down by grip and magazine, so the raw vector
	tilted every straightened gun nose-down by several degrees. A model authored
	at a genuine diagonal (no axis clearly dominant) keeps the raw reading.
]]
local function fromMuzzle(model: Model, inverse: CFrame, centre: Vector3): Vector3?
	local muzzle = named(model, ModelFacing.MuzzleNames, true)
	if not muzzle then
		return nil
	end
	local delta = (inverse * muzzle.WorldPosition) - centre
	if delta.Magnitude <= 0.05 then
		return nil
	end
	local ax, ay, az = math.abs(delta.X), math.abs(delta.Y), math.abs(delta.Z)
	local biggest = math.max(ax, ay, az)
	if ax + ay + az - biggest >= biggest * 0.6 then
		return delta.Unit
	elseif biggest == az then
		return Vector3.zAxis * math.sign(delta.Z)
	elseif biggest == ax then
		return Vector3.xAxis * math.sign(delta.X)
	end
	return Vector3.yAxis * math.sign(delta.Y)
end

--[[ The barrel in `pivot` space off the shape alone, or nil when the shape says
     nothing: it is already longest along Z, or no side is long enough to argue. ]]
local function fromShape(model: Model, inverse: CFrame, low: Vector3, high: Vector3): Vector3?
	local size = high - low
	local axis, length = Vector3.zAxis, size.Z
	if size.X > length then
		axis, length = Vector3.xAxis, size.X
	end
	if size.Y > length then
		axis, length = Vector3.yAxis, size.Y
	end
	if axis == Vector3.zAxis or length < size.Z * AXIS_MARGIN then
		return nil
	end
	local held = heldPart(model)
	if not held then
		return nil
	end
	local offset = ((inverse * held.CFrame).Position - (low + high) * 0.5):Dot(axis)
	return if offset > MIDDLE then -axis else axis
end

--[[
	Which way `model` points, which side of it is up and what it is held by, with
	`rotation` (its WeaponConfig.modelRotation) on top. Nil for a model with no
	parts in it.

	Give it the model as the ARTIST made it. A copy the server prepared is fine
	too: that carries a Grip with this answer already in it.

	`heldBy` measures the model from that part instead of from its own pivot, and
	only a pair needs it (see halvesOf).
]]
function ModelFacing.read(model: Model, rotation: any, heldBy: BasePart?): Reading?
	local turn = ModelFacing.turn(rotation)
	local pivot = if heldBy then heldBy:GetPivot() else model:GetPivot()
	local inverse = pivot:Inverse()

	local frame: CFrame
	local how: string
	local guessed = false

	local hold = named(model, ModelFacing.GripNames)
	if hold then
		frame, how = hold.WorldCFrame, "its own " .. hold.Name
		if hold:GetAttribute(ModelFacing.TurnedAttribute) == true then
			turn = CFrame.identity
		end
	else
		local low, high = ModelFacing.extents(model, pivot)
		if low.X > high.X then
			return nil
		end
		local centre = (low + high) * 0.5
		local forward = fromMuzzle(model, inverse, centre)
		how = "its own Muzzle"
		if not forward then
			forward = fromShape(model, inverse, low, high)
			guessed = forward ~= nil
			how = if guessed then "its longest side" else "nothing, ASSUMED as built"
		end
		frame = pivot * CFrame.new(centre)
		if forward and forward.Z > -ModelFacing.Tolerance then
			local up = if math.abs(forward.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
			frame *= CFrame.lookAt(Vector3.zero, forward, up)
		end
	end

	local turned = turn ~= CFrame.identity
	if turned then
		frame *= turn
	end
	return {
		frame = frame,
		hold = hold,
		how = how,
		guessed = guessed,
		turned = turned,
		forward = pivot:VectorToObjectSpace(frame.LookVector),
		up = pivot:VectorToObjectSpace(frame.UpVector),
	}
end

--[[
	The two guns of a pair, or nil when the model is not two guns: the halves the
	server named in a copy it prepared, or in the artist's own the first two
	child models with a part called Handle in them, in the order they come.

	── EACH IS READ BY ITSELF, FROM ITS HANDLE ─────────────────────────────────
	A pair has no barrel to measure. It is longest along whichever way the artist
	arranged the two guns, so measured as one thing the dual pistols pointed out
	of the side of their own box. And one half's own pivot is whatever duplicating
	it left behind; its Handle is the part the artist shaped, and it is what both
	hands have always held these by. So: read(half.model, rotation, half.handle).
]]
function ModelFacing.halvesOf(model: Model): { Half }?
	local halves: { Half } = {}
	local function take(child: Instance?)
		local handle = if child and child:IsA("Model") then child:FindFirstChild("Handle", true) else nil
		if handle and handle:IsA("BasePart") then
			table.insert(halves, { model = child :: Model, handle = handle })
		end
	end
	for _, name in PREPARED_HALVES do
		take(model:FindFirstChild(name))
	end
	if #halves < 2 then
		table.clear(halves)
		for _, child in model:GetChildren() do
			take(child)
		end
	end
	return if #halves >= 2 then { halves[1], halves[2] } else nil
end

local AXES = {
	{ "+X", Vector3.xAxis },
	{ "-X", -Vector3.xAxis },
	{ "+Y", Vector3.yAxis },
	{ "-Y", -Vector3.yAxis },
	{ "+Z", Vector3.zAxis },
	{ "-Z", -Vector3.zAxis },
}

--[[ A direction in a model's own pivot, in the fewest words: "-Y", or the three
     numbers when it is on no axis. ]]
function ModelFacing.axisName(direction: Vector3): string
	for _, axis in AXES do
		if direction:Dot(axis[2]) > 0.94 then
			return axis[1]
		end
	end
	return string.format("(%.2f, %.2f, %.2f)", direction.X, direction.Y, direction.Z)
end

return ModelFacing
