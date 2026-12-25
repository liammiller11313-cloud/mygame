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

	── A BLADE IS THE OTHER WAY ROUND ──────────────────────────────────────────
	What a gun is held by, when nothing says, is the biggest part in it. The
	biggest part of a machete is the blade, and held by that it points at whoever
	holds it. So for a melee weapon without a Grip or a Muzzle step 3 asks two other
	things: which part is NAMED for the hand, and else which end the blade or the head
	is at, and points it there. That works for one built along Z too, where a gun is
	taken as built. A mark that says nothing about the hand (a PrimaryPart that is the
	blade, a Handle as long as the weapon) only counts where the shape does not either.

	And a blade that lies flat, like a tray, is stood on its edge, whatever it was
	marked with. A person who wrote a modelRotation for it has settled that, 0, 0, 0
	included. See onEdge. The bat and the pipe are round, and are never rolled.

	Both are for the class Melee and nothing else, and not for the Classic Sword,
	which Roblox holds: isMelee says which weapons they are for, and every caller
	hands that to read.

	── AND WHERE IT IS WRONG, SOMEBODY SAYS SO BY HAND ─────────────────────────
	Two of those are guesses. The biggest part of a rifle can sit nearer its
	muzzle than its stock, and nothing measurable from outside says which side of
	a barrel is the top. WeaponConfig.modelRotation is the correction, and it is
	applied here, on top of the rule, so it turns the gun the same way everywhere
	and exactly once.

	Every modelRotation was written down by looking at what this rule answers for
	that model, on the tester's contact sheet and in the probe's report. Change
	the rule and each of those numbers is about a different starting point, so do
	not improve it without a fresh pass of studio-scripts/GunFacingProbe.lua. (The
	rule for a blade came later, and could: the one melee weapon with a number, the
	Fire Axe, is built along Y and comes out the same by both.)

	A model already close to forward is left exactly as its author made it.
	Overruling a deliberate cant is worse than the bug this fixes.
]]

local SmithPieces = require(script.Parent.SmithPieces)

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

--[[ On the Grip the server gives a blade it stood on its edge: that turn, as
     modelRotation would say it. It is in the copy already. Only
     studio-scripts/IconSheet.lua needs it, whose numbers are for a weapon that
     somebody turns by hand, and those are not stood on their edge as well. ]]
ModelFacing.EdgeAttribute = "FL_StoodOnEdge"

--[[ What the server calls the two guns of a pair in the copies it prepares. ]]
local PREPARED_HALVES = { "FL_Right", "FL_Left" }

--[[ A part of a melee weapon with one of these in its name is what the hand goes
     round. The last finds an axe's Shaft too. ]]
local HOLD_WORDS = { "handle", "grip", "hilt", "haft" }

--[[ The melee weapons that are round. They have no edge to stand on, so nothing rolls
     them, whatever they are made of: isMelee says "round" for these. ]]
local ROUND = { BaseballBat = true, LeadPipe = true }

--[[ How many times wider than thick a melee weapon has to be to be plainly a blade.
     The second is for one that nobody marked, or with a single part to see. A whole
     machete in one mesh has a box as thick as its handle, which is seldom that flat. ]]
local FLAT = 2.5
local FLAT_BARE = 1.3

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
	guessed: boolean, -- it was turned by its longest side
	turned: boolean, -- modelRotation was applied
	blade: boolean, -- nothing in this melee weapon is marked for the hand
	edge: Vector3?, -- the turn that stood it on its edge, as modelRotation says one
	forward: Vector3,
	up: Vector3,
}

--[[ One gun of a pair, and the part it is held by. ]]
export type Half = { model: Model, handle: BasePart }

local function boxOf(part: BasePart, inverse: CFrame): (Vector3, Vector3)
	local at = inverse * part.CFrame
	local half = part.Size * 0.5
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local corner = at * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
				low = low:Min(corner)
				high = high:Max(corner)
			end
		end
	end
	return low, high
end

--[[
	A model's own extents, measured in `frame` rather than in world axes, or those of
	the parts `only` picks out of it.

	GetBoundingBox answers in the pivot's axes and only in those. This walks the
	eight corners of every part through any frame it is given, which is what lets
	a gun be measured along its own barrel once that is known.
]]
function ModelFacing.extents(
	model: Model,
	frame: CFrame,
	only: ((part: BasePart) -> boolean)?
): (Vector3, Vector3)
	local inverse = frame:Inverse()
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (not only or only(part)) then
			local partLow, partHigh = boxOf(part, inverse)
			low, high = low:Min(partLow), high:Max(partHigh)
		end
	end
	return low, high
end

--[[ Whether a part is the gun's own, and not something put on it at the workbench. How large a gun is
     drawn and where its middle is go by the gun alone: with its suppressor counted in, a pistol came
     out a third smaller for having one. For `extents`. ]]
function ModelFacing.isOwn(part: BasePart): boolean
	return part:GetAttribute(SmithPieces.Mark) == nil
end

-- The box of a gun without what was put on it, in the same axes as GetBoundingBox, which it is for a plain one.
function ModelFacing.ownBox(model: Model): (CFrame, Vector3)
	local box, size = model:GetBoundingBox()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and not ModelFacing.isOwn(part) then
			local axes = box.Rotation
			local low, high = ModelFacing.extents(model, axes, ModelFacing.isOwn)
			return axes * CFrame.new((low + high) * 0.5), high - low
		end
	end
	return box, size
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

--[[ What a weapon with no hold point is marked as held by: its PrimaryPart, or a
     part called Handle. It only settles which END is the muzzle. ]]
local function markedPart(model: Model): BasePart?
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	local handle = model:FindFirstChild("Handle")
	return if handle and handle:IsA("BasePart") then handle else nil
end

--[[ And what a gun without either is taken to be held by: the biggest thing in it. ]]
local function biggestPart(model: Model): BasePart?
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

-- ── blades ──────────────────────────────────────────────────────────────────

--[[ Whether the rules for a blade are for this weapon. Not for one Roblox holds: its
     picture has a turn of its own (iconRotation), read off the answer without them. ]]
function ModelFacing.isMelee(definition: any): boolean | string
	if definition == nil or definition.class ~= "Melee" or definition.nativeTool == true then
		return false
	end
	return if ROUND[definition.id] then "round" else true
end

local function isSeen(part: BasePart): boolean
	return part.Transparency < 0.98
end

local function seenCount(model: Model): number
	local count = 0
	for _, part in model:GetDescendants() do
		count += if part:IsA("BasePart") and isSeen(part) then 1 else 0
	end
	return count
end

local function isForHand(part: BasePart): boolean
	local name = string.lower(part.Name)
	for _, word in HOLD_WORDS do
		if string.find(name, word, 1, true) then
			return true
		end
	end
	return false
end

--[[
	How much a part says about where the blade is, or the head.

	Not its size. The grip of a real machete is ten times as thick as the blade and
	holds more than all of it, and the haft of an axe is bigger than the head. A
	blade is BROAD AND THIN, so a part counts for its broadest face, squared, and
	for more the thinner it is. Tried on 24,000 made-up machetes, knives, swords,
	axes, hammers and bats, that puts the hand on the wrong end of one in fifty.
	Taking the biggest part for the blade does it to more than one in three.
]]
local function broadness(part: BasePart): number
	local size = part.Size
	local thin = math.max(math.min(size.X, size.Y, size.Z), 1e-3)
	local face = size.X * size.Y * size.Z / thin
	return face * face / math.sqrt(thin)
end

--[[ The part taken for the blade, or the head: the broadest there is to see. ]]
local function broadestPart(model: Model): BasePart?
	local best: BasePart? = nil
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and isSeen(part) and (not best or broadness(part) > broadness(best)) then
			best = part
		end
	end
	return best
end

--[[
	Which half of a flat weapon the hand is in when its broadest part runs the whole
	length: 1 for the half along `axis`, -1 for the other, 0 when nothing says.

	A real blade goes on under its grip, and a machete can be one mesh with a guard or
	a rivet beside it. That part is in the middle of the box and says nothing about
	the ends, so what is thicker than it does: that goes round the handle. Not when
	something is a good deal wider as well. Then the long part is the haft of an axe.
	A guard is wide too, but it is short.
]]
local function wrappedHalf(
	model: Model,
	pivot: CFrame,
	axis: Vector3,
	middle: Vector3,
	length: number
): number
	local blade = broadestPart(model)
	if not blade then
		return 0
	end
	local inverse = pivot:Inverse()
	local low, high = boxOf(blade, inverse)
	local size, centre = high - low, (low + high) * 0.5
	local thin = if axis == Vector3.xAxis then Vector3.yAxis else Vector3.xAxis
	local wide = Vector3.one - axis - thin
	if size:Dot(thin) > size:Dot(wide) then
		thin, wide = wide, thin
	end
	if size:Dot(axis) < length * 0.9 or size:Dot(wide) < size:Dot(thin) * 1.5 then
		return 0
	end
	local ahead, behind = 0, 0 -- how thick the rest is in either half, across the blade
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= blade and isSeen(part) then
			local partLow, partHigh = boxOf(part, inverse)
			local across = partHigh - partLow
			if across:Dot(wide) > size:Dot(wide) * 1.3 and across:Dot(axis) > length * 0.08 then
				return 0
			end
			local out = math.max((partHigh - centre):Dot(thin), (centre - partLow):Dot(thin)) * 2
			if ((partLow + partHigh) * 0.5 - middle):Dot(axis) > 0 then
				ahead = math.max(ahead, out)
			else
				behind = math.max(behind, out)
			end
		end
	end
	if math.max(ahead, behind) < size:Dot(thin) * 1.08 or math.abs(ahead - behind) < MIDDLE then
		return 0
	end
	return if ahead > behind then 1 else -1
end

--[[ Where the parts `wanted` picks are in `frame`, all taken together, each counting
     for its broadness. Nil when it picks none. ]]
local function middleOf(
	model: Model,
	frame: CFrame,
	wanted: (part: BasePart, at: Vector3) -> boolean
): Vector3?
	local sum, total = Vector3.zero, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local at = frame:PointToObjectSpace(part.CFrame.Position)
			if wanted(part, at) then
				local weight = broadness(part)
				sum += at * weight
				total += weight
			end
		end
	end
	return if total > 0 then sum / total else nil
end

--[[ How far along `axis` from the middle of a melee weapon's box the hand is, and
     what says so. 0 and nothing for a weapon that is all one part. ]]
local function handOnBlade(
	model: Model,
	pivot: CFrame,
	axis: Vector3,
	middle: Vector3,
	length: number
): (number, string?)
	--[[ By name, unless the part is about in the middle. That is a haft, nearly as
	     long as the whole axe, and it says nothing about which end the hand is at. ]]
	local named = middleOf(model, pivot, isForHand)
	local offset = if named then (named - middle):Dot(axis) else 0
	if math.abs(offset) > length * 0.1 + MIDDLE then
		return offset, "held by the part named for it"
	end
	local half = wrappedHalf(model, pivot, axis, middle, length)
	if half ~= 0 then
		return half * length * 0.5, "held at the end its grip is on"
	end
	local broad = middleOf(model, pivot, isSeen)
	offset = if broad then (middle - broad):Dot(axis) else 0
	return offset, if math.abs(offset) > MIDDLE then "held at the other end from its blade" else nil
end

--[[
	The turn that stands a blade on its edge, written the way modelRotation is, or
	nil when it needs none. `frame` is the way it lies: front -Z, top +Y.

	It lies flat when it is plainly wider than it is tall, `enough` times: all of it (an
	axe, whose haft and head are each as thick as they are wide) or its broadest part
	alone (a machete, whose guard and grip are thick).

	Its top is the side the handle is on. A machete's handle runs along the back of
	the blade and an axe's haft behind the bit, so that puts the cutting edge down.
	Where the handle is in the middle, or the weapon is all one part, the right side
	goes up: 0, 0, 90, as somebody wrote down for the Fire Axe.

	`ours` is for one whose top is this file's guess and not its artist's. That is
	turned over too, when it stands on its edge with the handle plainly at the bottom.
]]
local function onEdge(model: Model, frame: CFrame, ours: boolean, enough: number): Vector3?
	local low, high = ModelFacing.extents(model, frame, isSeen)
	local blade = broadestPart(model)
	if not blade then
		return nil
	end
	local bladeLow, bladeHigh = boxOf(blade, frame:Inverse())
	local all, alone = high - low, bladeHigh - bladeLow
	-- With a hair to spare, or 0.75 by 0.3 is flat on one machine and not on the next.
	local flat = all.X > all.Y * enough - MIDDLE or alone.X > alone.Y * enough - MIDDLE
	local upright = all.Y > all.X * enough - MIDDLE or alone.Y > alone.X * enough - MIDDLE

	local middle = (low.Z + high.Z) * 0.5
	-- One that runs on under its grip is as much behind the middle as ahead of it.
	local through = wrappedHalf(model, frame, Vector3.zAxis, (low + high) * 0.5, all.Z) ~= 0
	local function isBehind(part: BasePart, at: Vector3): boolean
		return isForHand(part)
			or (isSeen(part) and at.Z > middle - MIDDLE and not (through and part == blade))
	end
	local hand = middleOf(model, frame, isBehind)
	local rest = middleOf(model, frame, function(part: BasePart, at: Vector3): boolean
		return isSeen(part) and not isBehind(part, at)
	end)
	local lean = if hand and rest then hand - rest else Vector3.zero
	if flat then
		return Vector3.new(0, 0, if lean.X < -MIDDLE then -90 else 90)
	elseif ours and upright and lean.Y < -all.Y * 0.05 - MIDDLE then
		return Vector3.new(0, 0, 180)
	end
	return nil
end

--[[
	The butt of a melee weapon in `frame`: as far back as anything one can see in it
	reaches, in the middle of what does. The handle runs forward from there, and it
	is not in the middle of the box: a blade hangs down from it, and an axe's head
	stands out to one side. Nil for a weapon with nothing to see.
]]
function ModelFacing.buttOf(model: Model, frame: CFrame): Vector3?
	local low, high = ModelFacing.extents(model, frame, isSeen)
	if low.X > high.X then
		return nil
	end
	local inverse = frame:Inverse()
	local near = high.Z - (high.Z - low.Z) * 0.02
	local buttLow, buttHigh = ModelFacing.extents(model, frame, function(part: BasePart): boolean
		local _, back = boxOf(part, inverse)
		return isSeen(part) and back.Z >= near
	end)
	return Vector3.new((buttLow.X + buttHigh.X) * 0.5, (buttLow.Y + buttHigh.Y) * 0.5, high.Z)
end

-- ── the end of the barrel ───────────────────────────────────────────────────

--[[ What a barrel is called, and what is screwed onto the end of one. "cano" is
     Portuguese for it, and one of the owner's guns says so. ]]
local BORE_WORDS =
	{ "muzzle", "barrel", "cano", "suppressor", "silencer", "compensator", "flashhider", "brake" }

--[[ How far behind the front of a gun something may end and still be at its end, as a
     share of its length: anything, and something that is called a barrel. ]]
local BORE_NEAR = 0.04
local BORE_NEAR_NAMED = 0.25

--[[ Taller than this share of the gun and it is not a barrel but the gun, or most of
     it, in one piece: the middle of that is somewhere over the trigger. ]]
local BORE_TALL = 0.62

--[[ Then nothing says where the barrel is, except that guns are alike. In the tester's
     list of forty models it is this far under the top, as a share of the height,
     give or take a tenth: over it are the sights, under it all the rest. ]]
local BORE_HIGH = 0.26

--[[
	The end of a gun's barrel in `frame` (-Z down the barrel, +Y out of the top), for
	a model whose artist did not mark it with a Muzzle. Nil for one with no parts.

	It was the middle of the gun's front, measured on the whole box, and none of the
	owner's guns has a Muzzle. A gun hangs down from its barrel, by its grip and its
	magazine, so the middle of the UMP's box is half a stud under the barrel and every
	flash and every shot came out there.

	So: of the parts that reach the front, the one most like the end of a barrel, which
	is as wide as it is tall. A front sight is as near, and thin. Then forward along
	that line to whatever is furthest out on it, a suppressor for one.
]]
function ModelFacing.bore(model: Model, frame: CFrame): Vector3?
	local low, high = ModelFacing.extents(model, frame, isSeen)
	if low.X > high.X then
		low, high = ModelFacing.extents(model, frame)
		if low.X > high.X then
			return nil
		end
	end
	local length, height = high.Z - low.Z, high.Y - low.Y
	local inverse = frame:Inverse()

	local boxes: { { low: Vector3, high: Vector3 } } = {}
	local at: Vector3? = nil
	local best = -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and isSeen(part) then
			local partLow, partHigh = boxOf(part, inverse)
			table.insert(boxes, { low = partLow, high = partHigh })
			local name = string.lower(part.Name)
			local called = false
			for _, word in BORE_WORDS do
				called = called or string.find(name, word, 1, true) ~= nil
			end
			local reach = length * (if called then BORE_NEAR_NAMED else BORE_NEAR) + MIDDLE
			local behind = partLow.Z - low.Z
			local wide, tall = partHigh.X - partLow.X, partHigh.Y - partLow.Y
			if behind <= reach and tall <= height * BORE_TALL + MIDDLE then
				local middle = (partLow + partHigh) * 0.5
				local round = math.min(wide, tall) / math.max(wide, tall, MIDDLE)
				-- Of two alike the higher one: a tube of shells or a bipod's leg runs under the barrel.
				local score = round
					+ (if called then 0.5 else 0)
					- 0.5 * behind / reach
					+ 0.2 * (middle.Y - low.Y) / math.max(height, MIDDLE)
				if score > best then
					best, at = score, Vector3.new(middle.X, middle.Y, partLow.Z)
				end
			end
		end
	end
	if not at then
		return Vector3.new((low.X + high.X) * 0.5, high.Y - height * BORE_HIGH, low.Z)
	end

	local front = at.Z
	for _, box in boxes do
		if at.X >= box.low.X and at.X <= box.high.X and at.Y >= box.low.Y and at.Y <= box.high.Y then
			front = math.min(front, box.low.Z)
		end
	end
	return Vector3.new(at.X, at.Y, front)
end

-- ── the answer ──────────────────────────────────────────────────────────────

--[[ The barrel in `pivot` space off the shape alone, or nil when the shape says
     nothing: it is already longest along Z, or no side is long enough to argue.
     And, for a blade, what says which end it is held by. ]]
local function fromShape(
	model: Model,
	pivot: CFrame,
	low: Vector3,
	high: Vector3,
	melee: boolean,
	edged: boolean
): (Vector3?, string?)
	local size = high - low
	local axis, length = Vector3.zAxis, size.Z
	if size.X > length then
		axis, length = Vector3.xAxis, size.X
	end
	if size.Y > length then
		axis, length = Vector3.yAxis, size.Y
	end
	if axis ~= Vector3.zAxis and length < size.Z * AXIS_MARGIN then
		return nil
	end
	local middle = (low + high) * 0.5
	local held = markedPart(model) or (if melee then nil else biggestPart(model))
	local offset, by = 0, nil
	if held then
		offset = ((pivot:Inverse() * held.CFrame).Position - middle):Dot(axis)
	end
	--[[ On a blade only a mark that is named for the hand and plainly at one end settles
	     it. The bat and the pipe were marked before there was a rule for a blade, and
	     are held as they were. ]]
	local settled = held and (not edged or isForHand(held) and math.abs(offset) > length * 0.1)
	if melee and not settled then
		local shown, how = handOnBlade(model, pivot, axis, middle, length)
		if not held or math.abs(shown) > length * 0.05 then
			offset, by, held = shown, how, nil
		end
	end
	-- Built along Z it is left as it is, but for a blade with its handle plainly in front.
	if axis == Vector3.zAxis then
		local plain = if held then edged and offset < -length * 0.1 else math.abs(offset) > MIDDLE
		if not (melee and plain) then
			return nil
		end
	end
	return if offset > MIDDLE then -axis else axis, by
end

--[[
	Which way `model` points, which side of it is up and what it is held by, with
	`rotation` (its WeaponConfig.modelRotation) on top. Nil for a model with no
	parts in it.

	Give it the model as the ARTIST made it. A copy the server prepared is fine
	too: that carries a Grip with this answer already in it.

	`heldBy` measures the model from that part instead of from its own pivot, and
	only a pair needs it (see halvesOf). `melee` is isMelee's answer for the weapon,
	and has to come from every caller, or two of them draw one machete two ways.
]]
function ModelFacing.read(
	model: Model,
	rotation: any,
	heldBy: BasePart?,
	melee: (boolean | string)?
): Reading?
	local turn = ModelFacing.turn(rotation)
	local pivot = if heldBy then heldBy:GetPivot() else model:GetPivot()
	local inverse = pivot:Inverse()

	local frame: CFrame
	local how: string
	local guessed, blade = false, false
	local edge: Vector3? = nil

	local hold = named(model, ModelFacing.GripNames)
	if hold then
		frame, how = hold.WorldCFrame, "its own " .. hold.Name
		if hold:GetAttribute(ModelFacing.TurnedAttribute) == true then
			turn = CFrame.identity
		end
		local stood = hold:GetAttribute(ModelFacing.EdgeAttribute)
		edge = if typeof(stood) == "Vector3" then stood else nil
	else
		local low, high = ModelFacing.extents(model, pivot)
		if low.X > high.X then
			return nil
		end
		local centre = (low + high) * 0.5
		blade = if melee then markedPart(model) == nil else false
		local forward = fromMuzzle(model, inverse, centre)
		how = "its own Muzzle"
		if not forward then
			local by: string?
			forward, by = fromShape(model, pivot, low, high, if melee then true else false, melee == true)
			guessed = forward ~= nil and forward.Z > -ModelFacing.Tolerance
			how = if not forward
				then "nothing, ASSUMED as built"
				elseif by then "its longest side, " .. by
				else "its longest side"
		end
		frame = pivot * CFrame.new(centre)
		if forward and forward.Z > -ModelFacing.Tolerance then
			local up = if math.abs(forward.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
			frame *= CFrame.lookAt(Vector3.zero, forward, up)
		end
		if melee == true and typeof(rotation) ~= "Vector3" then
			local bare = blade or seenCount(model) == 1
			edge = onEdge(model, frame, guessed, if bare then FLAT_BARE else FLAT)
			if edge then
				frame *= ModelFacing.turn(edge)
				how ..= ", stood on its edge"
			end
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
		blade = blade,
		edge = edge,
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
