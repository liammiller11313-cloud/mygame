--!nonstrict
--[[
	TowerPuzzleSpots — where each light tower's puzzle goes: the fuse, the
	note, the tag, a can of fuel or the one with the key, SpotMin to SpotMax
	studs out on the side the team comes from, and the junction box on the tower itself (CampaignConfig.
	TowerPuzzles). Chosen at prep, inside CampaignService:onPrep after
	Finale.arm and before the item restock, so the pads under the spots are
	reserved before anything restocks onto them. Nothing is built here: the
	props go up only when the tower unlocks (Campaign/TowerPuzzleProps).

	A plain module its owner (Campaign/TowerPuzzles) requires, not a
	registered service. Nothing runs at require time, and nothing here
	yields: the prep must not.

	── THE ORDER OF THINGS (`plan`) ────────────────────────────────────────────
	  1. The junction box's mount, for every kind: on the face of the tower
	     beside its Panel ("Face"), else standing on the ground in front
	     ("Ground"), else hung in the air just in front ("Plate", the last
	     resort, which always exists).
	  2. A Panel puzzle needs nothing else: there is nothing to find.
	  3. An author's "Light Tower Puzzle Spot n" for this tower wins and is
	     trusted ("Marker"): the floor under it, up to MarkerDrop down (with
	     none, the junction box, and a warning). An unnumbered one goes to the
	     nearest tower within MarkerReach.
	  4. Otherwise the candidates (free item pads and ring samples SpotMin to
	     SpotMax out, scored toward SpotTarget and the team's side) are
	     measured best first, cheapest test first, and judged. The best
	     "Open" one wins, else the best "Covered" one, with up to SpotKeep - 1
	     spares behind it for the unlock's recheck.
	  5. None: the same on the ring just outside the tower's (NearRadii),
	     "Near". None again: the thing goes on the junction box ("Junction").
	     A tower is never sealed for good.
	A puzzle with more than one thing to find (cans, a torn note) is planned once
	for each: the later ones are `more`, which never take an author's marker (there
	is one, and the first has it) and keep SpotFromSpot from the ones before.
	The pad a spot came from, and any free pad within PAD_NEAR of it, is
	reserved (ItemPlacer:reservePad) and listed in plan.pads, which
	TowerPuzzles releases at teardown; a plan that throws releases its own
	first. A spare's are not: TowerPuzzles reserves them (`reserve`) only if
	it takes that spare at the unlock, so the unlock's recheck looks for an
	item on it too.

	── WHAT A SPOT MUST BE (`judge`, in this order) ────────────────────────────
	A floor (never a Roof, Wall or Ceiling: ModelKit.groundBelow), within
	SpotRise of the ring's floor, out of the water, with a SpotRoom box of
	nothing solid over it, a way to it from the ring's edge (floor probes every
	SpotPathStep, never a step up of more than SpotStepUp or down of more than
	SpotStepDown, nothing at knee or chest height between probes; one bend of
	DetourAngle either way allowed when the straight way is blocked), and
	clear of another tower's ring, the radio mast, Wally, the workbench, the
	spawn and the other towers' spots. "Open" with SpotSky of sky over it and
	a straight way; otherwise "Covered".

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	Every raycast and box query of the search is counted against the tower's
	RayBudget, and the search stops when it is spent (then Near gets what is
	left, then Junction). The junction box's mount is measured first and
	always, a handful of rays, and counted in plan.rays too.

	── WHAT IS PURE ────────────────────────────────────────────────────────────
	kindFor, dealPanels, candidates, judge (and stepOk, legOk and wayOf
	under it), pick, searchSpot and junctionAims read their arguments and the
	config and nothing else; searchCentre is searchSpot over the real floor.
	scripts/campaign_puzzles.py ports each of them line for line, runs the
	port against the real config and synthetic worlds (an open field, fences,
	an awning, a platform, a pond, a ditch, a drop, the mast, another tower,
	pads, walled yards, starved budgets) through a mirror of the measuring
	below, and holds each to the exact Luau it was ported from: change one
	without the other and it fails. Change the measuring and change its
	mirror there too.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)

local ModelKit = require(script.Parent.ModelKit)
local Types = require(script.Parent.Types)

type Ctx = Types.Ctx
type Tower = Types.Tower
type PuzzlePlan = Types.PuzzlePlan

-- An FL_ItemSpawn pad as `candidates` takes it: its top, and the pad.
export type Pad = { position: Vector3, part: BasePart? }

-- One spot to measure, `candidates`' answer, best (lowest score) first.
export type Candidate = {
	position: Vector3, -- a ring sample on the ring's level, or a pad's top
	radius: number, -- flat studs from the ring's centre
	off: number, -- degrees off the front, 0..180
	pad: BasePart?,
	score: number,
}

--[[ One stretch of a way, as measured: the floor height of the start, of
     every probe (false: none there) and, once every probe passed, of the
     goal; `blocked[i]` whether the knee or chest ray from floor i to floor
     i + 1 met something; `reached` once it got to the goal. ]]
export type Leg = { floors: { number | false }, blocked: { boolean }, reached: boolean }

-- A way from the ring's edge to a spot: whether its start has room to stand in, and its legs.
export type Way = { clear: boolean, legs: { Leg } }

--[[ What was measured at one spot, each field nil until measured (the search
     stops measuring a spot at the first test it fails, and when the ray
     budget runs out). Distances are flat studs, math.huge when there is
     nothing to be near. ]]
export type Measure = {
	ringY: number,
	floor: number?,
	wet: boolean?,
	room: boolean?,
	sky: boolean?,
	ways: { Way }?, -- [1] the straight way, then the detours tried
	other: number?, -- to the nearest other tower's ring centre
	mast: number?, -- to the radio mast's foot
	inMast: boolean?, -- inside the mast's footprint, SPOT_MAST_PAD all round
	wally: number?,
	bench: boolean?, -- within SpotFromBench of the workbench (Round/GunBench)
	spawn: number?,
	spot: number?, -- to the nearest spot another tower already took
}

-- A judged spot: `tier` when it passed, `reason` when it did not.
export type Verdict = { position: Vector3, ok: boolean, tier: string?, reason: string?, pad: BasePart? }

local PUZZLES = CampaignConfig.TowerPuzzles
local TOWERS = CampaignConfig.Towers
local MODELS = CampaignConfig.Models

local UP = Vector3.yAxis

-- judge's word for a spot whose measuring was cut short (the ray budget ran out): never a pass.
local UNMEASURED = "unmeasured"
-- searchSpot: this many bearings tried round the thing, and a floor no further than this off its own.
local SEARCH_BEARINGS = 8
local SEARCH_STEP = 3
-- junctionAims without a Panel: either side of the tower's middle, this far along it.
local JUNCTION_SLIDE = 2.5

-- Item spawn pads (ItemPlacer's tag); a free one this near a chosen spot, and
-- no further above or below it than PAD_RISE, is reserved with it.
local TAG_PAD = "FL_ItemSpawn"
local PAD_NEAR = 2.5
local PAD_RISE = 4
-- The room box sits this far over the floor; the ring's edge needs this much room to set out from.
local ROOM_LIFT = 0.15
local EDGE_ROOM = Vector3.new(1.5, 3, 1.5)
-- The water ray starts this far over ringY + SpotRise and stops this far over the floor.
local WATER_LIFT = 2
local WATER_STOP = 0.05
-- The sky ray starts this far over the floor.
local SKY_LIFT = 0.5
-- recheck: the floor must be within this of where it was.
local RECHECK_STEP = 1
-- A part this transparent is nothing to mount on.
local INVISIBLE = 0.95
-- The face a junction box bolts to: no more than this up or down (|normal.Y|),
-- looking out no further than this off the front (normal . front), and the
-- box's middle at least JunctionSize.X / 2 + JUNCTION_CLEAR from the Panel's.
local FLAT_FACE = 0.3
local FACING = 0.5
local JUNCTION_CLEAR = 1.2
-- The face ray starts this far in front of the tower's box and goes this far past its middle.
local JUNCTION_REACH = 3
local JUNCTION_PAST = 0.5
-- The box stands this far off the face.
local JUNCTION_GAP = 0.03
-- "Ground": this far out from the tower's box and this far along it, on floor no
-- further than GROUND_STEP off the ring's, with GROUND_ROOM spare all round.
local GROUND_OUT = 1.8
local GROUND_ALONG = 3
local GROUND_STEP = 3
local GROUND_ROOM = 0.3
-- "Plate": this far out from the tower's box.
local PLATE_OUT = 0.6
-- The mast's footprint is its solid parts (no more see-through than INVISIBLE,
-- and no thinner than MAST_THIN across their middle side: not a guy wire or a
-- strut) that reach down to within MAST_LOW of its foot, their middles within
-- MAST_REACH of it across (not a guy wire's anchor block); a spot keeps
-- SPOT_MAST_PAD clear of it all round.
local MAST_THIN = 1
local MAST_LOW = 10
local MAST_REACH = 30
local SPOT_MAST_PAD = 2

-- Debug.DrawSites.
local DRAW_SPOT = Color3.fromRGB(255, 140, 30)
local DRAW_SPARE = Color3.fromRGB(255, 220, 40)
local DRAW_REJECTED = Color3.fromRGB(130, 130, 130)
local DRAW_JUNCTION = Color3.fromRGB(40, 220, 235)

local TowerPuzzleSpots = {}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Campaign.Puzzles] " .. message)
end

local function flatUnit(vector: Vector3): Vector3?
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 1e-3 then level.Unit else nil
end

-- ════════════════════════════════════════════════════════════════════════════
--  The pure core (ported to scripts/campaign_puzzles.py and pinned)
-- ════════════════════════════════════════════════════════════════════════════

-- The kind of puzzle light tower `index` gets with the ladder off: TowerPuzzles.Kinds, wrapping past the end.
function TowerPuzzleSpots.kindFor(index: number): string
	local kinds = PUZZLES.Kinds
	return kinds[(math.max(math.floor(tonumber(index) or 1), 1) - 1) % #kinds + 1]
end

--[[ `count` generator panel kinds (GeneratorConfig.Kind) for this round's
     Panel towers, in tower order: TowerPuzzles.OldPanels shuffled with
     `random`, handed out without repeats while they last. ]]
function TowerPuzzleSpots.dealPanels(count: number, random: Random): { string }
	local pool = table.clone(PUZZLES.OldPanels)
	for index = #pool, 2, -1 do
		local swap = random:NextInteger(1, index)
		pool[index], pool[swap] = pool[swap], pool[index]
	end
	local dealt = {}
	for slot = 1, math.max(math.floor(count), 0) do
		table.insert(dealt, pool[(slot - 1) % #pool + 1])
	end
	return dealt
end

--[[ Where to look, best first: every pad of `pads` a flat SpotMin to SpotMax
     from the ring's `centre`, and SpotRadii x SpotBearings ring samples
     measured round from `front` (with `near`, NearRadii x SpotBearings ring
     samples and no pads). Score: |radius - SpotTarget|, plus
     SpotApproachPenalty for every 90 degrees off the front, less SpotPadBonus
     for a pad, plus a jitter of up to SpotJitter from `random`. ]]
function TowerPuzzleSpots.candidates(
	centre: Vector3,
	front: Vector3,
	pads: { Pad },
	random: Random,
	near: boolean?
): { Candidate }
	local list = {}
	if not near then
		for _, pad in pads do
			local flat = Vector3.new(pad.position.X - centre.X, 0, pad.position.Z - centre.Z)
			local radius = flat.Magnitude
			if radius >= PUZZLES.SpotMin and radius <= PUZZLES.SpotMax then
				local off = math.deg(math.acos(math.clamp(flat.Unit:Dot(front), -1, 1)))
				table.insert(list, {
					position = pad.position,
					radius = radius,
					off = off,
					pad = pad.part,
					score = math.abs(radius - PUZZLES.SpotTarget)
						+ PUZZLES.SpotApproachPenalty * off / 90
						- PUZZLES.SpotPadBonus
						+ random:NextNumber(0, PUZZLES.SpotJitter),
				})
			end
		end
	end
	local radii = if near then PUZZLES.NearRadii else PUZZLES.SpotRadii
	local step = 360 / PUZZLES.SpotBearings
	for _, radius in radii do
		for bearing = 0, PUZZLES.SpotBearings - 1 do
			local degrees = bearing * step
			local off = math.min(degrees, 360 - degrees)
			local c, s = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
			local out = Vector3.new(front.X * c - front.Z * s, 0, front.X * s + front.Z * c)
			table.insert(list, {
				position = centre + out * radius,
				radius = radius,
				off = off,
				pad = nil,
				score = math.abs(radius - PUZZLES.SpotTarget)
					+ PUZZLES.SpotApproachPenalty * off / 90
					+ random:NextNumber(0, PUZZLES.SpotJitter),
			})
		end
	end
	table.sort(list, function(a: Candidate, b: Candidate): boolean
		return a.score < b.score
	end)
	return list
end

--[[ One step of a way: from a probe's floor height `from` to the next one's
     `to` (false: no floor there), `blocked` when its knee or chest ray met
     something. ]]
local function stepOk(from: number, to: number | false, blocked: boolean): boolean
	return to ~= false
		and to - from <= PUZZLES.SpotStepUp
		and from - to <= PUZZLES.SpotStepDown
		and not blocked
end

-- A leg walked all the way to its goal, every step passing.
local function legOk(leg: Leg): boolean
	local floors = leg.floors
	if not leg.reached or #floors < 2 or floors[1] == false then
		return false
	end
	for index = 2, #floors do
		if not stepOk(floors[index - 1], floors[index], leg.blocked[index - 1] == true) then
			return false
		end
	end
	return true
end

--[[ How a spot is reached: "Straight" when the first way (straight out from
     the ring's edge) passes, "Detour" when a later one does, nil when none
     does. ]]
local function wayOf(ways: { Way }): string?
	for index, way in ways do
		local passes = way.clear and #way.legs > 0
		for _, leg in way.legs do
			passes = passes and legOk(leg)
		end
		if passes then
			return if index == 1 then "Straight" else "Detour"
		end
	end
	return nil
end

--[[ A measured spot against the thresholds, in this order: no floor, off the
     ring's level, water, no room, no way, near another tower's ring, near the
     mast, near Wally, near the workbench, near the spawn, near another tower's
     spot. A field not measured is passed over, and a spot with any test left
     unmeasured never passes (UNMEASURED). The first value says whether it passed; the second
     is its tier ("Open" with clear sky and a straight way, else "Covered")
     or the reason it did not. ]]
function TowerPuzzleSpots.judge(measure: Measure): (boolean, string)
	local floor = measure.floor
	if floor == nil then
		return false, "no floor"
	end
	if math.abs(floor - measure.ringY) > PUZZLES.SpotRise then
		return false, "off level"
	end
	if measure.wet == true then
		return false, "water"
	end
	if measure.room == false then
		return false, "no room"
	end
	local way = if measure.ways then wayOf(measure.ways) else nil
	if measure.ways and not way then
		return false, "no way"
	end
	if (measure.other or math.huge) < PUZZLES.SpotFromOther then
		return false, "near a tower"
	end
	if (measure.mast or math.huge) < PUZZLES.SpotFromMast or measure.inMast == true then
		return false, "near the mast"
	end
	if (measure.wally or math.huge) < PUZZLES.SpotFromWally then
		return false, "near Wally"
	end
	if measure.bench == true then
		return false, "near the workbench"
	end
	if (measure.spawn or math.huge) < PUZZLES.SpotFromSpawn then
		return false, "near the spawn"
	end
	if (measure.spot or math.huge) < PUZZLES.SpotFromSpot then
		return false, "near a spot"
	end
	if measure.wet == nil or measure.room == nil or measure.sky == nil or way == nil then
		return false, UNMEASURED
	end
	return true, if measure.sky and way == "Straight" then "Open" else "Covered"
end

--[[ The chosen spot and up to SpotKeep - 1 spares, from `verdicts` in the
     order they were measured (best first): every "Open" pass before every
     "Covered" one. Nil and no spares when nothing passed. ]]
function TowerPuzzleSpots.pick(verdicts: { Verdict }): (Verdict?, { Verdict })
	local ranked = {}
	for _, tier in { "Open", "Covered" } do
		for _, verdict in verdicts do
			if verdict.ok and verdict.tier == tier then
				table.insert(ranked, verdict)
			end
		end
	end
	local spares = {}
	for index = 2, math.min(#ranked, PUZZLES.SpotKeep) do
		table.insert(spares, ranked[index])
	end
	return ranked[1], spares
end

--[[ The middle of the amber circle round `thing`, a floor point: the first
     of up to SEARCH_BEARINGS `offsets` from it whose floor (`floorAt`, the
     floor straight down at a point, or nil) is no more than SEARCH_STEP off
     the thing's own, else the thing itself. ]]
function TowerPuzzleSpots.searchSpot(
	thing: Vector3,
	offsets: { Vector3 },
	floorAt: (Vector3) -> Vector3?
): Vector3
	for index = 1, math.min(#offsets, SEARCH_BEARINGS) do
		local floor = floorAt(thing + offsets[index])
		if floor and math.abs(floor.Y - thing.Y) <= SEARCH_STEP then
			return floor
		end
	end
	return thing
end

--[[ Where the junction box is tried on the tower, in order: points on the
     middle plane of the tower's box (the plane through `boxCentre` facing
     `front`), JunctionHeight over the box's bottom, which is the ring's
     floor. With a Panel: JunctionFromPanel along the tower's `axis` from it,
     first on the side of the tower's middle, then the other, then the
     middle. Without one: JUNCTION_SLIDE either side of the middle, then the
     middle. `boxSize` is the box measured along `axis`, up and along
     `front`. ]]
function TowerPuzzleSpots.junctionAims(
	boxCentre: Vector3,
	boxSize: Vector3,
	front: Vector3,
	axis: Vector3,
	panel: Vector3?
): { Vector3 }
	local height = boxCentre.Y - boxSize.Y / 2 + PUZZLES.JunctionHeight
	local function onPlane(point: Vector3): Vector3
		local level = Vector3.new(point.X, height, point.Z)
		return level - front * (level - boxCentre):Dot(front)
	end
	if panel then
		local side = if (panel - boxCentre):Dot(axis) < 0 then -1 else 1
		return {
			onPlane(panel - axis * side * PUZZLES.JunctionFromPanel),
			onPlane(panel + axis * side * PUZZLES.JunctionFromPanel),
			onPlane(boxCentre),
		}
	end
	return {
		onPlane(boxCentre - axis * JUNCTION_SLIDE),
		onPlane(boxCentre + axis * JUNCTION_SLIDE),
		onPlane(boxCentre),
	}
end

-- ════════════════════════════════════════════════════════════════════════════
--  Measuring (impure: the world, the services, the raycasts)
-- ════════════════════════════════════════════════════════════════════════════

-- One tower's search budget: every raycast and box query takes one.
type Meter = { left: number, spent: number }

-- What every spot of one tower is measured against.
type Env = {
	centre: Vector3,
	ringY: number,
	params: RaycastParams, -- the world's rays: solid things only, Campaign, bodies, the horde and gore aside
	water: RaycastParams, -- Terrain only, water seen
	overlap: OverlapParams,
	ignore: { Instance }, -- what a room box sees past: the rays' list and the terrain
	others: { Vector3 },
	mast: Vector3?,
	mastLow: Vector3?, -- the mast's footprint, a world-aligned box
	mastHigh: Vector3?,
	wally: Vector3?,
	spawn: Vector3?,
	taken: { Vector3 },
}

local function spend(meter: Meter): boolean
	if meter.left <= 0 then
		return false
	end
	meter.left -= 1
	meter.spent += 1
	return true
end

-- What the world tests see past: everything Campaign built, every character, the horde, the gore.
local function worldIgnore(): { Instance }
	local ignore = {}
	for _, name in { MODELS.WorldFolder, "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	return ignore
end

-- The floor under `point` (ModelKit.groundBelow), as one of the meter's rays. First: whether it could pay.
local function paidFloor(meter: Meter, point: Vector3, drop: number): (boolean, Vector3?, BasePart?)
	if not spend(meter) then
		return false, nil, nil
	end
	local floor, part = ModelKit.groundBelow(point, {}, drop)
	return true, floor, part
end

--[[ Whether a `size` box standing ROOM_LIFT over `floor` holds nothing solid
     (RespectCanCollide), the floor's own part aside. First: whether the meter
     could pay. ]]
local function roomAt(
	env: Env,
	meter: Meter,
	floor: Vector3,
	floorPart: BasePart?,
	size: Vector3
): (boolean, boolean)
	if not spend(meter) then
		return false, false
	end
	local ignore = env.ignore
	if floorPart then
		ignore = table.clone(env.ignore)
		table.insert(ignore, floorPart)
	end
	env.overlap.FilterDescendantsInstances = ignore
	local frame = CFrame.new(floor + UP * (size.Y / 2 + ROOM_LIFT))
	return true, #Workspace:GetPartBoundsInBox(frame, size, env.overlap) == 0
end

-- Whether a ray from `a` to `b` meets something solid. First: whether the meter could pay.
local function blockedBetween(env: Env, meter: Meter, a: Vector3, b: Vector3): (boolean, boolean)
	if not spend(meter) then
		return false, false
	end
	local reach = b - a
	if reach.Magnitude < 1e-3 then
		return true, false
	end
	return true, Workspace:Raycast(a, reach, env.params) ~= nil
end

--[[ One leg of a way, from the floor point `from` to the floor point `to`: a
     floor probe every SpotPathStep (from the last floor + SpotStepUp, down
     SpotStepUp + SpotStepDown), a knee ray and a chest ray between probes.
     It stops at the first step that fails, and answers nil when the meter
     runs out on the way. ]]
local function walk(env: Env, meter: Meter, from: Vector3, to: Vector3): Leg?
	local leg = { floors = { from.Y }, blocked = {}, reached = false }
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local steps = math.max(math.ceil(flat.Magnitude / PUZZLES.SpotPathStep), 1)
	local previous = from
	for step = 1, steps do
		local t = step / steps
		local probe = Vector3.new(from.X + flat.X * t, previous.Y + PUZZLES.SpotStepUp, from.Z + flat.Z * t)
		local paid, floor = paidFloor(meter, probe, PUZZLES.SpotStepUp + PUZZLES.SpotStepDown)
		if not paid then
			return nil
		end
		if not floor then
			table.insert(leg.floors, false)
			table.insert(leg.blocked, false)
			return leg
		end
		local blocked = false
		for _, height in { PUZZLES.SpotKnee, PUZZLES.SpotChest } do
			if not blocked then
				local afforded, hit = blockedBetween(env, meter, previous + UP * height, floor + UP * height)
				if not afforded then
					return nil
				end
				blocked = hit
			end
		end
		table.insert(leg.floors, floor.Y)
		table.insert(leg.blocked, blocked)
		if not stepOk(previous.Y, floor.Y, blocked) then
			return leg
		end
		previous = floor
	end
	-- The last probe stood on the goal's own spot: its floor must meet the goal's.
	table.insert(leg.floors, to.Y)
	table.insert(leg.blocked, false)
	leg.reached = true
	return leg
end

--[[ A way out of the ring to `spot`: from the ring's edge (Radius - 1 out on
     `bearing`, a floor with EDGE_ROOM of room to stand in), through `bend`
     when there is one. Nil when the meter ran out. ]]
local function wayTo(env: Env, meter: Meter, bearing: Vector3, spot: Vector3, bend: Vector3?): Way?
	local edge = env.centre + bearing * (TOWERS.Radius - 1)
	local paid, floor, part = paidFloor(
		meter,
		Vector3.new(edge.X, env.ringY + PUZZLES.SpotStepUp, edge.Z),
		PUZZLES.SpotStepUp + PUZZLES.SpotStepDown
	)
	if not paid then
		return nil
	end
	if not floor then
		return { clear = false, legs = {} }
	end
	local afforded, clear = roomAt(env, meter, floor, part, EDGE_ROOM)
	if not afforded then
		return nil
	end
	local way = { clear = clear, legs = {} }
	if not clear then
		return way
	end
	local from = floor
	for _, goal in (if bend then { bend, spot } else { spot }) do
		local leg = walk(env, meter, from, goal)
		if not leg then
			return nil
		end
		table.insert(way.legs, leg)
		if not legOk(leg) then
			return way
		end
		from = goal
	end
	return way
end

-- Whether judge has already refused what is measured so far (not merely waiting for more).
local function refused(measure: Measure): boolean
	local ok, why = TowerPuzzleSpots.judge(measure)
	return not ok and why ~= UNMEASURED
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function nearest(point: Vector3, list: { Vector3 }): number
	local best = math.huge
	for _, other in list do
		best = math.min(best, flatDistance(point, other))
	end
	return best
end

--[[ One candidate measured, cheapest test first, stopping at the first one
     judge refuses: the floor, the distances (free), the water, the room,
     the sky, then the straight way and, when it fails, a detour either side.
     Returns the measure, the floor point, and false when the meter ran out
     before it was done (the measure is then unfinished). ]]
local function measureSpot(env: Env, meter: Meter, candidate: Candidate): (Measure, Vector3?, boolean)
	local measure: Measure = { ringY = env.ringY }
	local at = candidate.position
	local paid, floor, part =
		paidFloor(meter, Vector3.new(at.X, env.ringY + PUZZLES.SpotRise, at.Z), PUZZLES.SpotRise * 2)
	if not paid then
		return measure, nil, false
	end
	measure.floor = if floor then floor.Y else nil
	if not floor or refused(measure) then
		return measure, floor, true
	end

	measure.other = nearest(floor, env.others)
	measure.mast = if env.mast then flatDistance(floor, env.mast) else math.huge
	measure.inMast = false
	if env.mastLow and env.mastHigh then
		local low, high =
			env.mastLow - Vector3.one * SPOT_MAST_PAD, env.mastHigh + Vector3.one * SPOT_MAST_PAD
		measure.inMast = floor.X >= low.X
			and floor.X <= high.X
			and floor.Z >= low.Z
			and floor.Z <= high.Z
			and floor.Y >= low.Y
			and floor.Y <= high.Y
	end
	measure.wally = if env.wally then flatDistance(floor, env.wally) else math.huge
	local bench = Registry.find("GunBench")
	measure.bench = bench ~= nil and bench:isNear(floor, PUZZLES.SpotFromBench)
	measure.spawn = if env.spawn then flatDistance(floor, env.spawn) else math.huge
	measure.spot = nearest(floor, env.taken)
	if refused(measure) then
		return measure, floor, true
	end

	-- Water: a Terrain-only ray from above, because groundBelow sees a pond's bed.
	if not spend(meter) then
		return measure, floor, false
	end
	local top = env.ringY + PUZZLES.SpotRise + WATER_LIFT
	local stop = floor.Y + WATER_STOP
	local splash = if top > stop
		then Workspace:Raycast(Vector3.new(floor.X, top, floor.Z), Vector3.new(0, stop - top, 0), env.water)
		else nil
	measure.wet = splash ~= nil and splash.Material == Enum.Material.Water
	if refused(measure) then
		return measure, floor, true
	end

	local afforded, room = roomAt(env, meter, floor, part, PUZZLES.SpotRoom)
	if not afforded then
		return measure, floor, false
	end
	measure.room = room
	if refused(measure) then
		return measure, floor, true
	end

	if not spend(meter) then
		return measure, floor, false
	end
	measure.sky = Workspace:Raycast(floor + UP * SKY_LIFT, UP * PUZZLES.SpotSky, env.params) == nil

	local out = flatUnit(floor - env.centre) or Vector3.zAxis
	local radius = flatDistance(floor, env.centre)
	local straight = wayTo(env, meter, out, floor, nil)
	if not straight then
		return measure, floor, false
	end
	local ways = { straight }
	if wayOf(ways) == nil then
		for _, side in { 1, -1 } do
			local turned = CFrame.Angles(0, math.rad(PUZZLES.DetourAngle * side), 0):VectorToWorldSpace(out)
			local bendAt = env.centre + turned * (radius * PUZZLES.DetourAt)
			local bendPaid, bend = paidFloor(
				meter,
				Vector3.new(bendAt.X, env.ringY + PUZZLES.SpotRise, bendAt.Z),
				PUZZLES.SpotRise * 2
			)
			if not bendPaid then
				return measure, floor, false
			end
			local detour = if bend
				then wayTo(env, meter, turned, floor, bend)
				else { clear = false, legs = {} }
			if not detour then
				return measure, floor, false
			end
			table.insert(ways, detour)
			if wayOf({ detour }) ~= nil then
				break
			end
		end
	end
	measure.ways = ways
	return measure, floor, true
end

--[[ Candidates measured and judged in order until SpotKeep pass as Open,
     SpotBudget have been measured, or the meter runs out. Every refusal goes
     into `rejected` (for Debug.DrawSites); every verdict is returned. ]]
local function search(env: Env, meter: Meter, list: { Candidate }, rejected: { any }): { Verdict }
	local verdicts = {}
	local open = 0
	for index, candidate in list do
		if index > PUZZLES.SpotBudget or open >= PUZZLES.SpotKeep or meter.left <= 0 then
			break
		end
		local measure, floor, finished = measureSpot(env, meter, candidate)
		if not finished then
			break
		end
		local ok, word = TowerPuzzleSpots.judge(measure)
		local position = floor or candidate.position
		if ok then
			table.insert(verdicts, { position = position, ok = true, tier = word, pad = candidate.pad })
			if word == "Open" then
				open += 1
			end
		else
			table.insert(verdicts, { position = position, ok = false, reason = word, pad = candidate.pad })
			table.insert(rejected, { position = position, reason = word })
		end
	end
	return verdicts
end

-- Wally's floor model, placed by his own prep just before Campaign's.
local function wallyPosition(): Vector3?
	for _, instance in CollectionService:GetTagged(Attributes.WallyTag) do
		if instance:IsDescendantOf(Workspace) then
			if instance:IsA("Model") then
				return instance:GetPivot().Position
			elseif instance:IsA("BasePart") then
				return instance.Position
			end
		end
	end
	return nil
end

local function spawnPosition(): Vector3?
	local level = Registry.find("LevelService")
	if not level or typeof(level.getSurvivorSpawnCFrame) ~= "function" then
		return nil
	end
	local ok, frame = pcall(level.getSurvivorSpawnCFrame, level, 1)
	return if ok and typeof(frame) == "CFrame" then frame.Position else nil
end

-- The middle extent of a part's three sides: under MAST_THIN is a wire or a strut.
local function middleSide(size: Vector3): number
	return size.X + size.Y + size.Z - math.min(size.X, size.Y, size.Z) - math.max(size.X, size.Y, size.Z)
end

--[[ The radio mast's footprint near the ground, as a world-aligned box: its
     solid parts that reach down to within MAST_LOW of its foot, with their
     middles within MAST_REACH of it across. The whole mast's box would take
     in its guy wires and their anchor blocks, 479 studs of column and every
     spot for a tower near it. Nil when there is no mast, or nothing solid
     near its foot. ]]
local function mastFootprint(beacon: Instance, foot: Vector3): (Vector3?, Vector3?)
	local low, high = nil, nil
	for _, part in ModelKit.partsOf(beacon) do
		if part.Transparency < INVISIBLE and middleSide(part.Size) >= MAST_THIN then
			local frame, half = part.CFrame, part.Size / 2
			local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
			local reach = Vector3.new(
				math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
				math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
				math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
			)
			local near = Vector3.new(frame.Position.X - foot.X, 0, frame.Position.Z - foot.Z).Magnitude
				<= MAST_REACH
			if near and frame.Position.Y - reach.Y <= foot.Y + MAST_LOW then
				low = if low then low:Min(frame.Position - reach) else frame.Position - reach
				high = if high then high:Max(frame.Position + reach) else frame.Position + reach
			end
		end
	end
	return low, high
end

local function environment(ctx: Ctx, tower: Tower, taken: { Vector3 }): Env
	local ignore = worldIgnore()
	local params = RaycastUtil.excluding(ignore)
	params.RespectCanCollide = true
	local water = RaycastParams.new()
	water.FilterType = Enum.RaycastFilterType.Include
	water.FilterDescendantsInstances = { Workspace.Terrain }
	water.IgnoreWater = false
	local roomIgnore = table.clone(ignore)
	table.insert(roomIgnore, Workspace.Terrain)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.RespectCanCollide = true

	local others = {}
	for _, other in ctx.towers or {} do
		if other ~= tower and other.site then
			table.insert(others, other.site.position)
		end
	end
	local mast, mastLow, mastHigh = nil, nil, nil
	local beacon = ctx.finale and ctx.finale.beacon
	if beacon and beacon.Parent then
		mast = ctx.finale.site or ModelKit.bounds(beacon).Position
		mastLow, mastHigh = mastFootprint(beacon, mast)
	end
	return {
		centre = tower.site.position,
		ringY = tower.site.position.Y,
		params = params,
		water = water,
		overlap = overlap,
		ignore = roomIgnore,
		others = others,
		mast = mast,
		mastLow = mastLow,
		mastHigh = mastHigh,
		wally = wallyPosition(),
		spawn = spawnPosition(),
		taken = taken or {},
	}
end

-- ── pads ────────────────────────────────────────────────────────────────────

local function padFree(placer: any, pad: BasePart): boolean
	if not placer or typeof(placer.isPadFree) ~= "function" then
		return false
	end
	local ok, free = pcall(placer.isPadFree, placer, pad)
	return ok and free == true
end

-- Every free FL_ItemSpawn pad in the live map, by its top.
local function freePads(root: Instance?): { Pad }
	local pads = {}
	if not root then
		return pads
	end
	local placer = Registry.find("ItemPlacer")
	for _, pad in CollectionService:GetTagged(TAG_PAD) do
		if pad:IsA("BasePart") and pad:IsDescendantOf(root) and padFree(placer, pad) then
			table.insert(pads, { position = pad.Position + UP * (pad.Size.Y / 2), part = pad })
		end
	end
	return pads
end

--[[ Reserves `own` (the pad a spot came from) and every free pad whose top
     is within PAD_NEAR across and PAD_RISE up or down of `point`, so no
     restock puts a medkit inside the prop and Wally never takes it. Each
     goes into plan.pads once. ]]
local function reserveAround(root: Instance?, plan: PuzzlePlan, point: Vector3, own: BasePart?)
	local placer = Registry.find("ItemPlacer")
	if not placer or typeof(placer.reservePad) ~= "function" then
		return
	end
	local function hold(pad: BasePart)
		if table.find(plan.pads, pad) then
			return
		end
		if pcall(placer.reservePad, placer, pad) then
			table.insert(plan.pads, pad)
		end
	end
	if own and padFree(placer, own) then
		hold(own)
	end
	if not root then
		return
	end
	for _, pad in CollectionService:GetTagged(TAG_PAD) do
		if pad:IsA("BasePart") and pad:IsDescendantOf(root) and padFree(placer, pad) then
			local top = pad.Position + UP * (pad.Size.Y / 2)
			if flatDistance(top, point) <= PAD_NEAR and math.abs(top.Y - point.Y) <= PAD_RISE then
				hold(pad)
			end
		end
	end
end

-- ── the junction box ────────────────────────────────────────────────────────

-- How far a box (`frame`, `size`) reaches along the flat unit `direction`, each way from its middle.
local function halfAlong(frame: CFrame, size: Vector3, direction: Vector3): number
	return math.abs(frame.RightVector:Dot(direction)) * size.X / 2
		+ math.abs(frame.UpVector:Dot(direction)) * size.Y / 2
		+ math.abs(frame.LookVector:Dot(direction)) * size.Z / 2
end

--[[ Where the junction box goes on `tower` (its model's box `frame`, `size`),
     and how: "Face" on the first aim (junctionAims) whose ray back along
     -front meets a visible, upright face of the tower looking out its front
     way, with the box's middle clear of the Panel; else "Ground", standing on
     the floor out in front of the tower with room for it; else "Plate", in
     the air just in front. Returns the box's middle with its front looking
     out, the mount, the rays and box queries it took, and the floor a
     "Ground" box stands on (the tower's middle otherwise). ]]
local function mountBox(
	env: Env,
	tower: Tower,
	frame: CFrame,
	size: Vector3,
	front: Vector3,
	axis: Vector3
): (CFrame, string, number, Vector3)
	local box = PUZZLES.JunctionSize
	local ringY = tower.site.position.Y
	local boxSize = Vector3.new(
		halfAlong(frame, size, axis) * 2,
		halfAlong(frame, size, UP) * 2,
		halfAlong(frame, size, front) * 2
	)
	local boxCentre = frame.Position
	local panel = if tower.panel and tower.panel.Parent then tower.panel.Position else nil
	local rays = 0

	local model = tower.model
	if model and model.Parent then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { model }
		for _, aim in TowerPuzzleSpots.junctionAims(boxCentre, boxSize, front, axis, panel) do
			rays += 1
			local reach = boxSize.Z / 2 + JUNCTION_REACH
			local hit = Workspace:Raycast(aim + front * reach, -front * (reach + JUNCTION_PAST), params)
			local normal = if hit then flatUnit(hit.Normal) else nil
			if
				hit
				and normal
				and hit.Instance.Transparency < INVISIBLE
				and math.abs(hit.Normal.Y) < FLAT_FACE
				and normal:Dot(front) >= FACING
			then
				local face = Vector3.new(hit.Position.X, ringY + PUZZLES.JunctionHeight, hit.Position.Z)
				local centre = face + normal * (box.Z / 2 + JUNCTION_GAP)
				if not panel or (centre - panel).Magnitude >= box.X / 2 + JUNCTION_CLEAR then
					return CFrame.lookAt(centre, centre + normal), "Face", rays, boxCentre
				end
			end
		end
	end

	local side = if panel and (panel - boxCentre):Dot(axis) < 0 then -1 else 1
	local spot = boxCentre + front * (boxSize.Z / 2 + GROUND_OUT) - axis * side * GROUND_ALONG
	rays += 1
	local floor, floorPart =
		ModelKit.groundBelow(Vector3.new(spot.X, ringY + GROUND_STEP, spot.Z), {}, GROUND_STEP * 2)
	if floor and math.abs(floor.Y - ringY) <= GROUND_STEP then
		local room = Vector3.new(box.X + GROUND_ROOM, PUZZLES.JunctionHeight + box.Y / 2, box.Z + GROUND_ROOM)
		local ignore = table.clone(env.ignore)
		if floorPart then
			table.insert(ignore, floorPart)
		end
		env.overlap.FilterDescendantsInstances = ignore
		rays += 1
		local lifted = CFrame.new(floor + UP * (room.Y / 2 + ROOM_LIFT))
		if #Workspace:GetPartBoundsInBox(lifted, room, env.overlap) == 0 then
			local centre = floor + UP * PUZZLES.JunctionHeight
			return CFrame.lookAt(centre, centre + front), "Ground", rays, floor
		end
	end

	local plate = Vector3.new(boxCentre.X, ringY + PUZZLES.JunctionHeight, boxCentre.Z)
		+ front * (boxSize.Z / 2 + PLATE_OUT)
	return CFrame.lookAt(plate, plate + front), "Plate", rays, boxCentre
end

-- ── markers ─────────────────────────────────────────────────────────────────

--[[ This tower's author marker: "Light Tower Puzzle Spot n" for its own
     number, else the nearest unnumbered one whose nearest tower it is, within
     MarkerReach. ]]
local function markerFor(ctx: Ctx, tower: Tower): Instance?
	if not ctx.root then
		return nil
	end
	local found = ModelKit.findAll(ctx.root, MODELS.PuzzleSpot)
	for _, marker in found do
		if marker.order == tower.index then
			return marker.instance
		end
	end
	local best, bestDistance = nil, math.huge
	for _, marker in found do
		if marker.order == 0 then
			local at = ModelKit.bounds(marker.instance).Position
			local owner, ownerDistance = nil, math.huge
			for _, other in ctx.towers or {} do
				local distance = flatDistance(at, other.site.position)
				if distance < ownerDistance then
					owner, ownerDistance = other, distance
				end
			end
			if owner == tower and ownerDistance <= PUZZLES.MarkerReach and ownerDistance < bestDistance then
				best, bestDistance = marker.instance, ownerDistance
			end
		end
	end
	return best
end

-- What the warnings call a kind's thing.
local THING_OF = table.freeze({
	Fuse = "fuse",
	Code = "note",
	Switches = "switch tag",
	Fuel = "fuel can",
	Key = "zombie with the key",
})
local function thingOf(kind: string): string
	return (THING_OF :: any)[kind] or "puzzle"
end

-- ════════════════════════════════════════════════════════════════════════════
--  The public functions
-- ════════════════════════════════════════════════════════════════════════════

--[[ plan's body: tower `tower`'s plan, at prep: its spot, the spares, the
     junction box's mount, and the pads it reserved itself (plan.pads, which
     is `pads`, so plan still holds them if this throws; released at
     teardown). `taken` holds the spots already chosen, for this tower and the
     others; `more`, that this is not the first thing of this tower's. See the header for the order of things. Never yields. ]]
local function planInto(
	ctx: Ctx,
	tower: Tower,
	kind: string,
	taken: { Vector3 },
	random: Random,
	pads: { BasePart },
	more: boolean?
): PuzzlePlan
	local centre = tower.site.position
	local front = flatUnit(-tower.site.heading) or Vector3.zAxis
	local frame, size = CFrame.new(centre), Vector3.zero
	if tower.model and tower.model.Parent then
		frame, size = tower.model:GetBoundingBox()
	end
	local along = if size.X >= size.Z then frame.RightVector else frame.LookVector
	local axis = flatUnit(along) or front:Cross(UP)
	local plan: PuzzlePlan = {
		kind = kind,
		tier = "Junction",
		spot = nil,
		spares = {},
		rejected = {},
		front = front,
		axis = axis,
		junction = CFrame.lookAt(centre, centre + front),
		mount = "Plate",
		pads = pads,
		rays = 0,
	}
	local mapName = if ctx.root then ctx.root.Name else "the map"
	local env = environment(ctx, tower, taken)

	local junction, mount, rays, footing = mountBox(env, tower, frame, size, front, axis)
	plan.junction, plan.mount, plan.rays = junction, mount, rays
	if mount == "Ground" then
		reserveAround(ctx.root, plan, footing, nil)
		warnOnce(
			"ground:" .. mapName .. ":" .. tower.index,
			string.format(
				"light tower %d on %s has no face beside its Panel the junction box fits on, so the box stands "
					.. "on the ground in front of it",
				tower.index,
				mapName
			)
		)
	elseif mount == "Plate" then
		warnOnce(
			"plate:" .. mapName .. ":" .. tower.index,
			string.format(
				"light tower %d on %s has no face beside its Panel and no floor in front of it for the junction "
					.. "box, so the box hangs in the air in front of it",
				tower.index,
				mapName
			)
		)
	end
	if kind == "Panel" then
		return plan
	end

	local marker = if more then nil else markerFor(ctx, tower)
	if marker then
		local floor = ModelKit.groundBelow(ModelKit.bounds(marker).Position, { marker }, PUZZLES.MarkerDrop)
		plan.rays += 1
		if not floor then
			--[[ Trusted, but not into the air: the unlock's recheck wants the floor
			     where the spot was, so a spot with none would only ever fall to
			     the junction box then. It goes there now, where DrawSites shows it. ]]
			warnOnce(
				"markerfloor:" .. marker:GetFullName(),
				string.format(
					"%s has no floor within %d studs under it (nothing solid, or only a Roof, Wall or Ceiling), "
						.. "so light tower %d's %s goes on its junction box instead: stand the marker on the floor",
					marker:GetFullName(),
					PUZZLES.MarkerDrop,
					tower.index,
					thingOf(kind)
				)
			)
			return plan
		end
		plan.tier = "Marker"
		plan.spot = floor
		reserveAround(ctx.root, plan, floor, nil)
		return plan
	end

	-- FIND THE WAY OUT: the places were walked to (Campaign/Maze), and straight lines through a maze find none.
	if tower.site.indoors then
		local things = tower.site.things or {}
		if more then
			local left = {}
			for _, floor in things do
				if nearest(floor, taken) >= PUZZLES.SpotFromSpot then
					table.insert(left, floor)
				end
			end
			things = left
		end
		if things[1] then
			plan.tier, plan.spot = "Covered", things[1]
			for index = 2, #things do
				table.insert(plan.spares, things[index])
			end
			reserveAround(ctx.root, plan, things[1], nil)
		end
		return plan
	end

	local meter: Meter = { left = math.max(PUZZLES.RayBudget, 0), spent = 0 }
	local verdicts = search(
		env,
		meter,
		TowerPuzzleSpots.candidates(centre, front, freePads(ctx.root), random),
		plan.rejected
	)
	local chosen, spares = TowerPuzzleSpots.pick(verdicts)
	local tier = if chosen then chosen.tier else nil
	if not chosen then
		verdicts =
			search(env, meter, TowerPuzzleSpots.candidates(centre, front, {}, random, true), plan.rejected)
		chosen, spares = TowerPuzzleSpots.pick(verdicts)
		tier = if chosen then "Near" else nil
	end
	plan.rays += meter.spent

	if chosen then
		plan.tier = tier
		plan.spot = chosen.position
		for _, spare in spares do
			table.insert(plan.spares, spare.position)
		end
		reserveAround(ctx.root, plan, chosen.position, chosen.pad)
		if tier == "Near" then
			warnOnce(
				"near:" .. mapName .. ":" .. tower.index,
				string.format(
					"light tower %d on %s has nowhere for its %s %d to %d studs out, so it goes just outside the "
						.. "ring: put a %s %d where you want it",
					tower.index,
					mapName,
					thingOf(kind),
					PUZZLES.SpotMin,
					PUZZLES.SpotMax,
					MODELS.PuzzleSpot,
					tower.index
				)
			)
		end
	else
		warnOnce(
			"junction:" .. mapName .. ":" .. tower.index,
			string.format(
				"light tower %d on %s has nowhere for its %s, even just outside the ring (%d spots refused, %d "
					.. "rays), so it goes on the junction box itself: put a %s %d where you want it",
				tower.index,
				mapName,
				thingOf(kind),
				#plan.rejected,
				plan.rays,
				MODELS.PuzzleSpot,
				tower.index
			)
		)
	end
	return plan
end

--[[ Tower `tower`'s plan, at prep (planInto). One that throws leaves no pad
     reserved: every pad it took is released before the error goes on to
     TowerPuzzles.prepare's warning. ItemPlacer's reservations outlive
     clearPlaced, so a pad left held would get no item in any mode, Classic
     and Versus included, until a different map is loaded (MapService:ensure
     keeps the live map, pads and all, from one round to the next). Never
     yields. ]]
function TowerPuzzleSpots.plan(
	ctx: Ctx,
	tower: Tower,
	kind: string,
	taken: { Vector3 },
	random: Random,
	more: boolean?
): PuzzlePlan
	local pads: { BasePart } = {}
	local ok, plan = pcall(planInto, ctx, tower, kind, taken, random, pads, more)
	if ok then
		return plan
	end
	local placer = Registry.find("ItemPlacer")
	if placer and typeof(placer.releasePad) == "function" then
		for _, pad in pads do
			pcall(placer.releasePad, placer, pad)
		end
	end
	error(plan, 0)
end

--[[ After the plan: the free item pads at the floor point `point` reserved
     for `plan` as its spot's were (reserveAround) and listed in plan.pads,
     which the teardown releases. TowerPuzzles', for a spare it takes at the
     unlock and for the floor beside the junction box, neither of which
     plan reserves. ]]
function TowerPuzzleSpots.reserve(ctx: Ctx, plan: PuzzlePlan, point: Vector3)
	if not ctx or typeof(plan) ~= "table" or typeof(plan.pads) ~= "table" or typeof(point) ~= "Vector3" then
		return
	end
	reserveAround(ctx.root, plan, point, nil)
end

--[[ At the unlock: is the floor point `position` still a spot? The floor
     straight down within RECHECK_STEP of where it was, the SpotRoom box over
     it still clear (debris, a destroyed floor, a prop moved in), and no item
     in that box either: a pickup never collides, so the clear test sees past
     one, and a spare is often an item pad a restock has filled since. ]]
function TowerPuzzleSpots.recheck(position: Vector3): boolean
	if typeof(position) ~= "Vector3" then
		return false
	end
	local floor, part = ModelKit.groundBelow(position, {}, RECHECK_STEP)
	if not floor or math.abs(floor.Y - position.Y) > RECHECK_STEP then
		return false
	end
	local ignore = worldIgnore()
	table.insert(ignore, Workspace.Terrain)
	if part then
		table.insert(ignore, part)
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore
	overlap.RespectCanCollide = true
	local room = PUZZLES.SpotRoom
	local box = CFrame.new(floor + UP * (room.Y / 2 + ROOM_LIFT))
	if #Workspace:GetPartBoundsInBox(box, room, overlap) > 0 then
		return false
	end
	--[[ Every pickup's Model carries PickupTag; its parts are CanCollide off,
	     so this one leaves RespectCanCollide off, and the parts a player sees
	     are queryable (only its invisible handle and floor ring are not). ]]
	local items = OverlapParams.new()
	items.FilterType = Enum.RaycastFilterType.Include
	items.FilterDescendantsInstances = CollectionService:GetTagged(Attributes.PickupTag)
	return #Workspace:GetPartBoundsInBox(box, room, items) == 0
end

--[[ The centre of the amber circle round `thing`, a floor point: SearchOffset
     from it on a random bearing with floor about as high as its own, or
     `thing` itself when no bearing has (searchSpot, with the real floor). ]]
function TowerPuzzleSpots.searchCentre(thing: Vector3, random: Random): Vector3
	local offsets = {}
	local start = random:NextNumber(0, math.pi * 2)
	local low, high = PUZZLES.SearchOffset[1], PUZZLES.SearchOffset[2]
	for bearing = 0, SEARCH_BEARINGS - 1 do
		local angle = start + bearing * (math.pi * 2 / SEARCH_BEARINGS)
		local distance = random:NextNumber(low, high)
		table.insert(offsets, Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance))
	end
	return TowerPuzzleSpots.searchSpot(thing, offsets, function(point: Vector3): Vector3?
		return (ModelKit.groundBelow(Vector3.new(point.X, thing.Y, point.Z), {}, SEARCH_STEP))
	end)
end

--[[ Prep: hides every Light Tower Puzzle Spot marker for the round, through
     ctx.journal, as CampaignService hides its tower markers: each part
     invisible and out of every collision, ray and touch, each Decal clear,
     each gui off. The journal puts them back at teardown. ]]
function TowerPuzzleSpots.hideMarkers(ctx: Ctx)
	if not ctx or not ctx.root or not ctx.journal then
		return
	end
	for _, marker in ModelKit.findAll(ctx.root, MODELS.PuzzleSpot) do
		for _, part in ModelKit.partsOf(marker.instance) do
			ctx.journal:set(part, "Transparency", 1)
			ctx.journal:set(part, "CanCollide", false)
			ctx.journal:set(part, "CanQuery", false)
			ctx.journal:set(part, "CanTouch", false)
		end
		for _, descendant in marker.instance:GetDescendants() do
			if descendant:IsA("Decal") then
				ctx.journal:set(descendant, "Transparency", 1)
			elseif descendant:IsA("SurfaceGui") or descendant:IsA("BillboardGui") then
				ctx.journal:set(descendant, "Enabled", false)
			end
		end
	end
end

--[[ Debug.DrawSites: a cube for every spot measured, into `folder`. Orange
     for the chosen spot, yellow for the spares, grey for the refused (the
     reason in its name), cyan for the junction box. Returns them, for the
     caller's trove. ]]
function TowerPuzzleSpots.draw(plans: { PuzzlePlan }, folder: Instance): { BasePart }
	local parts = {}
	local function cube(name: string, position: Vector3, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.one
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = color
		part.CFrame = CFrame.new(position)
		part.Parent = folder
		table.insert(parts, part)
	end
	for _, plan in plans do
		if typeof(plan) == "table" then
			for _, refusal in plan.rejected or {} do
				cube("Puzzle " .. refusal.reason, refusal.position + UP * 0.5, DRAW_REJECTED)
			end
			for _, spare in plan.spares or {} do
				cube("Puzzle Spare", spare + UP * 0.5, DRAW_SPARE)
			end
			if plan.spot then
				cube("Puzzle Spot", plan.spot + UP * 0.5, DRAW_SPOT)
			end
			if plan.junction then
				cube("Puzzle Junction", plan.junction.Position, DRAW_JUNCTION)
			end
		end
	end
	return parts
end

return TowerPuzzleSpots
