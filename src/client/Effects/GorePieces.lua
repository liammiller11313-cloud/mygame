--!strict
--[[
	GorePieces — the parts all of the blood is drawn with: made once, painted again.

	A piece is one part with a mesh on it that can be an oval, a rod or a slab. A ring
	is a fixed number of slots with so many pieces each. Nothing is built when somebody
	is shot: the blood is moved out of one place and into another.

	── WHO GIVES UP ITS PLACE ──────────────────────────────────────────────────
	When every slot is in use, the mark that goes is the one nobody would miss: one
	that is out of sight before one that is being looked at, then the oldest, with a far
	one counted as older than a near one. A plain oldest-first ring took the pool from
	under a body while somebody stood over it, because a wall behind their back had just
	been hit. And when the new one would be missed least of all, it is the one that is
	not drawn: under a bomb the bodies at the far end took the cuts of the near ones.

	And it goes before it is needed. A ring that is nearly full lets its next one dry
	away over half a second, so the slot is free by the time something wants it and
	nothing pops out of the picture. Only a horde that dies faster than that still
	takes a slot at once.
]]

local Workspace = game:GetService("Workspace")

local GoreShapes = require(script.Parent.GoreShapes)

export type Piece = {
	part: Part,
	mesh: SpecialMesh,
	-- Only on a piece that is worn: what holds it to the body.
	weld: WeldConstraint?,
}

-- What every slot of every ring has; each owner keeps more on its own.
export type Slot = {
	pieces: { Piece },
	used: number,
	live: boolean,
	at: Vector3,
	bornAt: number,
	-- When it started to go, 0 while it is staying.
	goingAt: number,
}

export type Ring = {
	slots: { any },
	-- How many may be in use at once. The settings turn this down, never up past `size`.
	limit: number,
	size: number,
	make: () -> any,
	-- Takes a slot out of use this instant.
	drop: (any) -> (),
	-- What lies as long as its body does. How old it is does not count against it.
	lasting: boolean,
}

-- What the going one is given: long enough to look like drying.
local GO_QUICK = 0.5

local GorePieces = {}

GorePieces.GoQuick = GO_QUICK

function GorePieces.new(parent: Instance, name: string, worn: boolean): Piece
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	--[[ Never solid and never in the way of a ray. A piece of scenery that stops a bullet
	     meant for the next zombie costs a kill, and nobody can see why. ]]
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Transparency = 1
	part.Material = Enum.Material.SmoothPlastic
	part.Size = Vector3.one * 0.1
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part

	local weld: WeldConstraint? = nil
	if worn then
		--[[ Weighs nothing and never leads: what it is welded to is simulated by the server,
		     and has to move exactly as it did without it. ]]
		part.Massless = true
		part.RootPriority = -127
		local made = Instance.new("WeldConstraint")
		made.Part1 = part
		made.Parent = part
		weld = made
	end
	part.Parent = parent
	return { part = part, mesh = mesh, weld = weld }
end

-- One row of a shape, at a place in the world.
function GorePieces.draw(piece: Piece, row: GoreShapes.Row, at: CFrame)
	local part = piece.part
	part.Size = row.size
	part.CFrame = at
	part.Color = row.color
	part.Reflectance = row.shine
	if piece.mesh.MeshType ~= row.mesh then
		piece.mesh.MeshType = row.mesh
	end
	part.Transparency = 0
end

--[[ Holds a drawn piece to a body part, where it lies now. It is loose before it is
     welded: an anchored piece would hold the whole body still. ]]
function GorePieces.wear(piece: Piece, host: BasePart)
	local weld = piece.weld
	if weld then
		piece.part.Anchored = false
		weld.Part0 = host
	end
end

function GorePieces.hide(piece: Piece)
	local weld = piece.weld
	if weld then
		weld.Part0 = nil
		piece.part.Anchored = true
	end
	piece.part.Transparency = 1
end

--[[ A body that falls out of the world takes what it wears along, and the engine destroys
     that. A piece that is gone for good gets a new part, or its slot would draw nothing
     for the rest of the session. ]]
function GorePieces.mend(parent: Instance, piece: Piece)
	if piece.part.Parent == nil then
		local fresh = GorePieces.new(parent, piece.part.Name, piece.weld ~= nil)
		piece.part, piece.mesh, piece.weld = fresh.part, fresh.mesh, fresh.weld
	end
end

-- ── rings ───────────────────────────────────────────────────────────────────

function GorePieces.ring(size: number, make: () -> any, drop: (any) -> (), lasting: boolean?): Ring
	return { slots = {}, limit = size, size = size, make = make, drop = drop, lasting = lasting == true }
end

--[[ How far off a place is, in studs, and out of sight counts as very far: behind the camera,
     or too far away to make out. ]]
local UNSEEN_FAR = 10000

function GorePieces.away(at: Vector3, eye: CFrame?): number
	if not eye then
		return 0
	end
	local to = at - eye.Position
	local far = to.Magnitude
	-- 0.35 is seventy degrees off the middle: past the corner of any view in the game.
	if far > 110 or (far > 9 and to:Dot(eye.LookVector) < far * 0.35) then
		far += UNSEEN_FAR
	end
	return far
end

-- A stud further off makes a mark this many seconds older.
local FAR_AGES = 0.1

local function leastMissed(ring: Ring, now: number, eye: CFrame?): (any, number)
	local best, most = nil, -math.huge
	for _, slot in ring.slots do
		if slot.live then
			local score = GorePieces.away(slot.at, eye) * FAR_AGES
				+ (if ring.lasting then 0 else now - slot.bornAt)
				+ (if slot.goingAt > 0 then 2 * UNSEEN_FAR else 0)
			if score > most then
				best, most = slot, score
			end
		end
	end
	return best, most
end

-- How many a ring holds in peace: one in ten is kept on its way out, so the next finds a place.
function GorePieces.room(ring: Ring): number
	return ring.limit - math.ceil(ring.limit / 10)
end

--[[ A slot to draw something in at `at`: a free one, a new one while the ring is still being
     filled, or the one least missed. Nil from a ring that holds nothing, and when that
     something would be missed less than all that is there. ]]
function GorePieces.take(ring: Ring, at: Vector3): any
	if ring.limit <= 0 then
		return nil
	end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame else nil
	local now = os.clock()

	local free, live, going = nil, 0, 0
	for _, slot in ring.slots do
		if not slot.live then
			free = free or slot
		else
			live += 1
			if slot.goingAt > 0 then
				going += 1
			end
		end
	end

	if live >= ring.limit then
		local least, score = leastMissed(ring, now, eye)
		if GorePieces.away(at, eye) * FAR_AGES > score then
			return nil
		end
		free = least
		ring.drop(free)
	else
		if not free then
			free = ring.make()
			table.insert(ring.slots, free)
		end
		if live + 1 - going > GorePieces.room(ring) then
			local next = leastMissed(ring, now, eye)
			if next and next.goingAt == 0 then
				next.goingAt = now
				next.goingFor = GO_QUICK
			end
		end
	end
	free.live = true
	free.at = at
	free.bornAt = now
	free.goingAt = 0
	return free
end

function GorePieces.count(ring: Ring): number
	local live = 0
	for _, slot in ring.slots do
		if slot.live then
			live += 1
		end
	end
	return live
end

-- Everything in it, now.
function GorePieces.empty(ring: Ring)
	for _, slot in ring.slots do
		if slot.live then
			ring.drop(slot)
		end
	end
end

--[[ How many may be in use from here on. What is over it goes at once: a player who has
     just asked for less is looking at the settings and not at the floor. ]]
function GorePieces.setLimit(ring: Ring, limit: number)
	ring.limit = limit
	local over = GorePieces.count(ring) - limit
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame else nil
	for _ = 1, over do
		local slot = leastMissed(ring, os.clock(), eye)
		if slot then
			ring.drop(slot)
		end
	end
end

--[[ Makes the slots that are missing, `few` at a time. The first body to come apart used
     to build every chunk it threw in the frame it burst. ]]
function GorePieces.fill(ring: Ring, few: number): boolean
	for _ = 1, few do
		if #ring.slots >= ring.size then
			return true
		end
		table.insert(ring.slots, ring.make())
	end
	return #ring.slots >= ring.size
end

return GorePieces
