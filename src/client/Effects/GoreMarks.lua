--!strict
--[[
	GoreMarks — the blood that lands: splats, what runs down from them, single drops,
	pools, and the black an explosion leaves.

	── IT LANDS WHERE IT WAS THROWN ────────────────────────────────────────────
	Everything here starts as something thrown from a body at a speed. `throw` follows
	its fall through the world, a tenth of a second at a time, and that says where it
	lands, how steeply and when. So a wall right behind a zombie is hit at once and high
	up, and with nothing behind them for sixty studs the same blood comes down on the
	ground a few steps further on, late, instead of hanging where a wall would be.

	── IT LIES ON SOMETHING, ALL OF IT ─────────────────────────────────────────
	A splat is up to sixteen ovals and the biggest is wider than a stair. Each of them
	asks the world for itself: is the way there from the middle open, and is there
	something under it? One that meets a wall is on the wall. One over an edge lands on
	what is below it, or is not drawn. And each is cut back to where its surface ends
	(`fit`), so none hangs in the air past a ledge or goes through a corner.

	── IT STAYS WITH WHAT IT IS ON ─────────────────────────────────────────────
	A mark remembers its surface. When that moves, a door or a chair somebody ran into,
	the mark moves with it; when it is gone, so is the mark. DebrisController says which
	box has just broken (`clear`), and for two seconds nothing more lands there: the
	break and the blood of the same shot come over different remotes, in either order.

	Nothing here is built when somebody dies. GorePieces has the parts.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Attributes = require(Shared.Net.Attributes)
local GoreConfig = require(Shared.Config.GoreConfig)
local MapConfig = require(Shared.Config.MapConfig)

local GorePieces = require(script.Parent.GorePieces)
local GoreShapes = require(script.Parent.GoreShapes)

local BLOOD = GoreConfig.Blood
local LITTLE = GoreConfig.Little
local WHOLE = GoreConfig.staysWhole()
-- Turns true on a body that is about to leave.
local GOING = Attributes.Infected.Going
local INK = GoreShapes.Ink

local GoreMarks = {}

-- ── how blood falls ─────────────────────────────────────────────────────────

local FALL = Vector3.new(0, -BLOOD.Gravity, 0)
-- One ray to a step of the fall. Fourteen of them is a drop of over a hundred studs.
local FALL_STEP = 0.1
local FALL_STEPS = 14

--[[ A part nobody can see stops no blood. Maps are full of them, zones and nets along the
     ledges, and a splat on one hangs in the air. ]]
local UNSEEN = 0.95
local UNSEEN_PASSES = 4

-- How far over a surface a blob looks for what is in its way, and how far under it for
-- something to lie on.
local OVER = 0.3
local UNDER = 0.4
-- How far two spots may be out of one plane and still be one floor.
local LEVEL = 0.09
-- And how much may stick up under a wide one before it is a thing of its own.
local RISE = 0.14
local STEPS_DOWN = 9 -- a drop thrown past an edge lands up to this far below it

--[[ Marks lie on each other, and two at one height flicker where they cross. Each new one
     starts a hair over the last, in turns. ]]
local LIFT = 0.0022
local LIFTS = 12

-- How steep a surface may be and still hold a pool, as the up of its normal.
local FLAT_ENOUGH = 0.6
-- And how upright a wall has to be for blood to run down it.
local WALL = 0.45

-- A box that broke keeps blood out this long. See the header.
local BROKEN_MEMORY = 2
local BROKEN_MARGIN = 0.15

--[[ What all of this may take of one frame, in seconds. What is over goes into the next
     one: twelve bodies under one bomb are a hundred things to find a floor for. At least
     this many get their turn whatever they take. ]]
local FRAME_TIME = 0.0015
local FRAME_LEAST = 2

-- A pool spreads and a run grows in this many steps, on a handheld and on a computer. A
-- step is a write to every oval of it, and in between there is none.
local GROW_STEPS = table.freeze({ 16, 16, 48 })

--[[ How long the runs under one splat are, against the longest of them. Next to each other
     they are never alike, and the short ones dried up before they had a bead. ]]
local RUN_LENGTHS = table.freeze({ 1, 0.3, 0.6, 0.17 })

type Mark = {
	pieces: { GorePieces.Piece },
	used: number,
	live: boolean,
	at: Vector3,
	bornAt: number,
	goingAt: number,
	goingFor: number,

	kind: string,
	-- Each piece's size and place once it is done growing, and when it starts to.
	full: { Vector3 },
	home: { CFrame },
	from: { number },
	-- Where all of it spreads from.
	middle: CFrame,
	-- How far the farthest piece lies from `at`.
	reach: number,

	grownAt: number, -- when it is done growing, 0 once it is
	growTime: number,
	growStep: number,
	-- A run's own numbers: how far down and how wide, and how far up under its splat.
	long: number,
	wide: number,
	under: number,

	fresh: Color3,
	dries: boolean,
	step: number,
	life: number,

	host: BasePart?,
	hostAt: CFrame,
	unsure: boolean, -- something beside it broke, and it waits to be fitted again

	-- A drop in the air: where it started, how it was thrown and what it will hit.
	flying: boolean,
	again: boolean, -- what it was going to hit had gone, and it flew on
	thrownAt: number,
	from0: Vector3,
	speed0: Vector3,
	lands: number,
	hit: Landing?,

	-- The finer half of a splat, borrowed from the Fine ring.
	trim: Mark?,
	body: Instance?, -- whose stain it is, where bodies stay whole
	owner: Mark?,
}

export type Landing = {
	position: Vector3,
	normal: Vector3,
	velocity: Vector3,
	seconds: number,
	part: BasePart?,
}

type Task = {
	due: number,
	run: () -> (),
}

type Broken = { cframe: CFrame, half: Vector3, until_: number }

local folder: Instance
local detail = 3
local still = false -- REDUCE MOTION: things are where they end up

local splats: GorePieces.Ring
local fines: GorePieces.Ring
local runs: GorePieces.Ring
local pools: GorePieces.Ring
local drops: GorePieces.Ring

local tasks: { Task } = {}
local spent = 0 -- of FRAME_TIME, in this frame
local broken: { Broken } = {}
local lifted = 0

-- ── asking the world ────────────────────────────────────────────────────────

--[[ The map and nothing else. A body, a dropped gun, a turret and somebody else's shield
     all move or go away, and blood on one would stay hanging where it was. Naming what
     counts, rather than what does not, keeps out everything a later build adds. ]]
local world = RaycastParams.new()
world.FilterType = Enum.RaycastFilterType.Include
world.IgnoreWater = false
world.RespectCanCollide = false
local space = OverlapParams.new() -- the same list, for `groundOf`
local worldAt = -math.huge

local function refreshWorld()
	local now = os.clock()
	if now - worldAt < 1 then
		return
	end
	worldAt = now
	local map = Workspace:FindFirstChild(MapConfig.LiveFolder)
	if map and #map:GetChildren() > 0 then
		local list: { Instance } = { map, Workspace.Terrain }
		local campaign = Workspace:FindFirstChild(CampaignConfig.Models.WorldFolder)
		if campaign then
			table.insert(list, campaign)
		end
		world.FilterType = Enum.RaycastFilterType.Include
		world.FilterDescendantsInstances = list
		space.FilterType = Enum.RaycastFilterType.Include
		space.FilterDescendantsInstances = list
		return
	end
	-- A place without a map: whatever is there but the bodies, and the blood itself.
	local list: { Instance } = {}
	for _, child in Workspace:GetChildren() do
		if child.Name == "Infected" or child.Name == "FL_Gore" then
			table.insert(list, child)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	world.FilterType = Enum.RaycastFilterType.Exclude
	world.FilterDescendantsInstances = list
	space.FilterType = Enum.RaycastFilterType.Exclude
	space.FilterDescendantsInstances = list
end

local function cast(from: Vector3, way: Vector3): RaycastResult?
	for _ = 1, UNSEEN_PASSES do
		local hit = Workspace:Raycast(from, way, world)
		if not hit then
			return nil
		end
		local part = hit.Instance
		if part:IsA("Terrain") or part.Transparency < UNSEEN then
			return hit
		end
		-- On from just inside it: a ray does not see the part it starts in.
		local far = way.Magnitude
		local gone = (hit.Position - from).Magnitude + 0.02
		if gone >= far then
			return nil
		end
		local unit = way / far
		from += unit * gone
		way = unit * (far - gone)
	end
	return nil
end

local function isWater(hit: RaycastResult): boolean
	return hit.Material == Enum.Material.Water
end

local function hostOf(hit: RaycastResult): BasePart?
	local part = hit.Instance
	return if part:IsA("Terrain") then nil else part :: BasePart
end

local function insideBox(cframe: CFrame, half: Vector3, position: Vector3): boolean
	local offset = cframe:PointToObjectSpace(position)
	return math.abs(offset.X) <= half.X and math.abs(offset.Y) <= half.Y and math.abs(offset.Z) <= half.Z
end

local function insideBroken(position: Vector3): boolean
	local now = os.clock()
	for _, box in broken do
		if box.until_ > now and insideBox(box.cframe, box.half, position) then
			return true
		end
	end
	return false
end

--[[ Where something thrown from `from` at `velocity` lands. Nil when it falls out of the
     world or into water, which takes blood without a mark. ]]
function GoreMarks.throw(from: Vector3, velocity: Vector3): Landing?
	refreshWorld()
	local at, speed, seconds = from, velocity, 0
	for _ = 1, FALL_STEPS do
		local way = speed * FALL_STEP + FALL * (FALL_STEP * FALL_STEP * 0.5)
		local hit = cast(at, way)
		if hit then
			if isWater(hit) then
				return nil
			end
			local share = FALL_STEP * math.clamp((hit.Position - at).Magnitude / way.Magnitude, 0, 1)
			return {
				position = hit.Position,
				normal = hit.Normal,
				velocity = speed + FALL * share,
				seconds = seconds + share,
				part = hostOf(hit),
			}
		end
		at += way
		speed += FALL * FALL_STEP
		seconds += FALL_STEP
	end
	return nil
end

-- How far it is to whatever stands on a line, or `far`.
function GoreMarks.open(from: Vector3, way: Vector3, far: number): number
	refreshWorld()
	local hit = cast(from, way * far)
	return if hit and not isWater(hit) then (hit.Position - from).Magnitude else far
end

--[[ What a blob meant for `spot` ends up on: whatever stands between it and the middle of
     its splat, or else what is under it. ]]
local function restOf(middle: Vector3, spot: Vector3, normal: Vector3): RaycastResult?
	local over = middle + normal * OVER
	local way = spot - middle
	if way.Magnitude > 0.08 then
		local hit = cast(over, way)
		if hit then
			return if isWater(hit) then nil else hit
		end
	end
	local hit = cast(spot + normal * OVER, normal * -(OVER + UNDER))
	-- Past an edge: what falls off a floor lands on the one below.
	if not hit and normal.Y > FLAT_ENOUGH then
		hit = cast(spot, Vector3.new(0, -STEPS_DOWN, 0))
	end
	return if hit and isWater(hit) then nil else hit
end

--[[ Most blood lands on one big block, a floor or a wall, with nothing standing on it. Then
     one look at the space over it, and where the block's face ends, say for a whole splat
     what a dozen rays for each of its ovals would. Nil when it is anything else, and then
     the rays are asked. ]]
type Ground = { cframe: CFrame, half: Vector3 }

-- What lies lower than this on a floor is under the blood anyhow.
local FLUSH = 0.01
local FACE_EDGE = 0.02

local function groundOf(part: BasePart?, lay: CFrame, wide: number, long: number): Ground?
	if not part or part.ClassName ~= "Part" or (part :: Part).Shape ~= Enum.PartType.Block then
		return nil
	end
	local over = lay * CFrame.new(0, FLUSH + OVER * 0.5, 0)
	for _, other in Workspace:GetPartBoundsInBox(over, Vector3.new(wide, OVER, long), space) do
		if other ~= part and other.Transparency < UNSEEN then
			return nil
		end
	end
	return { cframe = part.CFrame, half = part.Size * 0.5 }
end

-- Whether a flat oval lies on the block's face with all of it.
local function onFace(ground: Ground, lay: CFrame, size: Vector3): boolean
	local at = ground.cframe:PointToObjectSpace(lay.Position)
	local side = ground.cframe:VectorToObjectSpace(lay.RightVector) * (size.X * 0.5)
	local ahead = ground.cframe:VectorToObjectSpace(lay.LookVector) * (size.Z * 0.5)
	local half = ground.half
	return math.abs(at.X) + math.sqrt(side.X * side.X + ahead.X * ahead.X) <= half.X + FACE_EDGE
		and math.abs(at.Y) + math.sqrt(side.Y * side.Y + ahead.Y * ahead.Y) <= half.Y + FACE_EDGE
		and math.abs(at.Z) + math.sqrt(side.Z * side.Z + ahead.Z * ahead.Z) <= half.Z + FACE_EDGE
end

-- How far it is from `at` to the edge of the face along `way`, or `far`; 0 from off the face.
local function faceRoom(ground: Ground, at: Vector3, way: Vector3, far: number): number
	local from = ground.cframe:PointToObjectSpace(at)
	local heading = ground.cframe:VectorToObjectSpace(way)
	local half = ground.half
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local place, speed, edge = from:Dot(axis), heading:Dot(axis), half:Dot(axis)
		if math.abs(place) > edge + FACE_EDGE then
			return 0
		end
		if math.abs(speed) > 0.01 then
			far = math.min(far, ((if speed > 0 then edge else -edge) - place) / speed)
		end
	end
	return math.max(far, 0)
end

-- Whether the surface `at` lies on is there under `spot` too, level with it.
local function holds(at: Vector3, normal: Vector3, spot: Vector3): boolean
	local under = cast(spot + normal * OVER, normal * -(OVER + LEVEL))
	return under ~= nil
		and under.Normal:Dot(normal) > 0.95
		and math.abs((under.Position - at):Dot(normal)) < LEVEL
end

--[[ How far a surface goes on from `at` along `way`, up to `far`: to whatever stands on it,
     or to its edge. Asked on the way there too and not only at the end, which may well lie
     on the next board of a fence, or on the wall below a window. ]]
local ROOM_STEP = 0.5

local function roomOn(at: Vector3, normal: Vector3, way: Vector3, far: number): number
	local over = at + normal * OVER
	local hit = cast(over, way * far)
	if hit then
		far = math.max((hit.Position - over).Magnitude - 0.03, 0)
	end
	local step = math.clamp(far / 3, ROOM_STEP * 0.5, ROOM_STEP)
	local got = 0
	while got < far do
		local ahead = math.min(got + step, far)
		if not holds(at, normal, at + way * ahead) then
			-- The edge is between the two: found to an eighth of the step, or near it.
			for _ = 1, 3 do
				local half = (got + ahead) * 0.5
				if holds(at, normal, at + way * half) then
					got = half
				else
					ahead = half
				end
			end
			return got
		end
		got = ahead
	end
	return far
end

--[[ Cuts a flat oval back to the surface it lies on, `lay` being its frame there: to what
     stands on that, and to its edges. Nil when nothing worth drawing is left.

     What is left is an oval again. It is narrow at its ends, so only a wide one is asked
     for its corners too. ]]
local SLIVER = 0.04
local CORNERS = table.freeze({
	Vector3.new(0.33, 0, 0.33),
	Vector3.new(-0.33, 0, 0.33),
	Vector3.new(0.33, 0, -0.33),
	Vector3.new(-0.33, 0, -0.33),
})

local function fit(lay: CFrame, size: Vector3): (CFrame?, Vector3)
	local at, up = lay.Position, lay.UpVector
	local ahead, side = lay.LookVector, lay.RightVector
	local long, wide = size.Z * 0.5, size.X * 0.5
	local a, b, c, d = long, long, wide, wide
	if long > 0.05 then
		a, b = roomOn(at, up, ahead, long), roomOn(at, up, -ahead, long)
	end
	if wide > 0.08 then
		c, d = roomOn(at, up, side, wide), roomOn(at, up, -side, wide)
	end
	if a + b < size.Z or c + d < size.X then
		size = Vector3.new(c + d, size.Y, a + b)
		lay *= CFrame.new((c - d) * 0.5, 0, (b - a) * 0.5)
	end
	if size.X > 0.5 and size.Z > 0.5 then
		local middle = lay.Position + up * OVER
		for _ = 1, 2 do
			local whole = true
			for _, corner in CORNERS do
				local spot = lay * (corner * size)
				if cast(middle, spot + up * OVER - middle) or not holds(at, up, spot) then
					whole = false
					break
				end
			end
			if whole then
				break
			end
			size = Vector3.new(size.X * 0.72, size.Y, size.Z * 0.72)
		end
	end
	if size.X < SLIVER or size.Z < SLIVER then
		return nil, size
	end
	return lay, size
end

--[[ How far something thin sticks up under a wide blob: a painted line on a road, a mat, a
     drain. The blob goes over it. Left on the road, the line showed through a pool and
     flickered where the two were level. ]]
local function riseUnder(at: Vector3, frame: CFrame, normal: Vector3, wide: number, long: number): number
	local box = frame.Rotation + at + normal * OVER
	local hit = Workspace:Blockcast(box, Vector3.new(wide, 0.02, long), normal * -OVER, world)
	if not hit or hit.Instance:IsA("Terrain") or (hit.Instance :: BasePart).Transparency >= UNSEEN then
		return 0
	end
	local rise = OVER - hit.Distance - 0.01
	return if rise > 0.002 and rise < RISE then rise else 0
end

-- ── slots ───────────────────────────────────────────────────────────────────

local function newMark(count: number, name: string): () -> Mark
	return function()
		local pieces = table.create(count)
		for index = 1, count do
			pieces[index] = GorePieces.new(folder, name, false)
		end
		return {
			pieces = pieces,
			used = 0,
			live = false,
			at = Vector3.zero,
			bornAt = 0,
			goingAt = 0,
			goingFor = 1,
			kind = "",
			full = table.create(count, Vector3.zero),
			home = table.create(count, CFrame.identity),
			from = table.create(count, 0),
			middle = CFrame.identity,
			reach = 0,
			grownAt = 0,
			growTime = 0,
			growStep = 0,
			long = 0,
			wide = 0,
			under = 0,
			fresh = INK.Fresh,
			dries = true,
			step = 0,
			life = 0,
			host = nil,
			hostAt = CFrame.identity,
			unsure = false,
			flying = false,
			again = false,
			thrownAt = 0,
			from0 = Vector3.zero,
			speed0 = Vector3.zero,
			lands = 0,
			hit = nil,
			trim = nil,
			owner = nil,
		}
	end
end

local function dropMark(mark: Mark)
	mark.live = false
	mark.flying = false
	mark.hit = nil
	mark.host = nil
	for index = 1, mark.used do
		GorePieces.hide(mark.pieces[index])
	end
	mark.used = 0
	local trim = mark.trim
	if trim then
		mark.trim = nil
		trim.owner = nil
		if trim.live then
			dropMark(trim)
		end
	end
	local owner = mark.owner
	if owner then
		mark.owner = nil
		owner.trim = nil
	end
end

local function start(mark: Mark, kind: string, hit: { position: Vector3, normal: Vector3, part: BasePart? })
	mark.kind = kind
	mark.used = 0
	mark.at = hit.position
	mark.reach = 0
	mark.grownAt = 0
	mark.growStep = -1
	mark.step = 0
	-- A small one is dull from the start: nothing on the street is the bright red of a fresh wound.
	mark.fresh = if WHOLE then INK.Blood else INK.Fresh
	mark.dries = true
	mark.life = if WHOLE then LITTLE.SplatLife else BLOOD.DecalLifetime
	mark.body = nil
	mark.host = hit.part
	mark.hostAt = if hit.part then hit.part.CFrame else CFrame.identity
	mark.unsure = false
	mark.flying = false
	mark.again = false
	lifted = (lifted + 1) % LIFTS
end

-- The next piece of a mark, drawn at a place and remembered there.
local function put(mark: Mark, row: GoreShapes.Row, at: CFrame, size: Vector3?)
	local index = mark.used + 1
	local piece = mark.pieces[index]
	if not piece then
		return
	end
	mark.used = index
	GorePieces.draw(piece, row, at)
	if size then
		piece.part.Size = size
	end
	mark.full[index] = size or row.size
	mark.home[index] = at
	mark.from[index] = row.from or 0
	mark.reach = math.max(mark.reach, (at.Position - mark.at).Magnitude + row.size.Z * 0.5)
end

--[[ How big a list of rows is, from the middle of its frame out: the side of a square that
     holds all of it. ]]
local function spanOf(rows: { GoreShapes.Row }): number
	local far = 0
	for _, row in rows do
		far = math.max(
			far,
			Vector3.new(row.at.X, 0, row.at.Z).Magnitude + math.max(row.size.X, row.size.Z) * 0.5
		)
	end
	return far * 2
end

--[[ Lays one row of a flat shape down, each on what is really there. `frame` is the shape's
     own, on the surface it was drawn for, and `ground` that surface when it is a plain one. ]]
local function settle(
	mark: Mark,
	row: GoreShapes.Row,
	frame: CFrame,
	first: boolean,
	ground: Ground?
): boolean
	local middle, normal = frame.Position, frame.UpVector
	local spot = frame * Vector3.new(row.at.X, 0, row.at.Z)
	if ground then
		local lay = GoreShapes.lay(spot, normal, frame:VectorToWorldSpace(row.at.LookVector))
		if onFace(ground, lay, row.size) then
			put(mark, row, lay * CFrame.new(0, row.at.Y + lifted * LIFT, 0))
			return true
		end
	end
	local at, up = spot, normal
	if not first then
		local hit = restOf(middle, spot, normal)
		if not hit then
			return false
		end
		-- One surface with the middle's when it is only a bump away; else its own.
		at, up = hit.Position, hit.Normal
	end

	local way = frame:VectorToWorldSpace(row.at.LookVector)
	local lay, size = fit(GoreShapes.lay(at, up, way), row.size)
	if not lay then
		return false
	end
	if up.Y > FLAT_ENOUGH and (size.X > 0.45 or size.Z > 0.45) then
		lay += up * riseUnder(lay.Position, lay, up, size.X * 0.7, size.Z * 0.7)
	end
	put(mark, row, lay * CFrame.new(0, row.at.Y + lifted * LIFT, 0), size)
	return true
end

-- ── later ───────────────────────────────────────────────────────────────────

--[[ Runs something when it is due, and never too much in one frame: nobody sees which of
     sixty splats came two frames late. ]]
function GoreMarks.after(seconds: number, run: () -> ())
	table.insert(tasks, { due = os.clock() + seconds, run = run })
end

--[[ Runs something now, if this frame still has time for it, and else in one of the next.
     One kill is drawn in the frame it happens; a crowd that dies at once shares a few. ]]
function GoreMarks.soon(run: () -> ())
	if spent >= FRAME_TIME then
		table.insert(tasks, { due = 0, run = run })
		return
	end
	local began = os.clock()
	run()
	spent += os.clock() - began
end

local function runTasks(now: number)
	spent = 0
	if #tasks == 0 then
		return
	end
	local began = os.clock()
	local done = 0
	local index = 1
	while index <= #tasks do
		local entry = tasks[index]
		if entry.due <= now then
			table.remove(tasks, index)
			entry.run()
			done += 1
			spent = os.clock() - began
			if done >= FRAME_LEAST and spent >= FRAME_TIME then
				return
			end
		else
			index += 1
		end
	end
end

--[[ Whether what something was about to land on is still there. A shot that breaks a window
     or a crate breaks it on its way to the zombie, and a door swings while blood is in the
     air. ]]
local function stillThere(hit: Landing): boolean
	local part = hit.part
	if part and (part.Parent == nil or part.Transparency >= UNSEEN) then
		return false
	end
	if insideBroken(hit.position) then
		return false
	end
	return cast(hit.position + hit.normal * 0.15, hit.normal * -0.3) ~= nil
end

-- ── splats and what runs from them ──────────────────────────────────────────

--[[ One run, out from under a splat: it starts `edge` below `from`, which is somewhere on the
     splat, and shows from its rim. `down` is straight down the wall, whichever way it leans. ]]
local function layRun(
	from: Vector3,
	normal: Vector3,
	down: Vector3,
	length: number,
	width: number,
	edge: number,
	bead: boolean,
	part: BasePart?,
	ground: Ground?,
	late: number
)
	local top = from + down * edge * 0.7
	-- The splat it comes from may itself have been cut short, at a window above it.
	local under, room = 0, 0
	if ground then
		under, room = faceRoom(ground, top, -down, edge * 1.2), faceRoom(ground, top, down, length)
	elseif holds(from, normal, top) then
		under, room = roomOn(top, normal, -down, edge * 1.2), roomOn(top, normal, down, length)
	end
	from = top
	if room < width * 3 then
		return
	end
	local mark: Mark? = GorePieces.take(runs, from)
	if not mark then
		return
	end
	start(mark, "Run", { position = from, normal = normal, part = part })
	mark.long = room
	mark.wide = width
	mark.under = under
	mark.middle = GoreShapes.lay(from + normal * (0.014 + lifted * LIFT), normal, down)
	mark.growTime = if still then 0 else BLOOD.RunTime
	mark.grownAt = os.clock() + mark.growTime + late
	mark.reach = room + under
	mark.used = if bead then 2 else 1
	for index = 1, mark.used do
		local part2 = mark.pieces[index].part
		part2.Color = GoreShapes.RunColor
		part2.Reflectance = BLOOD.Wet
	end
	if mark.growTime <= 0 then
		mark.grownAt = os.clock()
	end
end

--[[
	A splat where something landed. `power` and `size` as GoreShapes has them.

	The whole of it is fitted here and not when the shot was fired: whatever it is about
	to land on may have broken on the way.
]]
local function land(hit: Landing, size: number, power: number, seed: number, near: boolean)
	local part = hit.part
	local mark: Mark? = GorePieces.take(splats, hit.position)
	if not mark then
		return
	end
	start(mark, "Splat", hit)

	local rng = Random.new(seed)
	local normal = hit.normal
	--[[ How flat it came in, 0 straight on and 1 along the surface. Blood that hits a wall
	     head-on has no way to go but up and round; with some of the way it was going, it
	     goes that way. ]]
	local unit = hit.velocity.Unit
	local flat = unit - normal * unit:Dot(normal)
	local glance = flat.Magnitude
	local along = flat
	if math.abs(normal.Y) < WALL then
		along += Vector3.yAxis * (1 - glance) * 0.8 + normal:Cross(Vector3.yAxis) * rng:NextNumber(-0.4, 0.4)
	end
	local frame = GoreShapes.lay(hit.position, normal, along)
	local spread = 0.62 + (1 - glance) * 1.5
	local fine = near and detail > 2 and fines.limit > 0
	local rows = GoreShapes.splat(
		rng,
		size,
		power * (0.45 + 0.55 * glance),
		spread,
		if fine then 3 else math.min(detail, 2)
	)
	local span = spanOf(rows)
	local ground = groundOf(part, frame, span, span)
	for index = 1, math.min(#rows, GoreShapes.SplatRows[math.min(detail, 2)]) do
		if WHOLE then
			rows[index].color = INK.Blood
		end
		if not settle(mark, rows[index], frame, index == 1, ground) and index == 1 then
			dropMark(mark)
			return
		end
	end

	if fine then
		local trim: Mark? = GorePieces.take(fines, hit.position)
		if trim then
			start(trim, "Fine", hit)
			for index = GoreShapes.SplatRows[2] + 1, #rows do
				settle(trim, rows[index], frame, false, ground)
			end
			trim.owner = mark
			mark.trim = trim
		end
	end

	if math.abs(normal.Y) < WALL and runs.limit > 0 then
		local side = normal:Cross(Vector3.yAxis).Unit
		local down = side:Cross(normal).Unit
		if down.Y > 0 then
			down = -down
		end
		local count = math.clamp(math.floor(size * 2.4), 1, if detail > 2 then 4 else 2)
		--[[ The others are measured by how far the longest gets, or on a low wall all of them
		     would end in one line at its foot. ]]
		local wanted = rng:NextNumber(1.4, 1.9) * (0.6 + size) + size * 0.4
		local strip =
			groundOf(part, GoreShapes.lay(hit.position + down * wanted * 0.5, normal, down), size, wanted)
		local longest = (
			if strip
				then faceRoom(strip, hit.position, down, wanted)
				else roomOn(hit.position, normal, down, wanted)
		) - size * 0.35
		local first = rng:NextInteger(0, count - 1)
		for index = 1, count do
			local which = (index + first) % count + 1
			local share = RUN_LENGTHS[which]
			local across = (index - (count + 1) * 0.5) * 0.25 + rng:NextNumber(-0.08, 0.08)
			-- It comes out from under the lower edge of the splat, which is an oval.
			local edge = size * 0.5 * math.sqrt(1 - math.min(math.abs(across) * 2, 0.95) ^ 2)
			layRun(
				hit.position + side * across * size,
				normal,
				down,
				longest * share * rng:NextNumber(0.9, 1.1),
				rng:NextNumber(0.04, 0.06) + 0.025 * share,
				edge,
				which == 1 or (which < 4 and rng:NextNumber() < 0.6),
				part,
				strip,
				rng:NextNumber(0.1, 0.6)
			)
		end
	end
end

--[[ Throws a splat's worth of blood. It is drawn when it gets there. `far` is how far it is
     from the camera, which decides how finely. When what it was going to hit has gone by
     then it flies on, once: out through the window the same shot broke. ]]
function GoreMarks.splat(
	from: Vector3,
	velocity: Vector3,
	size: number,
	power: number,
	seed: number,
	far: number,
	again: boolean?,
	within: number?
)
	if not BLOOD.DecalEnabled then
		return
	end
	local hit = GoreMarks.throw(from, velocity)
	if hit and (not within or (hit.position - from).Magnitude <= within) then
		GoreMarks.after(hit.seconds, function()
			if stillThere(hit) then
				land(hit, size, power, seed, far < 45)
			elseif not again then
				GoreMarks.splat(hit.position, hit.velocity, size, power, seed, far, true)
			end
		end)
	end
end

-- ── pools ───────────────────────────────────────────────────────────────────

local function growPool(mark: Mark, share: number)
	for index = 1, mark.used do
		local full, home = mark.full[index], mark.home[index]
		if full.X <= 0 then
			continue -- taken away with what it lay on
		end
		local from = mark.from[index]
		local grown = math.clamp((share - from) / (1 - from), 0, 1)
		grown = 1 - (1 - grown) * (1 - grown)
		local part = mark.pieces[index].part
		if grown <= 0.02 then
			part.Transparency = 1
			continue
		end
		part.Size = Vector3.new(math.max(full.X * grown, 0.05), full.Y, math.max(full.Z * grown, 0.05))
		-- Out from the middle as it spreads, along the floor it will lie on.
		local gap = home.Position - mark.middle.Position
		part.CFrame = home - gap * (1 - grown)
		part.Transparency = 0
	end
end

--[[
	A pool, spreading from under `above`. Only on a floor that is close below, `reach`
	studs at most: a body hung over an edge does not bleed on the street under it.

	On a slope it reaches downhill, and on anything steeper than a ramp there is none.

	`body` is whose it is where bodies stay whole: a small dark stain, none where one lies
	already, and it goes when the body does.
]]
function GoreMarks.pool(
	above: Vector3,
	size: number,
	seed: number,
	reach: number,
	seconds: number?,
	black: boolean?,
	body: Instance?
)
	if not BLOOD.PoolEnabled then
		return
	end
	if body then
		for _, slot in pools.slots do
			if slot.live and slot.body and (slot.at - above).Magnitude < LITTLE.Apart then
				return
			end
		end
	end
	refreshWorld()
	local hit = cast(above + Vector3.new(0, 0.6, 0), Vector3.new(0, -reach - 0.6, 0))
	if not hit or isWater(hit) or hit.Normal.Y < FLAT_ENOUGH or insideBroken(hit.Position) then
		return
	end
	local mark: Mark? = GorePieces.take(pools, hit.Position)
	if not mark then
		return
	end
	local normal = hit.Normal
	start(mark, "Pool", { position = hit.Position, normal = normal, part = hostOf(hit) })
	mark.fresh = GoreShapes.PoolColor
	mark.life = seconds or BLOOD.PoolLifetime

	local rng = Random.new(seed)
	local downhill = normal * Vector3.new(1, 0, 1)
	local steep = downhill.Magnitude
	local along = if steep > 0.05 then downhill else Vector3.zAxis
	local frame = GoreShapes.lay(hit.Position, normal, along)
	if steep <= 0.05 then
		frame *= CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	end
	mark.middle = frame
	local scorch = GoreConfig.Scorch
	local rows = if black
		then GoreShapes.pool(rng, size, detail, scorch.Color, 0)
		elseif body then GoreShapes.pool(rng, size, detail, LITTLE.StainColor, LITTLE.StainShine)
		else GoreShapes.pool(rng, size, detail)
	local span = spanOf(rows) * (1 + steep)
	local ground = groundOf(mark.host, frame, span, span)
	if black then
		mark.fresh = scorch.Color
		mark.dries = false
	elseif body then
		mark.body = body
		mark.dries = false
		mark.life = math.huge
	end
	for index, row in rows do
		if steep > 0.05 then
			-- Everything a little further down, and longer that way.
			row.at = row.at + Vector3.new(0, 0, -steep * size * 0.5 + row.at.Z * steep)
		end
		if not settle(mark, row, frame, index == 1, ground) and index == 1 then
			dropMark(mark)
			return
		end
	end
	if not still and not black then
		mark.growTime = BLOOD.PoolGrowTime
		mark.grownAt = os.clock() + BLOOD.PoolGrowTime
		growPool(mark, 0.02)
	end
end

-- ── single drops ────────────────────────────────────────────────────────────

local DROP_ROW: GoreShapes.Row = {
	mesh = Enum.MeshType.Sphere,
	size = Vector3.one,
	at = CFrame.identity,
	color = INK.Fresh,
	shine = BLOOD.Wet,
}

local function sendDrop(mark: Mark, from: Vector3, velocity: Vector3)
	local hit = GoreMarks.throw(from, velocity)
	mark.hit = hit
	mark.flying = true
	mark.thrownAt = os.clock()
	mark.from0 = from
	mark.speed0 = velocity
	mark.lands = mark.thrownAt + (if hit then hit.seconds else FALL_STEP * FALL_STEPS)
end

--[[ Where it comes down it is an oval along its flight: round from straight above, and the
     flatter it came in the longer. ]]
local function landDrop(mark: Mark)
	local hit = mark.hit
	if not hit then
		dropMark(mark)
		return
	end
	if not stillThere(hit) then
		if mark.again or still then
			dropMark(mark)
		else
			mark.again = true
			sendDrop(mark, hit.position, hit.velocity)
		end
		return
	end
	local part = hit.part
	mark.flying = false
	mark.hit = nil
	mark.at = hit.position
	mark.host = part
	mark.hostAt = if part then part.CFrame else CFrame.identity
	mark.bornAt = os.clock()
	local steep = math.max(math.abs(hit.velocity.Unit:Dot(hit.normal)), 0.26)
	local wide = mark.wide * 1.3
	local size = Vector3.new(wide, 0.05, wide / steep)
	local lay: CFrame? = GoreShapes.lay(hit.position, hit.normal, hit.velocity)
	local ground = groundOf(part, lay :: CFrame, size.X, size.Z)
	if not ground or not onFace(ground, lay :: CFrame, size) then
		lay, size = fit(lay :: CFrame, size)
	end
	if not lay then
		dropMark(mark)
		return
	end
	lifted = (lifted + 1) % LIFTS
	mark.used = 0
	DROP_ROW.size = size
	put(mark, DROP_ROW, lay * CFrame.new(0, 0.012 + lifted * LIFT, 0))
end

--[[ One drop, seen in the air and then where it falls. The same part is both, so the drop
     that lands is the one that flew. ]]
function GoreMarks.drop(from: Vector3, velocity: Vector3, wide: number)
	if not BLOOD.DecalEnabled then
		return
	end
	local mark: Mark? = GorePieces.take(drops, from)
	if not mark then
		return
	end
	start(mark, "Drop", { position = from, normal = Vector3.yAxis, part = nil })
	mark.life = BLOOD.DropLifetime
	mark.wide = wide
	sendDrop(mark, from, velocity)
	if still then
		landDrop(mark)
		return
	end
	DROP_ROW.size = Vector3.new(wide, wide, wide * 2)
	put(mark, DROP_ROW, CFrame.new(from))
end

local function fly(mark: Mark, now: number)
	if now >= mark.lands then
		landDrop(mark)
		return
	end
	local seconds = now - mark.thrownAt
	local velocity = mark.speed0 + FALL * seconds
	local at = mark.from0 + mark.speed0 * seconds + FALL * (seconds * seconds * 0.5)
	-- Pulled out along its way, and rounder as it slows at the top.
	local long = mark.wide * math.clamp(1.2 + velocity.Magnitude * 0.07, 1.2, 5)
	local part = mark.pieces[1].part
	part.Size = Vector3.new(mark.wide * 0.7, mark.wide * 0.7, long)
	if velocity.Magnitude < 0.01 then
		part.CFrame = CFrame.new(at)
		return
	end
	local up = if math.abs(velocity.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	part.CFrame = CFrame.lookAt(at, at + velocity, up)
end

-- ── what happens to a mark afterwards ───────────────────────────────────────

--[[ The surface has moved, or gone. A mark on it goes along: hung in the air where a door
     used to be, it was the one thing in the doorway. ]]
local function follow(mark: Mark)
	local host = mark.host
	if not host then
		return
	end
	if host.Parent == nil then
		dropMark(mark)
		return
	end
	local now = host.CFrame
	if now == mark.hostAt then
		return
	end
	local moved = now * mark.hostAt:Inverse()
	mark.hostAt = now
	mark.at = moved * mark.at
	mark.middle = moved * mark.middle
	for index = 1, mark.used do
		mark.home[index] = moved * mark.home[index]
		local part = mark.pieces[index].part
		part.CFrame = moved * part.CFrame
	end
end

local function dry(mark: Mark, now: number)
	local step = math.min(math.floor((now - mark.bornAt) / BLOOD.DryTime * BLOOD.DrySteps), BLOOD.DrySteps)
	if step == mark.step then
		return
	end
	mark.step = step
	local share = step / BLOOD.DrySteps
	-- The bright red goes first; the brown takes the rest of the minute.
	local color = if share < 0.34
		then mark.fresh:Lerp(INK.Blood, share / 0.34)
		else INK.Blood:Lerp(INK.Dry, (share - 0.34) / 0.66)
	local shine = BLOOD.Wet + (BLOOD.Damp - BLOOD.Wet) * share
	for index = 1, mark.used do
		local part = mark.pieces[index].part
		part.Color = color
		part.Reflectance = shine
	end
end

--[[ Going: every oval shrinks where it lies, so a splat breaks up into spots and the spots
     dry out. Fading them instead would show each oval through the next. ]]
local function go(mark: Mark, now: number)
	local left = 1 - (now - mark.goingAt) / mark.goingFor
	if left <= 0 then
		dropMark(mark)
		return
	end
	local trim = mark.trim
	if trim and trim.goingAt == 0 then
		trim.goingAt, trim.goingFor = mark.goingAt, mark.goingFor
	end
	for index = 1, mark.used do
		local full = mark.full[index]
		if full.X > 0 then
			mark.pieces[index].part.Size =
				Vector3.new(math.max(full.X * left, 0.02), full.Y, math.max(full.Z * left, 0.02))
		end
	end
end

local function growRun(mark: Mark, share: number)
	-- Quick at first and slower as the thread thins out.
	local grown = 1 - (1 - share) * (1 - share)
	if grown <= 0.03 then
		return
	end
	local size1, at1, size2, at2 = GoreShapes.run(mark.long, mark.wide, grown, mark.under)
	local thread = mark.pieces[1].part
	thread.Size, thread.CFrame = size1, mark.middle * at1
	thread.Transparency = 0
	mark.full[1], mark.home[1] = size1, thread.CFrame
	if mark.used > 1 then
		local bead = mark.pieces[2].part
		bead.Size, bead.CFrame = size2, mark.middle * at2
		bead.Transparency = 0
		mark.full[2], mark.home[2] = size2, bead.CFrame
	end
end

local function grow(mark: Mark, now: number)
	local steps = GROW_STEPS[detail]
	local share = if mark.growTime > 0 then math.clamp(1 - (mark.grownAt - now) / mark.growTime, 0, 1) else 1
	local step = math.floor(share * steps)
	if step ~= mark.growStep then
		mark.growStep = step
		if mark.kind == "Run" then
			growRun(mark, step / steps)
		else
			growPool(mark, math.max(step / steps, 0.02))
		end
	end
	if now >= mark.grownAt then
		mark.grownAt = 0
	end
end

local RINGS = {} :: { GorePieces.Ring }

--[[ Every frame: what is in the air, what is due, and what stands on something that moved.
     A comparison a mark, for marks that are nearly all lying still. ]]
function GoreMarks.step(now: number)
	runTasks(now)
	for _, slot in drops.slots do
		if slot.live and slot.flying then
			fly(slot, now)
		end
	end
	for _, ring in RINGS do
		for _, slot in ring.slots do
			if slot.live and slot.host then
				follow(slot)
			end
		end
	end
end

-- Twenty times a second: growing, drying and going.
function GoreMarks.sweep(now: number)
	for _, ring in RINGS do
		for _, slot in ring.slots do
			local mark = slot :: Mark
			if not mark.live or mark.flying then
				continue
			end
			-- Hidden, and nobody said so: it broke out of this client's hearing.
			local host = mark.host
			if host and host.Transparency >= UNSEEN then
				dropMark(mark)
				continue
			end
			if mark.goingAt > 0 then
				go(mark, now)
				continue
			end
			if mark.grownAt > 0 then
				grow(mark, now)
			end
			if mark.dries then
				dry(mark, now)
			end
			local body = mark.body
			if body and (body.Parent == nil or body:GetAttribute(GOING) == true) then
				mark.goingAt = now
				mark.goingFor = LITTLE.GoTime
			elseif now - mark.bornAt > mark.life then
				mark.goingAt = now
				mark.goingFor = BLOOD.GoTime
			end
		end
	end
	for index = #broken, 1, -1 do
		if broken[index].until_ <= now then
			table.remove(broken, index)
		end
	end
end

-- ── taking it away ──────────────────────────────────────────────────────────

--[[ Cuts what still lies beside a box that is empty now back to what is left to lie on: a
     splat across two boards reached over the one that broke. ]]
local function refit(mark: Mark)
	mark.unsure = false
	if mark.kind == "Run" then
		local lay = mark.middle
		mark.long = roomOn(lay.Position, lay.UpVector, lay.LookVector, mark.long)
		if mark.long < mark.wide * 3 then
			dropMark(mark)
		elseif mark.grownAt == 0 then
			growRun(mark, 1)
		end
		return
	end
	for index = 1, mark.used do
		local full = mark.full[index]
		if full.X > 0 then
			local lay, left = fit(mark.home[index], full)
			local part = mark.pieces[index].part
			if not lay then
				GorePieces.hide(mark.pieces[index])
				mark.full[index] = Vector3.zero
			elseif left ~= full then
				mark.full[index], mark.home[index] = left, lay
				if mark.grownAt == 0 then
					part.Size, part.CFrame = left, lay
				end
			end
		end
	end
end

--[[ The blood off a box that is empty now. The middle of a splat takes the rest of it along;
     a drop of one that lay across two boards goes with its own board. ]]
function GoreMarks.clear(cframe: CFrame, size: Vector3)
	local half = size * 0.5 + Vector3.one * BROKEN_MARGIN
	table.insert(broken, { cframe = cframe, half = half, until_ = os.clock() + BROKEN_MEMORY })
	local reach = half.Magnitude
	for _, ring in RINGS do
		for _, slot in ring.slots do
			local mark = slot :: Mark
			if not mark.live or mark.flying or (mark.at - cframe.Position).Magnitude > reach + mark.reach then
				continue
			end
			if insideBox(cframe, half, mark.at) then
				dropMark(mark)
				continue
			end
			for index = 1, mark.used do
				if insideBox(cframe, half, mark.pieces[index].part.Position) then
					if mark.kind == "Run" then
						dropMark(mark)
						break
					end
					GorePieces.hide(mark.pieces[index])
					mark.full[index] = Vector3.zero
				end
			end
			-- Once, however many boards the same blast takes out from around it.
			if mark.live and not mark.unsure then
				mark.unsure = true
				GoreMarks.after(0, function()
					if mark.live and mark.unsure and mark.goingAt == 0 then
						refit(mark)
					end
				end)
			end
		end
	end
end

-- All of it: a new map, or a player who asked for none.
function GoreMarks.empty()
	table.clear(tasks)
	table.clear(broken)
	worldAt = -math.huge
	for _, ring in RINGS do
		GorePieces.empty(ring)
	end
end

-- ── sizes ───────────────────────────────────────────────────────────────────

function GoreMarks.counts(): { splats: number, runs: number, pools: number, drops: number }
	return {
		splats = GorePieces.count(splats),
		runs = GorePieces.count(runs),
		pools = GorePieces.count(pools),
		drops = GorePieces.count(drops),
	}
end

function GoreMarks.setStill(value: boolean)
	still = value
end

--[[ `share` is how much of each ring may be used, and `fineness` how finely it is drawn, both
     from the settings; the rings themselves are the device's. ]]
function GoreMarks.setShare(share: number, splatShare: number, fineness: number)
	detail = fineness
	GorePieces.setLimit(splats, math.max(math.floor(splats.size * share * splatShare), 3))
	GorePieces.setLimit(fines, if fineness > 2 then math.floor(fines.size * share * splatShare) else 0)
	GorePieces.setLimit(runs, math.floor(runs.size * share * splatShare))
	GorePieces.setLimit(pools, math.max(math.floor(pools.size * share), 3))
	GorePieces.setLimit(drops, math.max(math.floor(drops.size * share), 4))
end

function GoreMarks.build(parent: Instance, slots: GoreConfig.Slots)
	folder = parent
	detail = slots.Detail
	local coarse = math.min(slots.Detail, 2)
	splats = GorePieces.ring(slots.Splats, newMark(GoreShapes.SplatRows[coarse], "FL_Blood"), dropMark)
	fines = GorePieces.ring(
		slots.Fine,
		newMark(GoreShapes.SplatRows[3] - GoreShapes.SplatRows[2], "FL_Blood"),
		dropMark
	)
	runs = GorePieces.ring(slots.Runs, newMark(2, "FL_Blood"), dropMark)
	pools = GorePieces.ring(slots.Pools, newMark(GoreShapes.PoolRows[slots.Detail], "FL_Blood"), dropMark)
	drops = GorePieces.ring(slots.Drops, newMark(1, "FL_Blood"), dropMark)
	RINGS = { splats, fines, runs, pools, drops }
end

-- Makes a few of the slots that are missing. True once they are all there.
function GoreMarks.fill(): boolean
	for _, ring in RINGS do
		if not GorePieces.fill(ring, 1) then
			return false
		end
	end
	return true
end

return GoreMarks
