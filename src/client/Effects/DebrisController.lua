--!strict
--[[
	DebrisController — the pieces of whatever just broke.

	DestructionService decides what breaks and hides it; BarricadeService does
	the same for wood. Neither of them throws anything. A break arrives here as
	ONE WorldBroken packet — the part, where it was hit, which way, what it is
	made of, how hard, and a seed — and this file builds the rest:

	  pieces of the part itself, in its own material and colour, thrown along
	    the hit and left to fall, bounce and come to rest on the floor
	  a burst of ImpactController's particles where it was hit, with no hole
	  the bullet holes, paint and blood that were ON the part, taken off with it
	  and, when ImpactController asks, a chip off a hard wall that was shot

	── A MOMENT, NOT STATE ─────────────────────────────────────────────────────
	The broken part is hidden by replicated properties. That is the state, and
	a late joiner sees it. The pieces are the moment, and a late joiner never
	sees them, which is right: a window that broke two minutes ago is a hole,
	not a shower of glass. Nothing here ever scans the world for broken parts,
	and nothing here ever throws pieces for a part it was not told about.

	── THE SEED IS THE POINT ───────────────────────────────────────────────────
	The same trade gibs make (GoreController): nothing is replicated. Every
	client in range feeds the server's seed to Random.new() and throws the same
	pieces from the same shared DebrisConfig, so four players watch one window
	break. Every roll is drawn for every piece, whichever way the piece turns
	out, so a wedge on one client cannot shift the stream and make the next
	piece something else on another.

	What legitimately differs between clients is how MANY — that is their
	device and their EFFECT QUALITY. The grid the pieces are laid out on is
	sized from the count before either of those, and walked in a scattered
	order, so the first N pieces are the same N everywhere and a phone's few
	still cover the whole pane rather than its top row.

	── WHAT THIS FILE DELIBERATELY DOES NOT DO ─────────────────────────────────
	  * play a sound. DestructionService plays the break once, for everyone in
	    range, and a second copy here would double every window in the game
	  * touch the broken part. The server hid it and the server puts it back
	    next round; a local write to a map part outlives the round that made it
	  * decide anything. A client never breaks a thing, it only watches

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	  * ring buffers, as for gibs: the ring IS the budget, sized per device
	    from GoreConfig.BudgetScale, and recycling the oldest piece is the only
	    way to stay under it. Slots are built on first use and never destroyed
	  * pieces collide with the map and with nothing else ("Debris"), are
	    anchored again the moment they settle, and only a fading piece is
	    written to every frame
	  * one Heartbeat connection, and it returns on its first line whenever
	    nothing is in the air or on the floor, which is nearly always
	  * one blast is one packet. Its breaks share the ring between them and
	    are thrown farthest first, so the pieces still flying when the ring
	    comes round again are the ones nearest the player
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local DebrisConfig = require(Shared.Config.DebrisConfig)
local DestructionConfig = require(Shared.Config.DestructionConfig)
local Device = require(Shared.Util.Device)
local Enums = require(Shared.Enums)
local GoreConfig = require(Shared.Config.GoreConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local BUDGET = DebrisConfig.Budget
local LIFE = DebrisConfig.Life
local CHIPS = DebrisConfig.Chips
local DESTRUCTION = Attributes.Destruction
local DAMAGE = Enums.DamageType

--[[ Settling and expiry read physics state and run on human timescales, so
     they sweep at 20Hz like GoreController's. Fades do not: a 1.2 second fade
     stepped twenty times a second visibly strobes, so a FADING piece is written
     every frame — and only a fading one. ]]
local SWEEP_INTERVAL = 1 / 20

local CULL_SQUARED = LIFE.CullDistance * LIFE.CullDistance
local CHIP_CULL_SQUARED = CHIPS.CullDistance * CHIPS.CullDistance

--[[ The thinnest a piece is ever built, on any axis. A glass shard is a tenth
     of a stud at most, and one much thinner than this is invisible edge-on and
     the shape most likely to fall straight through a floor between two
     physics steps. ]]
local MIN_SIDE = 0.05

--[[ How far a piece may start tipped out of the plane of the face, in
     radians. A little, so a pane's shards catch the light at different angles
     from the first frame; not so much that they stop reading as the pane they
     were a moment ago. Less where the part is too thin to hold a piece tipped
     that far: see throwPieces. ]]
local TILT = 0.3

--[[ How much darker than its part a piece may be. Forty pieces in exactly one
     colour read as a colour; a spread of shades reads as a material coming
     apart. Off the seed like everything else, so the same shard is the same
     shade on every client. ]]
local SHADE_MAX = 0.14

--[[ The grid is walked this far round each step (see coprimeStride). The
     golden ratio, because it is the step that lands farthest from every cell
     already visited, which is what keeps a short count spread out. ]]
local STRIDE_RATIO = 0.618

--[[ At and above this power a break's burst is drawn at ImpactController's
     explosive scale rather than a bullet's. DestructionConfig.Power: Bullet
     0.6, Melee 0.8, Crush 1.1, Blast 1.4 at the centre and less at the edge. ]]
local HEAVY_POWER = 1

-- The power is the server's to choose; this is only the cap on a bad packet.
local MAX_POWER = 3

--[[ A designer unit is found by walking up from the part to whatever carries
     its health or its tag. Six is deeper than any prop is nested and short of
     any map root, and the walk stops at Workspace whatever the count. ]]
local UNIT_DEPTH = 6

--[[ Settled pieces this close to a part that breaks, in studs past its faces,
     are let go so they fall with it instead of hanging where it used to be. A
     piece resting on a crate's lid is half its own height above the lid. ]]
local REST_MARGIN = 1.5

--[[ A chip's probe starts this far off the wall and looks as far again into
     it: enough to find the surface the server's ray found, too short ever to
     reach the next wall over. The chip itself starts CHIP_LIFT off the
     surface, so it is never born inside the wall it came out of. ]]
local CHIP_PROBE = 0.4
local CHIP_LIFT = 0.05

--[[ A surface this see-through is an invisible wall, and an invisible wall
     does not chip. PaintService draws its line in the same place. ]]
local INVISIBLE = 0.9

type Style = typeof(DebrisConfig.Soft)

--[[ One style per DestructionConfig.Kinds entry, looked up by the kind the
     server names. Built from the kinds rather than indexed straight off
     DebrisConfig, because DebrisConfig keeps Budget, Life and Chips beside the
     styles, and a packet naming "Life" must not be styled as one. ]]
local STYLES: { [string]: Style } = {}
for _, kind in DestructionConfig.Kinds do
	local style = (DebrisConfig :: any)[kind]
	if typeof(style) == "table" then
		STYLES[kind] = style
	end
end
local SOFT: Style = DebrisConfig.Soft

type Slot = {
	--[[ The two shapes a slot can throw, each built the first time this slot
	     is asked for it. A glass break wants mostly wedges and a barricade
	     mostly boxes, and the ring is shared by both, so the mix is decided per
	     PIECE from the seed rather than once per slot when it is built. ]]
	box: BasePart?,
	wedge: BasePart?,
	-- Whichever of the two was thrown last. The other is parked.
	part: BasePart?,
	expiresAt: number, -- 0 while parked
	fadeAt: number,
	fadeTime: number,
	settleAt: number, -- 0 while still moving
	transparency: number, -- what it was thrown at, which the fade starts from
}

type Ring = { slots: { Slot }, cursor: number, size: number }

type Break = {
	part: BasePart,
	position: Vector3,
	direction: Vector3,
	style: Style,
	power: number,
	seed: number,
	-- What the part looked like a moment before it was hidden. See onWorldBroken.
	transparency: number,
	distance: number, -- squared, from the camera
}

-- ── state ───────────────────────────────────────────────────────────────────

local DebrisController = {}

local trove = Trove.new()

local folder: Folder? = nil
local enabled = true
local qualityScale = 1

--[[ Two rings, two budgets. Fragments are sized per device in
     adoptDeviceBudget. Chips are DebrisConfig.Chips.Max wherever they are
     allowed at all, and their throttle — not their ring — is what EFFECT
     QUALITY turns down. ]]
local fragments: Ring = { slots = {}, cursor = 0, size = BUDGET.MinFragments }
local chipRing: Ring = { slots = {}, cursor = 0, size = CHIPS.Max }

local chipsAllowed = false
local chipTokens = 0
local chipTokensAt = 0

-- Whether anything is live in either ring. See update.
local busy = false
local sweepAccumulator = 0

--[[ "Debris" is registered by the server bootstrap and collides with Default
     and nothing else: a piece bounces off the floor and never shoves a
     survivor, never trips a zombie, and passes through other pieces, gibs and
     the "Shattered" pane it came out of. Probed once, lazily, because
     assigning an unregistered group throws and the answer is kept forever; a
     client that never got the group throws pieces that do not collide. ]]
local debrisGroup: string? = nil
local debrisGroupProbed = false

--[[ The chip probe. Searched as the Debris group when there is one, which is
     the world and nothing else — the same trick ProjectileService's ground
     probe uses — so it can never land on a body, a gib, a flying piece or a
     window that has already broken. ]]
local probeParams = RaycastParams.new()
local probeGrouped = false

-- Resolved at start, when every controller has registered.
local impactController: any = nil
local goreController: any = nil

-- Scratch for onWorldBroken, emptied on the way in and on the way out.
local pending: { Break } = {}
local forgotten: { [Instance]: boolean } = {}

-- For chips. They come from an unreliable ImpactEffect with no seed, so
-- nothing about them has to agree between clients.
local random = Random.new()

-- ── helpers ─────────────────────────────────────────────────────────────────

local function unitOr(vector: any, fallback: Vector3): Vector3
	if typeof(vector) == "Vector3" and vector.Magnitude > 1e-4 then
		return vector.Unit
	end
	return fallback
end

local function cameraPosition(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function within(cframe: CFrame, half: Vector3, position: Vector3): boolean
	local offset = cframe:PointToObjectSpace(position)
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

--[[ A step through a grid of `cells` that visits every cell once before any
     cell twice — any step sharing no factor with `cells` does — and lands a
     long way from the last cell each time. Pieces take cells in that order,
     so however few of them a client can afford, they spread over the face. ]]
local function coprimeStride(cells: number): number
	for stride = math.floor(cells * STRIDE_RATIO + 0.5), cells - 1 do
		local a, b = cells, stride
		while b ~= 0 do
			a, b = b, a % b
		end
		if a == 1 then
			return stride
		end
	end
	return 1
end

local function resolveDebrisGroup(): string?
	if debrisGroupProbed then
		return debrisGroup
	end
	debrisGroupProbed = true
	local probe = Instance.new("Part")
	local ok = pcall(function()
		probe.CollisionGroup = "Debris"
	end)
	probe:Destroy()
	debrisGroup = if ok then "Debris" else nil
	return debrisGroup
end

--[[ Parked: anchored, invisible, and answering to nothing. CanQuery = false
     only takes effect on a part that is also CanCollide = false, which is the
     other reason a parked piece is never left collidable — up to seventy
     invisible pieces would otherwise go on stopping the local player's
     tracers. ]]
local function dress(piece: BasePart, name: string): BasePart
	piece.Name = name
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.Locked = true
	piece.Transparency = 1
	local group = resolveDebrisGroup()
	if group then
		piece.CollisionGroup = group
	end
	piece.Parent = folder
	return piece
end

local function park(piece: BasePart)
	-- Destroyed under us (see shapeFor), and a destroyed part has nothing to park.
	if piece.Parent == nil then
		return
	end
	piece.Anchored = true
	piece.CanCollide = false
	piece.Transparency = 1
	piece.AssemblyLinearVelocity = Vector3.zero
	piece.AssemblyAngularVelocity = Vector3.zero
end

local function retire(slot: Slot)
	slot.expiresAt = 0
	slot.settleAt = 0
	local piece = slot.part
	if piece then
		park(piece)
	end
end

local function retireAll(ring: Ring)
	for _, slot in ring.slots do
		if slot.expiresAt > 0 then
			retire(slot)
		end
	end
end

--[[ The ring buffer IS the budget: past the ring's size the oldest piece is
     the one that goes. Lowering the size (Device.changed) leaves the slots
     past it to finish their lives and never be used again, which is a handful
     of parts and not worth code to reclaim. ]]
local function takeSlot(ring: Ring): Slot
	ring.cursor = (ring.cursor % ring.size) + 1
	local slot = ring.slots[ring.cursor]
	if not slot then
		slot = {
			box = nil,
			wedge = nil,
			part = nil,
			expiresAt = 0,
			fadeAt = 0,
			fadeTime = 0,
			settleAt = 0,
			transparency = 0,
		}
		ring.slots[ring.cursor] = slot
	end
	return slot
end

local function shapeFor(slot: Slot, wedge: boolean): BasePart
	local existing = if wedge then slot.wedge else slot.box
	local piece: BasePart
	--[[ Built the first time this slot is asked for this shape, and built again
	     if the engine destroyed the last one. A piece that falls out of the
	     world past Workspace.FallenPartsDestroyHeight — every piece does, on a
	     client that never got the Debris group — is Destroyed under us, and its
	     Parent is the only thing that says so. ]]
	if existing and existing.Parent ~= nil then
		piece = existing
	elseif wedge then
		piece = dress(Instance.new("WedgePart"), "FL_DebrisWedge")
		slot.wedge = piece
	else
		piece = dress(Instance.new("Part"), "FL_DebrisPiece")
		slot.box = piece
	end
	local last = slot.part
	if last and last ~= piece then
		park(last)
	end
	slot.part = piece
	return piece
end

--[[ How far a piece with these sides reaches along its part's own three axes
     (thin, mid, long), end to end, once turned by `pose` in the face's frame.
     A turned box is wider than it is long; see throwPieces. ]]
local function spanOf(pose: CFrame, thin: number, mid: number, long: number): (number, number, number)
	local x, y, z = pose.XVector, pose.YVector, pose.ZVector
	return math.abs(x.X) * thin + math.abs(y.X) * mid + math.abs(z.X) * long,
		math.abs(x.Y) * thin + math.abs(y.Y) * mid + math.abs(z.Y) * long,
		math.abs(x.Z) * thin + math.abs(y.Z) * mid + math.abs(z.Z) * long
end

--[[ A part's three axes, thinnest first, with their lengths. The two long ones
     are the face that broke — the side of a pane you look through, the front
     of a crate — and the short one is how deep it was. ]]
local function faceAxes(cframe: CFrame, size: Vector3): (Vector3, number, Vector3, number, Vector3, number)
	local a, b, c = cframe.XVector, cframe.YVector, cframe.ZVector
	local x, y, z = size.X, size.Y, size.Z
	if x > y then
		a, b = b, a
		x, y = y, x
	end
	if y > z then
		b, c = c, b
		y, z = z, y
	end
	if x > y then
		a, b = b, a
		x, y = y, x
	end
	return a, x, b, y, c, z
end

--[[
	Lets a dressed piece go.

	The order is the one gibs use and it matters: the caller anchored the piece
	before resizing it, so a slot recycled in mid-flight cannot carry its old
	velocity into its new size and place. This places it, lets go, and only
	then sets it moving.
]]
local function launch(
	slot: Slot,
	piece: BasePart,
	at: CFrame,
	velocity: Vector3,
	spin: Vector3,
	life: number,
	fade: number
)
	piece.CFrame = at
	piece.Transparency = slot.transparency
	piece.CanCollide = debrisGroup ~= nil
	piece.Anchored = false
	piece.AssemblyLinearVelocity = velocity
	piece.AssemblyAngularVelocity = spin

	local now = os.clock()
	slot.expiresAt = now + life
	slot.fadeTime = math.clamp(fade, 0.01, math.max(life, 0.01))
	slot.fadeAt = slot.expiresAt - slot.fadeTime
	--[[ A recycled slot can still be carrying the settle deadline of the piece
	     before it, and a stale one already in the past would anchor this piece
	     on the first sweep its speed dipped — at the top of its arc. ]]
	slot.settleAt = 0
	busy = true
end

-- ── breaks ──────────────────────────────────────────────────────────────────

--[[
	The part, in pieces.

	Laid out over the face that broke on a jittered grid, each piece drawn
	toward the hit by up to its style's Pull — glass gathers round the hole,
	a plank splits along its length — and kept inside the part's own box. They
	start in the plane of the face, turned by up to Twist, so for the first few
	frames they ARE the pane, and then they are not.

	`share` is this break's part of the packet's budget. See onWorldBroken.
]]
local function throwPieces(entry: Break, share: number)
	local part = entry.part
	local style = entry.style
	local cframe = part.CFrame
	local origin = cframe.Position
	local thinAxis, thin, midAxis, mid, longAxis, long = faceAxes(cframe, part.Size)

	--[[ How many: one more per AreaPerPiece of the face, inside the style's
	     range, and never fewer than one — the grid below is built from this
	     number, and a style tuned down to CountMin = 0 would otherwise ask for
	     a grid of nothing. It is the same on every client. Then EFFECT QUALITY,
	     floored so a break never reads as a part that simply vanished, and then
	     this break's share of the packet; those two are this client's own. ]]
	local wanted = math.max(
		math.clamp(
			style.CountMin + math.floor(mid * long / style.AreaPerPiece),
			style.CountMin,
			style.CountMax
		),
		1
	)
	local count = math.min(math.max(math.floor(wanted * qualityScale + 0.5), BUDGET.PerBreakMin), share)
	if count <= 0 then
		return
	end

	-- As square as the face: a tall pane gets tall cells, not slivers.
	local columns =
		math.clamp(math.floor(math.sqrt(wanted * long / math.max(mid, MIN_SIDE)) + 0.5), 1, wanted)
	local rows = math.ceil(wanted / columns)
	local cells = columns * rows
	local stride = coprimeStride(cells)

	-- Where the hit landed, in the face's own terms, and kept on the face: a
	-- blast's closest point can sit on an edge, and a bad one anywhere at all.
	local offset = entry.position - origin
	local hitLong = math.clamp(offset:Dot(longAxis), -long * 0.5, long * 0.5)
	local hitMid = math.clamp(offset:Dot(midAxis), -mid * 0.5, mid * 0.5)

	--[[ The face's own frame, thin axis first: a piece's Size is (thin, mid,
	     long) in it, which for a WedgePart puts the triangle in the plane of
	     the face and the thickness through it — a shard, not a doorstop. ]]
	local basis = CFrame.fromMatrix(Vector3.zero, thinAxis, midAxis)

	--[[ The look, read once and written to every piece: a recycled slot is
	     still wearing whatever broke last. Transparency is the one property a
	     piece cannot simply copy off the part — see DebrisConfig's header. ]]
	local material = part.Material
	local variant = part.MaterialVariant
	local color = part.Color
	local reflectance = math.clamp(part.Reflectance + style.Shine, 0, 1)
	local transparency = math.clamp(entry.transparency, 0, style.MaxTransparency)
	local direction = entry.direction
	local rng = Random.new(entry.seed)

	for index = 0, count - 1 do
		--[[ Every roll, every piece, in this order, whichever way the piece
		     turns out. A draw skipped on one branch would shift the stream for
		     every piece after it — on the clients that took that branch and not
		     on the ones that did not. ]]
		local wedge = rng:NextNumber() < style.Wedges
		local sideLong = rng:NextNumber(style.SizeMin, style.SizeMax)
		local sideMid = rng:NextNumber(style.SizeMin, style.SizeMax)
		local jitterLong = rng:NextNumber(-0.5, 0.5)
		local jitterMid = rng:NextNumber(-0.5, 0.5)
		local depth = rng:NextNumber(-1, 1)
		local pull = rng:NextNumber(0, style.Pull)
		local twist = rng:NextNumber(-style.Twist, style.Twist)
		local tiltMid = rng:NextNumber(-TILT, TILT)
		local tiltLong = rng:NextNumber(-TILT, TILT)
		local shade = 1 - rng:NextNumber(0, SHADE_MAX)
		local speed = rng:NextNumber(style.ImpulseMin, style.ImpulseMax) * entry.power
		local scatter = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
		local spin = Vector3.new(
			rng:NextNumber(-style.SpinMax, style.SpinMax),
			rng:NextNumber(-style.SpinMax, style.SpinMax),
			rng:NextNumber(-style.SpinMax, style.SpinMax)
		)

		-- Never bigger than the part it came out of, on any side.
		local pieceLong = math.clamp(sideLong, MIN_SIDE, math.max(long, MIN_SIDE))
		local pieceMid = math.clamp(sideMid, MIN_SIDE, math.max(mid, MIN_SIDE))
		local pieceThin =
			math.clamp(style.Thickness * math.max(pieceLong, pieceMid), MIN_SIDE, math.max(thin, MIN_SIDE))

		local cell = (index * stride) % cells
		local u = ((cell % columns + 0.5 + jitterLong) / columns - 0.5) * long
		local v = ((math.floor(cell / columns) + 0.5 + jitterMid) / rows - 0.5) * mid
		u += (hitLong - u) * pull
		v += (hitMid - v) * pull

		--[[ Kept inside the part's box, measured in the pose the piece will
		     actually take: turned by Twist in the face AND tipped by TILT out
		     of it. A shard turned forty-five degrees is wider than it is long,
		     and a plank tipped a few degrees is thicker than the board it came
		     out of. A piece poking out of the box is a piece born inside the
		     window frame, the floor or the next board along, and the solver's
		     answer to that is to fire it out at whatever speed un-sticks it.

		     So the tip is cut first, to what the part's thickness has room for
		     (a big shard in a thin pane leans a little, a piece as thick as its
		     board not at all), and a piece that still does not fit as turned is
		     made smaller until it does. Neither draws anything, so every client
		     still builds the same piece. ]]
		local tip = math.abs(tiltLong) * pieceMid + math.abs(tiltMid) * pieceLong
		if tip > 0 then
			local keep = math.clamp((thin - pieceThin) / tip, 0, 1)
			tiltMid *= keep
			tiltLong *= keep
		end
		local pose = CFrame.Angles(twist, tiltMid, tiltLong)
		local spanThin, spanMid, spanLong = spanOf(pose, pieceThin, pieceMid, pieceLong)
		local fit = math.min(1, thin / spanThin, mid / spanMid, long / spanLong)
		if fit < 1 then
			pieceThin = math.max(pieceThin * fit, MIN_SIDE)
			pieceMid = math.max(pieceMid * fit, MIN_SIDE)
			pieceLong = math.max(pieceLong * fit, MIN_SIDE)
			spanThin, spanMid, spanLong = spanOf(pose, pieceThin, pieceMid, pieceLong)
		end
		local roomLong = math.max(long - spanLong, 0) * 0.5
		local roomMid = math.max(mid - spanMid, 0) * 0.5
		local roomThin = math.max(thin - spanThin, 0) * 0.5
		local at = CFrame.new(
			origin
				+ longAxis * math.clamp(u, -roomLong, roomLong)
				+ midAxis * math.clamp(v, -roomMid, roomMid)
				+ thinAxis * (depth * roomThin)
		) * basis * pose

		local slot = takeSlot(fragments)
		local piece = shapeFor(slot, wedge)
		piece.Anchored = true
		piece.Size = Vector3.new(pieceThin, pieceMid, pieceLong)
		piece.Material = material
		piece.MaterialVariant = variant
		piece.Color = Color3.new(color.R * shade, color.G * shade, color.B * shade)
		piece.Reflectance = reflectance
		slot.transparency = transparency

		--[[ Along the hit, off it by up to Scatter, lifted by UpwardBias, all
		     of it times the break's power: a bullet pops a window into the
		     room, a pipe bomb throws it across the street. ]]
		launch(
			slot,
			piece,
			at,
			(direction + scatter * style.Scatter + Vector3.yAxis * style.UpwardBias) * speed,
			spin,
			LIFE.Seconds,
			LIFE.FadeSeconds
		)
	end
end

--[[ ImpactController's sparks and dust where the part was hit, aimed the way
     the pieces are going. `noHole`, because a hole drawn on a surface that is
     not there any more is the one thing this whole file exists to prevent. ]]
local function burst(entry: Break)
	local impacts = impactController
	if not impacts or typeof(impacts.spawnImpact) ~= "function" then
		return
	end
	local damageType = if entry.power >= HEAVY_POWER then DAMAGE.Explosive else DAMAGE.Bullet
	pcall(
		impacts.spawnImpact,
		impacts,
		entry.position,
		entry.direction,
		entry.part.Material,
		damageType,
		nil,
		true
	)
end

--[[ Lets go of every settled piece lying in or on a box. A piece that came to
     rest on a crate's lid is anchored where it lies, and when the crate breaks
     it would otherwise hang in the air where the lid was. ]]
local function release(ring: Ring, cframe: CFrame, half: Vector3)
	for _, slot in ring.slots do
		local piece = slot.part
		if slot.expiresAt > 0 and piece and piece.Anchored and within(cframe, half, piece.Position) then
			-- Collidable again first: settling switched it off (see updateRing).
			piece.CanCollide = debrisGroup ~= nil
			piece.Anchored = false
			slot.settleAt = 0
		end
	end
end

--[[
	Everything drawn in a box that is empty now: a part that broke, or the
	place a prop stood before a blast threw it.

	Bullet holes and paint are ImpactController's, blood is GoreController's,
	and all of them are discs laid against the surface, so a window that broke
	used to leave them hanging in the empty frame for the better part of a
	minute. Done for EVERY break this client hears about, near or far, with
	debris on or off: a hole was drawn by whoever saw the shot, and they may
	have walked away from the window since.
]]
local function forgetBox(cframe: CFrame, size: Vector3)
	local impacts = impactController
	if impacts and typeof(impacts.clearHoles) == "function" then
		pcall(impacts.clearHoles, impacts, cframe, size)
	end
	local gore = goreController
	if gore and typeof(gore.clearMarks) == "function" then
		pcall(gore.clearMarks, gore, cframe, size)
	end

	if busy then
		local half = size * 0.5 + Vector3.one * REST_MARGIN
		release(fragments, cframe, half)
		release(chipRing, cframe, half)
	end
end

-- A broken part's box, once per packet however many rows or units name it.
local function forget(part: BasePart)
	if forgotten[part] then
		return
	end
	forgotten[part] = true
	forgetBox(part.CFrame, part.Size)
end

--[[
	The designer unit a part belongs to, if it belongs to one.

	A Model unit breaks whole, but DestructionService only sends a line for its
	MaxDebrisParts largest parts: a crate's nails and hinges are hidden without
	one. Their holes still have to go, so the unit is found by walking up to
	whatever carries its health or its tag, and every part of it the server
	has marked Broken is forgotten along with the ones it named.
]]
local function unitOf(part: BasePart): Instance?
	local node: Instance? = part
	for _ = 1, UNIT_DEPTH do
		if node == nil or node == Workspace then
			return nil
		end
		if
			node:GetAttribute(DESTRUCTION.MaxHealth) ~= nil
			or CollectionService:HasTag(node, Attributes.DestructibleTag)
		then
			return node
		end
		node = node.Parent
	end
	return nil
end

local function farthestFirst(a: Break, b: Break): boolean
	return a.distance > b.distance
end

--[[
	One WorldBroken packet: every break of one shot, one swing or one blast,
	and where each prop that blast threw was standing.

	The marks come off every part, and off every one of those places, first,
	whatever happens next. Then the breaks this client can see are thrown, and
	they share the ring rather than race for it: a pipe bomb through a glass
	arcade is two dozen breaks in one packet, and two dozen full sets of shards
	from a ring of seventy would recycle the first windows' glass in the same
	frame it was thrown. Each gets an even share, never under
	Budget.PerBreakMin, and they go farthest first so the ones nearest the
	player are the last into the ring and the last out of it.
]]
local function onWorldBroken(payload: any)
	if typeof(payload) ~= "table" or typeof(payload.breaks) ~= "table" then
		return
	end
	table.clear(pending)
	table.clear(forgotten)
	local eye = cameraPosition()

	for _, raw in payload.breaks do
		if typeof(raw) ~= "table" then
			continue
		end
		--[[ Nil when the part was destroyed before the packet arrived. A map
		     part is hidden rather than destroyed, so that is a map unloading
		     under the break, and there is nothing left to throw. ]]
		local part = raw.part
		if typeof(part) ~= "Instance" or not part:IsA("BasePart") or part:IsA("Terrain") then
			continue
		end

		forget(part)
		local unit = unitOf(part)
		if unit and unit ~= part and not forgotten[unit] then
			forgotten[unit] = true
			for _, member in unit:GetDescendants() do
				if member:IsA("BasePart") and member:GetAttribute(DESTRUCTION.Broken) == true then
					forget(member)
				end
			end
		end

		if not enabled or not folder or not eye then
			continue
		end
		local position = if typeof(raw.position) == "Vector3" then raw.position else part.Position
		local delta = position - eye
		local distance = delta:Dot(delta)
		--[[ Written this way round so a NaN position fails it too: every
		     comparison with NaN is false, so `distance > CULL_SQUARED` would let
		     one through, and the sort below throws on an order it cannot keep. ]]
		if not (distance <= CULL_SQUARED) then
			continue
		end
		local power = raw.power
		local seed = raw.seed
		--[[ DestructionService sends the part's transparency from before it
		     hid it, beside the six fields the contract names: the part's own
		     reads 1 by the time this arrives. A row without one —
		     BarricadeService's planks — falls back to the part's own, and the
		     style's MaxTransparency makes either answer safe to draw. ]]
		local shown = raw.transparency
		table.insert(pending, {
			part = part,
			position = position,
			direction = unitOr(raw.direction, Vector3.yAxis),
			style = STYLES[raw.kind] or SOFT,
			power = if typeof(power) == "number" and power == power
				then math.clamp(power, 0, MAX_POWER)
				else 1,
			seed = if typeof(seed) == "number" and seed == seed then seed else 0,
			transparency = if typeof(shown) == "number" and shown == shown then shown else part.Transparency,
			distance = distance,
		})
	end
	table.clear(forgotten)

	--[[ Where every prop the blast threw was standing. Its holes, paint and
	     blood are fixed in world space and the gibs and pieces on it are
	     anchored where they settled, so they come down from the box it left
	     — the server's box, from before the throw, because by the time this
	     arrives the prop itself is somewhere else. Nothing is thrown for it:
	     the prop is its own debris. ]]
	local moved = payload.moved
	if typeof(moved) == "table" then
		for _, box in moved do
			if
				typeof(box) == "table"
				and typeof(box.cframe) == "CFrame"
				and typeof(box.size) == "Vector3"
			then
				forgetBox(box.cframe, box.size)
			end
		end
	end

	local count = #pending
	if count > 1 then
		table.sort(pending, farthestFirst)
	end
	local share = math.max(BUDGET.PerBreakMin, math.floor(fragments.size / math.max(count, 1)))
	for index, entry in pending do
		throwPieces(entry, share)
		if index > count - BUDGET.BurstsPerEvent then
			burst(entry)
		end
	end
	table.clear(pending)
end

-- ── chips ───────────────────────────────────────────────────────────────────

--[[ A token bucket of CHIPS, refilled at MaxPerSecond times EFFECT QUALITY and
     holding a second's worth. An SMG emptied into a wall asks for fifteen a
     second per shooter, and a full team doing it at once is what the cap is
     for. Spent BEFORE the probe, on purpose: the raycast is the one real cost
     in a chip, and this is what keeps it to MaxPerSecond as well. ]]
local function takeChipTokens(now: number, wanted: number): boolean
	local rate = CHIPS.MaxPerSecond * qualityScale
	chipTokens = math.min(math.max(rate, wanted), chipTokens + (now - chipTokensAt) * rate)
	chipTokensAt = now
	if chipTokens < wanted then
		return false
	end
	chipTokens -= wanted
	return true
end

local function probeSurface(position: Vector3, normal: Vector3): RaycastResult?
	if not probeGrouped then
		probeGrouped = true
		local group = resolveDebrisGroup()
		if group then
			local name: string = group
			pcall(function()
				probeParams.CollisionGroup = name
			end)
		end
	end
	return Workspace:Raycast(position + normal * CHIP_PROBE, normal * (-2 * CHIP_PROBE), probeParams)
end

--[[ What the struck surface looks like, or nil when it should not chip at all.
     Terrain has no Color of its own, only one per material, and asking it for
     a material it does not paint throws. ]]
local function surfaceLook(hit: RaycastResult): (Color3?, number, string)
	local source = hit.Instance
	if source:IsA("Terrain") then
		local ok, color = pcall(function()
			return (source :: Terrain):GetMaterialColor(hit.Material)
		end)
		return (if ok then color else nil), 0, ""
	end
	if source:IsA("BasePart") and source.Transparency < INVISIBLE then
		return source.Color, source.Reflectance, source.MaterialVariant
	end
	return nil, 0, ""
end

-- ── loop ────────────────────────────────────────────────────────────────────

local function updateRing(ring: Ring, now: number, sweep: boolean): boolean
	local live = false
	for _, slot in ring.slots do
		local piece = slot.part
		if slot.expiresAt <= 0 or not piece then
			continue
		end
		--[[ Over, or gone: a piece that fell out of the world was destroyed by
		     the engine and has nothing left to fade. Checked on the sweep — a
		     destroyed part a few frames late to be noticed costs nothing. ]]
		if now >= slot.expiresAt or (sweep and piece.Parent == nil) then
			retire(slot)
			continue
		end
		live = true

		if now >= slot.fadeAt then
			local alpha = math.clamp((now - slot.fadeAt) / slot.fadeTime, 0, 1)
			piece.Transparency = slot.transparency + (1 - slot.transparency) * alpha
		end

		--[[
			A piece that has come to rest stops being a physics body.

			GoreController's reason, word for word: a piece is airborne for under
			a second and then lies on the floor for six more, and for those six
			the solver is still integrating it and waking it whenever anything
			brushes past. Anchoring is invisible when it happens, because it
			only happens once the piece has been under SettleSpeed for
			SettleSeconds.

			And it stops colliding, which gibs do not do. Nothing a resting piece
			could collide with moves — the Debris group meets only the level —
			and CanQuery = false only takes effect once CanCollide is off. So a
			piece on the floor stops answering this client's raycasts: the
			predicted tracer, the interact ray and the blood that would otherwise
			be projected onto a shard and left hanging when the shard fades.
			Only the second or so in the air is still visible to them.
		]]
		if sweep and not piece.Anchored then
			if piece.AssemblyLinearVelocity.Magnitude >= LIFE.SettleSpeed then
				slot.settleAt = 0
			elseif slot.settleAt == 0 then
				slot.settleAt = now + LIFE.SettleSeconds
			elseif now >= slot.settleAt then
				slot.settleAt = 0
				piece.Anchored = true
				piece.CanCollide = false
			end
		end
	end
	return live
end

local function update(deltaTime: number)
	--[[ The common case by far: nothing has broken lately, and the whole loop
	     is this one branch. ]]
	if not busy then
		return
	end
	sweepAccumulator += deltaTime
	local sweep = sweepAccumulator >= SWEEP_INTERVAL
	if sweep then
		sweepAccumulator = 0
	end
	local now = os.clock()
	local fragmentsLive = updateRing(fragments, now, sweep)
	local chipsLive = updateRing(chipRing, now, sweep)
	busy = fragmentsLive or chipsLive
end

local function countLive(ring: Ring): number
	local live = 0
	for _, slot in ring.slots do
		if slot.expiresAt > 0 then
			live += 1
		end
	end
	return live
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[
	A chip off a hard wall, where a bullet just hit it. ImpactController calls
	this from its ImpactEffect handler for Stone, Wood and Metal surfaces.

	Not seeded and not shared: ImpactEffect is an unreliable per-pellet packet
	with no seed in it, and a quarter-stud flake is not something two players
	will ever compare. The probe exists for the colour — the packet only says
	what the wall is MADE of, and grey chips off a red brick wall read as a
	bug — and doubles as the check that this client's wall is where the
	server's was. When the probe finds something else there, nothing chips.
]]
function DebrisController:chip(position: Vector3, normal: Vector3, material: Enum.Material)
	if not enabled or not chipsAllowed or not folder then
		return
	end
	if typeof(position) ~= "Vector3" or typeof(material) ~= "EnumItem" then
		return
	end
	local eye = cameraPosition()
	if not eye then
		return
	end
	-- The right way round for a NaN position as well; see onWorldBroken.
	local delta = position - eye
	if not (delta:Dot(delta) <= CHIP_CULL_SQUARED) or not takeChipTokens(os.clock(), CHIPS.PerImpact) then
		return
	end

	local surface = unitOr(normal, Vector3.yAxis)
	local hit = probeSurface(position, surface)
	if not hit or hit.Material ~= material then
		return
	end
	local color, reflectance, variant = surfaceLook(hit)
	if not color then
		return
	end

	-- The style's scatter and lift, at the chip's own speed.
	local style = STYLES[DestructionConfig.kindFor(material)] or SOFT
	for _ = 1, CHIPS.PerImpact do
		local side = random:NextNumber(CHIPS.SizeMin, CHIPS.SizeMax)
		local slot = takeSlot(chipRing)
		local piece = shapeFor(slot, false)
		piece.Anchored = true
		-- A flake rather than a cube: a cube of concrete reads as a pebble.
		piece.Size =
			Vector3.new(side, side * random:NextNumber(0.45, 0.9), side * random:NextNumber(0.3, 0.7))
		piece.Material = material
		piece.MaterialVariant = variant
		piece.Color = color
		piece.Reflectance = reflectance
		slot.transparency = 0

		local scatter =
			Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
		local tumble =
			Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
		launch(
			slot,
			piece,
			CFrame.new(hit.Position + surface * (side * 0.5 + CHIP_LIFT))
				* CFrame.Angles(
					random:NextNumber(0, math.pi * 2),
					random:NextNumber(0, math.pi * 2),
					random:NextNumber(0, math.pi * 2)
				),
			(surface + scatter * style.Scatter + Vector3.yAxis * style.UpwardBias)
				* (CHIPS.Impulse * random:NextNumber(0.6, 1.2)),
			tumble * style.SpinMax,
			CHIPS.Seconds,
			CHIPS.FadeSeconds
		)
	end
end

--[[ Off takes everything already in the air with it, so a setting that says
     "no debris" does not leave a room full of it for the next seven seconds.
     Marks still come off broken parts while it is off; see `forget`. ]]
function DebrisController:setEnabled(value: boolean)
	enabled = value == true
	if not enabled then
		retireAll(fragments)
		retireAll(chipRing)
		busy = false
	end
end

function DebrisController:isEnabled(): boolean
	return enabled
end

--[[
	EFFECT QUALITY, 0-1 from SettingsConfig.Quality.

	Thins the pieces per break (never under Budget.PerBreakMin) and the chip
	rate. It never raises anything: the device's ring is a hardware fact and
	the setting can only ask for less of it. Only new breaks are affected.
]]
function DebrisController:setQuality(scale: number)
	qualityScale = if typeof(scale) == "number" and scale == scale then math.clamp(scale, 0, 1) else 1
end

-- What is on screen right now, for a debug overlay.
function DebrisController:getActiveCounts(): { fragments: number, chips: number }
	return { fragments = countLive(fragments), chips = countLive(chipRing) }
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

--[[
	Re-reads the device budget. Called from init and again whenever
	Device.changed fires, for GoreController's reason: Device answers Mobile
	until the camera exists, and a desktop that sized its ring from that answer
	would throw a phone's debris all session.

	The fallback for a class GoreConfig.BudgetScale does not list is the
	PHONE's scale, not the desktop's: a new class should never cost more than
	the cheapest one this file already knows.
]]
local function adoptDeviceBudget()
	local scale = Device.pick(GoreConfig.BudgetScale :: { [string]: number }, GoreConfig.BudgetScale.Mobile)
	-- Never an empty ring: takeSlot wraps its cursor by the size.
	fragments.size = math.max(math.floor(BUDGET.MaxFragments * scale), BUDGET.MinFragments, 1)
	chipsAllowed = CHIPS.Enabled
		and CHIPS.Max > 0
		and not (CHIPS.OffOnMobile and Device.get() == Device.Class.Mobile)
end

function DebrisController:init()
	--[[ Its own folder in Workspace, never anything under CurrentMap. Inside the
	     map root a piece would count as level floor to SpawnPlacement, as
	     paintable to PaintService and as a candidate to every scan that walks
	     the map — and a map unload would take the pieces with it mid-flight. ]]
	local created = Instance.new("Folder")
	created.Name = "FL_Debris"
	created.Parent = Workspace
	trove:add(created)
	folder = created

	probeParams.FilterType = Enum.RaycastFilterType.Exclude
	probeParams.FilterDescendantsInstances = { created }
	probeParams.IgnoreWater = true
	-- The server's bullet ray ignores CanCollide, so the probe has to as well
	-- or it misses every wall the bullet could hit and a body could not.
	probeParams.RespectCanCollide = false

	adoptDeviceBudget()
	trove:add(Device.changed:connect(adoptDeviceBudget))
end

function DebrisController:start()
	impactController = Registry.find("ImpactController")
	goreController = Registry.find("GoreController")

	trove:connect(Remotes.Event.WorldBroken.OnClientEvent, onWorldBroken)
	trove:connect(RunService.Heartbeat, update)
end

function DebrisController:destroy()
	trove:destroy()
	table.clear(fragments.slots)
	table.clear(chipRing.slots)
	table.clear(pending)
	table.clear(forgotten)
	folder = nil
	busy = false
end

Registry.register("DebrisController", DebrisController)

return DebrisController
